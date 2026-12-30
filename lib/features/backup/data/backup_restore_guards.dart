import 'dart:convert';
import 'dart:typed_data';

import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/data/database/database.dart';
import 'package:path/path.dart' as p;

/// Typed exception thrown inside backup restore transactions to trigger rollback.
class BackupValidationException implements Exception {
  final ValidationFailure failure;
  const BackupValidationException(this.failure);
}

/// Quotes a SQLite identifier with double quotes, escaping embedded quotes.
String quoteSqlIdentifier(String identifier) {
  final escaped = identifier.replaceAll('"', '""');
  return '"$escaped"';
}

/// Reads the allowed column names for [tableName] via `PRAGMA table_info`.
Future<Set<String>> loadTableColumnAllowlist(
  AppDatabase db,
  String tableName,
) async {
  final quotedTable = quoteSqlIdentifier(tableName);
  final rows = await db.customSelect('PRAGMA table_info($quotedTable);').get();
  return {for (final row in rows) row.read<String>('name')};
}

/// Validates that [rawPath] contains no traversal segments and stays within
/// [baseDir] when provided. Returns `null` when invalid.
String? resolveSafePhotoPath(String rawPath, String? baseDir) {
  if (rawPath.isEmpty || rawPath.contains('\u0000')) return null;

  final rawSegments = rawPath.split(RegExp(r'[/\\]+'));
  if (rawSegments.contains('..')) return null;

  if (baseDir == null || baseDir.isEmpty) {
    return p.normalize(rawPath);
  }

  final canonicalRoot = p.normalize(p.absolute(baseDir));
  final candidate = p.isAbsolute(rawPath)
      ? p.normalize(rawPath)
      : p.normalize(p.join(canonicalRoot, rawPath));
  if (!p.isWithin(canonicalRoot, candidate)) return null;
  return candidate;
}

/// Validates and decodes all photo entries before destructive restore writes.
Result<Map<String, Uint8List>, ValidationFailure> validateBackupPhotos(
  Map<String, String> photos,
  String? baseDir,
) {
  final validated = <String, Uint8List>{};
  for (final entry in photos.entries) {
    final safePath = resolveSafePhotoPath(entry.key, baseDir);
    if (safePath == null) {
      return const Err(
        ValidationFailure(
          fields: {'photos': 'Invalid photo path in backup bundle.'},
        ),
      );
    }
    if (entry.value.isNotEmpty) {
      try {
        validated[safePath] = base64Decode(entry.value);
      } catch (_) {
        return const Err(
          ValidationFailure(
            fields: {'photos': 'Corrupted photo payload in backup.'},
          ),
        );
      }
    }
  }
  return Ok(validated);
}
