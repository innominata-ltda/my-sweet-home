import 'package:my_sweet_home/core/money/money.dart';
import 'package:my_sweet_home/features/expenses/domain/models/category.dart';
import 'package:my_sweet_home/core/time/year_month.dart';

class Budget {
  final String id;
  final YearMonth month;
  final CategoryId? category;
  final Money limit;

  const Budget({
    required this.id,
    required this.month,
    this.category,
    required this.limit,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Budget &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          month == other.month &&
          category == other.category &&
          limit == other.limit;

  @override
  int get hashCode => Object.hash(id, month, category, limit);
}
