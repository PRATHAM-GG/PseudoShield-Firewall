import 'dart:async';
import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'package:pseudoshield/core/theme/tokens.dart';
import 'package:pseudoshield/features/firewall/app_list_tile.dart';
import 'package:pseudoshield/features/firewall/app_rule_screen.dart';
import 'package:pseudoshield/features/firewall/firewall_bridge.dart';
import 'package:pseudoshield/features/firewall/rule_engine.dart';

/// Foreground color on the saturated featured tile (#1A1A1A per DESIGN.md's
/// on-accent/on-primary/on-secondary, which all resolve to #1A1A1A).
const Color _kOnAccent = Color(0xFF1A1A1A);

/// Alpha for secondary text inside the saturated tile
/// (DESIGN.md featured-tile recipe: text-accent-foreground/70).
const int _kOnAccentSecondaryAlpha = 179; // 0.70 * 255

/// Ceiling used to scale the per-row usage progress bar (0-1).
const double _kUsageScaleMb = 100;

class _AppEntry {
  _AppEntry({
    required this.package,
    required this.name,
    this.iconBytes,
    required this.decision,
    required this.mbToday,
  });

  final String package;
  final String name;
  final Uint8List? iconBytes;
  final Decision decision;
  final double mbToday;
}

/// Firewall dashboard: master enable/disable featured tile + app list.
///
/// Queries [FirewallBridge.getInstalledApps] for the app list and
/// [FirewallBridge.getRules] for each app's ALLOW/BLOCK policy. Tapping a row
/// pushes [AppRuleScreen]; the list reloads whenever [FirewallBridge.rulesVersion]
/// bumps (a rule was saved) so badges never go stale.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  List<_AppEntry> _apps = const [];
  bool _loading = true;
  bool _usageAccessGranted = false;
  bool _showSystemApps = false; // filter: show system apps too
  String _searchQuery = '';
  bool _toggling = false; // guards the master switch while start/stop runs

  int _appsBlocked = 0;
  int _totalApps = 0;
  bool _defaultDenyEnabled = false; // default-deny for newly installed apps

  StreamSubscription<String>? _newAppSubscription;
  VoidCallback? _rulesListener;

  @override
  void initState() {
    super.initState();
    _load();
    // Reload badges after any rule save and after a new-app (default-deny)
    // rule is written by NewAppReceiver.
    _rulesListener = () => _load();
    FirewallBridge.rulesVersion.addListener(_rulesListener!);
    _newAppSubscription = FirewallBridge.newAppBlocked.listen(
      (_) => _load(),
      onError: (_, _) => null,
    );
  }

  @override
  void dispose() {
    if (_rulesListener != null) {
      FirewallBridge.rulesVersion.removeListener(_rulesListener!);
    }
    _newAppSubscription?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    // Set the active UID FIRST so getRules below reads this user's rules
    // (fresh logins have no active uid until this call).
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null && user.uid.isNotEmpty) {
        await FirewallBridge.setActiveUid(user.uid);
      }
    } catch (_) {
      // Firebase not initialized (e.g. in tests); skip setting active UID.
    }

    final apps = await FirewallBridge.getInstalledApps();
    final rules = await FirewallBridge.getRules();

    // Default-deny flag for newly installed apps (Task 14).
    try {
      _defaultDenyEnabled = await FirewallBridge.isDefaultDenyEnabled();
    } catch (_) {
      _defaultDenyEnabled = false;
    }

    // Master VPN state for the featured switch (truthful service flag).
    try {
      await FirewallBridge.getFirewallState();
    } catch (_) {
      // Channel unavailable; notifier keeps its last value.
    }

    // Usage access is system-wide; check once using the first app's identity.
    if (apps.isNotEmpty) {
      final first = apps.first;
      _usageAccessGranted = await FirewallBridge.hasUsageAccess(
        packageName: first['package'] as String? ?? '',
        uid: (first['uid'] as num?)?.toInt() ?? 0,
      );
    }

    final byPackage = <String, Rule>{};
    for (final raw in rules) {
      final pkg = raw['package'] as String?;
      if (pkg == null) continue;
      byPackage[pkg] = Rule(
        wifi: _decisionOf(raw['wifi']),
        mobile: _decisionOf(raw['mobile']),
      );
    }

    final entries = <_AppEntry>[];
    for (final raw in apps) {
      final pkg = raw['package'] as String?;
      final uid = (raw['uid'] as num?)?.toInt();
      // Filter out system apps unless the user opted to show them. Prefer the
      // FLAG_SYSTEM bit sent by the host; fall back to the uid heuristic, and
      // keep apps with unknown metadata (e.g. test fixtures).
      final isSystem = raw['isSystem'] as bool? ??
          (uid != null && uid < 10000);
      if (!_showSystemApps && isSystem) continue;
      final rule = pkg != null ? byPackage[pkg] : null;
      entries.add(_AppEntry(
        package: pkg ?? '',
        name: raw['name'] as String? ?? 'Unknown',
        iconBytes: raw['icon'] is Uint8List ? raw['icon'] as Uint8List : null,
        decision: _effective(rule),
        mbToday: (raw['mbToday'] as num?)?.toDouble() ?? 0.0,
      ));
    }

    // Sort blocked apps first, then alphabetically by name.
    entries.sort((a, b) {
      final aBlocked = a.decision == Decision.block ? 1 : 0;
      final bBlocked = b.decision == Decision.block ? 1 : 0;
      if (aBlocked != bBlocked) return bBlocked - aBlocked;
      return a.name.compareTo(b.name);
    });

    final appsBlocked = entries.where(
      (e) => e.decision == Decision.block,
    ).length;
    final totalApps = entries.length;

    if (!mounted) return;
    setState(() {
      _apps = entries;
      _loading = false;
      _appsBlocked = appsBlocked;
      _totalApps = totalApps;
    });
  }

  /// Starts/stops the VPN from the featured switch and reconciles the
  /// notifier with the service flag afterwards (covers consent-denied and
  /// establish-failure cases where the optimistic value would lie).
  Future<void> _setFirewall(bool enable) async {
    if (_toggling) return;
    setState(() => _toggling = true);
    try {
      if (enable) {
        await FirewallBridge.startFirewall();
      } else {
        await FirewallBridge.stopFirewall();
      }
      // Give the service a beat to establish/tear down, then read truth.
      await Future<void>.delayed(const Duration(milliseconds: 500));
      await FirewallBridge.getFirewallState();
    } catch (_) {
      // Channel error: leave notifier as-is.
    } finally {
      if (mounted) setState(() => _toggling = false);
    }
  }

  static Decision _decisionOf(dynamic value) {
    if (value == null) return Decision.allow;
    return value == 'BLOCK' ? Decision.block : Decision.allow;
  }

  /// Effective per-app decision shown on the row badge: BLOCK if either
  // network path is blocked, otherwise ALLOW (default-open when no rule).
  static Decision _effective(Rule? rule) {
    if (rule == null) return Decision.allow;
    return rule.wifi == Decision.block || rule.mobile == Decision.block
        ? Decision.block
        : Decision.allow;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: PsColors.background,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          children: [
            // Master firewall enable/disable (replaces the old privacy score
            // tile and the old center FAB — one loud featured tile).
            _firewallTile(),
            const SizedBox(height: 16),
            // Default-deny toggle for newly installed apps (Task 14).
            _defaultDenyTile(),
            const SizedBox(height: 16),
            // Search bar for apps.
            TextField(
              decoration: InputDecoration(
                hintText: 'Search apps...',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
              onChanged: (query) {
                setState(() {
                  _searchQuery = query.toLowerCase();
                });
              },
            ),
            const SizedBox(height: 16),
            // Filter chips: show system apps, show blocked only.
            Row(
              children: [
                FilterChip(
                  label: const Text('Show system apps'),
                  selected: _showSystemApps,
                  // Reload so the filter re-applies: entries are filtered
                  // during _load(), not at build time.
                  onSelected: (v) async {
                    setState(() => _showSystemApps = v);
                    await _load();
                  },
                  // Ensure adequate tap target and visual feedback.
                  showCheckmark: true,
                  checkmarkColor: PsColors.accent,
                  side: BorderSide(
                    color: _showSystemApps ? PsColors.accent : PsColors.border,
                    width: 1.5,
                  ),
                  selectedColor: PsColors.accent.withOpacity(0.12),
                  backgroundColor: PsColors.surface,
                  labelStyle: PsType.labelUpper.copyWith(
                    color: _showSystemApps ? PsColors.accent : PsColors.onSurfaceVariant,
                    fontSize: 13,
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                ),
                const SizedBox(width: 12),
              ],
            ),
            const SizedBox(height: 12),
            // Apps section.
            Text(
              'APPS',
              style: PsType.labelUpper.copyWith(
                color: PsColors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            if (_loading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: CircularProgressIndicator(),
                ),
              )
            else ..._apps.where((app) =>
                _searchQuery.isEmpty ||
                app.name.toLowerCase().contains(_searchQuery) ||
                app.package.toLowerCase().contains(_searchQuery)
            ).map((app) {
                  return Column(
                    children: [
                      AppListTile(
                        name: app.name,
                        package: app.package,
                        iconBytes: app.iconBytes,
                        decision: app.decision,
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => AppRuleScreen(
                                package: app.package,
                                name: app.name,
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 12),
                    ],
                  );
                }),
          ],
        ),
      ),
    );
  }

  /// Toggle for default-deny of newly installed apps (Task 14).
  /// Wired to [FirewallBridge.setDefaultDeny] / [FirewallBridge.isDefaultDenyEnabled].
  Widget _defaultDenyTile() {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(
        'Default-deny new apps',
        style: PsType.bodyMd.copyWith(color: PsColors.onSurface),
      ),
      subtitle: Text(
        'Newly installed apps are BLOCKED until you allow',
        style: PsType.bodySm.copyWith(color: PsColors.onSurfaceVariant),
      ),
      trailing: Switch(
        value: _defaultDenyEnabled,
        onChanged: (value) async {
          final ok = await FirewallBridge.setDefaultDeny(value);
          if (!mounted) return;
          setState(() => _defaultDenyEnabled = ok == true ? value : _defaultDenyEnabled);
        },
      ),
    );
  }

  /// Featured tile: master firewall enable/disable switch.
  ///
  /// Reads [FirewallBridge.firewallRunning] (the service's truthful flag) and
  /// drives [FirewallBridge.startFirewall] / [FirewallBridge.stopFirewall].
  Widget _firewallTile() {
    final secondaryStyle = PsType.labelMicro.copyWith(
      color: _kOnAccent.withAlpha(_kOnAccentSecondaryAlpha),
    );

    return ValueListenableBuilder<bool>(
      valueListenable: FirewallBridge.firewallRunning,
      builder: (context, running, _) {
        return Container(
          decoration: BoxDecoration(
            color: PsColors.accent, // #FCE570 — saturated accent fill
            border: Border.all(color: PsColors.accent, width: 1),
            borderRadius: BorderRadius.circular(24),
          ),
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'FIREWALL',
                style: PsType.labelUpper.copyWith(color: _kOnAccent),
              ),
              const SizedBox(height: 6),
              Text(
                running ? 'ON' : 'OFF',
                style: PsType.numeralXl.copyWith(color: _kOnAccent),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      running
                          ? 'Protecting — $_appsBlocked of $_totalApps apps blocked'
                          : 'Not protecting — tap to enable',
                      style: secondaryStyle,
                    ),
                  ),
                  SizedBox(
                    height: 32,
                    child: Switch(
                      value: running,
                      onChanged:
                          _toggling ? null : (v) => _setFirewall(v),
                      activeThumbColor: _kOnAccent,
                      inactiveThumbColor: _kOnAccent,
                      inactiveTrackColor:
                          _kOnAccent.withAlpha(64),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  /// Per-row data usage: periwinkle MB value with a thin progress bar
  // Usage row and grant badge removed per user request
}
