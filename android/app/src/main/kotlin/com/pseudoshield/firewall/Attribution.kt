package com.pseudoshield.firewall

import android.content.Context
import android.content.pm.PackageManager
import android.net.ConnectivityManager

/**
 * Resolves a socket owner UID to its package name.
 *
 * The VPN service obtains the UID of each managed socket with
 * [ConnectivityManager.getConnectionOwnerUid]; this object turns that UID into
 * the package name used for rule decisions and logcat output.
 */
object Attribution {
    private const val UNKNOWN = "unknown"

    @Volatile
    private var packageManager: PackageManager? = null

    /** Supplies the [PackageManager] used for UID -> package resolution. */
    fun initialize(context: Context) {
        packageManager = context.applicationContext.packageManager
    }

    /**
     * Returns the package owning [uid], or [UNKNOWN] for an invalid UID or when
     * no package can be resolved. [connectivityManager] is accepted for callers
     * that resolved the UID from a connection owner lookup; package resolution
     * itself is performed by [PackageManager.getNameForUid].
     */
    fun packageNameOf(uid: Int, connectivityManager: ConnectivityManager? = null): String {
        // Keep this guard first: JVM unit tests exercise it without an Android runtime.
        if (uid < 0) return UNKNOWN

        val pm = packageManager ?: return UNKNOWN
        return try {
            pm.getNameForUid(uid)
                ?.takeIf { it.isNotBlank() }
                ?.substringBefore(':')
                ?: UNKNOWN
        } catch (_: SecurityException) {
            UNKNOWN
        }
    }
}
