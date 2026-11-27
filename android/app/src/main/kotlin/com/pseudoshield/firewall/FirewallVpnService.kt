package com.pseudoshield.firewall

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Intent
import android.net.VpnService
import android.os.Build
import android.os.ParcelFileDescriptor
import androidx.core.app.NotificationCompat
import java.io.FileInputStream
import java.util.concurrent.atomic.AtomicBoolean

class FirewallVpnService : VpnService() {

    companion object {
        @Volatile
        var running: Boolean = false

        const val ACTION_START = "com.pseudoshield.START"
        const val ACTION_UPDATE = "com.pseudoshield.UPDATE"
        const val ACTION_STOP = "com.pseudoshield.STOP"
        private const val CHANNEL_ID = "pseudoshield_vpn"

        fun start(context: android.content.Context): Boolean {
            val prepare = VpnService.prepare(context)
            if (prepare != null) {
                try {
                    context.startActivity(prepare.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                } catch (_: Exception) {
                    return false
                }
                return false
            }
            context.startService(Intent(context, FirewallVpnService::class.java).setAction(ACTION_START))
            return true
        }

        fun stop(context: android.content.Context) {
            running = false
            try {
                context.startService(
                    Intent(context, FirewallVpnService::class.java).setAction(ACTION_STOP)
                )
            } catch (e: Exception) {
                context.stopService(Intent(context, FirewallVpnService::class.java))
            }
        }
    }

    private var vpnInterface: ParcelFileDescriptor? = null
    private var drainThread: Thread? = null
    private val isDraining = AtomicBoolean(false)

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                stopFirewall()
                return START_NOT_STICKY
            }
            ACTION_START, ACTION_UPDATE -> {
                startForeground(1, buildNotification())
                running = true
                rebuildTunnel()
            }
        }
        return START_STICKY
    }

    private fun rebuildTunnel() {
        stopDrainThread()
        vpnInterface?.close()
        vpnInterface = null

        val prefs = getSharedPreferences("pseudoshield_vpn", MODE_PRIVATE)
        val blockedStr = prefs.getString("blocked_packages", "") ?: ""
        val blockedPackages = blockedStr.split(",").filter { it.isNotEmpty() && it != packageName }

        if (blockedPackages.isEmpty()) return

        val builder = Builder()
            .setSession("PseudoShield Firewall")
            .addAddress("10.255.255.1", 32)
            .addRoute("0.0.0.0", 0)
            .addRoute("::", 0)
            .setBlocking(true)

        for (pkg in blockedPackages) {
            try {
                builder.addAllowedApplication(pkg)
            } catch (_: Exception) {
            }
        }

        vpnInterface = builder.establish()
        startDrainThread()
    }

    private fun startDrainThread() {
        val pfd = vpnInterface ?: return
        isDraining.set(true)
        drainThread = Thread {
            val input = FileInputStream(pfd.fileDescriptor)
            val buffer = ByteArray(32767)
            try {
                while (isDraining.get() && !Thread.currentThread().isInterrupted) {
                    if (input.read(buffer) < 0) break
                }
            } catch (_: Exception) {
            }
        }.apply {
            name = "PseudoShield-Sinkhole"
            start()
        }
    }

    private fun stopDrainThread() {
        isDraining.set(false)
        drainThread?.interrupt()
        drainThread = null
    }

    private fun stopFirewall() {
        running = false
        stopDrainThread()
        vpnInterface?.close()
        vpnInterface = null
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    override fun onDestroy() {
        stopFirewall()
        super.onDestroy()
    }

    private fun buildNotification(): Notification {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "PseudoShield Firewall",
                NotificationManager.IMPORTANCE_LOW
            )
            getSystemService(NotificationManager::class.java)
                ?.createNotificationChannel(channel)
        }
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("PseudoShield Active")
            .setContentText("Per-app firewall is protecting your device")
            .setSmallIcon(android.R.drawable.ic_lock_lock)
            .setOngoing(true)
            .build()
    }
}