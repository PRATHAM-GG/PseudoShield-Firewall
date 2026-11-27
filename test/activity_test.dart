import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:pseudoshield/features/activity/activity_screen.dart';
import 'package:pseudoshield/features/activity/daily_bar_chart.dart';
import 'package:pseudoshield/features/activity/log_repository.dart';
import 'package:pseudoshield/features/firewall/firewall_bridge.dart';

/// In-memory stand-in for the Firestore log store. Captures every write and
/// cap decision so tests can assert them without Firebase.
class FakeLogStore implements LogStore {
  FakeLogStore({
    List<Map<String, Object?>> docs = const <Map<String, Object?>>[],
  }) : _docs = List<Map<String, Object?>>.from(docs); // oldest first

  final List<Map<String, Object?>> writes = <Map<String, Object?>>[];
  final List<int> deleteOldestCalls = <int>[];
  final List<Map<String, Object?>> _docs;
  bool shouldFail = false;

  /// Path of the logs collection this store serves (`users/<uid>/logs`).
  @override
  String get collectionPath => 'users/test-uid/logs';

  @override
  Future<void> add(Map<String, Object?> data) async {
    if (shouldFail) throw Exception('firestore write failed');
    writes.add(Map.unmodifiable(data));
    _docs.add(Map.unmodifiable(data));
  }

  /// Log docs most-recent-first, per the [LogStore] contract.
  @override
  Stream<List<Map<String, Object?>>> recent() async* {
    yield _docs.reversed.toList();
  }

  @override
  Future<int> count() async => _docs.length;

  /// Deletes the [excess] oldest docs (by `at`, ascending).
  @override
  Future<void> deleteOldest(int excess) async {
    deleteOldestCalls.add(excess);
    final count = excess.clamp(0, _docs.length);
    if (count > 0) {
      _docs.removeRange(0, count);
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // google_fonts kicks off font loads eagerly when styles are created. Those
  // loads cannot succeed in a unit test (no bundled assets, no network), and
  // google_fonts reports the failure with debugPrint — silence that expected
  // noise per-test (same approach as dashboard_test/theme_test).
  GoogleFonts.config.allowRuntimeFetching = false;

  final kHit = Hit(
    app: 'Foo',
    domain: 'evil.com',
    ip: '1.2.3.4',
    at: DateTime(2026, 11, 24, 10, 0, 0),
  );

  group('LogRepository', () {
    test(
      'record writes {app, domain, ip, at} and trims nothing at or below 500',
      () async {
        final store = FakeLogStore();
        final repository = LogRepository(store: store, uid: 'u1');

        await repository.record(kHit);

        expect(store.writes, hasLength(1));
        expect(
          store.writes.first,
          <String, dynamic>{
            'app': 'Foo',
            'domain': 'evil.com',
            'ip': '1.2.3.4',
            'at': kHit.at,
          },
        );
        expect(store.deleteOldestCalls, isEmpty);
      },
    );

    test('record deletes the oldest docs when the user has more than 500', () async {
      final store = FakeLogStore(docs: List<Map<String, Object?>>.generate(
        503,
        (i) => <String, dynamic>{
          'app': 'old',
          'domain': 'd',
          'ip': '1',
          'at': DateTime(2026, 11, 24).add(Duration(minutes: i)),
        },
      ));
      final repository = LogRepository(store: store, uid: 'u1');

      await repository.record(kHit);

      expect(store.writes, hasLength(1));
      expect(store.deleteOldestCalls, <int>[4]);
    });

    test('recent maps stored docs to Hits, most recent first', () async {
      final earlier = DateTime(2026, 11, 24, 10, 0, 0);
      final later = DateTime(2026, 11, 24, 11, 0, 0);
      final store = FakeLogStore(docs: <Map<String, Object?>>[
        <String, dynamic>{
          'app': 'A',
          'domain': 'd',
          'ip': '1.1.1.1',
          'at': Timestamp.fromDate(earlier),
        },
        <String, dynamic>{
          'app': 'B',
          'domain': 'd',
          'ip': '2.2.2.2',
          'at': Timestamp.fromDate(later),
        },
      ]);
      final repository = LogRepository(store: store, uid: 'u1');

      final hits = await repository.recent().first;

      expect(hits.length, 2);
      expect(hits.map((hit) => hit.app), <String>['B', 'A']);
      expect(hits.first.at, later);
      expect(hits.last.at, earlier);
    });

    test('constructor rejects an empty uid', () {
      final store = FakeLogStore();
      expect(
        () => LogRepository(store: store, uid: ''),
        throwsArgumentError,
      );
    });
  });

  group('DailyBarChart', () {
    test('bucketsFor groups hits per local day, oldest day first', () {
      final hits = <Hit>[
        Hit(app: 'A', domain: 'd', ip: '1', at: DateTime(2026, 11, 24, 1, 0)),
        Hit(app: 'A', domain: 'd', ip: '1', at: DateTime(2026, 11, 24, 23, 0)),
        Hit(app: 'B', domain: 'd', ip: '2', at: DateTime(2026, 11, 25, 2, 0)),
      ];

      final buckets = DailyBarChart.bucketsFor(hits);

      expect(buckets.length, 2);
      expect(buckets.first.day, DateTime(2026, 11, 24));
      expect(buckets.first.count, 2);
      expect(buckets.last.day, DateTime(2026, 11, 25));
      expect(buckets.last.count, 1);
    });

    testWidgets('renders without crashing', (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: DailyBarChart(hits: <Hit>[])),
      );
      expect(find.byType(DailyBarChart), findsOneWidget);
    });
  });

