import 'package:my_sweet_home/core/money/money.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/expenses/domain/models/budget.dart';
import 'package:my_sweet_home/features/expenses/domain/models/category.dart';
import 'package:my_sweet_home/core/time/year_month.dart';
import 'package:my_sweet_home/features/expenses/domain/repositories/budget_repository.dart';

class FakeBudgetRepository implements BudgetRepository {
  final Map<String, Budget> _data = {};
  int _nextId = 1;

  @override
  Future<Result<List<Budget>, Failure>> ofMonth(YearMonth m) async {
    final budgets = _data.values.where((b) => b.month.iso == m.iso).toList();
    return Ok(budgets);
  }

  @override
  Future<Result<Budget, Failure>> setLimit(
    YearMonth m,
    CategoryId? category,
    Money limit,
  ) async {
    final existing = _data.values.where((b) {
      return b.month.iso == m.iso && b.category?.value == category?.value;
    }).firstOrNull;

    if (existing != null) {
      final updated = Budget(
        id: existing.id,
        month: m,
        category: category,
        limit: limit,
      );
      _data[existing.id] = updated;
      return Ok(updated);
    } else {
      final id = 'fake_bg_${_nextId++}';
      final newBudget = Budget(
        id: id,
        month: m,
        category: category,
        limit: limit,
      );
      _data[id] = newBudget;
      return Ok(newBudget);
    }
  }

  final Map<String, MonthBudgetIncome> _incomes = {};

  @override
  Future<Result<MonthBudgetIncome, Failure>> getIncome(YearMonth m) async {
    return Ok(_incomes[m.iso] ?? const MonthBudgetIncome());
  }

  @override
  Future<Result<Budget, Failure>> saveIncome({
    required YearMonth month,
    required Money baseIncome,
    required Money extraIncome,
  }) async {
    _incomes[month.iso] = MonthBudgetIncome(
      baseIncome: baseIncome,
      extraIncome: extraIncome,
    );
    return setLimit(month, null, Money(baseIncome.cents + extraIncome.cents));
  }

  void seed(Budget budget) {
    _data[budget.id] = budget;
  }
}
