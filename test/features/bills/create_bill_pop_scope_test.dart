import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/features/bills/presentation/create_bill_dialog.dart';

void main() {
  Widget buildApp() => MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Builder(
      builder: (context) => Scaffold(
        body: TextButton(
          onPressed: () {
            showDialog<void>(
              context: context,
              builder: (_) => CreateBillDialog(onSave: (_, _, _, _, [_]) {}),
            );
          },
          child: const Text('Open'),
        ),
      ),
    ),
  );

  testWidgets('untouched CreateBillDialog allows immediate pop', (
    tester,
  ) async {
    await tester.pumpWidget(buildApp());
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    final scope = tester.widget<PopScope<Object?>>(
      find.byKey(const Key('create_bill_pop_scope')),
    );
    expect(scope.canPop, isTrue);
  });

  testWidgets('dirty CreateBillDialog blocks pop and prompts to discard', (
    tester,
  ) async {
    await tester.pumpWidget(buildApp());
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).first, 'Internet');
    await tester.pump();

    final scope = tester.widget<PopScope<Object?>>(
      find.byKey(const Key('create_bill_pop_scope')),
    );
    expect(scope.canPop, isFalse);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();

    expect(find.byType(CreateBillDialog), findsNothing);
  });
}