  group('ActivityScreen', () {
    late TestDefaultBinaryMessenger messenger;
    late FakeLogStore logStore;
    late LogRepository repository;

    // Pretends to be the host side of the `pseudoshield/hits` EventChannel:
    // answers the Dart side's 'listen' activation so
    // [FirewallBridge.hits] (receiveBroadcastStream) activates, and
    // [sendHit] delivers hit events as if the firewall raised them.
    setUp(() {
      messenger = TestWidgetsFlutterBinding.instance.defaultBinaryMessenger;
      logStore = FakeLogStore();
      repository = LogRepository(store: logStore, uid: 'u1');
      messenger.setMockMethodCallHandler(
        const MethodChannel('pseudoshield/hits'),
        (call) async {
          switch (call.method) {
            case 'listen':
            case 'cancel':
              return null;
            default:
              return null;
          }
        },
      );
    });

    tearDown(() {
      messenger.setMockMethodCallHandler(
        const MethodChannel('pseudoshield/hits'),
        null,
      );
    });

    /// Delivers one hit event over the mocked `pseudoshield/hits` channel.
    Future<void> sendHit(WidgetTester tester, Map<String, dynamic> hit) async {
      await messenger.handlePlatformMessage(
        'pseudoshield/hits',
        const StandardMethodCodec().encodeSuccessEnvelope(hit),
        null,
      );
      await tester.pump(const Duration(seconds: 1));
    }

    Future<void> pumpScreen(WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(home: ActivityScreen(repository: repository)),
      );
      // Bridge subscription activates during initState; drain it plus any
      // resulting setState rebuild with a timed pump (same approach as
      // blocklist_screen_test/dashboard_test).
      await tester.pump(const Duration(seconds: 1));
    }

    testWidgets('shows the header, chart and an empty state with no hits', (
      WidgetTester tester,
    ) async {
      await pumpScreen(tester);

      expect(find.text('ACTIVITY'), findsOneWidget);
      expect(find.text('BLOCKED HITS'), findsOneWidget);
      expect(find.byType(DailyBarChart), findsOneWidget);
      expect(find.text('No blocked hits'), findsOneWidget);
    });

    testWidgets('renders blocked hits from the hits stream and records them', (
      WidgetTester tester,
    ) async {
      await pumpScreen(tester);

      await sendHit(
        tester,
        <String, dynamic>{
          'app': 'Foo',
          'domain': 'evil.com',
          'ip': '1.2.3.4',
          'at': '2026-11-24T10:00:00Z',
        },
      );

      expect(find.text('Foo'), findsOneWidget);
      expect(find.text('evil.com • 1.2.3.4'), findsOneWidget);
      expect(find.text('10:00'), findsOneWidget);
      // The hit is persisted through the log repository.
      expect(logStore.writes, hasLength(1));
      expect(logStore.writes.first['app'], 'Foo');
      expect(logStore.writes.first['domain'], 'evil.com');
      expect(logStore.writes.first['ip'], '1.2.3.4');
    });

    testWidgets('newer hits sort above older hits', (WidgetTester tester) async {
      await pumpScreen(tester);

      await sendHit(
        tester,
        <String, dynamic>{
          'app': 'First',
          'domain': 'd',
          'ip': '1',
          'at': '2026-11-24T10:00:00Z',
        },
      );
      await sendHit(
        tester,
        <String, dynamic>{
          'app': 'Second',
          'domain': 'd',
          'ip': '2',
          'at': '2026-11-24T10:01:00Z',
        },
      );

      // Rows render newest-first: 'Second' (10:01) above 'First' (10:00).
      final texts = find.byType(Text).evaluate().toList();
      final secondIndex =
          texts.indexWhere((e) => (e.widget as Text).data == 'Second');
      final firstIndex =
          texts.indexWhere((e) => (e.widget as Text).data == 'First');
      expect(secondIndex, isNot(-1));
      expect(firstIndex, isNot(-1));
      expect(secondIndex, lessThan(firstIndex));
    });

    testWidgets('filter chips per app show only matching hits', (
      WidgetTester tester,
    ) async {
      await pumpScreen(tester);

      await sendHit(
        tester,
        <String, dynamic>{
          'app': 'Foo',
          'domain': 'evil.com',
          'ip': '1.2.3.4',
          'at': '2026-11-24T10:00:00Z',
        },
      );
      await sendHit(
        tester,
        <String, dynamic>{
          'app': 'Bar',
          'domain': 'tracker.net',
          'ip': '2.3.4.5',
          'at': '2026-11-24T10:01:00Z',
        },
      );

      expect(find.text('Foo'), findsOneWidget);
      expect(find.text('Bar'), findsOneWidget);
      expect(find.text('ALL'), findsOneWidget);
      expect(find.text('FOO'), findsOneWidget);
      expect(find.text('BAR'), findsOneWidget);

      await tester.tap(find.text('BAR').first);
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('Foo'), findsNothing);
      expect(find.text('Bar'), findsOneWidget);
    });

    testWidgets('hit is not shown when the record write fails', (
      WidgetTester tester,
    ) async {
      logStore.shouldFail = true;
      await pumpScreen(tester);

      await sendHit(
        tester,
        <String, dynamic>{
          'app': 'Foo',
          'domain': 'evil.com',
          'ip': '1.2.3.4',
          'at': '2026-11-24T10:00:00Z',
        },
      );

      // Write failed: nothing is prepended to the UI list.
      expect(find.text('Foo'), findsNothing);
      expect(find.text('No blocked hits'), findsOneWidget);
      expect(logStore.writes, isEmpty);
    });
  });
}
