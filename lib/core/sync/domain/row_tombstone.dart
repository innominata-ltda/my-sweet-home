library;

import 'hlc.dart';

/// Represents a permanently deleted record (row tombstone)
/// after the trash purge period or direct physical deletion (RN-322).
final class RowTombstone {
  /// Unique tombstone ID (UUID).
  final String id;

  /// Table name of the purged row.
  final String table;

  /// Primary key of the purged row.
  final String rowId;

  /// Hybrid logical clock (HLC) at the purge moment.
  final Hlc hlc;

  /// Purge timestamp (ISO-8601 UTC).
  final String purgedAt;

  const RowTombstone({
    required this.id,
    required this.table,
    required this.rowId,
    required this.hlc,
    required this.purgedAt,
  });

  /// Canonical key uniquely identifying the purged row.
  String get key => '$table:$rowId';

  /// Serializes to Map/JSON.
  Map<String, dynamic> toJson() => {
    'id': id,
    'table': table,
    'row_id': rowId,
    'hlc': hlc.pack(),
    'purged_at': purgedAt,
  };

  /// Deserializes from Map/JSON.
  factory RowTombstone.fromJson(Map<String, dynamic> json) {
    final id = json['id'] as String;
    final table =
        (json['table'] ?? json['table_name'] ?? json['tableName']) as String;
    final rowId = (json['row_id'] ?? json['rowId']) as String;
    final rawHlc = json['hlc'];
    final hlc = rawHlc is Hlc ? rawHlc : Hlc.parse(rawHlc as String);
    final purgedAt =
        (json['purged_at'] ?? json['purgedAt'] ?? json['purged_date'])
            as String;

    return RowTombstone(
      id: id,
      table: table,
      rowId: rowId,
      hlc: hlc,
      purgedAt: purgedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RowTombstone &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          table == other.table &&
          rowId == other.rowId &&
          hlc == other.hlc &&
          purgedAt == other.purgedAt;

  @override
  int get hashCode => Object.hash(id, table, rowId, hlc, purgedAt);

  @override
  String toString() => 'RowTombstone($table:$rowId @ ${hlc.pack()})';
}
