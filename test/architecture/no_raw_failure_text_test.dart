import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CA-4.3 / RN-421: presentation/ does not reference .detail, .cause, or failure.toString()', () {
    test('no file in presentation/ exposes internal failure details', () {
      final forbiddenPatterns = <RegExp>[
        RegExp(r'\bfailure\.detail\b'),
        RegExp(r'\bfailure\.cause\b'),
        RegExp(r'\bfailure\.message\b'),
        RegExp(r'\bfailure\.toString\(\)'),
        RegExp(r'\bfailureOrNull\.toString\(\)'),
        RegExp(r'\b_previewFailure\.toString\(\)'),
        RegExp(r'\berr\.toString\(\)'),
        RegExp(r'\berror\.toString\(\)'),
        RegExp(r'\be\.toString\(\)'),
        RegExp(r'\$failure\b|\$\{failure\b'),
        RegExp(r'\$e\b|\$\{e\b(?!\.)'),
        RegExp(r'\bsnapshot\.error\b'),
        RegExp(r'StorageFailure\([^\)]*\)\s*:\s*final\s+detail'),
      ];

      final violations = <String>[];
      final libDir = Directory('lib');

      for (final entity in libDir.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final normalizedPath = entity.path.replaceAll('\\', '/');

        final isPresentation = normalizedPath.contains('/presentation/');
        final isAppUi =
            normalizedPath.startsWith('lib/app/') &&
            !normalizedPath.contains('/l10n/') &&
            !normalizedPath.contains('/data/');
        if (!isPresentation && !isAppUi) continue;
        if (normalizedPath.endsWith('.g.dart')) continue;

        final lines = entity.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final line = lines[i];
          final trimmed = line.trim();
          if (trimmed.startsWith('//') || trimmed.startsWith('/*')) continue;

          for (final pat in forbiddenPatterns) {
            if (pat.hasMatch(line)) {
              violations.add('$normalizedPath:${i + 1} viola CA-4.3 ($pat)');
            }
          }
        }
      }

      expect(
        violations,
        isEmpty,
        reason:
            'Failure detail leak violations found in presentation/:\n'
            '${violations.join('\n')}',
      );
    });
  });
}
