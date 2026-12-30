import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:mocktail/mocktail.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/ocr/data/adapters/ml_kit_text_recognizer_adapter.dart';
import 'package:path/path.dart' as p;

class _MockTextRecognizer extends Mock implements TextRecognizer {}

class _MockRecognizedText extends Mock implements RecognizedText {}

class _FakeInputImage extends Fake implements InputImage {}

void main() {
  setUpAll(() {
    registerFallbackValue(_FakeInputImage());
  });

  group('MlKitTextRecognizerAdapter temp storage isolation', () {
    late Directory appTempDir;
    late _MockTextRecognizer mockRecognizer;
    late MlKitTextRecognizerAdapter adapter;

    setUp(() async {
      appTempDir = await Directory.systemTemp.createTemp('ocr_app_private_');
      mockRecognizer = _MockTextRecognizer();
      adapter = MlKitTextRecognizerAdapter(
        recognizer: mockRecognizer,
        getTempDir: () async => appTempDir,
      );
    });

    tearDown(() async {
      if (await appTempDir.exists()) {
        await appTempDir.delete(recursive: true);
      }
    });

    test('writes temp JPEG inside app-private dir and deletes on ok', () async {
      final recognized = _MockRecognizedText();
      when(() => recognized.blocks).thenReturn([]);
      String? seenPath;
      when(() => mockRecognizer.processImage(any())).thenAnswer((inv) async {
        final input = inv.positionalArguments.first as InputImage;
        seenPath = input.filePath;
        return recognized;
      });

      final result = await adapter.recognize(Uint8List.fromList([1, 2, 3]));
      expect(result.isOk, isTrue);
      expect(seenPath, isNotNull);
      expect(p.isWithin(appTempDir.path, seenPath!), isTrue);
      expect(await File(seenPath!).exists(), isFalse);
    });

    test('deletes temp JPEG inside app-private dir on error', () async {
      String? seenPath;
      when(() => mockRecognizer.processImage(any())).thenAnswer((inv) async {
        final input = inv.positionalArguments.first as InputImage;
        seenPath = input.filePath;
        throw Exception('OCR boom');
      });

      final result = await adapter.recognize(Uint8List.fromList([1, 2, 3]));
      expect(result.isErr, isTrue);
      expect(result.failureOrNull, isA<OcrFailure>());
      expect(seenPath, isNotNull);
      expect(p.isWithin(appTempDir.path, seenPath!), isTrue);
      expect(await File(seenPath!).exists(), isFalse);
    });
  });
}
