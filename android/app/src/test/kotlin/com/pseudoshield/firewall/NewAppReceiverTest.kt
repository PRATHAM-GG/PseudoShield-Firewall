package com.pseudoshield.firewall

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** In-memory [RuleStorePrefs] for JVM unit tests without Android/Robolectric. */
class InMemoryPrefs2 : RuleStorePrefs {
    private val store = mutableMapOf<String, String>()
    override operator fun get(key: String): String? = store[key]
    override fun put(key: String, value: String) { store[key] = value }
    override fun remove(key: String) { store.remove(key) }
    override fun keys(): Set<String> = store.keys
    override fun clear() { store.clear() }
}

class NewAppReceiverTest {
    @Test
    fun `new package writes BLOCK and BLOCK rule and invokes newAppBlocked callback`() {
        val stores = mutableMapOf<String, RuleStorePrefs>()
        val store = RuleStore(
            activePrefs = InMemoryPrefs2(),
            prefsFile = { uid -> stores.getOrPut(uid) { InMemoryPrefs2() } },
            activeUidKey = "active_uid",
        )
        store.setActiveUid("alice")
        store.setDefaultDeny(true)

        var last: String? = null
        NewAppReceiver.store = store
        NewAppReceiver.newAppBlockedSink = { last = it }
        val receiver = NewAppReceiver()

        receiver.onPackageAdded("com.gamezone")

        assertEquals(
            mapOf("com.gamezone" to RuleEntry("BLOCK", "BLOCK", null)),
            store.allFor("alice")
        )
        assertEquals("com.gamezone", last)
    }

    @Test
    fun `default deny disabled does not write a rule nor invoke callback`() {
        val stores = mutableMapOf<String, RuleStorePrefs>()
        val store = RuleStore(
            activePrefs = InMemoryPrefs2(),
            prefsFile = { uid -> stores.getOrPut(uid) { InMemoryPrefs2() } },
            activeUidKey = "active_uid",
        )
        store.setActiveUid("alice")
        store.setDefaultDeny(false)

        var last: String? = null
        NewAppReceiver.store = store
        NewAppReceiver.newAppBlockedSink = { last = it }
        val receiver = NewAppReceiver()

        receiver.onPackageAdded("com.gamezone")

        assertTrue(store.allFor("alice").isEmpty())
        assertNull(last)
    }

    @Test
    fun `self package is ignored even when default deny enabled`() {
        val stores = mutableMapOf<String, RuleStorePrefs>()
        val store = RuleStore(
            activePrefs = InMemoryPrefs2(),
            prefsFile = { uid -> stores.getOrPut(uid) { InMemoryPrefs2() } },
            activeUidKey = "active_uid",
        )
        store.setActiveUid("alice")
        store.setDefaultDeny(true)

        var last: String? = null
        NewAppReceiver.store = store
        NewAppReceiver.newAppBlockedSink = { last = it }
        val receiver = NewAppReceiver()

        receiver.onPackageAdded("com.pseudoshield.pseudoshield")

        assertTrue(store.allFor("alice").isEmpty())
        assertNull(last)
    }

    @Test
    fun `no active uid writes nothing and invokes no callback`() {
        val stores = mutableMapOf<String, RuleStorePrefs>()
        val store = RuleStore(
            activePrefs = InMemoryPrefs2(),
            prefsFile = { uid -> stores.getOrPut(uid) { InMemoryPrefs2() } },
            activeUidKey = "active_uid",
        )
        store.setDefaultDeny(true)

        var last: String? = null
        NewAppReceiver.store = store
        NewAppReceiver.newAppBlockedSink = { last = it }
        val receiver = NewAppReceiver()

        receiver.onPackageAdded("com.gamezone")

        assertNull(store.activeUid)
        assertTrue(store.allFor("alice").isEmpty())
        assertNull(last)
    }
}
