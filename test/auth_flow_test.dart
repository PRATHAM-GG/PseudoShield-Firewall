import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pseudoshield/features/auth/auth_gate.dart';
import 'package:pseudoshield/features/auth/auth_service.dart';
import 'package:pseudoshield/features/auth/forgot_password_dialog.dart';
import 'package:pseudoshield/features/auth/login_screen.dart';
import 'package:pseudoshield/features/auth/verify_gate_screen.dart';
import 'package:pseudoshield/shell/app_shell.dart';

/// A [User] substitute constructible in tests. `firebase_auth.User` has a
/// private constructor, so a fake that [implements] `User` is used instead.
/// Members not exercised by these tests throw [UnimplementedError].
class FakeUser implements User {
  FakeUser({
    required this.uid,
    this.email,
    this.emailVerified = false,
  });

  @override
  final String uid;

  @override
  final String? email;

  @override
  final bool emailVerified;

  @override
  String? get displayName => null;

  @override
  bool get isAnonymous => false;

  @override
  UserMetadata get metadata => throw UnimplementedError();

  @override
  String? get phoneNumber => null;

  @override
  String? get photoURL => null;

  @override
  List<UserInfo> get providerData => const [];

  @override
  String? get refreshToken => null;

  @override
  String? get tenantId => null;

  @override
  MultiFactor get multiFactor => throw UnimplementedError();

  @override
  Future<void> delete() async => throw UnimplementedError();

  @override
  Future<String?> getIdToken([bool forceRefresh = false]) async =>
      throw UnimplementedError();

  @override
  Future<IdTokenResult> getIdTokenResult([bool forceRefresh = false]) async =>
      throw UnimplementedError();

  @override
  Future<UserCredential> linkWithCredential(AuthCredential credential) async =>
      throw UnimplementedError();

  @override
  Future<UserCredential> linkWithProvider(AuthProvider provider) async =>
      throw UnimplementedError();

  @override
  Future<UserCredential> reauthenticateWithProvider(AuthProvider provider) async =>
      throw UnimplementedError();

  @override
  Future<UserCredential> reauthenticateWithPopup(AuthProvider provider) async =>
      throw UnimplementedError();

  @override
  Future<void> reauthenticateWithRedirect(AuthProvider provider) async =>
      throw UnimplementedError();

  @override
  Future<UserCredential> linkWithPopup(AuthProvider provider) async =>
      throw UnimplementedError();

  @override
  Future<void> linkWithRedirect(AuthProvider provider) async =>
      throw UnimplementedError();

  @override
  Future<ConfirmationResult> linkWithPhoneNumber(
          String phoneNumber, [RecaptchaVerifier? verifier]) async =>
      throw UnimplementedError();

  @override
  Future<UserCredential> reauthenticateWithCredential(
          AuthCredential credential) async =>
      throw UnimplementedError();

  @override
  Future<void> reload() async => throw UnimplementedError();

  @override
  Future<void> sendEmailVerification([ActionCodeSettings? actionCodeSettings]) async =>
      throw UnimplementedError();

  @override
  Future<User> unlink(String providerId) async => throw UnimplementedError();

  @override
  Future<void> updatePassword(String newPassword) async =>
      throw UnimplementedError();

  @override
  Future<void> updatePhoneNumber(PhoneAuthCredential phoneCredential) async =>
      throw UnimplementedError();

  @override
  Future<void> updateDisplayName(String? displayName) =>
      throw UnimplementedError();

  @override
  Future<void> updatePhotoURL(String? photoURL) =>
      throw UnimplementedError();

  @override
  Future<void> updateProfile({String? displayName, String? photoURL}) =>
      throw UnimplementedError();

  @override
  Future<void> verifyBeforeUpdateEmail(
          String newEmail, [ActionCodeSettings? actionCodeSettings]) async =>
      throw UnimplementedError();

  @override
  String toString() =>
      'FakeUser(uid: $uid, email: $email, emailVerified: $emailVerified)';
}

