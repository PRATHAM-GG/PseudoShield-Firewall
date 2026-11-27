import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pseudoshield/features/firewall/firewall_bridge.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestDefaultBinaryMessenger messenger;

  setUp(() {
    messenger =
        TestWidgetsFlutterBinding.instance.defaultBinaryMessenger
            as TestDefaultBinaryMessenger;
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(
      const MethodChannel('pseudoshield/firewall'),
      null,
    );
  });

  group('FirewallBridge', () {
    test(
      'setAppRule invokes the channel with exact args ["com.x", "BLOCK", "ALLOW"]',
      () async {
        String? receivedMethod;
        dynamic receivedArgs;
        messenger.setMockMethodCallHandler(
          const MethodChannel('pseudoshield/firewall'),
          (call) async {
            receivedMethod = call.method;
            receivedArgs = call.arguments;
            return true;
          },
        );

        await FirewallBridge.setAppRule(
          package: 'com.x',
          wifi: 'BLOCK',
          mobile: 'ALLOW',
        );

        expect(receivedMethod, 'setAppRule');
        expect(receivedArgs, ['com.x', 'BLOCK', 'ALLOW']);
      },
    );

    test('getFirewallState returns false when the host responds with null', () async {
      messenger.setMockMethodCallHandler(
        const MethodChannel('pseudoshield/firewall'),
        (call) async => null,
      );
      expect(await FirewallBridge.getFirewallState(), isFalse);
    });

    test('getRules returns an empty list when the host responds with null', () async {
      messenger.setMockMethodCallHandler(
        const MethodChannel('pseudoshield/firewall'),
        (call) async => null,
      );
      expect(await FirewallBridge.getRules(), isEmpty);
    });

    test('getInstalledApps returns an empty list until Task 12', () async {
      messenger.setMockMethodCallHandler(
        const MethodChannel('pseudoshield/firewall'),
        (call) async => null,
      );
      expect(await FirewallBridge.getInstalledApps(), isEmpty);
    });

    test('setAutoArm invokes the channel with enabled flag', () async {
      String? receivedMethod;
      dynamic receivedArgs;
      messenger.setMockMethodCallHandler(
        const MethodChannel('pseudoshield/firewall'),
        (call) async {
          receivedMethod = call.method;
          receivedArgs = call.arguments;
          return true;
        },
      );

      await FirewallBridge.setAutoArm(true);

      expect(receivedMethod, 'setAutoArm');
      expect(receivedArgs, <String, dynamic>{'enabled': true});
    });

    test('isAutoArmEnabled returns false when the host responds with null', () async {
      messenger.setMockMethodCallHandler(
        const MethodChannel('pseudoshield/firewall'),
        (call) async => null,
      );
      expect(await FirewallBridge.isAutoArmEnabled(), isFalse);
    });

    test('setTrustedSsids invokes the channel with ssids list', () async {
      String? receivedMethod;
      dynamic receivedArgs;
      messenger.setMockMethodCallHandler(
        const MethodChannel('pseudoshield/firewall'),
        (call) async {
          receivedMethod = call.method;
          receivedArgs = call.arguments;
          return true;
        },
      );

      await FirewallBridge.setTrustedSsids(['HomeWiFi', 'OfficeWiFi']);

      expect(receivedMethod, 'setTrustedSsids');
      expect(receivedArgs, <String, dynamic>{'ssids': ['HomeWiFi', 'OfficeWiFi']});
    });

    test('getTrustedSsids returns an empty list when the host responds with null', () async {
      messenger.setMockMethodCallHandler(
        const MethodChannel('pseudoshield/firewall'),
        (call) async => null,
      );
      expect(await FirewallBridge.getTrustedSsids(), isEmpty);
    });
  });
}
