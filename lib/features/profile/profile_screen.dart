import 'package:flutter/material.dart';

import 'package:pseudoshield/core/theme/tokens.dart';
import 'package:pseudoshield/features/auth/auth_service.dart';
import 'package:pseudoshield/features/firewall/firewall_bridge.dart';
import 'package:pseudoshield/features/wifi/wifi_arm_settings.dart';

/// Profile screen: account email, usage totals, auto-arm switch, trusted-SSID
/// chips, logout (double-confirm → signOut → deleteAccount), and account
/// deletion.
///
/// Usage totals come from [FirewallBridge.getInstalledApps()] `mbToday` sum.
/// Auto-arm binds [FirewallBridge.setAutoArm] / [FirewallBridge.isAutoArmEnabled].
/// Trusted SSIDs bind [FirewallBridge.setTrustedSsids] /
/// [FirewallBridge.getTrustedSsids].
///
/// Takes an optional [auth] so tests can inject a fake backend instead of
/// initializing Firebase.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, this.auth});

  final AuthService? auth;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final AuthService _auth;
  String? _email;
  double _mbToday = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _auth = widget.auth ?? AuthService();
    _email = _auth.currentUser?.email;
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final apps = await FirewallBridge.getInstalledApps();
      double mb = 0;
      for (final app in apps) {
        final mbToday = app['mbToday'];
        if (mbToday is num) mb += mbToday.toDouble();
      }
      if (!mounted) return;
      setState(() {
        _mbToday = mb;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _signOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text(
          'Signing out stops the firewall and clears your local rules. '
          "They won't carry over to another account.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('CANCEL'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('SIGN OUT'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    await _auth.signOut();
  }

  Future<void> _deleteAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete account?'),
        content: const Text(
          'This permanently deletes your account and all associated data. '
          'This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('CANCEL'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('DELETE'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    await _auth.deleteAccount();
  }

  Widget _card({required Widget child}) => Container(
        decoration: BoxDecoration(
          color: PsColors.surface,
          border: Border.all(color: PsColors.border, width: 1),
          borderRadius: BorderRadius.circular(24),
        ),
        child: child,
      );

  Widget _row({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color iconColor,
    required Color titleColor,
    required Color subtitleColor,
    required Widget trailing,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        child: Row(
          children: [
            Icon(icon, size: 24, color: iconColor),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: PsType.bodyMd.copyWith(color: titleColor),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: PsType.bodySm.copyWith(color: subtitleColor),
                  ),
                ],
              ),
            ),
            trailing,
          ],
        ),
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
            // Account section.
            Text(
              'ACCOUNT',
              style: PsType.labelUpper.copyWith(
                color: PsColors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            _card(
              child: _row(
                icon: Icons.email,
                title: 'Email',
                subtitle: _email ?? 'Not signed in',
                iconColor: PsColors.onSurfaceVariant,
                titleColor: PsColors.onSurface,
                subtitleColor: PsColors.onSurfaceVariant,
                trailing: const Icon(
                  Icons.chevron_right,
                  color: PsColors.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(height: 24),
            // WiFi auto-arm section.
            Text(
              'WIFI AUTO-ARM',
              style: PsType.labelUpper.copyWith(
                color: PsColors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            _card(
              child: _row(
                icon: Icons.wifi,
                title: 'Auto-arm settings',
                subtitle: 'Open-WiFi prompt + trusted SSIDs',
                iconColor: PsColors.onSurfaceVariant,
                titleColor: PsColors.onSurface,
                subtitleColor: PsColors.onSurfaceVariant,
                trailing: const Icon(
                  Icons.chevron_right,
                  color: PsColors.onSurfaceVariant,
                ),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const WifiArmSettingsScreen(),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 24),
            // Danger zone section.
            Text(
              'DANGER ZONE',
              style: PsType.labelUpper.copyWith(
                color: PsColors.error,
              ),
            ),
            const SizedBox(height: 16),
            _card(
              child: _row(
                icon: Icons.logout,
                title: 'Sign out',
                subtitle: 'Stops firewall + clears local rules',
                iconColor: PsColors.error,
                titleColor: PsColors.error,
                subtitleColor: PsColors.onSurfaceVariant,
                trailing: const Icon(
                  Icons.logout,
                  color: PsColors.error,
                ),
                onTap: _signOut,
              ),
            ),
            const SizedBox(height: 12),
            _card(
              child: _row(
                icon: Icons.delete,
                title: 'Delete account',
                subtitle: 'Permanently delete your account and all data',
                iconColor: PsColors.error,
                titleColor: PsColors.error,
                subtitleColor: PsColors.onSurfaceVariant,
                trailing: const Icon(
                  Icons.delete,
                  color: PsColors.error,
                ),
                onTap: _deleteAccount,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
