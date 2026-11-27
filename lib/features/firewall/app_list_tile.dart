import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'package:pseudoshield/core/theme/tokens.dart';
import 'package:pseudoshield/features/firewall/rule_engine.dart';

/// A single app row in the firewall dashboard.
///
/// Built from the DESIGN.md `list-row` recipe: a `{colors.surface}` card,
/// 1px `{colors.border}` hairline, `{rounded.xl}` (24px), no elevation. Opens
/// with a `category-icon-tile` showing the per-app icon, then the app name /
/// package, and ends with an ALLOW/BLOCK badge chip (mint = ALLOW, coral =
/// BLOCK).
class AppListTile extends StatelessWidget {
  const AppListTile({
    super.key,
    required this.name,
    required this.package,
    this.iconBytes,
    required this.decision,
    required this.onTap,
  });

  final String name;
  final String package;
  final Uint8List? iconBytes;
  final Decision decision;
  final VoidCallback onTap;

  bool get _blocked => decision == Decision.block;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: Container(
        decoration: BoxDecoration(
          color: PsColors.surface,
          border: Border.all(color: PsColors.border, width: 1),
          borderRadius: BorderRadius.circular(24),
        ),
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            // category-icon-tile: surface-alt well, hairline border, per-app icon.
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: PsColors.surfaceAlt,
                border: Border.all(color: PsColors.border, width: 1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Center(
                child: iconBytes != null && iconBytes!.isNotEmpty
                    ? Image.memory(iconBytes!, width: 24, height: 24)
                    : Image.asset(
                        'assets/logo.png',
                        width: 24,
                        height: 24,
                      ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      color: Color(0xFFFAFAFA),
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    package,
                    style: const TextStyle(
                      color: Color(0xFFA1A1AA),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            // Badge pill: solid categorical fill, dark text.
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: _blocked ? PsColors.blocked : PsColors.allowed,
                border: Border.all(color: PsColors.border, width: 1),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                _blocked ? 'BLOCK' : 'ALLOW',
                style: const TextStyle(
                  color: Color(0xFF1A1A1A),
                  fontWeight: FontWeight.w700,
                  fontSize: 10,
                  letterSpacing: 1.0,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
