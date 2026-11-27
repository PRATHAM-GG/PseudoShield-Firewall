import 'package:flutter/material.dart';

import 'package:pseudoshield/core/theme/tokens.dart';
import 'package:pseudoshield/features/firewall/firewall_bridge.dart';
import 'package:pseudoshield/features/firewall/rule_engine.dart';
import 'package:pseudoshield/features/schedule/schedule_editor_screen.dart';

/// Schedules tab (Task 15): lists the apps that have an active schedule with
/// an edit affordance opening [ScheduleEditorScreen].
class ScheduleListScreen extends StatelessWidget {
  const ScheduleListScreen({super.key});

  static Decision _decisionOf(dynamic value) {
    if (value == null) return Decision.allow;
    return value == 'BLOCK' ? Decision.block : Decision.allow;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: PsColors.background,
      appBar: AppBar(
        backgroundColor: PsColors.background,
        elevation: 0,
        title: Text(
          'Scheduled apps',
          style: PsType.headlineMd.copyWith(color: PsColors.onSurface),
        ),
        centerTitle: false,
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: FirewallBridge.getRules(),
        builder: (context, snapshot) {
          final rules = snapshot.data ?? const <Map<String, dynamic>>[];
          final scheduled = <Map<String, dynamic>>[];
          for (final raw in rules) {
            final schedule = decodeScheduleJson(raw['scheduleJson']);
            if (schedule == null || !schedule.enabled) continue;
            scheduled.add(raw);
          }

          if (scheduled.isEmpty) {
            return Center(
              child: Text(
                'No apps with an active schedule',
                style: PsType.bodyMd.copyWith(color: PsColors.onSurfaceVariant),
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            itemCount: scheduled.length,
            itemBuilder: (context, index) {
              final raw = scheduled[index];
              final package = raw['package'] as String? ?? '';
              final schedule = decodeScheduleJson(raw['scheduleJson'])!;
              final rule = Rule(
                wifi: _decisionOf(raw['wifi']),
                mobile: _decisionOf(raw['mobile']),
                schedule: schedule,
              );
              return ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  package,
                  style: PsType.bodyMd.copyWith(color: PsColors.onSurface),
                ),
                subtitle: Text(
                  scheduleSummary(schedule),
                  style: PsType.bodySm.copyWith(color: PsColors.onSurfaceVariant),
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.edit, size: 20),
                  tooltip: 'Edit schedule',
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ScheduleEditorScreen(
                          packageName: package,
                          rule: rule,
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}
