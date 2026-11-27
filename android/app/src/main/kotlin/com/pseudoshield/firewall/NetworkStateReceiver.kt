package com.pseudoshield.firewall

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.wifi.ScanResult
import android.net.wifi.WifiManager
import android.os.Build

/**
 * BroadcastReceiver for open-WiFi auto-arm.
 *
 * Listens for [WifiManager.NETWORK_STATE_CHANGED_ACTION] and
 * [ConnectivityManager.CONNECTIVITY_ACTION]. When the device joins an open
 * (no-encryption) WiFi network, [autoArmEnabled] is true, the firewall is not
 * already running, and the SSID is not in [trustedSsids], posts an
 * "Open WiFi detected — ARM NOW" notification whose tap action starts the VPN
 * via `FirewallVpnService.start()`. Never silent-starts (Android 14+ background
 * limits require user interaction).
 *
 * The companion state (autoArmEnabled, trustedSsids, firewallRunning) is wired
 * by [Bridge] at startup so the manifest-instantiated receiver can read them.
 * Core logic is extracted to [shouldPrompt] so it can be unit-tested without
 * Android.
 */
class NetworkStateReceiver : BroadcastReceiver() {

    /** Preference file shared with Bridge for auto-arm state. */
    companion object {
        const val PREFS_NAME = "pseudoshield_firewall_prefs"
        const val KEY_AUTO_ARM = "auto_arm_enabled"
        const val KEY_TRUSTED_SSIDS = "trusted_ssids"
        const val NOTIFICATION_ID = 1002
        const val CHANNEL_ID = "pseudoshield_wifi_arm"

        /** Auto-arm enabled flag, persisted in prefs. */
        var autoArmEnabled: Boolean = false
            private set

        /** Trusted SSIDs that skip the auto-arm prompt. */
        var trustedSsids: Set<String> = emptySet()
            private set

        /** Whether the firewall VPN is currently running. */
        var firewallRunning: Boolean = false

        /** Persists auto-arm state to SharedPreferences. */
        fun persist(prefs: SharedPreferences) {
            prefs.edit()
                .putBoolean(KEY_AUTO_ARM, autoArmEnabled)
                .putString(KEY_TRUSTED_SSIDS, trustedSsids.joinToString(","))
                .apply()
        }

        /** Loads auto-arm state from SharedPreferences. */
        fun load(prefs: SharedPreferences) {
            autoArmEnabled = prefs.getBoolean(KEY_AUTO_ARM, false)
            trustedSsids = prefs.getString(KEY_TRUSTED_SSIDS, "")
                ?.split(",")
                ?.filter { it.isNotEmpty() }
                ?.toSet() ?: emptySet()
        }

        /** Sets auto-arm enabled from Dart (Bridge). */
        fun setAutoArm(enabled: Boolean) {
            autoArmEnabled = enabled
        }

        /** Whether auto-arm is enabled. */
        fun isAutoArmEnabled(): Boolean = autoArmEnabled

        /** Sets trusted SSIDs from Dart (Bridge). */
        fun setTrustedSsids(ssids: List<String>) {
            trustedSsids = ssids.toSet()
        }

        /** Returns trusted SSIDs. */
        fun getTrustedSsids(): List<String> = trustedSsids.toList()

        /**
         * Pure decision logic for whether to prompt the user to auto-arm on the
         * currently joined WiFi network. Extracted for unit testing.
         *
         * Returns true only when ALL of:
         *   - ssid is non-empty
         *   - encryption is null (open network, no WEP/WPA/WPA2/WPA3)
         *   - autoArmEnabled is true
         *   - firewallRunning is false
         *   - ssid is not in trustedSsids
         */
        fun shouldPrompt(
            ssid: String,
            encryption: String?,
            autoArmEnabled: Boolean,
            firewallRunning: Boolean,
            trustedSsids: Set<String>,
        ): Boolean {
            if (ssid.isEmpty()) return false
            if (encryption != null) return false // encrypted network
            if (!autoArmEnabled) return false
            if (firewallRunning) return false
            if (ssid in trustedSsids) return false
            return true
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action
        if (action != WifiManager.NETWORK_STATE_CHANGED_ACTION &&
            action != ConnectivityManager.CONNECTIVITY_ACTION) {
            return
        }

        // Debounce: minimum 5 seconds between rebuilds to avoid loops
        val prefs = context.getSharedPreferences(Companion.PREFS_NAME, Context.MODE_PRIVATE)
        val now = System.currentTimeMillis()
        val lastRebuild = prefs.getLong("last_rebuild_time", 0)
        if (now - lastRebuild < 5000) return

        // Only request rebuild if network type actually changed (WiFi <-> mobile).
        val cm = context.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
        val network = cm.activeNetwork ?: return
        val caps = cm.getNetworkCapabilities(network) ?: return
        val newNetType = when {
            caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) -> "WIFI"
            caps.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) -> "MOBILE"
            else -> "OTHER"
        }

