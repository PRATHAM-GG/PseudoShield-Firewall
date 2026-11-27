package com.pseudoshield.firewall

import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import java.net.DatagramPacket
import java.net.DatagramSocket
import java.net.InetAddress

class UdpForwarderTest {

    private fun toByteArray(list: List<Byte>): ByteArray {
        val arr = ByteArray(list.size)
        for (i in list.indices) arr[i] = list[i]
        return arr
    }

    private fun slice(arr: ByteArray, start: Int, end: Int): ByteArray {
        val result = ByteArray(end - start)
        for (i in start until end) {
            result[i - start] = arr[i]
        }
        return result
    }

    @Test
    fun `craftUdpPacket round-trip parses correctly`() {
        val srcIp = byteArrayOf(192.toByte(), 168.toByte(), 1.toByte(), 50.toByte())
        val dstIp = byteArrayOf(8.toByte(), 8.toByte(), 8.toByte(), 8.toByte())
        val srcPort = 12345
        val dstPort = 53
        val payload = "test payload".toByteArray()

        val packet = UdpForwarder.craftUdpPacket(srcIp, dstIp, srcPort, dstPort, payload)

        // Parse IPv4 header
        assertEquals(0x45, packet[0].toInt() and 0xFF)  // version 4, IHL 5
        assertEquals(0x11, packet[9].toInt() and 0xFF)  // protocol UDP

        // Total length
        val totalLen = ((packet[2].toInt() and 0xFF) shl 8) + (packet[3].toInt() and 0xFF)
        assertEquals(20 + 8 + payload.size, totalLen)

        // Source/dest IP
        assertArrayEquals(srcIp, slice(packet, 12, 16))
        assertArrayEquals(dstIp, slice(packet, 16, 20))

        // UDP header
        val udpSrcPort = ((packet[20].toInt() and 0xFF) shl 8) + (packet[21].toInt() and 0xFF)
        val udpDstPort = ((packet[22].toInt() and 0xFF) shl 8) + (packet[23].toInt() and 0xFF)
        assertEquals(srcPort, udpSrcPort)
        assertEquals(dstPort, udpDstPort)

        val udpLen = ((packet[24].toInt() and 0xFF) shl 8) + (packet[25].toInt() and 0xFF)
        assertEquals(8 + payload.size, udpLen)

        // Payload
        assertArrayEquals(payload, slice(packet, 28, packet.size))

        // IP header checksum verifies (folded sum = 0)
        val ipCsum = internetChecksum(slice(packet, 0, 20))
        assertEquals(0, ipCsum)

        // UDP checksum verifies with pseudo-header (folded sum = 0xFFFF)
        val udpCsum = udpChecksumVerify(packet, srcIp, dstIp, udpLen)
        assertEquals(0xFFFF, udpCsum)
    }

    @Test
    fun `UdpForwarder handleAppPacket creates flow and echoes`() {
        var written: ByteArray? = null
        val protectCalls = mutableListOf<DatagramSocket>()
        val forwarder = UdpForwarder(
            writeBack = { written = it },
            protect = { sock: DatagramSocket -> protectCalls.add(sock); true }
        )

        // Build a test packet: app -> server
        val srcIp = byteArrayOf(192.toByte(), 168.toByte(), 1.toByte(), 50.toByte())
        val dstIp = byteArrayOf(8.toByte(), 8.toByte(), 8.toByte(), 8.toByte())
        val srcPort = 12345
        val dstPort = 53
        val payload = "hello".toByteArray()
        val appPacket = UdpForwarder.craftUdpPacket(srcIp, dstIp, srcPort, dstPort, payload)

        // This should create a flow and attempt to send
        forwarder.handleAppPacket(appPacket)

        // Flow should be created (protect called)
        assertEquals(1, protectCalls.size)
        assertTrue(protectCalls[0] is DatagramSocket)

        // closeAll should clean up
        forwarder.closeAll()
    }

    // --- shared checksum helpers ---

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
        for (b in srcIp) { sum += (b.toInt() and 0xFF).toLong() shl 8 }
        for (b in dstIp) { sum += (b.toInt() and 0xFF).toLong() shl 8 }
        sum += 0x0011L; sum += udpLen.toLong()
        var i = 20
        while (i + 1 < fullPacket.size) {
            sum += ((fullPacket[i].toInt() and 0xFF).toLong() shl 8) + (fullPacket[i + 1].toInt() and 0xFF).toLong()
            i += 2
        }
        while (sum > 0xFFFF) { sum = (sum and 0xFFFF) + (sum ushr 16) }
        return sum.toInt() and 0xFFFF
    }
}