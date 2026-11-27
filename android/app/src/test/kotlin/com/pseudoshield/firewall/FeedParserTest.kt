package com.pseudoshield.firewall

import org.junit.Assert.assertEquals
import org.junit.Test

class FeedParserTest {

    @Test
    fun `parse normalizes and filters junk entries`() {
        val sample = """
            # comment
            localhost
            127.0.0.1 localhost
            127.0.0.1 localhost.localdomain
            ::1 ip6-localhost
            255.255.255.255 broadcasthost
            0.0.0.0
            0.0.0.0 ad-assets.futurecdn.net
            0.0.0.0 ck.getcookiestxt.com
            evil.example.com
        """.trimIndent()

        assertEquals(
            listOf("ad-assets.futurecdn.net", "ck.getcookiestxt.com", "evil.example.com"),
            FeedParser.parse(sample)
        )
    }

    @Test
    fun `parse handles empty and whitespace`() {
        assertEquals(emptyList<String>(), FeedParser.parse(""))
        assertEquals(emptyList<String>(), FeedParser.parse("   \n\t  "))
    }

    @Test
    fun `parse drops IP literals and entries without dot`() {
        val sample = """
            192.168.1.1
            10.0.0.1
            localhost
            local
            invalid
        """.trimIndent()
        assertEquals(emptyList<String>(), FeedParser.parse(sample))
    }

    @Test
    fun `parse drops entries with percent sign`() {
        val sample = """
            fe80::1%lo0 localhost
            example.com
        """.trimIndent()
        assertEquals(listOf("example.com"), FeedParser.parse(sample))
    }

    @Test
    fun `parse lowercases and dedupes preserving order`() {
        val sample = """
            Example.COM
            example.com
            Test.Example.COM
        """.trimIndent()
        assertEquals(listOf("example.com", "test.example.com"), FeedParser.parse(sample))
    }
}