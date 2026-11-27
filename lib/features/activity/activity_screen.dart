import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'package:pseudoshield/core/theme/tokens.dart';
import 'package:pseudoshield/features/activity/daily_bar_chart.dart';
import 'package:pseudoshield/features/activity/log_repository.dart';
import 'package:pseudoshield/features/firewall/firewall_bridge.dart';

/// Activity screen: live blocked-hit feed, per-app filter chips, and the
/// daily hit bar chart.
///
/// Consumes [FirewallBridge.hits] (the `pseudoshield/hits` EventChannel):
/// every hit is recorded through [LogRepository] and prepended to the list,
/// newest first.
class ActivityScreen extends StatefulWidget {
  /// Creates an [ActivityScreen]. [repository] is injected in tests; in
  /// production it defaults to a Firestore-backed [LogRepository] for the
  /// current user. [uid] overrides the auth-derived uid (used by the shell
  /// when Firebase Auth is unavailable); when neither [repository] nor [uid]
  /// is given, [FirebaseAuth.instance.currentUser] is consulted.
  const ActivityScreen({super.key, this.repository, this.uid});

  final LogRepository? repository;
  final String? uid;

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen> {
  late final LogRepository _repository;
  StreamSubscription<Hit>? _hitsSubscription;
  List<Hit> _hits = const <Hit>[];
  // null or 'ALL' means no filter; otherwise the selected app id.
  String? _selectedApp;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? _resolveRepository();
    _hitsSubscription = FirewallBridge.hits.listen(_onHit);
  }

  LogRepository _resolveRepository() {
    final effectiveUid = widget.uid ?? FirebaseAuth.instance.currentUser?.uid;
    if (effectiveUid == null || effectiveUid.isEmpty) {
      throw StateError('ActivityScreen requires an authenticated user (uid)');
    }
    return LogRepository(uid: effectiveUid);
  }

  @override
  void dispose() {
    _hitsSubscription?.cancel();
    super.dispose();
  }

  /// Handles one live hit from [FirewallBridge.hits].
  ///
  /// The write is awaited and the UI is updated only on success, so a failed
  /// Firestore write never diverges the list from persistence. [mounted] is
  /// checked before and after the await.
  void _onHit(Hit hit) {
    _recordHit(hit);
  }

  Future<void> _recordHit(Hit hit) async {
    try {
      await _repository.record(hit);
    } catch (e) {
      debugPrint('ActivityScreen: failed to record hit: $e');
      return;
    }
    if (!mounted) return;
    setState(() => _hits = <Hit>[hit, ..._hits]);
  }

  /// The user's distinct apps, 'ALL' first.
  List<String> get _apps {
    final apps = <String>{'ALL'}..addAll(_hits.map((hit) => hit.app));
    return apps.toList()..sort();
  }

  /// Hits for the currently selected app, newest first.
  List<Hit> get _visibleHits {
    if (_selectedApp == null || _selectedApp == 'ALL') return _hits;
    return _hits.where((hit) => hit.app == _selectedApp).toList();
  }

  @override
  Widget build(BuildContext context) {
    final visible = _visibleHits;
    return Scaffold(
      backgroundColor: PsColors.background,
      body: SafeArea(
        child: Column(
          children: [
            _header,
            const SizedBox(height: 12),
            _chartCard,
            const SizedBox(height: 16),
            _chipBar,
            const SizedBox(height: 12),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                children: visible.isEmpty
                    ? <Widget>[
                        const SizedBox(height: 24),
                        Center(
                          child: Text(
                            'No blocked hits',
                            style: PsType.bodySm.copyWith(
                              color: PsColors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ]
                    : visible.map((hit) {
                        return Column(
                          children: [
                            _hitRow(hit),
                            const SizedBox(height: 12),
                          ],
                        );
                      }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget get _header => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header recipe (DESIGN.md): eyebrow + headline.
            Text(
              'ACTIVITY',
              style: PsType.labelUpper.copyWith(
                color: PsColors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'BLOCKED HITS',
              style: PsType.displayMd.copyWith(color: PsColors.onSurface),
            ),
          ],
        ),
      );

  Widget get _chartCard => Container(
        decoration: BoxDecoration(
          color: PsColors.surface,
          border: Border.all(color: PsColors.border, width: 1),
          borderRadius: BorderRadius.circular(24),
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'HITS PER DAY',
              style: PsType.labelUpper.copyWith(
                color: PsColors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(height: 140, child: DailyBarChart(hits: _hits)),
          ],
        ),
      );

  Widget get _chipBar => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(
              'APP',
              style: PsType.labelUpper.copyWith(
                color: PsColors.onSurfaceVariant,
              ),
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              children: [
                for (final app in _apps)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _appChip(app),
                  ),
              ],
            ),
          ),
        ],
      );

  Widget _appChip(String app) {
    final active = _selectedApp == null ? app == 'ALL' : _selectedApp == app;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _selectedApp = app == 'ALL' ? null : app),
      child: Container(
        decoration: BoxDecoration(
          color: active ? PsColors.secondary : PsColors.surface,
          border: active
              ? null
              : Border.all(color: PsColors.border, width: 1),
          borderRadius: BorderRadius.circular(20),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Center(
          child: Text(
            app.toUpperCase(),
            style: PsType.labelUpper.copyWith(
              color:
                  active ? const Color(0xFF1A1A1A) : PsColors.onSurfaceVariant, // on-secondary #1A1A1A
            ),
          ),
        ),
      ),
    );
  }

  Widget _hitRow(Hit hit) {
    // Coral icon-tile: 10% wash + 20% border + full-strength glyph.
    final coral10 = Color.fromARGB(25, 247, 165, 165);
    final coral20 = Color.fromARGB(51, 247, 165, 165);
    return Container(
      decoration: BoxDecoration(
        color: PsColors.surface,
        border: Border.all(color: PsColors.border, width: 1),
        borderRadius: BorderRadius.circular(24),
      ),
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: coral10,
              border: Border.all(color: coral20, width: 1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Center(
              child: Icon(Icons.block, size: 24, color: PsColors.blocked),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hit.app,
                  style: const TextStyle(
                    color: PsColors.onSurface,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${hit.domain} • ${hit.ip}',
                  style: PsType.bodySm.copyWith(
                    color: PsColors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${hit.at.hour}:${hit.at.minute.toString().padLeft(2, '0')}',
                style: PsType.bodySm.copyWith(
                  color: PsColors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
