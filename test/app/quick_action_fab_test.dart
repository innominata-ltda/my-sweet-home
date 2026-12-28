import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/widgets/quick_action_fab.dart';
import 'package:my_sweet_home/design_system/icons/app_icons.dart';

void main() {
  testWidgets('QuickActionFab expands, invokes action, and closes', (
    tester,
  ) async {
    bool isOpen = false;
    bool closed = false;
    final tapped = <String>[];

    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) {
            return Scaffold(
              body: const SizedBox.expand(),
              floatingActionButton: QuickActionFab(
                isOpen: isOpen,
                disableAnimations: true,
                tooltip: 'Quick actions',
                closeTooltip: 'Close',
                onToggle: () => setState(() => isOpen = !isOpen),
                onClose: () {
                  closed = true;
                  setState(() => isOpen = false);
                },
                actions: [
                  QuickActionItem(
                    itemKey: const Key('qa_expense'),
                    icon: AppIcons.expense,
                    label: 'New expense',
                    onPressed: () => tapped.add('expense'),
                  ),
                  QuickActionItem(
                    itemKey: const Key('qa_list'),
                    icon: AppIcons.shopping,
                    label: 'Shopping list',
                    onPressed: () => tapped.add('list'),
                  ),
                  QuickActionItem(
                    itemKey: const Key('qa_task'),
                    icon: AppIcons.task,
                    label: 'New task',
                    onPressed: () => tapped.add('task'),
                  ),
                  QuickActionItem(
                    itemKey: const Key('qa_ocr'),
                    icon: AppIcons.camera,
                    label: 'Scan receipt',
                    onPressed: () => tapped.add('ocr'),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );

    expect(find.byKey(const Key('qa_expense')), findsNothing);
    await tester.tap(find.byKey(const Key('home_quick_action_fab')));
    await tester.pump();
    expect(find.byKey(const Key('qa_expense')), findsOneWidget);
    expect(find.byKey(const Key('qa_list')), findsOneWidget);
    expect(find.byKey(const Key('qa_task')), findsOneWidget);
    expect(find.byKey(const Key('qa_ocr')), findsOneWidget);

    await tester.tap(find.byKey(const Key('qa_expense')));
    await tester.pump();
    expect(closed, isTrue);
    expect(tapped, ['expense']);
    expect(isOpen, isFalse);
  });

  testWidgets('QuickActionFab animates rotation when effects are enabled', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          floatingActionButton: QuickActionFab(
            isOpen: true,
            disableAnimations: false,
            tooltip: 'Open',
            closeTooltip: 'Close',
            onToggle: () {},
            onClose: () {},
            actions: const [],
          ),
        ),
      ),
    );
    final rotation = tester.widget<AnimatedRotation>(
      find.byType(AnimatedRotation),
    );
    expect(rotation.duration, const Duration(milliseconds: 180));
  });
}
