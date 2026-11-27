package com.pseudoshield.firewall

import java.net.InetAddress
import java.net.Inet4Address
import java.net.Inet6Address
import java.util.regex.Pattern

/**
 * Pure hosts-file line parser for the threat feed.
 *
 * No Android runtime — trivially unit-testable on the JVM.
 *
 * Parsing rules:
 * - blank lines are skipped
 * - comment lines (starting with `#`) are skipped
 * - split line on whitespace; if first token parses as an IP literal
 *   (IPv4 or IPv6) → take the LAST token as candidate, else take the FIRST token
 * - drop candidates that are IP literals, contain `%`, lack a `.`
 *   (kills `localhost`, `local`, `broadcasthost`, `ip6-*`), or fail
 *   label regex `[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+`
 *   AND require at least one letter (to reject pure numeric labels like IP addresses)
 * - lowercase; dedupe preserving order; cap [MAX_ENTRIES]
 */
object FeedParser {
    /** Maximum number of feed entries to accept. */
    const val MAX_ENTRIES = 50_000

    private val DOMAIN_LABEL_REGEX = Pattern.compile(
        "^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+$"
    )

    private val LOCALHOST_VARIANTS = setOf(
        "localhost",
        "localhost.localdomain",
        "local",
        "broadcasthost"
    )

    private val IP6_PREFIXES = listOf("ip6-", "ipv6-")

    /**
     * Parses hosts-file [text] into a list of domains, capped at [MAX_ENTRIES].
     */
    fun parse(text: String): List<String> {
        val domains = mutableListOf<String>()
        val seen = mutableSetOf<String>()

        for (line in text.lines()) {
            if (domains.size >= MAX_ENTRIES) break
            val trimmed = line.trim()
            if (trimmed.isEmpty()) continue
            if (trimmed.startsWith("#")) continue

            // Split on whitespace and extract candidate
            val tokens = trimmed.split("\\s+".toRegex()).filter { it.isNotEmpty() }
            if (tokens.isEmpty()) continue

            val candidate = if (isIpLiteral(tokens[0])) {
                tokens.last()
            } else {
                tokens[0]
            }

            // Normalize and validate
            val normalized = candidate.lowercase()
            if (!isValidDomain(normalized)) continue
            if (seen.contains(normalized)) continue

            seen.add(normalized)
            domains.add(normalized)
        }
        return domains
    }

    private fun isIpLiteral(token: String): Boolean {
        return try {
            val addr = InetAddress.getByName(token)
            addr is Inet4Address || addr is Inet6Address
        } catch (_: Exception) {
            false
        }
    }

    private fun isValidDomain(domain: String): Boolean {
        // Must contain at least one dot
        if (!domain.contains(".")) return false
        // No percent signs (zone IDs)
        if (domain.contains("%")) return false
        // Block known localhost variants
        if (LOCALHOST_VARIANTS.contains(domain)) return false
        // Block ip6-* prefixes
        if (IP6_PREFIXES.any { domain.startsWith(it) }) return false
        // Must match label regex
        if (!DOMAIN_LABEL_REGEX.matcher(domain).matches()) return false
        // Must contain at least one letter (reject pure numeric labels like IP addresses)
        if (!domain.any { it.isLetter() }) return false
        return true
    }
}

// Constants moved to top level since object cannot have companion object
private val LOCALHOST_VARIANTS = setOf(
    "localhost",
    "localhost.localdomain",
    "local",
    "broadcasthost"
)

private val IP6_PREFIXES = listOf("ip6-", "ipv6-")

private val DOMAIN_LABEL_REGEX = Pattern.compile(
    "^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+$"
)