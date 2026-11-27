package com.pseudoshield.firewall

/** Per-app network policy. */
public enum class Policy { ALLOW, BLOCK }

/** Routing decision for a packet. */
public enum class Route {
    DROP_POLICY,   // per-app BLOCK policy
    DROP_ICMP,     // ICMP (ping) - dropped
    DROP_OTHER,    // unsupported protocol (e.g. IPv6)
    DNS,           // UDP/53 - DNS sinkhole or upstream relay
    TCP,           // TCP -> lwIP + TcpForwarder
    UDP            // UDP (non-DNS) -> UdpForwarder
}