package com.pseudoshield.firewall

import org.junit.Assert.assertEquals
import org.junit.Test

class PacketRouteTest {

    @Test
    fun `route decision table`() {
        // (proto, dstPort, policy) -> Route
        assertEquals(Route.DNS, FirewallVpnService.route(17, 53, Policy.ALLOW))
        assertEquals(Route.TCP, FirewallVpnService.route(6, 443, Policy.ALLOW))
        assertEquals(Route.UDP, FirewallVpnService.route(17, 443, Policy.ALLOW))
        assertEquals(Route.DROP_ICMP, FirewallVpnService.route(1, 0, Policy.ALLOW))
        assertEquals(Route.DROP_POLICY, FirewallVpnService.route(6, 443, Policy.BLOCK))
        assertEquals(Route.DROP_POLICY, FirewallVpnService.route(17, 53, Policy.BLOCK))
        assertEquals(Route.DROP_OTHER, FirewallVpnService.route(41, 0, Policy.ALLOW))
    }
}