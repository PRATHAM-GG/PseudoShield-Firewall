import 'package:cloud_firestore/cloud_firestore.dart';

/// Contract for persisting a user profile document.
///
/// The production implementation ([_FirestoreUserStore]) writes to Cloud
/// Firestore; tests inject a fake so Firebase is never initialized.
abstract class UserProfileStore {
  /// Creates (or overwrites) the profile document at [documentPath] with [data].
  Future<void> set(String documentPath, Map<String, Object?> data);
}

/// Writes the user profile document to `users/{uid}`.
///
/// Idempotent: re-running `ensureProfile` (e.g. after every sign-in) simply
/// overwrites the same document.
class UserRepository {
  /// Creates a [UserRepository] backed by [store], which defaults to Cloud
  /// Firestore.
  UserRepository({UserProfileStore? store})
      : _store = store ?? _FirestoreUserStore(FirebaseFirestore.instance);

  final UserProfileStore _store;

  /// Ensures a profile exists for [uid] with [email] and a server timestamp.
  ///
  /// Writes `{email, createdAt: FieldValue.serverTimestamp()}` to
  /// `users/$uid` with `SetOptions(merge: false)`.
  Future<void> ensureProfile(String uid, String email) async {
    await _store.set(
      'users/$uid',
      <String, Object?>{
        'email': email,
        'createdAt': FieldValue.serverTimestamp(),
      },
    );
  }
}

/// [UserProfileStore] backed by Cloud Firestore.
class _FirestoreUserStore implements UserProfileStore {
  _FirestoreUserStore(this._firestore);

  final FirebaseFirestore _firestore;

  @override
  Future<void> set(String documentPath, Map<String, Object?> data) async {
    await _firestore.doc(documentPath).set(data, SetOptions(merge: false));
  }
}
