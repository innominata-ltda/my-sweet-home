import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

final _ptLocaleFallback = RegExp(
  r'''lookupAppLocalizations\(\s*const\s+Locale\(\s*'pt'\s*\)''',
);
final _platformLocaleRead = RegExp(r'PlatformDispatcher\.instance\.locale');
final _noopClass = RegExp(r'\bclass\s+_Noop\w*');
final _appErrorStateClass = RegExp(r'\bclass\s+AppErrorState\b');
final _presentationImport = RegExp(
  r'''import\s+['"][^'"]*/presentation/[^'"]*['"]''',
);
final _colorsLiteral = RegExp(r'\bColors\.(?!transparent\b)\w+');
final _hexColorLiteral = RegExp(r'\bColor\(\s*0x[0-9a-fA-F]+');
final _materialPageRoute = RegExp(r'\bMaterialPageRoute\b');

const _colorLiteralExceptions = <String>{
  'lib/features/ocr/presentation/ocr_capture_screen.dart',
  'lib/features/ocr/presentation/widgets/framing_guide_overlay.dart',
  'lib/features/ocr/presentation/widgets/live_camera_preview.dart',
  'lib/features/sync/presentation/widgets/household_invite_dialog.dart',
};

const _canonicalAppErrorState =
    'lib/design_system/components/app_error_state.dart';

bool hasHardcodedPtLocaleFallback(String source) =>
    _ptLocaleFallback.hasMatch(source);

bool hasPlatformLocaleRead(String source) =>
    _platformLocaleRead.hasMatch(source);

bool hasNoopClass(String source) => _noopClass.hasMatch(source);

bool hasDataToPresentationImport(String source) =>
    _presentationImport.hasMatch(source);

bool hasDisallowedColorLiteral(String source) =>
    _colorsLiteral.hasMatch(source) || _hexColorLiteral.hasMatch(source);

bool hasMaterialPageRoute(String source) => _materialPageRoute.hasMatch(source);

List<String> findAppErrorStateDefinitions(Map<String, String> files) => [
  for (final entry in files.entries)
    if (_appErrorStateClass.hasMatch(entry.value)) entry.key,
];

Iterable<File> _dartFilesIn(String relativeDir) {
  final dir = Directory('${Directory.current.path}/$relativeDir');
  if (!dir.existsSync()) return const [];
  return dir
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'));
}

String _relativePath(File file) {
  final root = '${Directory.current.path}/';
  return file.path.startsWith(root)
      ? file.path.substring(root.length)
      : file.path;
}

void main() {
  group('guardrail detectors (failing fixtures)', () {
    test('detects hardcoded Portuguese locale fallback', () {
      expect(
        hasHardcodedPtLocaleFallback(
          "final l10n = lookupAppLocalizations(const Locale('pt'));",
        ),
        isTrue,
      );
      expect(
        hasHardcodedPtLocaleFallback('final l10n = AppLocalizations.of(ctx);'),
        isFalse,
      );
    });

    test('detects PlatformDispatcher.instance.locale reads', () {
      expect(
        hasPlatformLocaleRead(
          'final l = ui.PlatformDispatcher.instance.locale;',
        ),
        isTrue,
      );
      expect(
        hasPlatformLocaleRead('final l = ref.watch(activeLocaleProvider);'),
        isFalse,
      );
    });

    test('detects _Noop stub classes', () {
      expect(hasNoopClass('class _NoopService implements Service {}'), isTrue);
      expect(hasNoopClass('class FakeService implements Service {}'), isFalse);
    });

    test('detects duplicate AppErrorState classes', () {
      final defs = findAppErrorStateDefinitions({
        _canonicalAppErrorState:
            'class AppErrorState extends StatelessWidget {}',
        'lib/app/other.dart': 'class AppErrorState extends StatelessWidget {}',
      });
      expect(defs, hasLength(2));
    });

    test('detects data -> presentation imports', () {
      expect(
        hasDataToPresentationImport(
          "import 'package:my_sweet_home/features/foo/presentation/bar.dart';",
        ),
        isTrue,
      );
      expect(
        hasDataToPresentationImport(
          "import 'package:my_sweet_home/features/foo/domain/bar.dart';",
        ),
        isFalse,
      );
    });

    test('detects disallowed Colors. and Color(0x literals', () {
      expect(hasDisallowedColorLiteral('color: Colors.red'), isTrue);
      expect(hasDisallowedColorLiteral('color: Color(0xFF112233)'), isTrue);
      expect(hasDisallowedColorLiteral('color: Colors.transparent'), isFalse);
      expect(hasDisallowedColorLiteral('color: colorScheme.primary'), isFalse);
    });

    test('detects imperative MaterialPageRoute usages', () {
      expect(
        hasMaterialPageRoute('MaterialPageRoute<void>(builder: (_) => Page())'),
        isTrue,
      );
      expect(hasMaterialPageRoute("context.push('/about');"), isFalse);
    });
  });

  group('repository architecture guardrails', () {
    test('no hardcoded pt locale fallbacks in lib/', () {
      final violations = [
        for (final file in _dartFilesIn('lib'))
          if (hasHardcodedPtLocaleFallback(file.readAsStringSync()))
            _relativePath(file),
      ];
      expect(violations, isEmpty);
    });

    test('no PlatformDispatcher.instance.locale reads in lib/features/', () {
      final violations = [
        for (final file in _dartFilesIn('lib/features'))
          if (hasPlatformLocaleRead(file.readAsStringSync()))
            _relativePath(file),
      ];
      expect(violations, isEmpty);
    });

    test('no _Noop stub classes in lib/', () {
      final violations = [
        for (final file in _dartFilesIn('lib'))
          if (hasNoopClass(file.readAsStringSync())) _relativePath(file),
      ];
      expect(violations, isEmpty);
    });

    test('only canonical AppErrorState exists in lib/', () {
      final files = {
        for (final file in _dartFilesIn('lib'))
          _relativePath(file): file.readAsStringSync(),
      };
      expect(findAppErrorStateDefinitions(files), [_canonicalAppErrorState]);
    });

    test(
      'no data -> presentation imports in lib/data/ or features/*/data/',
      () {
        final violations = <String>[];
        for (final file in _dartFilesIn('lib/data')) {
          if (hasDataToPresentationImport(file.readAsStringSync())) {
            violations.add(_relativePath(file));
          }
        }
        for (final file in _dartFilesIn('lib/features')) {
          final rel = _relativePath(file);
          if (rel.contains('/data/') &&
              hasDataToPresentationImport(file.readAsStringSync())) {
            violations.add(rel);
          }
        }
        expect(violations, isEmpty);
      },
    );

    test('no non-exception color literals in lib/features/*/presentation/', () {
      final violations = <String>[];
      for (final file in _dartFilesIn('lib/features')) {
        final rel = _relativePath(file);
        if (!rel.contains('/presentation/') ||
            _colorLiteralExceptions.contains(rel)) {
          continue;
        }
        if (hasDisallowedColorLiteral(file.readAsStringSync())) {
          violations.add(rel);
        }
      }
      expect(violations, isEmpty);
    });

    test('no imperative MaterialPageRoute usages in lib/', () {
      final violations = [
        for (final file in _dartFilesIn('lib'))
          if (hasMaterialPageRoute(file.readAsStringSync()))
            _relativePath(file),
      ];
      expect(violations, isEmpty);
    });
  });
}
