package com.pseudoshield.firewall

import org.junit.Assert.assertEquals
import org.junit.Test

class BridgeDomainSetTest {

    @Test
    fun `enforcementDomains unions custom and feed lowercased`() {
        assertEquals(setOf("a.com", "b.com"), Bridge.testEnforcementDomains(setOf("A.com"), setOf("b.com")))
    }

    @Test
    fun `enforcementDomains handles empty sets`() {
        assertEquals(emptySet<String>(), Bridge.testEnforcementDomains(emptySet(), emptySet()))
        assertEquals(setOf("a.com"), Bridge.testEnforcementDomains(setOf("a.com"), emptySet()))
        assertEquals(setOf("b.com"), Bridge.testEnforcementDomains(emptySet(), setOf("b.com")))
    }

    @Test
    fun `enforcementDomains deduplicates overlapping entries`() {
        assertEquals(setOf("a.com"), Bridge.testEnforcementDomains(setOf("a.com"), setOf("a.com")))
    }
}