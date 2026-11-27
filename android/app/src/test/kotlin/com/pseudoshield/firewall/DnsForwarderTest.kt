package com.pseudoshield.firewall

import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.nio.charset.StandardCharsets

class DnsForwarderTest {

    private fun toByteArray(list: List<Byte>): ByteArray {
        val arr = ByteArray(list.size)
        for (i in list.indices) arr[i] = list[i]
        return arr
    }

    /** Builds a minimal DNS query packet for [name] with [qtype] (1=A, 28=AAAA). */
    private fun dnsQueryPacket(name: String, qtype: Int = 1): ByteArray {
        val packet = mutableListOf<Byte>()
        // Header: ID=0x1234, flags=0x0100 (standard query, RD set, QR=0 => query), QDCOUNT=1, rest zero
        packet.addAll(
            listOf(
                0x12.toByte(), 0x34.toByte(), 0x01.toByte(), 0x00.toByte(),
                0x00.toByte(), 0x01.toByte(), 0x00.toByte(), 0x00.toByte(),
                0x00.toByte(), 0x00.toByte(), 0x00.toByte(), 0x00.toByte(),
            )
        )
        // QNAME: length-prefixed labels, terminated by 0x00
        for (label in name.split(".")) {
            val bytes = label.toByteArray(StandardCharsets.UTF_8)
            packet.add(bytes.size.toByte())
            packet.addAll(bytes.toList())
        }
        packet.add(0x00.toByte())
        // QTYPE, QCLASS = IN
        packet.addAll(listOf<Byte>(
            ((qtype ushr 8) and 0xFF).toByte(), (qtype and 0xFF).toByte(),
            0x00.toByte(), 0x01.toByte()
        ))
        return toByteArray(packet)
    }

    /** Builds a minimal IPv4+UDP+DNS packet wrapping [dnsPayload]. */
    private fun ipUdpDnsPacket(
        srcIp: ByteArray = byteArrayOf(192.toByte(), 168.toByte(), 1.toByte(), 50.toByte()),
        dstIp: ByteArray = byteArrayOf(8.toByte(), 8.toByte(), 8.toByte(), 8.toByte()),
        srcPort: Int = 12345,
        dstPort: Int = 53,
        dnsPayload: ByteArray
    ): ByteArray {
        val udpLen = 8 + dnsPayload.size
        val ipTotalLen = 20 + udpLen
        val packet = ByteArray(ipTotalLen)
        // IPv4 header (no options)
        packet[0] = 0x45.toByte()          // version 4, IHL 5
        packet[1] = 0x00.toByte()          // DSCP/ECN
        packet[2] = ((ipTotalLen ushr 8) and 0xFF).toByte()
        packet[3] = (ipTotalLen and 0xFF).toByte()
        packet[4] = 0x00.toByte()          // identification
        packet[5] = 0x01.toByte()
        packet[6] = 0x00.toByte()          // flags + fragment offset
        packet[7] = 0x00.toByte()
        packet[8] = 0x40.toByte()          // TTL 64
        packet[9] = 0x11.toByte()          // protocol UDP
        packet[10] = 0x00.toByte()         // header checksum (filled later)
        packet[11] = 0x00.toByte()
        packet[12] = srcIp[0]; packet[13] = srcIp[1]; packet[14] = srcIp[2]; packet[15] = srcIp[3]
        packet[16] = dstIp[0]; packet[17] = dstIp[1]; packet[18] = dstIp[2]; packet[19] = dstIp[3]
        // UDP header
        packet[20] = ((srcPort ushr 8) and 0xFF).toByte()
        packet[21] = (srcPort and 0xFF).toByte()
        packet[22] = ((dstPort ushr 8) and 0xFF).toByte()
        packet[23] = (dstPort and 0xFF).toByte()
        packet[24] = ((udpLen ushr 8) and 0xFF).toByte()
        packet[25] = (udpLen and 0xFF).toByte()
        packet[26] = 0x00.toByte()         // UDP checksum (0 = omitted, but we verify it)
        packet[27] = 0x00.toByte()
        // DNS payload
        dnsPayload.copyInto(packet, 28)
        // IP header checksum
        val ipCsum = internetChecksum(packet.copyOfRange(0, 20))
        packet[10] = ((ipCsum ushr 8) and 0xFF).toByte()
        packet[11] = (ipCsum and 0xFF).toByte()
        // UDP checksum with pseudo-header (compute for outgoing packet)
        val udpCsum = udpChecksum(packet, srcIp, dstIp, udpLen, compute = true)
        packet[26] = ((udpCsum ushr 8) and 0xFF).toByte()
        packet[27] = (udpCsum and 0xFF).toByte()
        return packet
    }

