import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/features/ocr/domain/models/ocr_document.dart';
import 'package:my_sweet_home/features/ocr/presentation/ocr_benchmark_page.dart';
import 'package:my_sweet_home/features/ocr/presentation/providers/ocr_providers.dart';

import '../../../fakes/fake_text_recognizer_adapter.dart';

void main() {
  testWidgets('OcrBenchmarkPage uses textRecognizerProvider and custom paths', (
    tester,
  ) async {
    final tempDir = await Directory.systemTemp.createTemp('ocr_bench_test_');
    addTearDown(() => tempDir.deleteSync(recursive: true));

    final imageFile = File('${tempDir.path}/sample.jpg')
      ..writeAsBytesSync([0xff, 0xd8, 0xff, 0xd9]);
    final gtFile = File('${tempDir.path}/gt.json')
      ..writeAsStringSync(
        jsonEncode([
          {
            'id': 'sample.jpg',
            'expected': {
              'storeName': 'TEST STORE',
              'cnpj': null,
              'year': null,
              'month': null,
              'day': null,
              'itemCount': 0,
              'total': null,
              'paymentMethod': null,
              'items': <Map<String, dynamic>>[],
            },
          },
        ]),
      );
    final dumpFile = File('${tempDir.path}/dump.json');
    final fakeRecognizer = FakeTextRecognizerAdapter(
      documentToReturn: OcrDocument(),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [textRecognizerProvider.overrideWithValue(fakeRecognizer)],
        child: MaterialApp(
          home: OcrBenchmarkPage(
            fixtureDirectories: [tempDir.path],
            groundTruthPath: gtFile.path,
            dumpOutputPath: dumpFile.path,
          ),
        ),
      ),
    );

    await tester.tap(find.text('Executar Benchmark Completo'));
    await tester.pumpAndSettle();

    expect(fakeRecognizer.recognizeFileHistory, [imageFile.path]);
    expect(dumpFile.existsSync(), isTrue);
    final dump =
        jsonDecode(dumpFile.readAsStringSync()) as Map<String, dynamic>;
    expect(dump.containsKey('sample.jpg'), isTrue);
  });
}
