package com.pseudoshield.firewall

import java.time.LocalDateTime
import java.time.LocalTime
import java.time.temporal.ChronoUnit

/**
 * Mirror of the Dart [Schedule] (rule_engine.dart): the ABAC time attribute.
 *
 * [days] uses `DateTime.weekday` numbering: 1 = Monday … 7 = Sunday, which
 * matches [java.time.DayOfWeek.value] (MONDAY = 1 … SUNDAY = 7). The window
 * is start-inclusive, end-exclusive ([start <= now < end]) at minute
 * granularity ([TimeOfDay] has no seconds); [enabled] turns the window on
 * top of the policy — the schedule gates, the net policy decides.
 */
data class ScheduleKt(
    val enabled: Boolean,
    val start: LocalTime,
    val end: LocalTime,
    val days: Set<Int>,
)

object ScheduleCheck {
    /**
     * True when [now] is inside [sched]'s window: [sched] is enabled,
     * [now]'s weekday is in [sched.days], and `start <= now.time < end`
     * (seconds dropped, matching the Dart TimeOfDay mirror).
     */
    fun inWindow(sched: ScheduleKt, now: LocalDateTime): Boolean {
        if (!sched.enabled) return false
        if (!sched.days.contains(now.dayOfWeek.value)) return false
        val time = now.toLocalTime().truncatedTo(ChronoUnit.MINUTES)
        return !time.isBefore(sched.start) && time.isBefore(sched.end)
    }
}
