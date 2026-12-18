import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/sync/domain/column_version.dart';
import 'package:my_sweet_home/core/sync/domain/hlc.dart';
import 'package:my_sweet_home/core/sync/domain/row_tombstone.dart';
import 'package:my_sweet_home/core/sync/domain/version_vector.dart';
import 'package:my_sweet_home/features/sync/domain/sync_batch.dart';

void main() {
  test('countBatchByTable aggregates changes and tombstones', () {
    const hlc = Hlc(millis: 100, counter: 0, siteId: 'a');
    expect(
      countBatchByTable(
        const SyncBatch(
          householdId: 'h',
          fromSiteId: 'a',
          senderVector: VersionVector({}),
        ),
      ),
      isEmpty,
    );
    final counts = countBatchByTable(
      const SyncBatch(
        householdId: 'h',
        fromSiteId: 'a',
        senderVector: VersionVector({'a': hlc}),
        changes: [
          ColumnVersion(
            table: 'shopping_items',
            rowId: 'r1',
            column: 'name',
            hlc: hlc,
            value: 'Milk',
          ),
        ],
        purged: [
          RowTombstone(
            id: 'tb-1',
            table: 'tasks',
            rowId: 't1',
            hlc: hlc,
            purgedAt: '2026-12-18T12:00:00Z',
          ),
        ],
      ),
    );
    expect(counts, {'shopping_items': 1, 'tasks': 1});
  });
}
