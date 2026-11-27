library pseudoshield.firewall_bridge;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// A hit observed by the firewall (emitted by Task 7 enforcement over
/// `pseudoshield/hits`).
class Hit {
  const Hit({
    required this.app,
    required this.domain,
    required this.ip,
    required this.at,
  });

  final String app;
  final String domain;
  final String ip;
  final DateTime at;
}

const String _kChannel = 'pseudoshield/firewall';
const String _kHitsChannel = 'pseudoshield/hits';
const String _kNewAppChannel = 'pseudoshield/newapp';

/// Host-side bridge for the firewall.
///
/// Every method forwards to `pseudoshield/firewall` over a [MethodChannel].
/// Task 6 registers all channel methods on the Kotlin host but defers real
/// enforcement to Task 7, so methods without a service yet return safe
/// defaults (`false`, empty lists, `0`). `setAppRule` sends its arguments as
/// the list `[package, wifi, mobile]` to match the host wire encoding.
class FirewallBridge {
  FirewallBridge._();

  static final MethodChannel _channel = MethodChannel(_kChannel);
  static final EventChannel _hits = EventChannel(_kHitsChannel);
  static final EventChannel _newApp = EventChannel(_kNewAppChannel);

  /// Live master VPN state. Updated by [startFirewall], [stopFirewall] and
  /// [getFirewallState]; widgets listen instead of polling the channel.
  static final ValueNotifier<bool> firewallRunning = ValueNotifier<bool>(false);

  /// Bumped after every successful rule change so lists reload their badges.
  static final ValueNotifier<int> rulesVersion = ValueNotifier<int>(0);

  /// Stream of firewall hits from `pseudoshield/hits`.
  ///
  /// Cached: each `receiveBroadcastStream()` call installs a new platform
  /// message handler for the channel, so a fresh stream per listener would
  /// steal events from earlier subscribers.
  static Stream<Hit>? _hitsStream;
  static Stream<Hit> get hits => _hitsStream ??=
      _hits.receiveBroadcastStream().cast<Map<dynamic, dynamic>>().map(_hitFromMap);

  /// Stream of package names newly default-denied from `pseudoshield/newapp`.
  /// Cached for the same handler-ownership reason as [hits].
  static Stream<String>? _newAppStream;
  static Stream<String> get newAppBlocked =>
      _newAppStream ??= _newApp.receiveBroadcastStream().cast<String>();

  static Hit _hitFromMap(Map<dynamic, dynamic> m) => Hit(
        app: m['app'] as String,
        domain: m['domain'] as String,
        ip: m['ip'] as String,
        at: DateTime.parse(m['at'] as String),
      );

  static Future<bool> startFirewall() async {
    final ok = (await _channel.invokeMethod<bool>('startFirewall')) == true;
    if (ok) firewallRunning.value = true;
    return ok;
  }

  static Future<bool> stopFirewall() async {
    final ok = (await _channel.invokeMethod<bool>('stopFirewall')) == true;
    firewallRunning.value = false;
    return ok;
  }

  static Future<bool> getFirewallState() async {
    final on = (await _channel.invokeMethod<bool>('getFirewallState')) == true;
    firewallRunning.value = on;
    return on;
  }

  static Future<bool> setAppRule({
    required String package,
    required String wifi,
    required String mobile,
    String? scheduleJson,
  }) async {
    // Wire encoding pinned by Task 6: [package, wifi, mobile]. scheduleJson
    // is appended only when present so existing callers round-trip unchanged.
    final args = <String>[package, wifi, mobile];
    if (scheduleJson != null) {
      args.add(scheduleJson);
    }
    final ok = await _channel.invokeMethod<bool>(
      'setAppRule',
      args,
    );
    if (ok == true) rulesVersion.value++;
    return ok == true;
  }

  static Future<bool> setDefaultDeny(bool enabled) async {
    final ok = await _channel.invokeMethod<bool>(
      'setDefaultDeny',
      <String, dynamic>{'enabled': enabled},
    );
    return ok == true;
  }

  static Future<bool> isDefaultDenyEnabled() async =>
      (await _channel.invokeMethod<bool>('isDefaultDenyEnabled')) == true;

