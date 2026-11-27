import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pseudoshield/features/blocklist/feed_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestDefaultBinaryMessenger messenger;

  setUp(() {
    messenger =
        TestWidgetsFlutterBinding.instance.defaultBinaryMessenger;
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(
      const MethodChannel('pseudoshield/firewall'),
      null,
    );
  });

  group('FeedService', () {
    test('initial status is feedUrl with zero count and no error', () {
      final service = FeedService();
      expect(service.status.url, FeedService.feedUrl);
      expect(service.status.entryCount, 0);
      expect(service.status.error, isNull);
      expect(service.status.lastSyncAt, isNull);
    });

    test('sync() failure surfaces FeedStatus(error) and keeps count', () async {
      // Establish a prior count with a successful sync.
      messenger.setMockMethodCallHandler(
        const MethodChannel('pseudoshield/firewall'),
        (call) async {
          switch (call.method) {
            case 'syncFeed':
              return 5;
            case 'getFeedStatus':
              return <String, dynamic>{
                'url': FeedService.feedUrl,
                'lastSyncAt': null,
                'count': 5,
              };
            default:
              return null;
          }
        },
      );

      final service = FeedService();
      expect(await service.sync(), 5);
      expect(service.status.entryCount, 5);
      expect(service.status.error, isNull);

      // Now make syncFeed throw.
      messenger.setMockMethodCallHandler(
        const MethodChannel('pseudoshield/firewall'),
        (call) async {
          if (call.method == 'syncFeed') throw Exception('network down');
          return null;
        },
      );

      expect(await service.sync(), -1);
      expect(service.status.error, isNotNull);
      expect(service.status.entryCount, 5); // count kept on failure
    });

    test('sync() success updates status from host and clears error', () async {
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      messenger.setMockMethodCallHandler(
        const MethodChannel('pseudoshield/firewall'),
        (call) async {
          switch (call.method) {
            case 'syncFeed':
              return 3;
            case 'getFeedStatus':
              return <String, dynamic>{
                'url': FeedService.feedUrl,
                'lastSyncAt': nowMs,
                'count': 3,
              };
            default:
              return null;
          }
        },
      );

      final service = FeedService();
      expect(await service.sync(), 3);
      expect(service.status.entryCount, 3);
      expect(service.status.error, isNull);
      expect(service.status.lastSyncAt, isNotNull);
      expect(service.status.lastSyncAt, equals(DateTime.fromMillisecondsSinceEpoch(nowMs)));
    });
  });
}
