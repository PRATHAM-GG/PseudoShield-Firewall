import 'package:pseudoshield/features/firewall/firewall_bridge.dart';

/// Status of a threat-feed sync.
class FeedStatus {
  const FeedStatus({
    required this.url,
    required this.lastSyncAt,
    required this.entryCount,
    this.error,
  });

  /// Feed URL last synced (or attempted).
  final String url;

  /// Last successful sync time, or null if never synced.
  final DateTime? lastSyncAt;

  /// Number of feed domains currently stored.
  final int entryCount;

  /// Error message from the last failed sync, or null.
  final String? error;

  FeedStatus copyWith({
    String? url,
    DateTime? lastSyncAt,
    int? entryCount,
    String? error,
  }) {
    return FeedStatus(
      url: url ?? this.url,
      lastSyncAt: lastSyncAt ?? this.lastSyncAt,
      entryCount: entryCount ?? this.entryCount,
      error: error,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FeedStatus &&
          runtimeType == other.runtimeType &&
          url == other.url &&
          lastSyncAt == other.lastSyncAt &&
          entryCount == other.entryCount &&
          error == other.error;

  @override
  int get hashCode =>
      url.hashCode ^ lastSyncAt.hashCode ^ entryCount.hashCode ^ error.hashCode;
}

/// Threat-feed sync service over the `pseudoshield/firewall` MethodChannel.
///
/// Wires [FirewallBridge.syncFeed] / [FirewallBridge.getFeedStatus] and tracks
/// the resulting [FeedStatus]. A sync failure surfaces [FeedStatus.error] and
/// keeps the previous entry count.
class FeedService {
  FeedService();

  /// StevenBlack/hosts consolidated feed (verbatim per Task 10 brief).
  static const String feedUrl =
      "https://raw.githubusercontent.com/StevenBlack/hosts/master/hosts";

  static final FeedService instance = FeedService();

  FeedStatus _status = const FeedStatus(
    url: feedUrl,
    lastSyncAt: null,
    entryCount: 0,
    error: null,
  );

  /// Current feed status.
  FeedStatus get status => _status;

  /// Syncs the threat feed from [feedUrl] through the host bridge.
  ///
  /// Returns the entry count reported by the host, or -1 on failure. On
  /// failure the existing [FeedStatus.entryCount] is kept and [FeedStatus.error]
  /// is set.
  Future<int> sync() async {
    try {
      final count = await FirewallBridge.syncFeed(feedUrl);
      if (count < 0) {
        _status = _status.copyWith(error: 'syncFeed failed (count $count)');
        return count;
      }
      final status = await FirewallBridge.getFeedStatus();
      _status = FeedStatus(
        url: (status['url'] as String?) ?? feedUrl,
        lastSyncAt: _toDateTime(status['lastSyncAt']),
        entryCount: (status['count'] as int?) ?? 0,
        error: null,
      );
      return count;
    } catch (e) {
      _status = _status.copyWith(error: e.toString());
      return -1;
    }
  }
}

DateTime? _toDateTime(dynamic millis) {
  if (millis == null) return null;
  return DateTime.fromMillisecondsSinceEpoch(millis as int);
}
