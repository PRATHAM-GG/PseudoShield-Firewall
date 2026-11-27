package com.pseudoshield.firewall

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.LocalDateTime
import java.time.LocalTime

/**
 * Mirrors Task 3's Dart `decide` schedule branch edge cases (rule_engine_test.dart):
 * 08:59 day-in-set -> out; 09:00 exactly -> in; 17:00 exactly -> out (end exclusive);
 * day not in set -> out.
 *
 * 2026-11-24 is a Tuesday (DayOfWeek.TUESDAY == 2), matching DateTime.weekday.
 */
class ScheduleCheckTest {
    private val start = LocalTime.of(9, 0)
    private val end = LocalTime.of(17, 0)

    private fun sched(enabled: Boolean = true, days: Set<Int> = setOf(2)) =
        ScheduleKt(enabled = enabled, start = start, end = end, days = days)

    @Test
    fun `disabled schedule is out of window`() {
        assertFalse(
            ScheduleCheck.inWindow(sched(enabled = false), LocalDateTime.of(2026, 11, 24, 12, 0)),
        )
    }

    @Test
    fun `0859 day in set is before the window`() {
        assertFalse(ScheduleCheck.inWindow(sched(), LocalDateTime.of(2026, 11, 24, 8, 59)))
    }

    @Test
    fun `0900 exactly is inside the window`() {
        assertTrue(ScheduleCheck.inWindow(sched(), LocalDateTime.of(2026, 11, 24, 9, 0)))
    }

    @Test
    fun `midday is inside the window`() {
        assertTrue(ScheduleCheck.inWindow(sched(), LocalDateTime.of(2026, 11, 24, 12, 0)))
    }

    @Test
    fun `1700 exactly is outside because the end is exclusive`() {
        assertFalse(ScheduleCheck.inWindow(sched(), LocalDateTime.of(2026, 11, 24, 17, 0)))
    }

    @Test
    fun `day not in set is out of window`() {
        // 2026-11-24 is a Tuesday; the rule only covers Wednesdays (3).
        assertFalse(
            ScheduleCheck.inWindow(sched(days = setOf(3)), LocalDateTime.of(2026, 11, 24, 12, 0)),
        )
    }

    @Test
    fun `day in set on another weekday is inside the window`() {
        // 2026-11-25 is a Wednesday.
        assertTrue(
            ScheduleCheck.inWindow(sched(days = setOf(3)), LocalDateTime.of(2026, 11, 25, 12, 0)),
        )
    }
}
