import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/design_system/components/app_empty_state.dart';
import 'package:my_sweet_home/features/mascot/presentation/widgets/mascot_widget.dart';

void main() {
  test('AppEmptyState.mascot defaults animateMascot to false', () {
    const widget = AppEmptyState.mascot(title: 'Empty');
    expect(widget.animateMascot, isFalse);
  });

  testWidgets('AppEmptyState.mascot renders MascotWidget with expression', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AppEmptyState.mascot(
            title: 'Empty',
            mascotExpression: MascotExpression.waving,
          ),
        ),
      ),
    );

    final mascot = tester.widget<MascotWidget>(find.byType(MascotWidget));
    expect(mascot.expression, MascotExpression.waving);
    expect(mascot.animateIdle, isFalse);
  });
}
