import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'package:pseudoshield/core/theme/tokens.dart';
import 'package:pseudoshield/features/firewall/firewall_bridge.dart';
import 'package:pseudoshield/features/firewall/rule_engine.dart';
import 'package:pseudoshield/features/schedule/schedule_editor_screen.dart';

/// Per-app rule screen: WiFi / mobile ALLOW/BLOCK [SegmentedButton]s per the
/// DESIGN.md chip recipe (pill, surface fill, hairline border, categorical
/// fill when active). Changes are persisted through [FirewallBridge.setAppRule]
/// so the rule snapshot is pushed to enforcement within 1s.
class AppRuleScreen extends StatefulWidget {
  const AppRuleScreen({super.key, required this.package, required this.name});

  final String package;
  final String name;

  @override
  State<AppRuleScreen> createState() => _AppRuleScreenState();
}

class _AppRuleScreenState extends State<AppRuleScreen> {
  Decision _wifi = Decision.allow;
  Decision _mobile = Decision.allow;
  Schedule? _schedule;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final rules = await FirewallBridge.getRules();
    Decision wifi = Decision.allow;
    Decision mobile = Decision.allow;
    for (final raw in rules) {
      if ((raw['package'] as String?) == widget.package) {
        wifi = _decisionOf(raw['wifi']);
        mobile = _decisionOf(raw['mobile']);
        _schedule = decodeScheduleJson(raw['scheduleJson']);
        break;
      }
    }
    if (!mounted) return;
    setState(() {
      _wifi = wifi;
      _mobile = mobile;
      _loading = false;
    });
  }

  static Decision _decisionOf(dynamic value) {
    if (value == null) return Decision.allow;
    return value == 'BLOCK' ? Decision.block : Decision.allow;
  }

  Future<void> _save() async {
    // The Kotlin store rejects setAppRule with NO_ACTIVE_UID until an active
    // uid is set; set it defensively so a save can never fail for that reason.
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null && user.uid.isNotEmpty) {
        await FirewallBridge.setActiveUid(user.uid);
      }
    } catch (_) {
      // Firebase not initialized (tests); the store's existing uid applies.
    }

    // Capture a local so flow analysis promotes the nullable field to a
    // non-null Schedule for encodeScheduleJson (fields aren't promoted
    // through a ternary).
    final schedule = _schedule;
    final ok = await FirewallBridge.setAppRule(
      package: widget.package,
      wifi: _wifi == Decision.block ? 'BLOCK' : 'ALLOW',
      mobile: _mobile == Decision.block ? 'BLOCK' : 'ALLOW',
      scheduleJson: schedule == null ? null : encodeScheduleJson(schedule),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok ? 'Rule saved for ${widget.name}' : 'Failed to save rule',
        ),
      ),
    );
  }

  Widget _scheduleEntry() {
    final rule = Rule(wifi: _wifi, mobile: _mobile, schedule: _schedule);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(
        'SCHEDULE',
        style: PsType.labelUpper.copyWith(color: PsColors.onSurfaceVariant),
      ),
      subtitle: Text(
        scheduleSummary(_schedule),
        style: PsType.bodySm.copyWith(color: PsColors.onSurfaceVariant),
      ),
      trailing: const Icon(Icons.edit, size: 20),
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ScheduleEditorScreen(
              packageName: widget.package,
              rule: rule,
            ),
          ),
        );
      },
    );
  }

  Widget _segment(String label, Decision value, void Function(Decision) onChanged) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(0, 0, 0, 8),
          child: Text(
            label.toUpperCase(),
            style: PsType.labelMicro.copyWith(
              color: PsColors.onSurfaceVariant,
            ),
          ),
        ),
        SegmentedButton<Decision>(
          segments: const <ButtonSegment<Decision>>[
            ButtonSegment<Decision>(
              value: Decision.allow,
              label: Text('ALLOW'),
            ),
            ButtonSegment<Decision>(
              value: Decision.block,
              label: Text('BLOCK'),
            ),
          ],
          selected: <Decision>{value},
          onSelectionChanged: (selection) => onChanged(selection.first),
          style: SegmentedButton.styleFrom(
            backgroundColor: PsColors.surface,
            foregroundColor: PsColors.onSurfaceVariant,
            disabledForegroundColor: PsColors.onSurfaceVariant,
            selectedForegroundColor: const Color(0xFF1A1A1A),
            selectedBackgroundColor: PsColors.secondary,
            side: const BorderSide(color: PsColors.border, width: 1.5),
            shape: const StadiumBorder(),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            minimumSize: const Size(80, 48),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: PsColors.background,
      appBar: AppBar(
        backgroundColor: PsColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: PsColors.onSurface),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          widget.name,
          style: PsType.headlineMd.copyWith(color: PsColors.onSurface),
        ),
        centerTitle: false,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        children: [
          if (_loading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(),
              ),
            )
          else ...[
            Text(
              'APP RULE',
              style: PsType.labelUpper.copyWith(
                color: PsColors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              widget.name,
              style: PsType.headlineMd.copyWith(color: PsColors.onSurface),
            ),
            const SizedBox(height: 20),
            _segment('WiFi', _wifi, (d) => setState(() => _wifi = d)),
            const SizedBox(height: 16),
            _segment('Mobile', _mobile, (d) => setState(() => _mobile = d)),
            const SizedBox(height: 20),
            _scheduleEntry(),
            const SizedBox(height: 28),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: PsColors.primary,
                  foregroundColor: const Color(0xFF1A1A1A),
                  elevation: 0,
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text(
                  'SAVE RULE',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
