import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/data/database/database.dart';
import 'package:my_sweet_home/data/sync/change_capture.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.memory();
  });

  tearDown(() async {
    await db.close();
  });

  test(
    'concurrent runAsRemote scopes across instances keep echo guard active',
    () async {
      final captureA = ChangeCapture(db: db);
      final captureB = ChangeCapture(db: db);
      final releaseA = Completer<void>();
      final releaseB = Completer<void>();
      final bothStarted = Completer<void>();
      var started = 0;

      final futureA = captureA.runAsRemote(() async {
        started++;
        if (started == 2) bothStarted.complete();
        await releaseA.future;
      });

      final futureB = captureB.runAsRemote(() async {
        started++;
        if (started == 2) bothStarted.complete();
        await releaseB.future;
      });

      await bothStarted.future;
      expect(await captureA.isApplyingRemote(), isTrue);

      releaseA.complete();
      await futureA;
      expect(await captureB.isApplyingRemote(), isTrue);

      releaseB.complete();
      await futureB;
      expect(await captureA.isApplyingRemote(), isFalse);
    },
  );

  test('nested runAsRemote in same zone does not deadlock', () async {
    final capture = ChangeCapture(db: db);
    final result = await capture.runAsRemote(() async {
      expect(await capture.isApplyingRemote(), isTrue);
      return capture.runAsRemote(() async {
        expect(await capture.isApplyingRemote(), isTrue);
        return 42;
      });
    });

    expect(result, 42);
    expect(await capture.isApplyingRemote(), isFalse);
  });
}
