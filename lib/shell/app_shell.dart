import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'package:pseudoshield/core/theme/tokens.dart';
// Activity tab removed per user request
import 'package:pseudoshield/features/blocklist/blocklist_screen.dart';
import 'package:pseudoshield/features/firewall/app_rule_screen.dart';
import 'package:pseudoshield/features/firewall/dashboard_screen.dart';
import 'package:pseudoshield/features/firewall/firewall_bridge.dart';
import 'package:pseudoshield/features/firewall/new_app_prompt.dart';
import 'package:pseudoshield/features/profile/profile_screen.dart';
import 'package:pseudoshield/features/schedule/schedule_list_screen.dart';

/// App shell shown once the user is email-verified.
///
/// Bottom tab bar (5 tabs). The master VPN enable/disable switch lives on the
/// Firewall tab's featured tile ([DashboardScreen]) and drives
/// [FirewallBridge.startFirewall] / [FirewallBridge.stopFirewall], reflecting
/// [FirewallBridge.firewallRunning].
///
/// Blocklist is wired to [BlocklistScreen] (Task 9); Activity (Task 11) is
/// wired to [ActivityScreen]; Schedules (Task 15) is wired to
/// [ScheduleListScreen]; Profile remains a placeholder.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  static const double _kTabBarHeight = 70.0;

  int _tab = 0;
  StreamSubscription<String>? _newAppSubscription;
  bool _promptShowing = false;

  static const List<String> _tabLabels = <String>[
    'Firewall',
    'Blocklist',
    'Schedules',
    'Profile',
  ];
  static const List<IconData> _tabIcons = <IconData>[
    Icons.shield,
    Icons.block,
    Icons.schedule,
    Icons.person,
  ];

  @override
  void initState() {
    super.initState();
    _listenNewAppBlocked();
  }

  @override
  void dispose() {
    _newAppSubscription?.cancel();
    super.dispose();
  }

  void _listenNewAppBlocked() {
    _newAppSubscription = FirewallBridge.newAppBlocked.listen((packageName) {
      FirewallBridge.invalidateInstalledAppsCache();
      if (!mounted || _promptShowing) return;
      _showNewAppBlockedPrompt(packageName);
    }, onError: (_, _) => null);
  }

  void _showNewAppBlockedPrompt(String packageName) {
    _promptShowing = true;
    showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => NewAppPromptScreen(
        packageName: packageName,
        onReview: () {
          Navigator.pop(dialogContext);
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) =>
                  AppRuleScreen(package: packageName, name: packageName),
            ),
          );
        },
        onCancel: () => Navigator.pop(dialogContext),
      ),
    ).whenComplete(() {
      if (mounted) setState(() => _promptShowing = false);
    });
  }

  Widget _tabBody() {
    switch (_tab) {
      case 0:
        return const DashboardScreen();
      case 1:
        return const BlocklistScreen();
      case 2:
        return const ScheduleListScreen();
      case 3:
        return const ProfileScreen();
      default:
        return const DashboardScreen();
    }
  }

  Widget _placeholder(String title, String subtitle) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.construction, size: 40, color: PsColors.onSurfaceVariant),
            const SizedBox(height: 12),
            Text(
              title.toUpperCase(),
              style: PsType.headlineMd.copyWith(color: PsColors.onSurface),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              style: PsType.bodySm.copyWith(color: PsColors.onSurfaceVariant),
            ),
          ],
        ),
      );

  Widget _tabItem(int index) {
    final active = _tab == index;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _tab = index),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            _tabIcons[index],
            size: 24,
            color: active ? PsColors.primary : PsColors.onSurfaceVariant,
          ),
          const SizedBox(height: 4),
          Text(
            _tabLabels[index].toUpperCase(),
            style: PsType.labelMicro.copyWith(
              color: active ? PsColors.primary : PsColors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _tabBar() => Container(
        height: _kTabBarHeight,
        width: double.infinity,
        decoration: BoxDecoration(
          color: PsColors.surface,
          border: Border(
            top: BorderSide(color: PsColors.border, width: 1),
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: List.generate(_tabLabels.length, _tabItem),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: PsColors.background,
      body: Column(
        children: [
          Expanded(child: _tabBody()),
          _tabBar(),
        ],
      ),
    );
  }
}
