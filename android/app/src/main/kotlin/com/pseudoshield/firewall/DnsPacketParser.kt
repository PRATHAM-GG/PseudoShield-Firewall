package com.pseudoshield.firewall

import java.nio.charset.StandardCharsets

/**
 * Pure DNS query-name parser.
 *
 * Given a raw DNS packet, returns the lowercased QNAME of the first query, or
 * [null] when the packet is not a DNS query, is truncated, or uses name
 * compression (which this parser intentionally does not follow for queries).
 *
 * No Android runtime is required; safe to unit test on the JVM.
 */
object DnsPacketParser {
    private const val HEADER_LEN = 12
    private const val QR_MASK = 0x80
    private const val COMPRESSION_MASK = 0xC0

    /**
     * Parses the query name from [packet].
     *
     * @return the lowercased domain name, or [null] if [packet] is not a DNS
     *         query, is truncated, or the QNAME uses name compression.
     */
    fun parseQueryName(packet: ByteArray): String? {
        if (packet.size < HEADER_LEN) return null

        // Bit 15 of the flags field (QR) must be 0 for a query.
        if ((packet[2].toInt() and QR_MASK) != 0) return null

        val qdcount = ((packet[4].toInt() and 0xFF) shl 8) or (packet[5].toInt() and 0xFF)
        if (qdcount < 1) return null

        val labels = mutableListOf<String>()
        var offset = HEADER_LEN
        while (true) {
            if (offset >= packet.size) return null // truncated
            val len = packet[offset].toInt() and 0xFF
            offset++
            if (len == 0x00) break // end of QNAME
            if ((len and COMPRESSION_MASK) == COMPRESSION_MASK) return null // compression pointer
            if (offset + len > packet.size) return null // truncated label
            labels.add(String(packet.copyOfRange(offset, offset + len), StandardCharsets.UTF_8))
            offset += len
        }
        return labels.joinToString(".").lowercase()
    }
}
