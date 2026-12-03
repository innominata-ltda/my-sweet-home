import 'package:my_sweet_home/core/home_widgets/home_widget_snapshot.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_sync_coordinator.dart';
import 'package:my_sweet_home/core/quantity/quantity.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/extras/domain/stock_item.dart';
import 'package:my_sweet_home/features/extras/domain/stock_repository.dart';
import 'package:my_sweet_home/features/products/domain/matcher.dart';
import 'package:my_sweet_home/features/products/domain/product_repository.dart';

typedef _AlertEntry = ({
  StockItem item,
  String name,
  String severity,
  int normalizedQty,
});

/// Builds the JSON payload for the Household Stock Alert home screen widget.
class StockAlertSnapshotBuilder implements HomeWidgetSnapshotBuilder {
  /// Creates a builder backed by [stockRepository] and [productRepository].
  const StockAlertSnapshotBuilder({
    required this.stockRepository,
    required this.productRepository,
  });

  /// Maximum number of alerted items included in the widget payload.
  static const int maxVisibleItems = 20;

  /// Repository queried for household stock entries and low-stock thresholds.
  final StockRepository stockRepository;

  /// Repository queried to resolve product IDs to canonical display names.
  final ProductRepository productRepository;

  @override
  HomeWidgetKind get kind => HomeWidgetKind.stockAlert;

  @override
  Future<Map<String, Object?>?> buildPayload({
    required bool hideValues,
    required DateTime nowUtc,
  }) async {
    final List<StockItem> stockItems;
    try {
      switch (await stockRepository.getStockItems()) {
        case Ok(:final value):
          stockItems = value;
        case Err():
          return null;
      }
    } on Object {
      return null;
    }

    final classified = <({StockItem item, String severity})>[];
    for (final item in stockItems) {
      final severity = _classifySeverity(item);
      if (severity != null) classified.add((item: item, severity: severity));
    }
    if (classified.isEmpty) {
      return <String, Object?>{
        'totalAlerts': 0,
        'overflowCount': 0,
        'items': const <Map<String, Object?>>[],
      };
    }

    final names = await _loadProductNames();
    final alerted =
        classified
            .map((e) {
              final raw = names[e.item.productId]?.trim();
              final name = (raw != null && raw.isNotEmpty)
                  ? raw
                  : e.item.productId;
              return (
                item: e.item,
                name: name,
                severity: e.severity,
                normalizedQty: _normalizedQuantity(e.item.quantity),
              );
            })
            .toList(growable: false)
          ..sort(_compareAlerts);

    final visible = alerted
        .take(maxVisibleItems)
        .map(
          (e) => <String, Object?>{
            'id': e.item.id,
            'name': e.name,
            'quantityText': _formatQuantity(e.item.quantity),
            'severity': e.severity,
          },
        )
        .toList(growable: false);
    final overflow = alerted.length > maxVisibleItems
        ? alerted.length - maxVisibleItems
        : 0;

    return <String, Object?>{
      'totalAlerts': alerted.length,
      'overflowCount': overflow,
      'items': visible,
    };
  }

  Future<Map<String, String>> _loadProductNames() async {
    final Result<ProductIndex, Failure> result;
    try {
      result = await productRepository.buildIndex();
    } on Object {
      return const <String, String>{};
    }
    return switch (result) {
      Ok(:final value) => <String, String>{
        for (final p in value.products) p.id: p.canonicalName,
      },
      Err() => const <String, String>{},
    };
  }

  static String? _classifySeverity(StockItem item) {
    final q = item.quantity;
    if (q.valueMilli <= 0) return 'critical';
    final th = item.lowStockThreshold;
    if (th == null) return null;
    final isLow = q.unit.dimension == th.unit.dimension
        ? _normalizedQuantity(q) <= _normalizedQuantity(th)
        : q.valueMilli <= th.valueMilli;
    return isLow ? 'warning' : null;
  }

  static int _normalizedQuantity(Quantity q) =>
      q.valueMilli * q.unit.milliPerUnit;

  static int _compareAlerts(_AlertEntry a, _AlertEntry b) {
    final rankA = a.severity == 'critical' ? 0 : 1;
    final rankB = b.severity == 'critical' ? 0 : 1;
    if (rankA != rankB) return rankA.compareTo(rankB);
    final byQty = a.normalizedQty.compareTo(b.normalizedQty);
    if (byQty != 0) return byQty;
    final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
    if (byName != 0) return byName;
    return a.item.id.compareTo(b.item.id);
  }

  static String _formatQuantity(Quantity quantity) {
    final valueMilli = quantity.valueMilli;
    final unitName = quantity.unit.name;
    if (valueMilli % 1000 == 0) return '${valueMilli ~/ 1000} $unitName';
    final formatted = quantity.displayValue
        .toStringAsFixed(3)
        .replaceFirst(RegExp(r'\.?0+$'), '');
    return '$formatted $unitName';
  }
}
