import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/home_widgets/home_widget_reactive_sync.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_snapshot.dart';
import 'package:my_sweet_home/design_system/components/app_masked_money.dart';

void main() {
  test('AppMaskedMoney masks text and semantics when hideValues is true', () {
    expect(
      AppMaskedMoney.format('R\$ 1.250,00', hideValues: true),
      AppMaskedMoney.maskedValue,
    );
    expect(
      AppMaskedMoney.format('R\$ 1.250,00', hideValues: false),
      'R\$ 1.250,00',
    );
    expect(
      AppMaskedMoney.semanticLabel('R\$ 1.250,00', hideValues: true),
      AppMaskedMoney.hiddenSemanticValue,
    );
    expect(
      AppMaskedMoney.semanticLabel('R\$ 1.250,00', hideValues: false),
      'R\$ 1.250,00',
    );
  });

  test('HomeWidgetReactiveSync refreshes financial widgets on settings', () {
    final kinds = HomeWidgetReactiveSync.tableToWidgetKinds['settings'];
    expect(
      kinds,
      containsAll(<HomeWidgetKind>{
        HomeWidgetKind.monthBalance,
        HomeWidgetKind.dueBills,
        HomeWidgetKind.shoppingList,
        HomeWidgetKind.mascotMomo,
        HomeWidgetKind.economyGoal,
      }),
    );
  });
}
