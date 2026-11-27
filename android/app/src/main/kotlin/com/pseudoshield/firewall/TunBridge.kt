package com.pseudoshield.firewall

class TunBridge private constructor() {
    companion object {
        @JvmStatic
        fun onUdp(protocol: Int, packet: ByteArray) {
            // No-op - new architecture doesn't use native stack
        }
    }
}