package com.pseudoshield.firewall

import android.Manifest.permission.POST_NOTIFICATIONS
import android.app.Activity
import android.app.AppOpsManager
import android.app.usage.NetworkStatsManager
import android.content.Context
import android.util.Log
import android.content.Intent
import android.content.IntentFilter
import android.content.SharedPreferences
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.net.ConnectivityManager
import android.net.wifi.WifiManager
import android.os.Build
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.BufferedReader
import java.io.InputStreamReader
import java.net.HttpURLConnection
import java.net.URL

import com.pseudoshield.pseudoshield.MainActivity

const val FEED_DOMAINS_KEY = "feed_domains"
const val FEED_URL_KEY = "feed_url"
const val FEED_LAST_SYNC_AT_KEY = "feed_last_sync_at"
const val CUSTOM_BLOCKED_DOMAINS_KEY = "custom_blocked_domains"
const val AUTO_ARM_ENABLED_KEY = "auto_arm_enabled"
const val TRUSTED_SSIDS_KEY = "trusted_ssids"
const val FEED_PREFS_NAME = "pseudoshield_firewall_prefs"

internal fun enforcementDomains(custom: Set<String>, feed: Set<String>): Set<String> {
    return (custom + feed).map { it.lowercase() }.toSet()
}

class Bridge private constructor(
    private val context: Context,
    private val engine: FlutterEngine
) {
    companion object {
        const val CHANNEL = "pseudoshield/firewall"
        const val HITS_CHANNEL = "pseudoshield/hits"
        const val NEW_APP_CHANNEL = "pseudoshield/newapp"
        private const val NOTIFY_REQUEST_CODE = 1001

        fun register(context: Context, engine: FlutterEngine) {
            Bridge(context, engine).setup()
        }

        @JvmStatic
        fun testEnforcementDomains(custom: Set<String>, feed: Set<String>): Set<String> = enforcementDomains(custom, feed)
    }

    private val store = RuleStore(context)
    private val usageMeter = UsageMeter()
    private val feedPrefs: SharedPreferences =
        context.getSharedPreferences(FEED_PREFS_NAME, Context.MODE_PRIVATE)
    private val blockedDomains = mutableSetOf<String>()
    @Volatile
    private var hitsSink: EventChannel.EventSink? = null

    private fun loadCustomBlockedDomains() {
        val saved = feedPrefs.getString(CUSTOM_BLOCKED_DOMAINS_KEY, null)
            ?.split(",")
            ?.filter { it.isNotEmpty() }
            ?.toSet() ?: emptySet()
        blockedDomains.clear()
        blockedDomains.addAll(saved)
    }

    private fun setup() {
        loadCustomBlockedDomains()
        val messenger = engine.dartExecutor.binaryMessenger
        MethodChannel(messenger, CHANNEL).setMethodCallHandler { call, result ->
            @Suppress("UNCHECKED_CAST")
            val args = (call.arguments as? Map<*, *>) ?: emptyMap<Any, Any>()
            fun <T> get(name: String): T? = args.get(name) as? T
            when (call.method) {
                "startFirewall" -> {
                    requestNotificationPermissionIfNeeded()
                    val activity = context as? MainActivity
                    if (activity != null) {
                        activity.startFirewall(result)
                    } else {
                        result.success(FirewallVpnService.start(context))
                    }
                }
                "stopFirewall" -> {
                    FirewallVpnService.stop(context)
                    result.success(true)
                }
                "getFirewallState" -> result.success(FirewallVpnService.running)
                "setAppRule" -> {
                    val list = call.arguments as? List<*>
                    val pkg = list?.elementAtOrNull(0) as? String
                    val wifi = list?.elementAtOrNull(1) as? String
                    val mobile = list?.elementAtOrNull(2) as? String
                    val scheduleJson = list?.elementAtOrNull(3) as? String
                    if (pkg == null || wifi == null || mobile == null) {
                        result.error("ARGUMENT_ERROR", "expected [package, wifi, mobile] list", null)
                        return@setMethodCallHandler
                    }
                    val uid = store.activeUid ?: run {
                        result.error("NO_ACTIVE_UID", "no active uid set", null)
                        return@setMethodCallHandler
                    }
                    store.set(uid, pkg, wifi, mobile, scheduleJson)
                    // Update global blocked packages list
                    val blockedPkgs = store.allFor(uid).filter { it.value.wifi == "BLOCK" || it.value.mobile == "BLOCK" }.keys
                    context.getSharedPreferences("pseudoshield_vpn", android.content.Context.MODE_PRIVATE)
                        .edit().putString("blocked_packages", blockedPkgs.joinToString(",")).apply()
                    // Rebuild tunnel with updated blocked packages
                    if (FirewallVpnService.running) {
                        try {
                            context.startService(
                                Intent(context, FirewallVpnService::class.java)
                                    .setAction(FirewallVpnService.ACTION_UPDATE)
                            )
                        } catch (e: Exception) {
                            Log.w("Bridge", "rebuild request rejected: ${e.message}")
                        }
                    }
                    result.success(true)
                }
                "setDefaultDeny" -> {
                    val enabled = get<Boolean>("enabled") ?: run {
                        result.error("ARGUMENT_ERROR", "enabled is required", null)
                        return@setMethodCallHandler
                    }
                    store.setDefaultDeny(enabled)
                    result.success(true)
                }
                "isDefaultDenyEnabled" -> result.success(store.isDefaultDenyEnabled())
                "getRules" -> result.success(rulesToList())
                "setActiveUid" -> {
                    val uid = get<String>("uid") ?: run {
                        result.error("ARGUMENT_ERROR", "uid is required", null)
                        return@setMethodCallHandler
                    }
                    store.setActiveUid(uid)
                    result.success(true)
                }
                "clearActiveUid" -> {
                    store.clearActive()
                    result.success(true)
                }
                "getInstalledApps" -> result.success(installedApps())
                "hasUsageAccess" -> {
                    @Suppress("UNCHECKED_CAST")
                    val pkg = get<String>("packageName") ?: run {
                        result.error("ARGUMENT_ERROR", "packageName is required", null)
                        return@setMethodCallHandler
                    }
                    val uid = get<Int>("uid") ?: run {
                        result.error("ARGUMENT_ERROR", "uid is required", null)
                        return@setMethodCallHandler
                    }
                    result.success(hasUsageAccess(pkg, uid))
                }
                "openUsageSettings" -> {
                    openUsageSettings()
                    result.success(true)
                }
                "addBlockedDomain" -> {
                    val d = get<String>("domain") ?: run {
                        result.error("ARGUMENT_ERROR", "domain is required", null)
                        return@setMethodCallHandler
                    }
                    val lower = d.lowercase()
                    blockedDomains.add(lower)
                    feedPrefs.edit().putString(CUSTOM_BLOCKED_DOMAINS_KEY, blockedDomains.joinToString(",")).apply()
                    // pushEnforcementDomains removed
                    result.success(true)
                }
                "removeBlockedDomain" -> {
                    val d = get<String>("domain") ?: run {
                        result.error("ARGUMENT_ERROR", "domain is required", null)
                        return@setMethodCallHandler
                    }
                    blockedDomains.remove(d.lowercase())
                    feedPrefs.edit().putString(CUSTOM_BLOCKED_DOMAINS_KEY, blockedDomains.joinToString(",")).apply()
                    // pushEnforcementDomains removed
                    result.success(true)
                }
                "getBlockedDomains" -> result.success((blockedDomains + feedDomains()).sorted().toList())
                "syncFeed" -> {
                    val url = get<String>("url") ?: run {
                        result.error("ARGUMENT_ERROR", "url is required", null)
                        return@setMethodCallHandler
                    }
                    Thread(Runnable { result.success(syncFeed(url)) }, "feed-sync").start()
                }
                "getFeedStatus" -> result.success(
                    mapOf<String, Any?>(
                        "url" to (feedPrefs.getString(FEED_URL_KEY, null) ?: ""),
                        "lastSyncAt" to lastSyncAtOrNull(),
                        "count" to feedDomainCount(),
                    )
                )
                "setAutoArm" -> {
                    val enabled = get<Boolean>("enabled") ?: run {
                        result.error("ARGUMENT_ERROR", "enabled is required", null)
                        return@setMethodCallHandler
                    }
                    NetworkStateReceiver.setAutoArm(enabled)
                    NetworkStateReceiver.persist(feedPrefs)
                    result.success(true)
                }
                "isAutoArmEnabled" -> result.success(NetworkStateReceiver.isAutoArmEnabled())
                "setTrustedSsids" -> {
                    val ssids = get<List<String>>("ssids") ?: run {
                        result.error("ARGUMENT_ERROR", "ssids is required", null)
                        return@setMethodCallHandler
                    }
                    NetworkStateReceiver.setTrustedSsids(ssids)
                    NetworkStateReceiver.persist(feedPrefs)
                    result.success(true)
                }
                "getTrustedSsids" -> result.success(NetworkStateReceiver.getTrustedSsids())
                else -> result.notImplemented()
            }
        }

        EventChannel(messenger, HITS_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                    hitsSink = events
                }
                override fun onCancel(arguments: Any?) {
                    hitsSink = null
                }
            }
        )

        EventChannel(messenger, NEW_APP_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                    NewAppReceiver.store = store
                    NewAppReceiver.newAppBlockedSink = { pkg -> events.success(pkg) }
                }
                override fun onCancel(arguments: Any?) {
                    NewAppReceiver.newAppBlockedSink = null
                }
            }
        )

        val filter = IntentFilter().apply {
            addAction(WifiManager.NETWORK_STATE_CHANGED_ACTION)
            addAction(ConnectivityManager.CONNECTIVITY_ACTION)
        }
        context.applicationContext.registerReceiver(NetworkStateReceiver(), filter)
        NetworkStateReceiver.load(feedPrefs)
    }

    private fun requestNotificationPermissionIfNeeded() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return
        if (!(context is Activity)) return
        if (ContextCompat.checkSelfPermission(context, POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED) {
            return
        }
        ActivityCompat.requestPermissions(context, arrayOf(POST_NOTIFICATIONS), NOTIFY_REQUEST_CODE)
    }

    // pushRules removed - new architecture uses ACTION_UPDATE via FirewallVpnService

    private fun rulesToList(): List<Map<String, Any?>> {
        val uid = store.activeUid ?: return emptyList()
        return store.allFor(uid).map { (pkg, policies) ->
            mapOf(
                "package" to pkg,
                "wifi" to policies.wifi,
                "mobile" to policies.mobile,
                "scheduleJson" to policies.scheduleJson,
            )
        }
    }

    private fun installedApps(): List<Map<String, Any?>> {
        val pm = context.packageManager
        val stats = context.getSystemService(Context.NETWORK_STATS_SERVICE) as? NetworkStatsManager
        val now = System.currentTimeMillis()
        return pm.getInstalledApplications(PackageManager.GET_META_DATA).map { info ->
            val mbToday = if (stats != null) usageMeter.todayMbFor(info.packageName, info.uid, stats, now) else 0.0
            // Get app icon as bytes
            val iconBytes = try {
                val drawable = info.loadIcon(pm)
                val bitmap = (drawable as? android.graphics.drawable.BitmapDrawable)?.bitmap
                    ?: run {
                        val bmp = android.graphics.Bitmap.createBitmap(
                            drawable.intrinsicWidth.coerceAtLeast(1),
                            drawable.intrinsicHeight.coerceAtLeast(1),
                            android.graphics.Bitmap.Config.ARGB_8888
                        )
                        val canvas = android.graphics.Canvas(bmp)
                        drawable.setBounds(0, 0, canvas.width, canvas.height)
                        drawable.draw(canvas)
                        bmp
                    }
                val stream = java.io.ByteArrayOutputStream()
                bitmap.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, stream)
                stream.toByteArray()
            } catch (_: Exception) {
                null
            }
            mutableMapOf<String, Any?>().apply {
                put("package", info.packageName)
                put("name", info.loadLabel(pm)?.toString() ?: "Unknown")
                put("uid", info.uid)
                put("mbToday", mbToday)
                put("isSystem", (info.flags and ApplicationInfo.FLAG_SYSTEM) != 0)
                if (iconBytes != null) put("icon", iconBytes)
            }
        }
    }

    private fun hasUsageAccess(packageName: String, uid: Int): Boolean {
        val appOps = context.getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
        return appOps.checkOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, uid, packageName) == AppOpsManager.MODE_ALLOWED
    }

    private fun openUsageSettings() {
        val intent = Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        context.startActivity(intent)
    }

    private fun feedDomains(): Set<String> =
        feedPrefs.getString(FEED_DOMAINS_KEY, null)
            ?.split(",")
            ?.filter { it.isNotEmpty() }
            ?.toSet() ?: emptySet()

    private fun feedDomainCount(): Int = feedDomains().size

    private fun lastSyncAtOrNull(): Long? {
        val millis = feedPrefs.getLong(FEED_LAST_SYNC_AT_KEY, 0L)
        return if (millis == 0L) null else millis
    }

    private fun syncFeed(url: String): Int {
        return try {
            val connection = URL(url).openConnection() as HttpURLConnection
            connection.requestMethod = "GET"
            connection.connectTimeout = 15_000
            connection.readTimeout = 30_000
            connection.instanceFollowRedirects = true
            val statusCode = connection.responseCode
            if (statusCode != 200) {
                connection.disconnect()
                -1
            } else {
                val body = BufferedReader(InputStreamReader(connection.inputStream)).use { it.readText() }
                connection.disconnect()
                val domains = FeedParser.parse(body)
                val editor = feedPrefs.edit()
                editor.putString(FEED_DOMAINS_KEY, domains.joinToString(","))
                editor.putString(FEED_URL_KEY, url)
                editor.putLong(FEED_LAST_SYNC_AT_KEY, System.currentTimeMillis())
                editor.apply()
                domains.size
            }
        } catch (e: Exception) {
            -1
        }
    }

    // pushEnforcementDomains removed - new architecture uses NextDNS
}