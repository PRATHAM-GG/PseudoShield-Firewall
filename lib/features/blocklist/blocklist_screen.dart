import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:pseudoshield/core/theme/tokens.dart';
import 'package:pseudoshield/features/blocklist/feed_service.dart';
import 'package:pseudoshield/features/blocklist/nextdns_service.dart';
import 'package:pseudoshield/features/firewall/firewall_bridge.dart';

/// Domain blocklist screen: add custom blocked domains through
/// [FirewallBridge.addBlockedDomain] and remove them through
/// [FirewallBridge.removeBlockedDomain]; the current list comes from
/// [FirewallBridge.getBlockedDomains].
///
/// UI per DESIGN.md:
/// * input-text recipe — surface fill, 1px border, rounded-lg (16px), accent
///   focus ring, left icon, body-md text.
/// * text-button ADD recipe — transparent, accent uppercase label-uppercase.
/// * list-row recipe cards — surface, 1px hairline border, rounded-xl (24px),
///   opening with a coral category-icon-tile (10% wash + 20% border +
///   full-strength glyph) and a delete affordance per row.
class BlocklistScreen extends StatefulWidget {
  const BlocklistScreen({super.key});

  @override
  State<BlocklistScreen> createState() => _BlocklistScreenState();
}

class _BlocklistScreenState extends State<BlocklistScreen> {
  final TextEditingController _controller = TextEditingController();
  List<String> _domains = const <String>[];
  bool _loading = true;
  bool _feedLoading = false;
  String? _profileId;
  String? _apiKey;
  NextDnsService? _nextDns;

  @override
  void initState() {
    super.initState();
    _loadCredentials();
    _load();
  }

  Future<void> _loadCredentials() async {
    final prefs = await SharedPreferences.getInstance();
    _profileId = prefs.getString('nextdns_profile_id');
    _apiKey = prefs.getString('nextdns_api_key');
    if (_profileId != null && _apiKey != null && _apiKey!.isNotEmpty) {
      _nextDns = NextDnsService(profileId: _profileId!, apiKey: _apiKey!);
    }
  }

