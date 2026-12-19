library;

import 'package:my_sweet_home/core/result/result.dart';

/// Executed synchronization report (RF-122, CA-3.1, T-11).
final class SyncReport {
  final int sentChangesCount;
  final int appliedChangesCount;
  final int peersContactedCount;
  final Map<String, int> sentByTable;
  final Map<String, int> appliedByTable;

  const SyncReport({
    this.sentChangesCount = 0,
    this.appliedChangesCount = 0,
    this.peersContactedCount = 0,
    this.sentByTable = const {},
    this.appliedByTable = const {},
  });

  /// Returns a combined report summing counts and per-table maps.
  SyncReport merge(SyncReport other) => SyncReport(
    sentChangesCount: sentChangesCount + other.sentChangesCount,
    appliedChangesCount: appliedChangesCount + other.appliedChangesCount,
    peersContactedCount: peersContactedCount + other.peersContactedCount,
    sentByTable: mergeTableCounts(sentByTable, other.sentByTable),
    appliedByTable: mergeTableCounts(appliedByTable, other.appliedByTable),
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SyncReport &&
          runtimeType == other.runtimeType &&
          sentChangesCount == other.sentChangesCount &&
          appliedChangesCount == other.appliedChangesCount &&
          peersContactedCount == other.peersContactedCount &&
          _mapEquals(sentByTable, other.sentByTable) &&
          _mapEquals(appliedByTable, other.appliedByTable);

  @override
  int get hashCode => Object.hash(
    sentChangesCount,
    appliedChangesCount,
    peersContactedCount,
    _mapHash(sentByTable),
    _mapHash(appliedByTable),
  );

  static bool _mapEquals(Map<String, int> a, Map<String, int> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (b[entry.key] != entry.value) return false;
    }
    return true;
  }

  static int _mapHash(Map<String, int> map) => Object.hashAllUnordered(
    map.entries.map((e) => Object.hash(e.key, e.value)),
  );
}

/// Sums per-table change counts from two maps into an unmodifiable map.
Map<String, int> mergeTableCounts(Map<String, int> a, Map<String, int> b) {
  if (a.isEmpty && b.isEmpty) return const {};
  final merged = <String, int>{...a};
  for (final entry in b.entries) {
    merged[entry.key] = (merged[entry.key] ?? 0) + entry.value;
  }
  return Map.unmodifiable(merged);
}

/// Representation of a node/device discovered on local network (mDNS / Wi-Fi).
final class DiscoveredPeer {
  final String siteId;
  final String? name;
  final String address;
  final int port;

  const DiscoveredPeer({
    required this.siteId,
    this.name,
    required this.address,
    required this.port,
  });
}

/// Household synchronization transport port (RF-122, CA-3.1, CA-6.2, T-11).
abstract interface class SyncTransportPort {
  /// Starts announcement and listening for devices on local network.
  Future<Result<void, Failure>> start();

  /// Stops announcement and synchronization server.
  Future<Result<void, Failure>> stop();

  /// Triggers immediate synchronization against known peers (RF-122, CA-3.1, CA-6.2).
  Future<Result<SyncReport, Failure>> syncNow();

  /// Observa os aparelhos conectados ou descobertos na mesma rede.
  Stream<List<DiscoveredPeer>> watchPeers();
}
