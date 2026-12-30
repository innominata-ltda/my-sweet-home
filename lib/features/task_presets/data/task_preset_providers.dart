import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_sweet_home/app/providers.dart';
import 'package:my_sweet_home/core/providers/core_providers.dart';
import 'package:my_sweet_home/data/trash/drift_trash_policy.dart';
import 'package:my_sweet_home/features/task_presets/data/asset_task_preset_catalog.dart';
import 'package:my_sweet_home/features/task_presets/data/drift_task_from_preset.dart';
import 'package:my_sweet_home/features/task_presets/domain/ports/task_from_preset_port.dart';
import 'package:my_sweet_home/features/task_presets/domain/ports/task_preset_catalog_port.dart';

typedef TaskCreatedHook = Future<void> Function(CreatedTask task);

/// Extension point overridden at the app composition root to schedule
/// reminders for preset-created tasks without cross-feature imports.
final taskCreatedHookProvider = Provider<TaskCreatedHook?>((ref) => null);

final taskPresetCatalogProvider = Provider<TaskPresetCatalogPort>((ref) {
  return AssetTaskPresetCatalog();
});

final taskFromPresetPortProvider = Provider<TaskFromPresetPort>((ref) {
  final db = ref.watch(databaseProvider);
  final clock = ref.watch(clockProvider);
  final idGen = ref.watch(idGeneratorProvider);
  final onTaskCreated = ref.watch(taskCreatedHookProvider);
  return DriftTaskFromPreset(
    db: db,
    clock: clock,
    idGenerator: idGen,
    trashPolicy: DriftTrashPolicy.system(db: db),
    onTaskCreated: onTaskCreated,
  );
});
