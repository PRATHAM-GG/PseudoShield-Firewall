import 'package:flutter/material.dart';

import 'package:pseudoshield/core/theme/tokens.dart';
import 'package:pseudoshield/features/firewall/firewall_bridge.dart';

/// WiFi auto-arm settings screen.
///
/// Shows an auto-arm switch that binds [FirewallBridge.setAutoArm] /
/// [FirewallBridge.isAutoArmEnabled], plus trusted-SSID chips that bind
/// [FirewallBridge.setTrustedSsids] / [FirewallBridge.getTrustedSsids].
/// Trusted SSIDs are skipped by the open-WiFi auto-arm prompt on the host.
class WifiArmSettingsScreen extends StatefulWidget {
  const WifiArmSettingsScreen({super.key});

  @override
  State<WifiArmSettingsScreen> createState() => _WifiArmSettingsScreenState();
}

class _WifiArmSettingsScreenState extends State<WifiArmSettingsScreen> {
  bool _autoArm = false;
  bool _loading = true;
  final TextEditingController _ssidController = TextEditingController();
  List<String> _trustedSsids = const <String>[];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _ssidController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final autoArm = await FirewallBridge.isAutoArmEnabled();
      final ssids = await FirewallBridge.getTrustedSsids();
      if (!mounted) return;
      setState(() {
        _autoArm = autoArm;
        _trustedSsids = ssids;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _setAutoArm(bool value) async {
    final ok = await FirewallBridge.setAutoArm(value);
    if (!mounted || !ok) return;
    setState(() => _autoArm = value);
  }

  Future<void> _addSsid() async {
    final ssid = _ssidController.text.trim();
    if (ssid.isEmpty) return;
    if (_trustedSsids.contains(ssid)) return;
    final updated = [..._trustedSsids, ssid];
    final ok = await FirewallBridge.setTrustedSsids(updated);
    if (!mounted || !ok) return;
    _ssidController.clear();
    setState(() => _trustedSsids = updated);
  }

  Future<void> _removeSsid(String ssid) async {
    final updated = _trustedSsids.where((s) => s != ssid).toList();
    final ok = await FirewallBridge.setTrustedSsids(updated);
    if (!mounted || !ok) return;
    setState(() => _trustedSsids = updated);
  }

  Widget _chip(String ssid) {
    final active = Color.fromARGB(38, 142, 153, 243); // secondary at 15%
    final activeBorder = Color.fromARGB(76, 142, 153, 243); // secondary at 30%
    return Container(
      decoration: BoxDecoration(
        color: active,
        border: Border.all(color: activeBorder, width: 1),
        borderRadius: BorderRadius.circular(24),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            ssid,
            style: PsType.labelUpper.copyWith(color: PsColors.onSurfaceVariant),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () => _removeSsid(ssid),
            child: const Icon(
              Icons.close,
              size: 16,
              color: PsColors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        backgroundColor: PsColors.background,
        body: Center(
          child: CircularProgressIndicator(color: PsColors.primary),
        ),
      );
    }

    return Scaffold(
      backgroundColor: PsColors.background,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          children: [
            Text(
              'WIFI AUTO-ARM',
              style: PsType.labelUpper.copyWith(
                color: PsColors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            // Auto-arm switch row.
            Container(
              decoration: BoxDecoration(
                color: PsColors.surface,
                border: Border.all(color: PsColors.border, width: 1),
                borderRadius: BorderRadius.circular(24),
              ),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
              child: Row(
                children: [
                  Icon(
                    Icons.wifi,
                    size: 24,
                    color: PsColors.onSurfaceVariant,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Auto-arm on open WiFi',
                          style: PsType.bodyMd.copyWith(
                            color: PsColors.onSurface,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Prompt to arm the firewall when joining an open network',
                          style: PsType.bodySm.copyWith(
                            color: PsColors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: _autoArm,
                    onChanged: _setAutoArm,
                    activeThumbColor: PsColors.primary,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            // Trusted SSIDs section.
            Text(
              'TRUSTED SSIDS',
              style: PsType.labelUpper.copyWith(
                color: PsColors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Trusted networks skip the auto-arm prompt.',
              style: PsType.bodySm.copyWith(
                color: PsColors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _ssidController,
                    decoration: InputDecoration(
                      hintText: 'MyOpenWiFi',
                      hintStyle: PsType.bodyMd.copyWith(
                        color: PsColors.onSurfaceVariant,
                      ),
                      filled: true,
                      fillColor: PsColors.surface,
                      contentPadding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(
                          color: PsColors.border,
                          width: 1,
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(
                          color: PsColors.border,
                          width: 1,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(
                          color: Color.fromARGB(128, 252, 229, 112),
                          width: 2,
                        ),
                      ),
                    ),
                    onSubmitted: (_) => _addSsid(),
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  height: 48,
                  child: TextButton(
                    onPressed: _addSsid,
                    style: TextButton.styleFrom(
                      backgroundColor: PsColors.accent.withOpacity(0.12),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      minimumSize: const Size(80, 48),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: StadiumBorder(
                        side: BorderSide(color: PsColors.accent, width: 1.5),
                      ),
                    ),
                    child: Text(
                      'ADD',
                      style: PsType.labelUpper.copyWith(color: PsColors.accent),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_trustedSsids.isEmpty)
              Text(
                'No trusted SSIDs',
                style: PsType.bodySm.copyWith(
                  color: PsColors.onSurfaceVariant,
                ),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _trustedSsids.map(_chip).toList(),
              ),
          ],
        ),
      ),
    );
  }
}
