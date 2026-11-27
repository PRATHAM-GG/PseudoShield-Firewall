package com.pseudoshield.firewall

import org.junit.Assert.assertEquals
import org.junit.Test

/** A fake [BucketSource] so no Android runtime or Robolectric is required. */
private class FakeBucketSource(
    private val bytes: Long,
    private val throwSecurity: Boolean = false
) : UsageMeter.BucketSource {
    override fun bytesSinceMidnight(packageName: String, uid: Int, now: Long): Long {
        if (throwSecurity) throw SecurityException("usage access denied")
        return bytes
    }
}

class UsageMeterTest {
    private val meter = UsageMeter()
    private val now = 1_700_000_000_000L // fixed "now" so midnight math is stable

    @Test
    fun `fake bucket sum converts to MB rounded to 1 decimal`() {
        // 1 MiB exactly -> 1.0 MB
        assertEquals(1.0, meter.todayMbFor("com.example.foo", 1000, FakeBucketSource(1048576), now), 0.0001)
        // 1,500,000 bytes -> 1.4306 MB -> 1.4
        assertEquals(1.4, meter.todayMbFor("com.example.foo", 1000, FakeBucketSource(1_500_000), now), 0.0001)
        // 1,550,000 bytes -> 1.478 MB -> 1.5
        assertEquals(1.5, meter.todayMbFor("com.example.foo", 1000, FakeBucketSource(1_550_000), now), 0.0001)
        // zero bytes -> 0.0
        assertEquals(0.0, meter.todayMbFor("com.example.foo", 1000, FakeBucketSource(0), now), 0.0001)
        // Just below 1.05 MB boundary -> 1.0
        assertEquals(1.0, meter.todayMbFor("com.example.foo", 1000, FakeBucketSource(1_101_004), now), 0.0001)
        // Just above 1.05 MB boundary -> 1.1 (HALF_UP exact-decimal rounding)
        assertEquals(1.1, meter.todayMbFor("com.example.foo", 1000, FakeBucketSource(1_101_005), now), 0.0001)
    }

    @Test
    fun `denied usage returns zero`() {
        assertEquals(
            0.0,
            meter.todayMbFor("com.example.foo", 1000, FakeBucketSource(999999, throwSecurity = true), now),
            0.0001,
        )
    }
}
