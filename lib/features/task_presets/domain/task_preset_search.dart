import 'package:my_sweet_home/core/text/normalizer.dart';
import 'package:my_sweet_home/features/task_presets/domain/task_preset.dart';

String _normalize(String input) {
  return foldAccents(input)
      .replaceAll(RegExp(r'[^\w\s]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

/// Pure search in catalog ignoring case, accents and punctuation (RN-359).
final class TaskPresetSearch {
  const TaskPresetSearch();

  List<TaskPreset> filter({
    required List<TaskPreset> presets,
    required String query,
  }) {
    final normQuery = _normalize(query);
    if (normQuery.isEmpty) return presets;

    final terms = normQuery.split(' ').where((t) => t.isNotEmpty).toList();

    return presets.where((preset) {
      final target =
          '${_normalize(preset.title)} ${_normalize(preset.area.label)}';
      return terms.every(target.contains);
    }).toList();
  }
}