    private fun internetChecksum(data: ByteArray): Int {
        var sum = 0L
        var i = 0
        while (i + 1 < data.size) {
            sum += ((data[i].toInt() and 0xFF) shl 8) + (data[i + 1].toInt() and 0xFF)
            i += 2
        }
        if (i < data.size) {
            sum += (data[i].toInt() and 0xFF) shl 8
        }
        while (sum > 0xFFFF) {
            sum = (sum and 0xFFFF) + (sum ushr 16)
        }
        return (0xFFFF - sum.toInt()) and 0xFFFF
    }

    private fun udpChecksumVerify(fullPacket: ByteArray, srcIp: ByteArray, dstIp: ByteArray, udpLen: Int): Int {
        var sum = 0L
        // Pseudo-header
        for (b in srcIp) { sum += (b.toInt() and 0xFF).toLong() shl 8 }
        for (b in dstIp) { sum += (b.toInt() and 0xFF).toLong() shl 8 }
        sum += 0x0011                  // protocol UDP
        sum += udpLen                  // UDP length
        // UDP header + payload
        val udpStart = 20
        var i = udpStart
        while (i + 1 < fullPacket.size) {
            sum += ((fullPacket[i].toInt() and 0xFF).toLong() shl 8) + (fullPacket[i + 1].toInt() and 0xFF).toLong()
            i += 2
        }
        while (sum > 0xFFFF) {
            sum = (sum and 0xFFFF) + (sum ushr 16)
        }
        return sum.toInt() and 0xFFFF
    }

    @Test
    fun `domainMatches exact and subdomain`() {
        val set = setOf("example.com")
        assertTrue(DnsForwarder.domainMatches("example.com", set))
        assertTrue(DnsForwarder.domainMatches("www.example.com", set))
        assertFalse(DnsForwarder.domainMatches("notexample.com", set))
    }

    @Test
    fun `sinkhole A reply echoes id and answers 0_0_0_0`() {
        val q = dnsQueryPacket("www.example.com", qtype = 1)
        val r = DnsForwarder.buildSinkholeReply(q)!!
        assertEquals(0x1234, ((r[0].toInt() and 0xFF) shl 8) or (r[1].toInt() and 0xFF))
        assertEquals(0x80, r[2].toInt() and 0x80)               // QR=1
        assertEquals(0, r[3].toInt() and 0x0F)                  // RCODE=NOERROR
        assertEquals(1, ((r[6].toInt() and 0xFF) shl 8) or (r[7].toInt() and 0xFF)) // ANCOUNT=1
        assertArrayEquals(byteArrayOf(0, 0, 0, 0), r.copyOfRange(r.size - 4, r.size))
    }

    @Test
    fun `sinkhole AAAA reply is empty NOERROR`() {
        val q = dnsQueryPacket("www.example.com", qtype = 28)   // AAAA
        val r = DnsForwarder.buildSinkholeReply(q)!!
        assertEquals(0x1234, ((r[0].toInt() and 0xFF) shl 8) or (r[1].toInt() and 0xFF))
        assertEquals(0x80, r[2].toInt() and 0x80)               // QR=1
        assertEquals(0, r[3].toInt() and 0x0F)                  // RCODE=NOERROR
        assertEquals(0, ((r[6].toInt() and 0xFF) shl 8) or (r[7].toInt() and 0xFF)) // ANCOUNT=0
    }

