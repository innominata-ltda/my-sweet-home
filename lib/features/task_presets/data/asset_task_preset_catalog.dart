import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/task_presets/domain/ports/task_preset_catalog_port.dart';
import 'package:my_sweet_home/features/task_presets/domain/task_preset.dart';

/// Implementation of [TaskPresetCatalogPort] reading local catalog from
/// [AssetBundle] with in-memory caching. Makes no network or `dart:io` calls.
class AssetTaskPresetCatalog implements TaskPresetCatalogPort {
  final AssetBundle _bundle;
  final String _assetPath;
  TaskPresetCatalog? _cachedCatalog;

  AssetTaskPresetCatalog({
    AssetBundle? bundle,
    this._assetPath = 'assets/seed/task_presets.json',
  }) : _bundle = bundle ?? rootBundle;

  @override
  Future<Result<TaskPresetCatalog, Failure>> load() async {
    final cached = _cachedCatalog;
    if (cached != null) {
      return Ok(cached);
    }
    try {
      final jsonString = await _bundle.loadString(_assetPath);
      final jsonMap = json.decode(jsonString) as Map<String, dynamic>;
      final catalog = TaskPresetCatalog.fromJson(jsonMap);
      _cachedCatalog = catalog;
      return Ok(catalog);
    } catch (e) {
      return Err(
        StorageFailure(
          detail: 'Failed to load task preset catalog: $e',
          cause: e,
        ),
      );
    }
  }
}