        // Read previous netType from SharedPreferences
        val prevNetType = prefs.getString("prev_net_type", "")
        if (newNetType != prevNetType) {
            prefs.edit().putString("prev_net_type", newNetType).apply()
            prefs.edit().putLong("last_rebuild_time", System.currentTimeMillis()).apply()
            // requestRebuild removed - new architecture
        }

        val wifiManager = context.getSystemService(Context.WIFI_SERVICE) as WifiManager
        val ssid = try {
            wifiManager.connectionInfo.ssid?.removeSurrounding("\"") ?: ""
        } catch (e: Exception) {
            // ACCESS_WIFI_STATE may not be granted; cannot read SSID, skip prompt.
            return
        }
        if (ssid.isEmpty()) return

        // Determine whether the connected network is open (no encryption) by
        // scanning for the matching SSID's security info.
        val scanResult = wifiManager.scanResults.firstOrNull { it.SSID == ssid }
        val encryption = when (scanResult?.let { it.security() }) {
            WifiSecurity.NONE -> null
            else -> scanResult?.let { it.security() }?.toString()
        }

        if (shouldPrompt(
            ssid = ssid,
            encryption = encryption,
            autoArmEnabled = Companion.autoArmEnabled,
            firewallRunning = Companion.firewallRunning,
            trustedSsids = Companion.trustedSsids,
        )) {
            postOpenWifiNotification(context)
        }
    }

    /** Posts an "Open WiFi detected — ARM NOW" notification whose tap starts the VPN. */
    private fun postOpenWifiNotification(context: Context) {
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            manager.createNotificationChannel(
                NotificationChannel(
                    CHANNEL_ID,
                    "Open WiFi Auto-Arm",
                    NotificationManager.IMPORTANCE_HIGH,
                ).apply { description = "Prompt to arm the firewall on open WiFi" }
            )
        }

        val startIntent = Intent(context, FirewallVpnService::class.java)
        startIntent.flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        val pendingIntent = PendingIntent.getActivity(
            context,
            NOTIFICATION_ID,
            startIntent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )

        val notification = Notification.Builder(context, CHANNEL_ID)
            .setContentTitle("Open WiFi detected")
            .setContentText("Tap ARM NOW to start the firewall VPN.")
            .setSmallIcon(android.R.drawable.ic_dialog_info)
            .setContentIntent(pendingIntent)
            .setAutoCancel(true)
            .build()

        manager.notify(NOTIFICATION_ID, notification)
    }
}

/** Security type of a scanned network (mirrors ScanResult.security). */
enum class WifiSecurity { NONE, WEP, WPA, WPA2, WPA3, EAP, UNKNOWN }

/** Extension to parse ScanResult.security into our enum. */
private fun ScanResult.security(): WifiSecurity {
    return when {
        capabilities.contains("WPA3") -> WifiSecurity.WPA3
        capabilities.contains("WPA2") -> WifiSecurity.WPA2
        capabilities.contains("WPA") -> WifiSecurity.WPA
        capabilities.contains("WEP") -> WifiSecurity.WEP
        capabilities.contains("EAP") -> WifiSecurity.EAP
        else -> WifiSecurity.NONE
    }
}