    @Test
    fun `wrapDnsReply swaps endpoints and checksums verify`() {
        val q = dnsQueryPacket("a.example.com", qtype = 1)
        val ipQuery = ipUdpDnsPacket(dnsPayload = q)
        val replyDns = DnsForwarder.buildSinkholeReply(q)!!
        val out = DnsForwarder.wrapDnsReply(ipQuery, replyDns)

        // IPv4 version/IHL
        assertEquals(0x45, out[0].toInt() and 0xFF)
        // Total length = 20 + 8 + replyDns.size
        val expectedLen = 20 + 8 + replyDns.size
        assertEquals(expectedLen, ((out[2].toInt() and 0xFF) shl 8) + (out[3].toInt() and 0xFF))
        // Protocol UDP
        assertEquals(0x11, out[9].toInt() and 0xFF)
        // IP src/dst swapped
        assertArrayEquals(byteArrayOf(8.toByte(), 8.toByte(), 8.toByte(), 8.toByte()), out.copyOfRange(12, 16))   // original dst
        assertArrayEquals(byteArrayOf(192.toByte(), 168.toByte(), 1.toByte(), 50.toByte()), out.copyOfRange(16, 20)) // original src
        // UDP ports swapped
        assertEquals(53, ((out[20].toInt() and 0xFF) shl 8) + (out[21].toInt() and 0xFF))
        assertEquals(12345, ((out[22].toInt() and 0xFF) shl 8) + (out[23].toInt() and 0xFF))
        // UDP length
        assertEquals(8 + replyDns.size, ((out[24].toInt() and 0xFF) shl 8) + (out[25].toInt() and 0xFF))
        // DNS payload at end
        assertArrayEquals(replyDns, out.copyOfRange(28, out.size))
        // IP header checksum verifies
        val ipCsum = internetChecksum(out.copyOfRange(0, 20))
        assertEquals(0, ipCsum)
        // UDP checksum verifies with pseudo-header
        val udpCsum = udpChecksum(out, byteArrayOf(8.toByte(), 8.toByte(), 8.toByte(), 8.toByte()), byteArrayOf(192.toByte(), 168.toByte(), 1.toByte(), 50.toByte()), 8 + replyDns.size, compute = false)
        assertEquals(0xFFFF, udpCsum)
    }

    @Test
    fun `buildSinkholeReply returns null for non-query`() {
        val response = dnsQueryPacket("example.com").toMutableList()
        response[2] = (response[2].toInt() or 0x80).toByte()  // QR=1
        assertNull(DnsForwarder.buildSinkholeReply(toByteArray(response)))
    }

    private fun udpChecksum(fullPacket: ByteArray, srcIp: ByteArray, dstIp: ByteArray, udpLen: Int, compute: Boolean): Int {
        var sum = 0L
        for (b in srcIp) { sum += (b.toInt() and 0xFF).toLong() shl 8 }
        for (b in dstIp) { sum += (b.toInt() and 0xFF).toLong() shl 8 }
        sum += 0x0011L; sum += udpLen.toLong()
        var i = 20
        while (i + 1 < fullPacket.size) {
            sum += ((fullPacket[i].toInt() and 0xFF).toLong() shl 8) + (fullPacket[i + 1].toInt() and 0xFF).toLong()
            i += 2
        }
        while (sum > 0xFFFF) { sum = (sum and 0xFFFF) + (sum ushr 16) }
        return if (compute) {
            val csum = (0xFFFF - sum.toInt()) and 0xFFFF
            if (csum == 0) 0xFFFF else csum
        } else {
            sum.toInt() and 0xFFFF
        }
    }
}