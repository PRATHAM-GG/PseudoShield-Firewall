# PseudoShield Firewall

Android per-app network firewall. Block or allow internet access for individual apps. Block websites via NextDNS.

## Features
- Per-app ALLOW/BLOCK for Wi-Fi and mobile data
- Domain blocking via NextDNS + Android Private DNS
- Sinkhole VPN (blocked apps trapped, allowed apps bypass at native speed)
- Auto-arm on untrusted Wi-Fi networks
- Trusted SSIDs whitelist
- Schedule-based rules
- Firebase Auth

## Setup
1. Clone repo
2. `flutter pub get`
3. Configure Firebase (add `google-services.json` to `android/app/`)
4. `flutter build apk --release`
5. Install: `adb install -r build/app/outputs/flutter-apk/app-release.apk`

## NextDNS Setup
1. Create account at nextdns.io
2. Get Profile ID + API Key
3. Phone: Settings → Private DNS → `<profileId>.dns.nextdns.io`
4. Chrome: Settings → Privacy → Use secure DNS → Off
5. App: Blocklist tab → gear icon → enter credentials → Save

## Tech Stack
Flutter, Kotlin, Android VpnService, NextDNS, Firebase Auth

## License
MIT