/// A single sign-in / sign-up attempt recorded by the fake backend.
class _Creds {
  const _Creds(this.email, this.password);
  final String email;
  final String password;
}

/// In-memory [AuthBackend] for tests. Firebase is never initialized.
class FakeAuthBackend implements AuthBackend {
  FakeAuthBackend();

  final _user = StreamController<User?>();
  User? _currentUser;

  @override
  Stream<User?> get authChanges => _user.stream;

  @override
  User? get currentUser => _currentUser;

  final List<_Creds> _signInCalls = [];
  final List<_Creds> _signUpCalls = [];
  String? lastResetEmail;
  int verificationEmailsSent = 0;
  int signOutCalls = 0;
  int deleteCalls = 0;

  void setUser(User? user) {
    _currentUser = user;
    _user.add(user);
  }

  @override
  Future<void> signUp(String email, String password) async {
    _signUpCalls.add(_Creds(email, password));
  }

  @override
  Future<void> signIn(String email, String password) async {
    _signInCalls.add(_Creds(email, password));
  }

  @override
  Future<void> sendVerification() async {
    verificationEmailsSent++;
  }

  @override
  Future<void> resetPassword(String email) async {
    lastResetEmail = email;
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
    _currentUser = null;
    _user.add(null);
  }

  @override
  Future<void> deleteAccount() async {
    deleteCalls++;
  }
}

