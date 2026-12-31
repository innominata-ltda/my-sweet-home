import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/core/money/money.dart';
import 'package:my_sweet_home/core/quantity/quantity.dart';
import 'package:my_sweet_home/features/prices/domain/price_point/price_point.dart';
import 'package:my_sweet_home/features/prices/domain/price_point/price_stats.dart';
import 'package:my_sweet_home/features/prices/domain/store/store.dart';
import 'package:my_sweet_home/features/prices/presentation/widgets/price_chart_widget.dart';

Widget _wrap(Widget child) => MaterialApp(
  locale: const Locale('pt'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

void main() {
  final store = Store(
    id: 's1',
    name: 'Market',
    createdAt: DateTime(2026, 1, 1),
    updatedAt: DateTime(2026, 1, 1),
  );
  const stats = PriceStats(
    averagePrice: Money(500),
    observationsCount: 1,
    windowDays: 30,
  );

  testWidgets(
    'renders single-point chart with non-collapsed X bounds and dots',
    (tester) async {
      final point = PricePoint(
        id: 'p1',
        productId: 'prod-1',
        storeId: 's1',
        date: DateTime(2026, 9, 10),
        normalizedPrice: const Money(500),
        unit: Unit.kg,
        source: PricePointSource.purchase,
      );

      await tester.pumpWidget(
        _wrap(
          PriceChartWidget(
            history: [point],
            stats: stats,
            stores: {'s1': store},
          ),
        ),
      );

      final chart = tester.widget<LineChart>(find.byType(LineChart));
      expect(chart.data.maxX, greaterThan(chart.data.minX));
      expect(chart.data.lineBarsData.single.dotData.show, isTrue);
    },
  );

  testWidgets('renders identical-timestamp series with expanded X bounds', (
    tester,
  ) async {
    final date = DateTime(2026, 9, 10, 12);
    final points = [
      PricePoint(
        id: 'p1',
        productId: 'prod-1',
        storeId: 's1',
        date: date,
        normalizedPrice: const Money(500),
        unit: Unit.kg,
        source: PricePointSource.purchase,
      ),
      PricePoint(
        id: 'p2',
        productId: 'prod-1',
        storeId: 's1',
        date: date,
        normalizedPrice: const Money(600),
        unit: Unit.kg,
        source: PricePointSource.purchase,
      ),
    ];

    await tester.pumpWidget(
      _wrap(
        PriceChartWidget(history: points, stats: stats, stores: {'s1': store}),
      ),
    );

    final chart = tester.widget<LineChart>(find.byType(LineChart));
    expect(chart.data.maxX, greaterThan(chart.data.minX));
    expect(chart.data.lineBarsData.single.dotData.show, isTrue);
  });
}
