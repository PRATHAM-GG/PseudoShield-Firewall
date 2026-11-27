import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:pseudoshield/features/auth/auth_service.dart';
import 'package:pseudoshield/features/profile/profile_screen.dart';

/// A [User] substitute constructible in tests. `firebase_auth.User` has a
/// private constructor, so a fake that [implements] `User` is used instead.
class _FakeUser implements User {
  _FakeUser({
    required this.uid,
    this.email,
  });

  @override
  final String uid;
  @override
  final String? email;
  @override
  final bool emailVerified = false;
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
  String toString() => '_FakeUser(uid: $uid, email: $email)';
}

/// In-memory [AuthBackend] for tests.
class _FakeAuthBackend implements AuthBackend {
  _FakeAuthBackend({this.user});

  User? user;

  @override
  Stream<User?> get authChanges => Stream.value(user);

  @override
  User? get currentUser => user;

  @override
  Future<void> signUp(String email, String password) async => throw UnimplementedError();

  @override
  Future<void> signIn(String email, String password) async => throw UnimplementedError();

  @override
  Future<void> sendVerification() async => throw UnimplementedError();

  @override
  Future<void> resetPassword(String email) async => throw UnimplementedError();

  int signOutCalls = 0;
  int deleteCalls = 0;

  @override
  Future<void> signOut() async {
    signOutCalls++;
    user = null;
  }

  @override
  Future<void> deleteAccount() async {
    deleteCalls++;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  late TestDefaultBinaryMessenger messenger;
  bool autoArm = false;
  List<String> trustedSsids = const <String>[];
  late _FakeAuthBackend backend;

  setUp(() {
    messenger = TestWidgetsFlutterBinding.instance.defaultBinaryMessenger;
    autoArm = false;
    trustedSsids = const <String>[];
    backend = _FakeAuthBackend(
      user: _FakeUser(uid: 'uid-1', email: 'alice@example.com'),
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('pseudoshield/firewall'),
      (call) async {
        switch (call.method) {
          case 'getInstalledApps':
            return <dynamic>[
              <String, dynamic>{'package': 'com.app.one', 'mbToday': 12.5},
              <String, dynamic>{'package': 'com.app.two', 'mbToday': 7.5},
            ];
          case 'isAutoArmEnabled':
            return autoArm;
          case 'setAutoArm':
            autoArm = call.arguments['enabled'] as bool;
            return true;
          case 'getTrustedSsids':
            return trustedSsids;
          case 'setTrustedSsids':
            trustedSsids = List<String>.from(call.arguments['ssids'] as List);
            return true;
          default:
            return null;
        }
      },
    );
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(
      const MethodChannel('pseudoshield/firewall'),
      null,
    );
  });

  Future<void> pumpScreen(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ProfileScreen(auth: AuthService(backend: backend)),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
  }

  group('ProfileScreen', () {
    testWidgets('shows account email, usage total, auto-arm, trusted SSIDs',
      (WidgetTester tester) async {
        await pumpScreen(tester);

        expect(find.text('ACCOUNT'), findsOneWidget);
        expect(find.text('Email'), findsOneWidget);
        expect(find.text('alice@example.com'), findsOneWidget);
        expect(find.text('USAGE'), findsOneWidget);
        expect(find.text('Data today'), findsOneWidget);
        expect(find.text('20.0 MB across installed apps'), findsOneWidget);
        expect(find.text('WIFI AUTO-ARM'), findsOneWidget);
        expect(find.text('Auto-arm settings'), findsOneWidget);
        expect(find.text('DANGER ZONE'), findsOneWidget);
        expect(find.text('Sign out'), findsOneWidget);
        expect(find.text('Delete account'), findsOneWidget);
      },
    );

    testWidgets('usage total sums mbToday from getInstalledApps',
      (WidgetTester tester) async {
        await pumpScreen(tester);

        // 12.5 + 7.5 = 20.0 MB
        expect(find.text('20.0 MB across installed apps'), findsOneWidget);
      },
    );

    testWidgets('navigates to WifiArmSettingsScreen on auto-arm tap',
      (WidgetTester tester) async {
        await pumpScreen(tester);

        await tester.tap(find.text('Auto-arm settings'));
        await tester.pumpAndSettle();

        expect(find.text('WIFI AUTO-ARM'), findsOneWidget);
        expect(find.text('Auto-arm on open WiFi'), findsOneWidget);
      },
    );

    testWidgets('sign out dialog requires confirmation',
      (WidgetTester tester) async {
        await pumpScreen(tester);

        await tester.tap(find.text('Sign out'));
        await tester.pumpAndSettle();

        expect(find.text('Sign out?'), findsOneWidget);
        expect(find.text('SIGN OUT'), findsOneWidget);
        expect(find.text('CANCEL'), findsOneWidget);

        // Cancel does not sign out.
        await tester.tap(find.text('CANCEL'));
        await tester.pumpAndSettle();
        expect(find.text('Sign out?'), findsNothing);
        expect(backend.signOutCalls, 0);
      },
    );

    testWidgets('sign out calls auth.signOut after confirmation',
      (WidgetTester tester) async {
        await pumpScreen(tester);

        await tester.tap(find.text('Sign out'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('SIGN OUT'));
        await tester.pumpAndSettle();

        expect(backend.signOutCalls, 1);
      },
    );

    testWidgets('delete account dialog requires confirmation',
      (WidgetTester tester) async {
        await pumpScreen(tester);

        await tester.tap(find.text('Delete account'));
        await tester.pumpAndSettle();

        expect(find.text('Delete account?'), findsOneWidget);
        expect(find.text('DELETE'), findsOneWidget);
        expect(find.text('CANCEL'), findsOneWidget);

        // Cancel does not delete.
        await tester.tap(find.text('CANCEL'));
        await tester.pumpAndSettle();
        expect(find.text('Delete account?'), findsNothing);
        expect(backend.deleteCalls, 0);
      },
    );

    testWidgets('delete account calls auth.deleteAccount after confirmation',
      (WidgetTester tester) async {
        await pumpScreen(tester);

        await tester.tap(find.text('Delete account'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('DELETE'));
        await tester.pumpAndSettle();

        expect(backend.deleteCalls, 1);
      },
    );
  });
}
