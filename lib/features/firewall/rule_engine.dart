import 'package:flutter/material.dart';

/// Which network path a rule is evaluated against.
enum NetType { wifi, mobile }

/// ALLOW/BLOCK outcome of a rule evaluation.
enum Decision { allow, block }

/// Per-network policy carried by a [Rule] — decision-valued by design.
typedef NetPolicy = Decision;

/// Time window a [Rule] is gated by (the ABAC time attribute).
///
/// [days] uses `DateTime.weekday` numbering: 1 = Monday … 7 = Sunday.
/// The window is start-inclusive, end-exclusive on [now]'s calendar day
/// (`start <= now.time < end`); [enabled] turns the window on top of the
/// policy.
class Schedule {
  const Schedule({
    required this.enabled,
    required this.start,
    required this.end,
    required this.days,
  });

  final bool enabled;
  final TimeOfDay start;
  final TimeOfDay end;
  final Set<int> days;
}

/// Per-app ABAC rule: one net policy per network type, optionally gated
/// by a [schedule].
class Rule {
  const Rule({required this.wifi, required this.mobile, this.schedule});

  final NetPolicy wifi;
  final NetPolicy mobile;
  final Schedule? schedule;
}

/// Decides network access for [rule] on [net] at [now].
///
/// - `rule == null` ⇒ [Decision.allow] (default-open per-app absence;
///   default-deny is a separate feature flag).
/// - Otherwise the rule's net policy for [net] decides. The schedule
///   gates *when that policy is evaluated*, but its own decision equals
///   the rule's net policy for the network — "schedule gates, policy
///   decides" — so both the open and the closed gate resolve to the net
///   policy; the schedule never substitutes a different decision.
Decision decide(Rule? rule, NetType net, DateTime now) {
  if (rule == null) {
    return Decision.allow;
  }
  final NetPolicy policy = net == NetType.wifi ? rule.wifi : rule.mobile;
  final Schedule? schedule = rule.schedule;
  if (schedule != null && schedule.enabled && _inWindow(schedule, now)) {
    // Gate open (enabled, weekday in set, start <= now < end): the
    // schedule's decision applies — pinned equal to the net policy.
    return policy;
  }
  // Gate closed (absent / disabled / weekday not in set / outside the
  // window): the enable-window sits on top of the policy and never
  // replaces it — the rule's net policy applies.
  return policy;
}

/// `start <= now.time < end` as [DateTime] comparisons on [now]'s
/// calendar day (TimeOfDay is minute-granular, so seconds are dropped);
/// the weekday must be in [Schedule.days] first.
bool _inWindow(Schedule schedule, DateTime now) {
  if (!schedule.days.contains(now.weekday)) {
    return false;
  }
  DateTime at(int hour, int minute) =>
      DateTime(now.year, now.month, now.day, hour, minute);
  final time = at(now.hour, now.minute);
  final start = at(schedule.start.hour, schedule.start.minute);
  final end = at(schedule.end.hour, schedule.end.minute);
  return !time.isBefore(start) && time.isBefore(end);
}