Future<void> pumpAuthGate(WidgetTester tester, AuthBackend backend) async {
  await tester.pumpWidget(
    MaterialApp(
      home: AuthGate(auth: AuthService(backend: backend)),
    ),
  );
  // Deliver any already-emitted auth event (e.g. a pre-set user) so the
  // StreamBuilder settles beyond its initial ConnectionState.waiting build.
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestDefaultBinaryMessenger messenger;

  setUp(() {
    messenger = TestWidgetsFlutterBinding.instance.defaultBinaryMessenger;
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(
      const MethodChannel('pseudoshield/firewall'),
      null,
    );
  });

  group('LoginScreen', () {
    testWidgets('shows email and password fields plus SIGN UP and LOG IN', (
      WidgetTester tester,
    ) async {
      String? signedInEmail;
      await tester.pumpWidget(
        MaterialApp(
          home: LoginScreen(
            onSignedUp: () {},
            onSignedIn: (email, _) => signedInEmail = email,
            onForgotPassword: () {},
          ),
        ),
      );

      expect(find.byType(TextField), findsNWidgets(2));
      expect(find.text('LOG IN'), findsOneWidget);
      expect(find.text('SIGN UP'), findsOneWidget);
      expect(find.text('Forgot password?'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, 'alice@example.com');
      await tester.enterText(find.byType(TextField).at(1), 'hunter2');
      await tester.tap(find.text('LOG IN'));
      await tester.pump();

      expect(signedInEmail, 'alice@example.com');
    });
  });

  group('ForgotPasswordDialog', () {
    testWidgets('sends reset with the typed email', (WidgetTester tester) async {
      String? resetEmail;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => showDialog<bool>(
                  context: tester.element(find.byType(Scaffold)),
                  builder: (_) => ForgotPasswordDialog(
                    onReset: (email) => resetEmail = email,
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.byType(ForgotPasswordDialog), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, 'alice@example.com');
      await tester.tap(find.text('SEND RESET'));
      await tester.pumpAndSettle();

      expect(resetEmail, 'alice@example.com');
    });
  });

  group('AuthGate', () {
    testWidgets('unauthenticated user shows the login screen', (
      WidgetTester tester,
    ) async {
      final backend = FakeAuthBackend();
      backend.setUser(null);
      await pumpAuthGate(tester, backend);

      expect(find.text('LOG IN'), findsOneWidget);
      expect(find.text('SIGN UP'), findsOneWidget);
      expect(find.byType(VerifyGateScreen), findsNothing);
    });

    testWidgets('verified user reaches AppShell', (
      WidgetTester tester,
    ) async {
      final backend = FakeAuthBackend();
      backend.setUser(
        FakeUser(uid: 'uid-1', email: 'alice@example.com', emailVerified: true),
      );
      await pumpAuthGate(tester, backend);

      expect(find.byType(AppShell), findsOneWidget);
      expect(find.byType(LoginScreen), findsNothing);
    });

    testWidgets('unverified user sees the verify gate with a resend button', (
      WidgetTester tester,
    ) async {
      final backend = FakeAuthBackend();
      backend.setUser(
        FakeUser(uid: 'uid-1', email: 'alice@example.com', emailVerified: false),
      );
      await pumpAuthGate(tester, backend);

      expect(find.byType(VerifyGateScreen), findsOneWidget);
      expect(find.text('RESEND VERIFICATION'), findsOneWidget);

      await tester.tap(find.text('RESEND VERIFICATION'));
      await tester.pump();

      expect(backend.verificationEmailsSent, 1);
    });

    testWidgets('signing out from the verify gate routes back to login', (
      WidgetTester tester,
    ) async {
      final backend = FakeAuthBackend();
      backend.setUser(
        FakeUser(uid: 'uid-1', email: 'alice@example.com', emailVerified: false),
      );
      await pumpAuthGate(tester, backend);

      // Mock the firewall channel so stopFirewall/clearActiveUid don't
      // reach a real host in unit tests.
      messenger.setMockMethodCallHandler(
        const MethodChannel('pseudoshield/firewall'),
        (call) async {
          switch (call.method) {
            case 'stopFirewall':
            case 'clearActiveUid':
              return true;
            default:
              return null;
          }
        },
      );

      await tester.tap(find.text('Sign out'));
      await tester.pumpAndSettle();

      expect(find.text('LOG IN'), findsOneWidget);
      expect(backend.signOutCalls, 1);
    });
  });

  group('AuthService', () {
    test('signIn forwards to the backend', () async {
      final backend = FakeAuthBackend();
      final service = AuthService(backend: backend);
      await service.signIn('alice@example.com', 'hunter2');
      expect(backend._signInCalls, hasLength(1));
      expect(backend._signInCalls.first.email, 'alice@example.com');
    });

    test('signUp forwards to the backend', () async {
      final backend = FakeAuthBackend();
      final service = AuthService(backend: backend);
      await service.signUp('alice@example.com', 'hunter2');
      expect(backend._signUpCalls, hasLength(1));
    });

    test('sendVerification forwards to the backend', () async {
      final backend = FakeAuthBackend();
      final service = AuthService(backend: backend);
      await service.sendVerification();
      expect(backend.verificationEmailsSent, 1);
    });

    test('resetPassword forwards to the backend', () async {
      final backend = FakeAuthBackend();
      final service = AuthService(backend: backend);
      await service.resetPassword('alice@example.com');
      expect(backend.lastResetEmail, 'alice@example.com');
    });

    test('signOut calls the backend and runs teardown hooks', () async {
      final backend = FakeAuthBackend();
      backend.setUser(
        FakeUser(uid: 'uid-1', email: 'alice@example.com', emailVerified: true),
      );
      final service = AuthService(backend: backend);
      int hooksRan = 0;
      SignOutHooks.register(() => hooksRan++);

      // Mock the firewall channel so stopFirewall/clearActiveUid don't
      // reach a real host in unit tests.
      messenger.setMockMethodCallHandler(
        const MethodChannel('pseudoshield/firewall'),
        (call) async {
          switch (call.method) {
            case 'stopFirewall':
            case 'clearActiveUid':
              return true;
            default:
              return null;
          }
        },
      );

      await service.signOut();

      expect(backend.signOutCalls, 1);
      expect(hooksRan, 1);

      messenger.setMockMethodCallHandler(
        const MethodChannel('pseudoshield/firewall'),
        null,
      );
    });
  });
}
