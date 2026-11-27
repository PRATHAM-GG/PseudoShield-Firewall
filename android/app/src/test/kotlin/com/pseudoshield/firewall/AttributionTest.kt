package com.pseudoshield.firewall

import org.junit.Assert.assertEquals
import org.junit.Test

class AttributionTest {
    @Test
    fun `invalid uid maps to unknown package`() {
        assertEquals("unknown", Attribution.packageNameOf(-1))
    }
}