  Future<void> _showSettings() async {
    final profileController = TextEditingController(text: _profileId ?? '');
    final apiKeyController = TextEditingController(text: _apiKey ?? '');
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('NextDNS Settings'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: profileController,
              decoration: const InputDecoration(labelText: 'Profile ID'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: apiKeyController,
              decoration: const InputDecoration(labelText: 'API Key'),
              obscureText: true,
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('CANCEL')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('SAVE')),
        ],
      ),
    );
    if (result == true) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('nextdns_profile_id', profileController.text.trim());
      await prefs.setString('nextdns_api_key', apiKeyController.text.trim());
      setState(() {
        _profileId = profileController.text.trim();
        _apiKey = apiKeyController.text.trim();
        if (_profileId!.isNotEmpty && _apiKey!.isNotEmpty) {
          _nextDns = NextDnsService(profileId: _profileId!, apiKey: _apiKey!);
        }
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final domains = await FirewallBridge.getBlockedDomains();
      if (!mounted) return;
      setState(() {
        _domains = domains;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  /// Adds a domain after trimming + lowercasing it. Skips the bridge call when a
  /// case-insensitive match already exists, so the list stays deduplicated and
  /// delete removes exactly one row per domain.
  Future<void> _add() async {
    final domain = _controller.text.trim().toLowerCase();
    if (domain.isEmpty) return;
    if (_domains.any((d) => d.toLowerCase() == domain)) return;
    final ok = await FirewallBridge.addBlockedDomain(domain);
    if (!mounted || !ok) return;
    // Also block via NextDNS if configured
    if (_nextDns != null) {
      await _nextDns!.blockDomain(domain);
      await _nextDns!.enableAntiBypass();
    }
    _controller.clear();
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Domain "$domain" added to blocklist'),
        backgroundColor: PsColors.accent,
        behavior: SnackBarBehavior.floating,
        shape: const StadiumBorder(),
      ),
    );
  }

  Future<void> _clearAll() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Clear all domains?'),
        content: const Text('Remove all blocked domains from the blocklist?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('CANCEL'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('CLEAR ALL'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    for (final domain in _domains.toList()) {
      await FirewallBridge.removeBlockedDomain(domain);
      if (_nextDns != null) {
        await _nextDns!.unblockDomain(domain);
      }
    }
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('All domains cleared'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _remove(String domain) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove domain?'),
        content: Text('Remove "$domain" from the blocklist?'),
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
    if (confirmed != true) return;
    final ok = await FirewallBridge.removeBlockedDomain(domain);
    if (!mounted || !ok) return;
    // Also unblock via NextDNS if configured
    if (_nextDns != null) {
      await _nextDns!.unblockDomain(domain);
    }
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Domain "$domain" removed from blocklist'),
        backgroundColor: PsColors.accent,
        behavior: SnackBarBehavior.floating,
        shape: const StadiumBorder(),
      ),
    );
  }

  // Feed sync removed per user request

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: PsColors.background,
      appBar: AppBar(
        backgroundColor: PsColors.background,
        title: const Text('Blocklist'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: _showSettings,
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          children: [
            Text(
              'BLOCKED DOMAINS',
              style: PsType.labelUpper.copyWith(
                color: PsColors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: TextField(controller: _controller, decoration: _inputDecoration)),
                const SizedBox(width: 12),
                _addButton,
              ],
            ),
            const SizedBox(height: 16),
            if (_loading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (_domains.isEmpty)
              Text(
                'No blocked domains',
                style: PsType.bodySm.copyWith(color: PsColors.onSurfaceVariant),
              )
            else ..._domains.map((domain) {
              return Column(
                children: [
                  _domainRow(domain),
                  const SizedBox(height: 12),
                ],
              );
            }),
            const SizedBox(height: 12),
            Center(
              child: TextButton(
                onPressed: _clearAll,
                child: const Text('CLEAR ALL'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Feed card removed per user request
  InputDecoration get _inputDecoration => InputDecoration(
        hintText: 'example.com',
        hintStyle: PsType.bodyMd.copyWith(color: PsColors.onSurfaceVariant),
        prefixIcon: const Icon(
          Icons.search,
          size: 20,
          color: PsColors.onSurfaceVariant,
        ),
        filled: true,
        fillColor: PsColors.surface,
        contentPadding: const EdgeInsets.fromLTRB(48, 16, 16, 16),
        border: _outlineBorder(PsColors.border),
        enabledBorder: _outlineBorder(PsColors.border),
        focusedBorder: _outlineBorder(
          Color.fromARGB(128, 252, 229, 112), // accent #FCE570 at 50% alpha
          2,
        ),
      );

  OutlineInputBorder _outlineBorder(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: color, width: width),
      );

  Widget get _addButton => TextButton(
        onPressed: _add,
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
      );

  Widget _domainRow(String domain) {
    final coral = Color.fromARGB(25, 247, 165, 165); // blocked #F7A5A5 at 10%
    final coralBorder = Color.fromARGB(51, 247, 165, 165); // blocked at 20%
    return Container(
      decoration: BoxDecoration(
        color: PsColors.surface,
        border: Border.all(color: PsColors.border, width: 1),
        borderRadius: BorderRadius.circular(24),
      ),
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          // category-icon-tile: 10% wash + 20% border + full-strength glyph,
          // blocked hue (coral).
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: coral,
              border: Border.all(color: coralBorder, width: 1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Center(
              child: Icon(Icons.block, size: 24, color: PsColors.blocked),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  domain,
                  style: TextStyle(
                    color: PsColors.onSurface,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Blocked',
                  style: PsType.bodySm.copyWith(color: PsColors.onSurfaceVariant),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.delete, size: 20, color: PsColors.blocked),
            onPressed: () => _remove(domain),
            tooltip: 'Delete $domain',
            padding: const EdgeInsets.all(8),
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            iconSize: 20,
            color: PsColors.blocked,
            // Provide accessibility label for the delete button
            // Note: IconButton doesn't have semanticLabel, but the tooltip serves as accessibility hint
          ),
        ],
      ),
    );
  }
}
