package com.pseudoshield.firewall

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class DnsPacketParserTest {

    private fun toByteArray(list: List<Byte>): ByteArray {
        val arr = ByteArray(list.size)
        for (i in list.indices) arr[i] = list[i]
        return arr
    }

    /** Builds a minimal DNS query packet for [name]. */
    private fun queryPacket(name: String): ByteArray {
        val packet = mutableListOf<Byte>()
        // Header: ID=0xAAAA, flags=0x0100 (standard query, RD set, QR=0 => query), QDCOUNT=1, rest zero
        packet.addAll(
            listOf(
                0xAA.toByte(), 0xAA.toByte(), 0x01.toByte(), 0x00.toByte(),
                0x00.toByte(), 0x01.toByte(), 0x00.toByte(), 0x00.toByte(),
                0x00.toByte(), 0x00.toByte(), 0x00.toByte(), 0x00.toByte(),
            )
        )
        // QNAME: length-prefixed labels, terminated by 0x00
        for (label in name.split(".")) {
            val bytes = label.toByteArray(Charsets.UTF_8)
            packet.add(bytes.size.toByte())
            packet.addAll(bytes.toList())
        }
        packet.add(0x00.toByte())
        // QTYPE = A, QCLASS = IN
        packet.addAll(listOf(0x00.toByte(), 0x01.toByte(), 0x00.toByte(), 0x01.toByte()))
        return toByteArray(packet)
    }

    @Test
    fun `query for evil_example parses to lowercased name`() {
        assertEquals("evil.example", DnsPacketParser.parseQueryName(queryPacket("evil.example")))
    }

    @Test
    fun `uppercase name is lowercased`() {
        assertEquals("evil.example", DnsPacketParser.parseQueryName(queryPacket("Evil.Example")))
    }

    @Test
    fun `truncated packet returns null`() {
        assertNull(
            DnsPacketParser.parseQueryName(
                toByteArray(
                    listOf(
                        0xAA.toByte(), 0xAA.toByte(), 0x01.toByte(), 0x00.toByte(),
                        0x00.toByte(), 0x01.toByte(), 0x00.toByte(), 0x00.toByte(),
                        0x00.toByte(), 0x00.toByte(), 0x00.toByte(), 0x00.toByte(),
                    )
                )
            )
        )
    }

    @Test
    fun `response packet (QR=1) returns null`() {
        val pkt = queryPacket("evil.example").toMutableList()
        pkt[2] = (pkt[2].toInt() or 0x80).toByte()
        assertNull(DnsPacketParser.parseQueryName(toByteArray(pkt)))
    }

    @Test
    fun `non-DNS packet returns null`() {
        assertNull(
            DnsPacketParser.parseQueryName(
                toByteArray(
                    listOf(
                        0x45.toByte(), 0x00.toByte(), 0x00.toByte(), 0x14.toByte(),
                        0x00.toByte(), 0x01.toByte(), 0x00.toByte(), 0x00.toByte(),
                        0x40.toByte(), 0x11.toByte(),
                    )
                )
            )
        )
    }

    @Test
    fun `zero QDCOUNT returns null`() {
        val pkt = queryPacket("evil.example").toMutableList()
        pkt[4] = 0x00.toByte()
        pkt[5] = 0x00.toByte()
        assertNull(DnsPacketParser.parseQueryName(toByteArray(pkt)))
    }
}
