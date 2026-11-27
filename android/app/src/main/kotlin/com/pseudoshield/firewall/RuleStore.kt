package com.pseudoshield.firewall

import android.content.Context
import android.content.SharedPreferences

/**
 * Contract for persisting key/value pairs. The production impl wraps
 * [SharedPreferences]; tests supply an in-memory fake so no Android runtime
 * or Robolectric is required.
 */
interface RuleStorePrefs {
    operator fun get(key: String): String?
    fun put(key: String, value: String)
    fun remove(key: String)
    fun keys(): Set<String>
    fun clear()
}

/** Production [RuleStorePrefs] backed by a named SharedPreferences file. */
class SharedPreferencesStore(
    private val prefs: SharedPreferences
) : RuleStorePrefs {
    override operator fun get(key: String): String? = prefs.getString(key, null)

    override fun put(key: String, value: String) {
        prefs.edit().putString(key, value).apply()
    }

    override fun remove(key: String) {
        prefs.edit().remove(key).apply()
    }

    override fun keys(): Set<String> = prefs.all.keys

    override fun clear() = prefs.edit().clear().apply()
}

/** A persisted per-app rule: net policies per network plus optional schedule
 * JSON (the pinned shape is `{"enabled":true,"start":"09:00","end":"17:00","days":[1,2,3,4,5]}`).
 */
data class RuleEntry(
    val wifi: String,
    val mobile: String,
    val scheduleJson: String?,
)

/**
 * UID-namespaced rule store.
 *
 * Rules live in a SharedPreferences file named `rules_<uid>`. An active UID
 * is tracked under [activeUidKey] in the default preferences file so that
 * per-uid rule files survive logout/re-login; only the active-uid key is
 * deleted by [clearActive].
 */
class RuleStore(
    /** Preferences for the default file (holds the active UID). */
    private val activePrefs: RuleStorePrefs,
    /** Resolves the [RuleStorePrefs] for a given [uid]. */
    private val prefsFile: (String) -> RuleStorePrefs,
    private val activeUidKey: String = "pseudoshield_firewall_active_uid"
) {
    /** Convenience factory for production: backs every file with SharedPreferences. */
    constructor(
        context: Context,
        activeUidKey: String = "pseudoshield_firewall_active_uid",
        prefsName: String = "pseudoshield_firewall_prefs"
    ) : this(
        SharedPreferencesStore(context.getSharedPreferences(prefsName, Context.MODE_PRIVATE)),
        { uid -> SharedPreferencesStore(context.getSharedPreferences("rules_$uid", Context.MODE_PRIVATE)) },
        activeUidKey
    )

    /** Set the firewall rule for package [pkg] under [uid]. */
    fun set(
        uid: String,
        pkg: String,
        wifi: String,
        mobile: String,
        scheduleJson: String? = null,
    ) {
        val prefs = prefsFile(uid)
        prefs.put("$pkg|wifi", wifi)
        prefs.put("$pkg|mobile", mobile)
        // An absent schedule is stored as an empty string so an previously
        // saved schedule can be cleared; [allFor] reports empty as null.
        prefs.put("$pkg|schedule", scheduleJson ?: "")
    }

    /** All rules for [uid] as `package -> [RuleEntry]`. */
    fun allFor(uid: String): Map<String, RuleEntry> {
        val prefs = prefsFile(uid)
        val result = mutableMapOf<String, RuleEntry>()
        for (key in prefs.keys()) {
            if (key.endsWith("|wifi")) {
                val pkg = key.substringBefore('|')
                val wifi = prefs.get("$pkg|wifi") ?: ""
                val mobile = prefs.get("$pkg|mobile") ?: ""
                val scheduleJson = prefs.get("$pkg|schedule")?.takeIf { it.isNotEmpty() }
                result[pkg] = RuleEntry(wifi, mobile, scheduleJson)
            }
        }
        return result
    }

    /** Remove every rule stored under [uid]. */
    fun clearUid(uid: String) {
        prefsFile(uid).clear()
    }

    /** Default-deny flag for new apps, stored under key [DEFAULT_DENY_KEY] in the
     * active-prefs file (single global flag for the active session). */
    companion object {
        const val DEFAULT_DENY_KEY = "default_deny"

        fun getBlockedPackages(context: android.content.Context): List<String> {
            // Return list of packages with BLOCK policy
            // This is a simplified version - in production, read from store
            return emptyList()
        }
    }

    /** Enable/disable default-deny for newly installed packages. */
    fun setDefaultDeny(enabled: Boolean) {
        activePrefs.put(DEFAULT_DENY_KEY, enabled.toString())
    }

    /** Whether default-deny for new apps is currently enabled. */
    fun isDefaultDenyEnabled(): Boolean {
        return activePrefs.get(DEFAULT_DENY_KEY) == "true"
    }

    /** Currently active UID, or null if none is set. */
    val activeUid: String?
        get() = activePrefs.get(activeUidKey)

    /** Set the active UID. */
    fun setActiveUid(uid: String) { activePrefs.put(activeUidKey, uid) }

    /** Clear the active UID (per-uid rule files persist). */
    fun clearActive() { activePrefs.remove(activeUidKey) }
}
