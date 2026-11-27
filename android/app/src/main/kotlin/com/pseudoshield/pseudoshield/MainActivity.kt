package com.pseudoshield.pseudoshield

import android.app.Activity
import android.content.Intent
import android.net.VpnService
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

import com.pseudoshield.firewall.Bridge
import com.pseudoshield.firewall.FirewallVpnService

class MainActivity : FlutterActivity() {
    companion object {
        private const val REQUEST_VPN = 1001
    }

    private var pendingStartResult: io.flutter.plugin.common.MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        Bridge.register(this, flutterEngine)
    }

    /** Starts the firewall VPN service (called via Bridge / startFirewall). */
    fun startFirewall(result: io.flutter.plugin.common.MethodChannel.Result) {
        val prepareIntent = VpnService.prepare(this)
        if (prepareIntent == null) {
            startService(Intent(this, FirewallVpnService::class.java).setAction(FirewallVpnService.ACTION_START))
            result.success(true)
        } else {
            pendingStartResult = result
            startActivityForResult(prepareIntent, REQUEST_VPN)
        }
    }

    /** Stops the firewall VPN service (called via Bridge / stopFirewall). */
    fun stopFirewall(result: io.flutter.plugin.common.MethodChannel.Result) {
        startService(Intent(this, FirewallVpnService::class.java).setAction(FirewallVpnService.ACTION_STOP))
        result.success(true)
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != REQUEST_VPN) return
        val result = pendingStartResult
        pendingStartResult = null
        if (resultCode == Activity.RESULT_OK) {
            startService(Intent(this, FirewallVpnService::class.java).setAction(FirewallVpnService.ACTION_START))
            result?.success(true)
        } else {
            result?.success(false)
        }
    }
}
