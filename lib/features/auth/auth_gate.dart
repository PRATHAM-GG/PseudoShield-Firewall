import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'auth_service.dart';
import 'forgot_password_dialog.dart';
import 'login_screen.dart';
import 'signup_screen.dart';
import 'verify_gate_screen.dart';
import 'package:pseudoshield/shell/app_shell.dart';

/// Auth lifecycle gate.
///
/// - unauthenticated → LoginScreen
/// - authenticated, !emailVerified → VerifyGateScreen
/// - verified → AppShell (real shell built in Task 8)
class AuthGate extends StatelessWidget {
  const AuthGate({super.key, required this.auth});

  final AuthService auth;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: auth.authChanges,
      builder: (context, snapshot) {
        final user = snapshot.data;

        // Still loading initial auth state.
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            backgroundColor: Color(0xFF0F0F11),
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (user == null) {
          return _LoginWrapper(auth: auth);
        }

        if (!user.emailVerified) {
          return VerifyGateScreen(
            onResend: auth.sendVerification,
            onSignedOut: () => _signOut(auth, context),
          );
        }

        return AppShell();
      },
    );
  }

  Future<void> _signOut(AuthService auth, BuildContext context) async {
    await auth.signOut();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Signed out')),
      );
    }
  }
}

class _LoginWrapper extends StatelessWidget {
  const _LoginWrapper({required this.auth});

  final AuthService auth;

  @override
  Widget build(BuildContext context) {
    return LoginScreen(
      onSignedUp: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => SignupScreen(
              onSignedUp: (email, password) async {
                await auth.signUp(email, password);
                if (context.mounted) Navigator.of(context).pop();
              },
            ),
          ),
        );
      },
      onSignedIn: (email, password) async {
        await auth.signIn(email, password);
      },
      onForgotPassword: () {
        showDialog<void>(
          context: context,
          builder: (_) => ForgotPasswordDialog(
            onReset: (email) async {
              await auth.resetPassword(email);
              if (context.mounted) Navigator.of(context).pop();
            },
          ),
        );
      },
    );
  }
}
