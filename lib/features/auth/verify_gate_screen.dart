import 'package:flutter/material.dart';

import 'package:pseudoshield/core/theme/tokens.dart';

/// Verify gate: shown when the user is authenticated but !emailVerified.
class VerifyGateScreen extends StatelessWidget {
  const VerifyGateScreen({super.key, required this.onResend, required this.onSignedOut});

  /// Callback when the user taps Resend verification email.
  final VoidCallback onResend;

  /// Callback when the user signs out.
  final VoidCallback onSignedOut;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: PsColors.background,
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.verified_outlined, size: 64, color: PsColors.onSurfaceVariant),
              const SizedBox(height: 16),
              Text(
                'Verify your email',
                style: PsType.headlineMd.copyWith(color: PsColors.onSurface),
              ),
              const SizedBox(height: 8),
              Text(
                'Check your inbox and verify your email before entering the firewall.',
                style: PsType.bodySm.copyWith(color: PsColors.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: onResend,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: PsColors.primary,
                    foregroundColor: const Color(0xFF1A1A1A),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(9999),
                    ),
                  ),
                  child: const Text(
                    'RESEND VERIFICATION',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.44,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: onSignedOut,
                child: const Text('Sign out'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
