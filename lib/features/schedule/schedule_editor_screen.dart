import 'dart:convert';

import 'package:flutter/material.dart';

import 'package:pseudoshield/core/theme/tokens.dart';
import 'package:pseudoshield/features/firewall/firewall_bridge.dart';
import 'package:pseudoshield/features/firewall/rule_engine.dart';

const _dayLabels = <int, String>{
  1: 'MON',
  2: 'TUE',
  3: 'WED',
  4: 'THU',
  5: 'FRI',
  6: 'SAT',
  7: 'SUN',
};

/// Encodes [schedule] to the pinned JSON shape:
/// `{"enabled":true,"start":"09:00","end":"17:00","days":[1,2,3,4,5]}`.
String encodeScheduleJson(Schedule schedule) => jsonEncode(<String, dynamic>{
      'enabled': schedule.enabled,
      'start': _hhmm(schedule.start),
      'end': _hhmm(schedule.end),
      'days': schedule.days.toList()..sort(),
    });

String _hhmm(TimeOfDay time) =>
    '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

/// Decodes the pinned schedule JSON shape (a `String` or already-decoded
/// map) into a [Schedule], or null when absent or malformed.
Schedule? decodeScheduleJson(dynamic json) {
  if (json == null) return null;
  final obj = json is String ? jsonDecode(json) as Map<String, dynamic> : json as Map<String, dynamic>;
  try {
    return Schedule(
      enabled: obj['enabled'] as bool? ?? false,
      start: _timeOfDay(obj['start']),
      end: _timeOfDay(obj['end']),
      days: (obj['days'] as List? ?? const <dynamic>[]).cast<int>().toSet(),
    );
  } catch (_) {
    return null;
  }
}

TimeOfDay _timeOfDay(dynamic hhmm) {
  final parts = (hhmm as String).split(':');
  return TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
}

/// Human summary of [schedule], e.g. `09:00-17:00 MON-FRI`, or
/// `Not scheduled` when null or disabled.
String scheduleSummary(Schedule? schedule) {
  if (schedule == null || !schedule.enabled) return 'Not scheduled';
  final labels = schedule.days.toList()..sort();
  final time = '${_hhmm(schedule.start)}-${_hhmm(schedule.end)}';
  if (labels.length == 7) return '$time daily';
  return '$time ${labels.map((day) => _dayLabels[day]!).join(', ')}';
}

/// Per-app schedule editor: day chips (MON-SUN, accent when active),
/// start/end time pickers. SAVE persists the whole rule (wifi/mobile +
/// schedule JSON) through [FirewallBridge.setAppRule].
class ScheduleEditorScreen extends StatefulWidget {
  const ScheduleEditorScreen({super.key, required this.packageName, required this.rule});

  final String packageName;
  final Rule rule;

  @override
  State<ScheduleEditorScreen> createState() => _ScheduleEditorScreenState();
}

class _ScheduleEditorScreenState extends State<ScheduleEditorScreen> {
  late bool _enabled;
  late TimeOfDay _start;
  late TimeOfDay _end;
  late Set<int> _days;
  late Decision _wifi;
  late Decision _mobile;

  @override
  void initState() {
    super.initState();
    final schedule = widget.rule.schedule;
    _enabled = schedule?.enabled ?? false;
    _start = schedule?.start ?? const TimeOfDay(hour: 9, minute: 0);
    _end = schedule?.end ?? const TimeOfDay(hour: 17, minute: 0);
    _days = Set<int>.from(schedule?.days ?? const <int>{1, 2, 3, 4, 5});
    _wifi = widget.rule.wifi;
    _mobile = widget.rule.mobile;
  }

  Future<void> _pickTime({required bool isStart}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: isStart ? _start : _end,
    );
    if (picked != null && mounted) {
      if (isStart) {
        _start = picked;
      } else {
        _end = picked;
      }
      setState(() {});
    }
  }

  Future<void> _save() async {
    final scheduleJson = encodeScheduleJson(
      Schedule(enabled: _enabled, start: _start, end: _end, days: _days),
    );
    final ok = await FirewallBridge.setAppRule(
      package: widget.packageName,
      wifi: _wifi == Decision.block ? 'BLOCK' : 'ALLOW',
      mobile: _mobile == Decision.block ? 'BLOCK' : 'ALLOW',
      scheduleJson: scheduleJson,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok ? 'Schedule saved for ${widget.packageName}' : 'Failed to save schedule',
        ),
      ),
    );
  }

  Widget _dayChip(int day) {
    final active = _days.contains(day);
    return FilterChip(
      label: Text(_dayLabels[day]!),
      selected: active,
      onSelected: (selected) => setState(() {
        if (selected) {
          _days.add(day);
        } else {
          _days.remove(day);
        }
      }),
      selectedColor: PsColors.accent,
      checkmarkColor: PsColors.background,
      labelStyle: PsType.bodySm.copyWith(
        color: active ? PsColors.background : PsColors.onSurfaceVariant,
      ),
      side: const BorderSide(color: PsColors.border),
      shape: const StadiumBorder(),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    );
  }

  Widget _timeRow(String label, TimeOfDay time, VoidCallback onTap) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(
        label,
        style: PsType.labelMicro.copyWith(color: PsColors.onSurfaceVariant),
      ),
      subtitle: Text(
        _hhmm(time),
        style: PsType.bodyMd.copyWith(color: PsColors.onSurface),
      ),
      trailing: const Icon(Icons.access_time, size: 20),
      onTap: onTap,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: PsColors.background,
      appBar: AppBar(
        backgroundColor: PsColors.background,
        elevation: 0,
        title: Text(
          'Schedule',
          style: PsType.headlineMd.copyWith(color: PsColors.onSurface),
        ),
        centerTitle: false,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        children: [
          Text(
            'SCHEDULE',
            style: PsType.labelUpper.copyWith(color: PsColors.onSurfaceVariant),
          ),
          const SizedBox(height: 4),
          Text(
            widget.packageName,
            style: PsType.headlineMd.copyWith(color: PsColors.onSurface),
          ),
          const SizedBox(height: 4),
          Text(
            'WiFi ${_wifi == Decision.block ? 'BLOCK' : 'ALLOW'} · '
            'Mobile ${_mobile == Decision.block ? 'BLOCK' : 'ALLOW'}',
            style: PsType.bodySm.copyWith(color: PsColors.onSurfaceVariant),
          ),
          const SizedBox(height: 20),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              'Enabled',
              style: PsType.bodyMd.copyWith(color: PsColors.onSurface),
            ),
            value: _enabled,
            onChanged: (value) => setState(() => _enabled = value),
          ),
          const SizedBox(height: 16),
          Text(
            'Days',
            style: PsType.labelMicro.copyWith(color: PsColors.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _dayLabels.keys.map((day) => _dayChip(day)).toList(),
          ),
          const SizedBox(height: 24),
          _timeRow('Start', _start, () => _pickTime(isStart: true)),
          _timeRow('End', _end, () => _pickTime(isStart: false)),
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
                'SAVE',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  letterSpacing: 1.2,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
