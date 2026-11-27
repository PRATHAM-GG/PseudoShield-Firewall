import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pseudoshield/features/profile/user_repository.dart';

/// In-memory stand-in for the Firestore profile store. Captures the document
/// path and data of every write so tests can assert them without Firebase.
class FakeProfileStore implements UserProfileStore {
  String? lastDocumentPath;
  Map<String, Object?>? lastData;
  int callCount = 0;

  @override
  Future<void> set(String documentPath, Map<String, Object?> data) async {
    lastDocumentPath = documentPath;
    lastData = Map.unmodifiable(data);
    callCount++;
  }
}

void main() {
  group('UserRepository', () {
    test(
      'ensureProfile writes {email, createdAt: serverTimestamp()} to users/<uid>',
      () async {
        final store = FakeProfileStore();
        final repository = UserRepository(store: store);

        await repository.ensureProfile('uid-123', 'alice@example.com');

        expect(store.lastDocumentPath, 'users/uid-123');
        expect(store.callCount, 1);
        expect(
          store.lastData,
          {
            'email': 'alice@example.com',
            'createdAt': isA<FieldValue>(),
          },
        );
      },
    );

    test(
      'ensureProfile is idempotent: repeated calls overwrite the same document',
      () async {
        final store = FakeProfileStore();
        final repository = UserRepository(store: store);

        await repository.ensureProfile('uid-123', 'alice@example.com');
        await repository.ensureProfile('uid-123', 'alice@example.com');

        expect(store.callCount, 2);
        expect(store.lastDocumentPath, 'users/uid-123');
        expect(store.lastData?['email'], 'alice@example.com');
        expect(store.lastData?['createdAt'], isA<FieldValue>());
      },
    );
  });
}
