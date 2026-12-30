import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/core/tasks/task_draft.dart';
import 'package:my_sweet_home/data/database/database.dart';
import 'package:my_sweet_home/data/trash/drift_trash_policy.dart';
import 'package:my_sweet_home/features/task_presets/data/asset_task_preset_catalog.dart';
import 'package:my_sweet_home/features/task_presets/data/drift_task_from_preset.dart';
import 'package:my_sweet_home/features/task_presets/domain/ports/task_from_preset_port.dart';

import '../../fakes/fake_clock.dart';
import '../../fakes/sequential_id_generator.dart';

class _CountingAssetBundle extends CachingAssetBundle {
  _CountingAssetBundle(this.payload);

  final String payload;
  int loadCalls = 0;

  @override
  Future<ByteData> load(String key) =>
      Future.error(UnsupportedError('not used'));

  @override
  Future<String> loadString(String key, {bool cache = true}) async {
    loadCalls++;
    return payload;
  }
}

void main() {
  test(
    'AssetTaskPresetCatalog loads once from AssetBundle and caches result',
    () async {
      final bundle = _CountingAssetBundle(
        '{"version":1,"updatedAt":"2026-01-01T00:00:00Z","presets":[]}',
      );
      final catalog = AssetTaskPresetCatalog(bundle: bundle);

      final first = await catalog.load();
      final second = await catalog.load();

      expect(first.isOk, isTrue);
      expect(second.isOk, isTrue);
      expect(bundle.loadCalls, 1);
    },
  );

  test(
    'DriftTaskFromPreset invokes onTaskCreated for create and createBatch',
    () async {
      final db = AppDatabase.memory();
      addTearDown(db.close);
      final hookCalls = <CreatedTask>[];
      final creator = DriftTaskFromPreset(
        db: db,
        clock: FakeClock(DateTime.utc(2026, 12, 30, 8)),
        idGenerator: SequentialIdGenerator(),
        trashPolicy: DriftTrashPolicy.system(db: db),
        onTaskCreated: (task) async => hookCalls.add(task),
      );

      final single = await creator.create(
        TaskDraft(
          title: 'Clean kitchen',
          firstOccurrence: DateTime.utc(2026, 12, 31, 9),
          allDay: true,
        ),
      );
      expect(single.isOk, isTrue);

      final batch = await creator.createBatch([
        TaskDraft(
          title: 'Take out trash',
          firstOccurrence: DateTime.utc(2027, 1, 1, 9),
          allDay: true,
        ),
      ]);
      expect(batch.isOk, isTrue);

      expect(hookCalls.map((t) => t.title).toList(), [
        'Clean kitchen',
        'Take out trash',
      ]);
    },
  );
}
