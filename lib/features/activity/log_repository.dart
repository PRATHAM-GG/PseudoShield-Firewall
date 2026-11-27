import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:pseudoshield/features/firewall/firewall_bridge.dart';

/// Client-side cap on log docs kept per user; the oldest are deleted first.
const int _kMaxLogsPerUser = 500;

/// Contract for the storage behind [LogRepository].
///
/// Tests inject a fake so Firestore is never initialized. The production
/// implementation ([_FirestoreLogStore]) writes to Cloud Firestore under
/// `users/<uid>/logs`.
abstract class LogStore {
  /// Path of the logs collection this store serves (`users/<uid>/logs`).
  String get collectionPath;

  /// Persists one log doc (server-assigned id).
  Future<void> add(Map<String, Object?> data);

  /// All log docs most-recent-first, as raw data maps.
  Stream<List<Map<String, Object?>>> recent();

  /// Total number of log docs.
  Future<int> count();

  /// Deletes the [excess] oldest docs (by `at`, ascending).
  Future<void> deleteOldest(int excess);
}

/// Audit-log repository for blocked firewall hits.
///
/// Writes one Firestore doc `{app, domain, ip, at}` per hit under
/// `users/<uid>/logs/{auto}` and keeps the client-side cap of 500 docs per
/// user: after every write, if the user has more than 500 docs, the oldest
/// ones (by `at`, ascending) are deleted first.
class LogRepository {
  /// Creates a [LogRepository] backed by [store], which defaults to Cloud
  /// Firestore under `users/<uid>/logs`.
  ///
  /// Throws [ArgumentError] when [uid] is empty — writes must never land at
  /// `users//logs/...`.
  LogRepository({LogStore? store, required String uid})
      : _store = store ?? _FirestoreLogStore(FirebaseFirestore.instance, uid) {
    if (uid.isEmpty) {
      throw ArgumentError.value(uid, 'uid', 'must not be empty');
    }
  }

  final LogStore _store;

  /// Persists [hit] as `{app, domain, ip, at}` and enforces the 500-doc cap.
  Future<void> record(Hit h) async {
    await _store.add(<String, Object?>{
      'app': h.app,
      'domain': h.domain,
      'ip': h.ip,
      'at': h.at,
    });
    final count = await _store.count();
    if (count > _kMaxLogsPerUser) {
      await _store.deleteOldest(count - _kMaxLogsPerUser);
    }
  }

  /// The user's log docs, most recent first.
  Stream<List<Hit>> recent() =>
      _store.recent().map((docs) => docs.map(_hitFromMap).toList());

  static Hit _hitFromMap(Map<String, Object?> data) => Hit(
        app: data['app'] as String,
        domain: data['domain'] as String,
        ip: data['ip'] as String,
        at: _toDateTime(data['at']),
      );

  static DateTime _toDateTime(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    if (value is String) return DateTime.parse(value);
    throw ArgumentError.value(value, 'at', 'unsupported log timestamp');
  }
}

/// [LogStore] backed by Cloud Firestore.
class _FirestoreLogStore implements LogStore {
  _FirestoreLogStore(this._firestore, this._uid);

  final FirebaseFirestore _firestore;
  final String _uid;

  @override
  String get collectionPath => 'users/$_uid/logs';

  @override
  Future<void> add(Map<String, Object?> data) async {
    await _firestore.collection(collectionPath).add(data);
  }

  @override
  Stream<List<Map<String, Object?>>> recent() =>
      _firestore
          .collection(collectionPath)
          .orderBy('at', descending: true)
          .snapshots()
          .map((snap) => snap.docs.map((doc) => doc.data()).toList());

  @override
  Future<int> count() async {
    final agg = await _firestore.collection(collectionPath).count().get();
    return agg.count ?? 0;
  }

  /// Deletes the [excess] oldest docs with `orderBy at asc limit excess`.
  @override
  Future<void> deleteOldest(int excess) async {
    final snap = await _firestore
        .collection(collectionPath)
        .orderBy('at', descending: false)
        .limit(excess)
        .get();
    for (final doc in snap.docs) {
      await doc.reference.delete();
    }
  }
}
