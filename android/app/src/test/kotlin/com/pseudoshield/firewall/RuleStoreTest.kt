package com.pseudoshield.firewall

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** In-memory [RuleStorePrefs] for JVM unit tests without Android/Robolectric. */
class InMemoryPrefs : RuleStorePrefs {
    private val store = mutableMapOf<String, String>()

    override operator fun get(key: String): String? = store[key]

    override fun put(key: String, value: String) {
        store[key] = value
    }

    override fun remove(key: String) {
        store.remove(key)
    }

    override fun keys(): Set<String> = store.keys

    override fun clear() {
        store.clear()
    }
}

class RuleStoreTest {
    @Test
    fun `set then allFor roundtrips per uid`() {
        val stores = mutableMapOf<String, RuleStorePrefs>()
        val store = RuleStore(
            activePrefs = InMemoryPrefs(),
            prefsFile = { uid -> stores.getOrPut(uid) { InMemoryPrefs() } },
            activeUidKey = "active_uid",
        )

        store.set("alice", "com.x", "ALLOW", "BLOCK")
        store.set("alice", "com.y", "BLOCK", "ALLOW")
        store.set("bob", "com.x", "BLOCK", "BLOCK")

        assertEquals(
            mapOf(
                "com.x" to RuleEntry("ALLOW", "BLOCK", null),
                "com.y" to RuleEntry("BLOCK", "ALLOW", null),
            ),
            store.allFor("alice")
        )
        assertEquals(
            mapOf("com.x" to RuleEntry("BLOCK", "BLOCK", null)),
            store.allFor("bob")
        )
    }

    @Test
    fun `set persists scheduleJson alongside the rule`() {
        val stores = mutableMapOf<String, RuleStorePrefs>()
        val store = RuleStore(
            activePrefs = InMemoryPrefs(),
            prefsFile = { uid -> stores.getOrPut(uid) { InMemoryPrefs() } },
            activeUidKey = "active_uid",
        )

        val scheduleJson = "{\"enabled\":true,\"start\":\"09:00\",\"end\":\"17:00\",\"days\":[1,2,3,4,5]}"
        store.set("alice", "com.x", "ALLOW", "BLOCK", scheduleJson)

        assertEquals(
            RuleEntry("ALLOW", "BLOCK", scheduleJson),
            store.allFor("alice")["com.x"]
        )
        // A rule saved without a schedule has a null scheduleJson.
        store.set("alice", "com.y", "ALLOW", "ALLOW")
        assertEquals(RuleEntry("ALLOW", "ALLOW", null), store.allFor("alice")["com.y"])
    }

    @Test
    fun `clearUid removes only that uid`() {
        val stores = mutableMapOf<String, RuleStorePrefs>()
        val store = RuleStore(
            activePrefs = InMemoryPrefs(),
            prefsFile = { uid -> stores.getOrPut(uid) { InMemoryPrefs() } },
            activeUidKey = "active_uid",
        )

        store.set("alice", "com.x", "ALLOW", "BLOCK")
        store.set("bob", "com.y", "BLOCK", "ALLOW")

        store.clearUid("alice")

        assertTrue(store.allFor("alice").isEmpty())
        assertEquals(
            mapOf("com.y" to RuleEntry("BLOCK", "ALLOW", null)),
            store.allFor("bob")
        )
    }

    @Test
    fun `activeUid set and clear`() {
        val stores = mutableMapOf<String, RuleStorePrefs>()
        val store = RuleStore(
            activePrefs = InMemoryPrefs(),
            prefsFile = { uid -> stores.getOrPut(uid) { InMemoryPrefs() } },
            activeUidKey = "active_uid",
        )

        assertNull(store.activeUid)

        store.setActiveUid("alice")
        assertEquals("alice", store.activeUid)

        store.clearActive()
        assertNull(store.activeUid)

        // Per-uid rule files persist after clearing the active uid.
        store.set("bob", "com.z", "ALLOW", "ALLOW")
        store.clearActive()
        assertEquals(
            mapOf("com.z" to RuleEntry("ALLOW", "ALLOW", null)),
            store.allFor("bob")
        )
    }
}
