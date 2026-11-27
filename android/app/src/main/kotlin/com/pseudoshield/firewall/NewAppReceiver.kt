package com.pseudoshield.firewall

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * BroadcastReceiver for `Intent.ACTION_PACKAGE_ADDED`.
 *
 * When another package is installed and default-deny is enabled in
 * [RuleStore], writes a BLOCK/BLOCK rule for that package and invokes
 * [companion.newAppBlockedSink] so Bridge can push `newAppBlocked(packageName)`
 * to Flutter over the `pseudoshield/newapp` event channel, where the UI shows
 * an in-app prompt.
 *
 * The [RuleStore] and callback live on the companion object and are wired by
 * [Bridge.register] at startup; the manifest-instantiated receiver reads them
 * there. They are also settable directly so the receiver can be unit-tested
 * with plain JUnit (no Android/Robolectric, no Flutter engine classes).
 */
class NewAppReceiver : BroadcastReceiver() {

    /** This app's own package — never default-denied by the receiver. */
    companion object {
        const val SELF_PACKAGE = "com.pseudoshield.pseudoshield"
        var store: RuleStore? = null
        var newAppBlockedSink: ((String) -> Unit)? = null
    }

    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action
        if (action != Intent.ACTION_PACKAGE_ADDED) return
        val packageName = intent.data?.schemeSpecificPart ?: return
        onPackageAdded(packageName)
        // The installed-app set changed: re-apply the VPN bypass set so the
        // new package is either bypassing (allowed) or captured (default-deny
        // BLOCK rule written above) instead of lingering as a straggler.
        // requestRebuild removed - new architecture
    }

    /** Core logic, callable directly in unit tests (no Context required). */
    fun onPackageAdded(packageName: String) {
        if (packageName == SELF_PACKAGE) return
        val ruleStore = Companion.store ?: return
        val uid = ruleStore.activeUid ?: return
        if (!ruleStore.isDefaultDenyEnabled()) return
        ruleStore.set(uid, packageName, "BLOCK", "BLOCK")
        Companion.newAppBlockedSink?.invoke(packageName)
    }
}