  static Future<List<Map<String, dynamic>>> getRules() async {
    final list = await _channel.invokeMethod<List<dynamic>>('getRules');
    return _castAppMaps(list);
  }

  static Future<void> setActiveUid(String uid) async =>
      _channel.invokeMethod<void>('setActiveUid', <String, dynamic>{'uid': uid});

  static Future<void> clearActiveUid() async =>
      _channel.invokeMethod<void>('clearActiveUid');

  /// Cached installed apps. Populated on first call, invalidated on package
  /// install/uninstall.
  static List<Map<String, dynamic>>? _cachedApps;

  static Future<List<Map<String, dynamic>>> getInstalledApps() async {
    if (_cachedApps != null) return _cachedApps!;
    final list = await _channel.invokeMethod<List<dynamic>>('getInstalledApps');
    _cachedApps = _castAppMaps(list);
    return _cachedApps!;
  }

  /// Force refresh the installed apps cache.
  static Future<List<Map<String, dynamic>>> refreshInstalledApps() async {
    _cachedApps = null;
    return getInstalledApps();
  }

  /// Invalidate the installed apps cache (call on package install/uninstall).
  static void invalidateInstalledAppsCache() {
    _cachedApps = null;
  }

  static Future<bool> hasUsageAccess({
    required String packageName,
    required int uid,
  }) async =>
      (await _channel.invokeMethod<bool>(
        'hasUsageAccess',
        <String, dynamic>{'packageName': packageName, 'uid': uid},
      )) == true;

  static Future<void> openUsageSettings() async =>
      _channel.invokeMethod<void>('openUsageSettings');

  /// Decodes channel maps (which arrive as `_Map<Object?, Object?>` after the
  /// `StandardMethodCodec` round-trip, both in tests and on a real device)
  /// into genuine [Map<String, dynamic>] so callers can index them safely.
  static List<Map<String, dynamic>> _castAppMaps(List<dynamic>? list) {
    return list
        ?.map<Map<String, dynamic>>((e) {
          if (e is! Map) {
            return <String, dynamic>{};
          }
          return Map<String, dynamic>.fromEntries(
            e.entries.map(
              (entry) => MapEntry<String, dynamic>(
                entry.key as String,
                entry.value,
              ),
            ),
          );
        })
        .toList() ?? const <Map<String, dynamic>>[];
  }

  static Future<bool> addBlockedDomain(String domain) async {
    final ok = await _channel.invokeMethod<bool>(
      'addBlockedDomain',
      <String, dynamic>{'domain': domain},
    );
    return ok == true;
  }

  static Future<bool> removeBlockedDomain(String domain) async {
    final ok = await _channel.invokeMethod<bool>(
      'removeBlockedDomain',
      <String, dynamic>{'domain': domain},
    );
    return ok == true;
  }

  static Future<List<String>> getBlockedDomains() async {
    final list = await _channel.invokeMethod<List<dynamic>>('getBlockedDomains');
    return (list as List?)?.cast<String>() ?? const <String>[];
  }

  static Future<int> syncFeed(String url) async {
    final count = await _channel.invokeMethod<int>(
      'syncFeed',
      <String, dynamic>{'url': url},
    );
    return count ?? 0;
  }

  static Future<Map<String, dynamic>> getFeedStatus() async {
    final status = await _channel.invokeMethod<Map<dynamic, dynamic>>('getFeedStatus');
    return (status as Map?)?.cast<String, dynamic>() ?? <String, dynamic>{};
  }

  static Future<bool> setAutoArm(bool enabled) async {
    final ok = await _channel.invokeMethod<bool>(
      'setAutoArm',
      <String, dynamic>{'enabled': enabled},
    );
    return ok == true;
  }

  static Future<bool> isAutoArmEnabled() async =>
      (await _channel.invokeMethod<bool>('isAutoArmEnabled')) == true;

  static Future<bool> setTrustedSsids(List<String> ssids) async {
    final ok = await _channel.invokeMethod<bool>(
      'setTrustedSsids',
      <String, dynamic>{'ssids': ssids},
    );
    return ok == true;
  }

  static Future<List<String>> getTrustedSsids() async {
    final list = await _channel.invokeMethod<List<dynamic>>('getTrustedSsids');
    return list?.cast<String>() ?? const <String>[];
  }
}
