/// Composition-root re-exports of canonical cross-feature repository and port
/// providers so feature `presentation/` layers do not import sibling `data/`
/// directories directly.
library;

export 'package:my_sweet_home/features/expenses/data/expense_providers.dart'
    show monthSummaryRepositoryProvider;
export 'package:my_sweet_home/features/prices/data/prices_repository_provider.dart'
    show pricePointRepositoryProvider;
export 'package:my_sweet_home/features/products/data/product_repository_provider.dart'
    show productRepositoryProvider;
export 'package:my_sweet_home/features/shopping/data/shopping_repository_provider.dart'
    show shoppingListRepositoryProvider;
export 'package:my_sweet_home/features/task_presets/data/task_preset_providers.dart'
    show taskFromPresetPortProvider;
