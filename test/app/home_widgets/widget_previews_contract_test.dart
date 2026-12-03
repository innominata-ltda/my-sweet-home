import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('all 10 Android widget info XMLs declare a valid previewLayout', () {
    const resRoot = 'android/app/src/main/res';
    final infoFiles =
        Directory('$resRoot/xml')
            .listSync()
            .whereType<File>()
            .where((f) => f.path.endsWith('_info.xml'))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));

    expect(infoFiles.length, 10);

    final previewPattern = RegExp(r'android:previewLayout="@layout/([^"]+)"');
    for (final file in infoFiles) {
      final xml = file.readAsStringSync();
      final match = previewPattern.firstMatch(xml);
      expect(
        match,
        isNotNull,
        reason: '${file.path} must declare android:previewLayout',
      );
      final layoutName = match!.group(1)!;
      expect(
        File('$resRoot/layout/$layoutName.xml').existsSync(),
        isTrue,
        reason: 'Missing preview layout $layoutName.xml for ${file.path}',
      );
    }

    final en = File('$resRoot/values/widget_preview_strings.xml')
        .readAsStringSync();
    final pt = File('$resRoot/values-pt/widget_preview_strings.xml')
        .readAsStringSync();
    final keyRe = RegExp(r'<string\s+name="([^"]+)"');
    final enKeys = keyRe.allMatches(en).map((m) => m.group(1)!).toSet();
    final ptKeys = keyRe.allMatches(pt).map((m) => m.group(1)!).toSet();
    expect(enKeys, isNotEmpty);
    expect(ptKeys, equals(enKeys));
  });
}
