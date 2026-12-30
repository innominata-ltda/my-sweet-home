import 'package:my_sweet_home/core/money/money.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/expenses/domain/models/budget.dart';
import 'package:my_sweet_home/features/expenses/domain/models/category.dart';
import 'package:my_sweet_home/core/time/year_month.dart';

class MonthBudgetIncome {
  final Money baseIncome;
  final Money extraIncome;

  const MonthBudgetIncome({
    this.baseIncome = const Money(0),
    this.extraIncome = const Money(0),
  });

  Money get totalBudget => Money(baseIncome.cents + extraIncome.cents);
}

abstract interface class BudgetRepository {
  Future<Result<List<Budget>, Failure>> ofMonth(YearMonth m);
  Future<Result<Budget, Failure>> setLimit(
    YearMonth m,
    CategoryId? category,
    Money limit,
  );
  Future<Result<MonthBudgetIncome, Failure>> getIncome(YearMonth m);
  Future<Result<Budget, Failure>> saveIncome({
    required YearMonth month,
    required Money baseIncome,
    required Money extraIncome,
  });
}
