import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/home_widgets/builders/first_home_checklist_snapshot_builder.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_snapshot.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/extras/domain/models/checklist_item.dart';
import 'package:my_sweet_home/features/extras/domain/repositories/checklist_repository.dart';

class _FakeChecklistRepo implements ChecklistRepository {
  _FakeChecklistRepo(this.items);

  List<ChecklistItem> items;
  Failure? failure;
  Object? thrownError;

  @override
  Future<Result<List<ChecklistItem>, Failure>> getItems({
    String? roomCategory,
  }) async {
    if (thrownError != null) {
      throw thrownError!;
    }
    if (failure != null) {
      return Err(failure!);
    }
    return Ok(List<ChecklistItem>.unmodifiable(items));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

ChecklistItem _item(
  String id,
  String title, {
  String room = 'Kitchen',
  bool marked = false,
  int position = 0,
}) => ChecklistItem(
  id: id,
  roomCategory: room,
  title: title,
  isMarked: marked,
  position: position,
);

void main() {
  final nowUtc = DateTime.utc(2026, 12, 2, 10);

  group('FirstHomeChecklistSnapshotBuilder', () {
    test('computes progress, sorts pending deterministically, caps at 20 with overflow', () async {
      final repo = _FakeChecklistRepo([
        _item('m1', 'Broom', marked: true, position: 0),
        _item('m2', 'Mop', marked: true, position: 1),
        _item('p5', 'Zebra', room: 'Bedroom', position: 2),
        _item('p4', 'alpha', room: 'Bath', position: 1),
        _item('p3', 'Beta', room: 'Kitchen', position: 1),
        _item('p2', 'Alpha', room: 'Living', position: 1),
        _item('p1', 'First', room: 'Kitchen', position: 0),
      ]);
      final builder = FirstHomeChecklistSnapshotBuilder(
        checklistRepository: repo,
      );

      expect(builder.kind, HomeWidgetKind.firstHomeChecklist);
      final payload = (await builder.buildPayload(
        hideValues: false,
        nowUtc: nowUtc,
      ))!;

      expect(payload['totalCount'], 7);
      expect(payload['completedCount'], 2);
      expect(payload['percent'], 28);
      expect(payload['isCompleted'], isFalse);
      expect(payload['pendingOverflowCount'], 0);
      expect(payload['pendingItems'], <Map<String, Object?>>[
        {'id': 'p1', 'title': 'First', 'roomCategory': 'Kitchen'},
        {'id': 'p2', 'title': 'Alpha', 'roomCategory': 'Living'},
        {'id': 'p4', 'title': 'alpha', 'roomCategory': 'Bath'},
        {'id': 'p3', 'title': 'Beta', 'roomCategory': 'Kitchen'},
        {'id': 'p5', 'title': 'Zebra', 'roomCategory': 'Bedroom'},
      ]);

      final cappedRepo = _FakeChecklistRepo([
        for (var i = 0; i < 23; i++) _item('c$i', 'Item $i', position: i),
      ]);
      final cappedPayload = (await FirstHomeChecklistSnapshotBuilder(
        checklistRepository: cappedRepo,
      ).buildPayload(hideValues: false, nowUtc: nowUtc))!;
      expect((cappedPayload['pendingItems'] as List).length, 20);
      expect(cappedPayload['pendingOverflowCount'], 3);
    });

    test('computes 0% when items exist and none are marked', () async {
      final repo = _FakeChecklistRepo([
        _item('b', 'Blender', position: 1),
        _item('a', 'Air fryer', position: 0),
      ]);
      final builder = FirstHomeChecklistSnapshotBuilder(
        checklistRepository: repo,
      );

      final payload = await builder.buildPayload(
        hideValues: true,
        nowUtc: nowUtc,
      );
      expect(payload, <String, Object?>{
        'totalCount': 2,
        'completedCount': 0,
        'percent': 0,
        'isCompleted': false,
        'pendingOverflowCount': 0,
        'pendingItems': <Map<String, Object?>>[
          {'id': 'a', 'title': 'Air fryer', 'roomCategory': 'Kitchen'},
          {'id': 'b', 'title': 'Blender', 'roomCategory': 'Kitchen'},
        ],
      });
    });

    test('emits celebratory completed state at 100%', () async {
      final repo = _FakeChecklistRepo([
        _item('1', 'Plates', marked: true),
        _item('2', 'Cups', marked: true),
      ]);
      final builder = FirstHomeChecklistSnapshotBuilder(
        checklistRepository: repo,
      );

      final payload = await builder.buildPayload(
        hideValues: false,
        nowUtc: nowUtc,
      );
      expect(payload, <String, Object?>{
        'totalCount': 2,
        'completedCount': 2,
        'percent': 100,
        'isCompleted': true,
        'pendingOverflowCount': 0,
        'pendingItems': <Map<String, Object?>>[],
      });
    });

    test('guards zero-item checklist against division by zero', () async {
      final repo = _FakeChecklistRepo(const []);
      final builder = FirstHomeChecklistSnapshotBuilder(
        checklistRepository: repo,
      );

      final payload = await builder.buildPayload(
        hideValues: false,
        nowUtc: nowUtc,
      );
      expect(payload, <String, Object?>{
        'totalCount': 0,
        'completedCount': 0,
        'percent': 0,
        'isCompleted': false,
        'pendingOverflowCount': 0,
        'pendingItems': <Map<String, Object?>>[],
      });
    });

    test('returns null on Err failure or thrown repository error', () async {
      final repo = _FakeChecklistRepo(const []);
      final builder = FirstHomeChecklistSnapshotBuilder(
        checklistRepository: repo,
      );

      repo.failure = const StorageFailure(detail: 'db read failed');
      expect(
        await builder.buildPayload(hideValues: false, nowUtc: nowUtc),
        isNull,
      );

      repo.failure = null;
      repo.thrownError = StateError('vault locked');
      expect(
        await builder.buildPayload(hideValues: false, nowUtc: nowUtc),
        isNull,
      );
    });
  });
}
