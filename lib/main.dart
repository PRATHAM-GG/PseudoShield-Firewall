import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'firebase_options.dart';
import 'features/auth/auth_gate.dart';
import 'features/auth/auth_service.dart';
import 'core/theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const PseudoShieldApp());
}

class PseudoShieldApp extends StatelessWidget {
  const PseudoShieldApp({super.key});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      ),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const MaterialApp(
            home: Scaffold(
              backgroundColor: Color(0xFF0F0F11),
              body: Center(child: CircularProgressIndicator()),
            ),
          );
        }
        if (snapshot.hasError) {
          return const MaterialApp(
            home: Scaffold(
              backgroundColor: Color(0xFF0F0F11),
              body: Center(child: Text('Firebase init failed')),
            ),
          );
        }

        return MaterialApp(
          title: 'PseudoShield',
          theme: buildAppTheme(),
          home: AuthGate(auth: AuthService()),
        );
      },
    );
  }
}

/// Throwaway shell for the week-1 attribution spike: one FAB starts/stops the
/// native VPN service over a dedicated MethodChannel.
///
/// Retained so the pre-existing `test/widget_test.dart` keeps passing while
/// the real app shell is built in Task 8.
class SpikeApp extends StatelessWidget {
  const SpikeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      title: 'PseudoShield spike',
      home: SpikeHome(),
    );
  }
}

class SpikeHome extends StatefulWidget {
  const SpikeHome({super.key});

  @override
  State<SpikeHome> createState() => _SpikeHomeState();
}

class _SpikeHomeState extends State<SpikeHome> {
  static const MethodChannel _channel = MethodChannel('pseudoshield/spike');

  bool _running = false;
  String _status = 'Stopped';

  Future<void> _toggle() async {
    if (_running) {
      try {
        await _channel.invokeMethod<void>('stop');
      } on PlatformException catch (e) {
        _setStatus('Error: ${e.message}');
        return;
      }
      _setStatus('Stopped', running: false);
      return;
    }

    try {
      final started = await _channel.invokeMethod<bool>('start') ?? false;
      _setStatus(started ? 'Running' : 'VPN permission denied', running: started);
    } on PlatformException catch (e) {
      _setStatus('Error: ${e.message}');
    }
  }

  void _setStatus(String status, {bool running = false}) {
    if (!mounted) return;
    setState(() {
      _status = status;
      _running = running;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('PseudoShield spike')),
      body: Center(child: Text('Attribution spike: $_status')),
      floatingActionButton: FloatingActionButton(
        onPressed: _toggle,
        tooltip: _running ? 'Stop spike' : 'Start spike',
        child: Icon(_running ? Icons.stop : Icons.power_settings_new),
      ),
    );
  }
}
