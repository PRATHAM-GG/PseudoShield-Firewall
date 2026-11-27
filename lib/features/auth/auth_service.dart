import 'package:firebase_auth/firebase_auth.dart';

import 'package:pseudoshield/features/firewall/firewall_bridge.dart';

/// Backend for [AuthService]. The Firebase implementation backs the real app;
/// tests inject a fake backend so Firebase is never initialized in tests.
abstract class AuthBackend {
  Stream<User?> get authChanges;
  User? get currentUser;
  Future<void> signUp(String email, String password);
  Future<void> signIn(String email, String password);
  Future<void> sendVerification();
  Future<void> resetPassword(String email);
  Future<void> signOut();
  Future<void> deleteAccount();
}

/// Firebase-backed [AuthBackend].
class FirebaseAuthBackend implements AuthBackend {
  FirebaseAuthBackend(this._auth);

  final FirebaseAuth _auth;

  @override
  Stream<User?> get authChanges => _auth.authStateChanges();

  @override
  User? get currentUser => _auth.currentUser;

  @override
  Future<void> signUp(String email, String password) async {
    await _auth.createUserWithEmailAndPassword(email: email, password: password);
  }

  @override
  Future<void> signIn(String email, String password) async {
    await _auth.signInWithEmailAndPassword(email: email, password: password);
  }

  @override
  Future<void> sendVerification() async {
    await currentUser?.sendEmailVerification();
  }

  @override
  Future<void> resetPassword(String email) async {
    await _auth.sendPasswordResetEmail(email: email);
  }

  @override
  Future<void> signOut() async {
    await _auth.signOut();
  }

  @override
  Future<void> deleteAccount() async {
    await currentUser?.delete();
  }
}

/// Firebase Auth lifecycle for PseudoShield.
///
/// Lifecycle only (sign up / sign in / verify / reset / sign out / delete).
/// `signOut()` wires the firewall teardown hooks that Task 8 owns; until
/// FirewallBridge.stop() / RuleStore.clear() exist they are no-op stubs behind
/// [SignOutHooks] with a TODO marker for Task 8 to wire.
class AuthService {
  AuthService({AuthBackend? backend}) : _backend = backend ?? FirebaseAuthBackend(FirebaseAuth.instance);

  final AuthBackend _backend;

  /// Emits the current user whenever auth state changes.
  Stream<User?> get authChanges => _backend.authChanges;

  /// The currently signed-in user, or null when unauthenticated.
  User? get currentUser => _backend.currentUser;

  /// Register a new account with [email] and [password].
  Future<void> signUp(String email, String password) async {
    await _backend.signUp(email, password);
  }

  /// Sign in with [email] and [password].
  Future<void> signIn(String email, String password) async {
    await _backend.signIn(email, password);
  }

  /// Send email verification to the current user.
  Future<void> sendVerification() async {
    await _backend.sendVerification();
  }

  /// Send a password-reset email to [email].
  Future<void> resetPassword(String email) async {
    await _backend.resetPassword(email);
  }

  /// Sign out: stop the VPN + clear the active UID before Firebase sign-out so
  /// account 1's rules can't enforce under account 2 (§6.11). Teardown hooks
  /// still run after Firebase sign-out.
  Future<void> signOut() async {
    await FirewallBridge.stopFirewall();
    await FirewallBridge.clearActiveUid();
    await _backend.signOut();
    SignOutHooks.run();
  }

  /// Delete the current user's account: teardown the firewall first.
  Future<void> deleteAccount() async {
    await FirewallBridge.stopFirewall();
    await FirewallBridge.clearActiveUid();
    await _backend.deleteAccount();
  }
}

/// Registry of callbacks run after `signOut()`.
///
/// Until Task 8 provides FirewallBridge.stop() and RuleStore.clear(), these
/// are no-op stubs. Task 8 wires the real stop + clear here via
/// `SignOutHooks.register(...)`.
class SignOutHooks {
  SignOutHooks._();

  static final List<void Function()> _callbacks = <void Function()>[];

  /// Register a teardown callback to run after every `signOut()`.
  static void register(void Function() callback) {
    _callbacks.add(callback);
  }

  /// Run all registered teardown callbacks (no-ops until Task 8 wires them).
  static void run() {
    for (final callback in _callbacks) {
      callback();
    }
  }
}
