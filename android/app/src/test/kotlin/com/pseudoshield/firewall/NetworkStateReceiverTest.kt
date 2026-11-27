package com.pseudoshield.firewall

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/** In-memory [RuleStorePrefs] for JVM unit tests without Android/Robolectric. */
class InMemoryPrefs3 : RuleStorePrefs {
    private val store = mutableMapOf<String, String>()
    override operator fun get(key: String): String? = store[key]
    override fun put(key: String, value: String) { store[key] = value }
    override fun remove(key: String) { store.remove(key) }
    override fun keys(): Set<String> = store.keys
    override fun clear() { store.clear() }
}

class NetworkStateReceiverTest {

    @Test
    fun `open WiFi + auto-arm enabled + firewall not running → should prompt`() {
        assertTrue(
            NetworkStateReceiver.shouldPrompt(
                ssid = "OpenCafe",
                encryption = null, // no encryption = open network
                autoArmEnabled = true,
                firewallRunning = false,
                trustedSsids = emptySet()
            )
        )
    }

    @Test
    fun `encrypted WiFi does not prompt even with auto-arm enabled`() {
        assertFalse(
            NetworkStateReceiver.shouldPrompt(
                ssid = "HomeWiFi",
                encryption = "WPA2",
                autoArmEnabled = true,
                firewallRunning = false,
                trustedSsids = emptySet()
            )
        )
    }

    @Test
    fun `auto-arm disabled does not prompt`() {
        assertFalse(
            NetworkStateReceiver.shouldPrompt(
                ssid = "OpenCafe",
                encryption = null,
                autoArmEnabled = false,
                firewallRunning = false,
                trustedSsids = emptySet()
            )
        )
    }

    @Test
    fun `firewall already running does not prompt`() {
        assertFalse(
            NetworkStateReceiver.shouldPrompt(
                ssid = "OpenCafe",
                encryption = null,
                autoArmEnabled = true,
                firewallRunning = true,
                trustedSsids = emptySet()
            )
        )
    }

    @Test
    fun `trusted SSID skips the prompt even when open`() {
        assertFalse(
            NetworkStateReceiver.shouldPrompt(
                ssid = "OpenCafe",
                encryption = null,
                autoArmEnabled = true,
                firewallRunning = false,
                trustedSsids = setOf("OpenCafe")
            )
        )
    }

    @Test
    fun `non-trusted open WiFi still prompts`() {
        assertTrue(
            NetworkStateReceiver.shouldPrompt(
                ssid = "OpenCafe",
                encryption = null,
                autoArmEnabled = true,
                firewallRunning = false,
                trustedSsids = setOf("OtherNetwork")
            )
        )
    }

    @Test
    fun `no SSID (disconnected) does not prompt`() {
        assertFalse(
            NetworkStateReceiver.shouldPrompt(
                ssid = "",
                encryption = null,
                autoArmEnabled = true,
                firewallRunning = false,
                trustedSsids = emptySet()
            )
        )
    }
}
