// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'My Sweet Home';

  @override
  String get productsTitle => 'Products';

  @override
  String get expensesTitle => 'Expenses';

  @override
  String get budgetTitle => 'Budget';

  @override
  String get billsTitle => 'Bills';

  @override
  String get tasksTitle => 'Tasks';

  @override
  String get calendarTitle => 'Calendar';

  @override
  String get recipesTitle => 'Recipes';

  @override
  String get expenseQuickAddTitle => 'New Expense';

  @override
  String get expenseQuickAddSave => 'Save';

  @override
  String expenseQuickAddError(Object error) {
    return 'Error: $error';
  }

  @override
  String get recipeDraftNewTitle => 'New Recipe';

  @override
  String get recipeDraftTitleLabel => 'Title';

  @override
  String get recipeDraftPrepLabel => 'Instructions';

  @override
  String get recipeDraftTimeLabel => 'Time (min)';

  @override
  String get recipeDraftServingsLabel => 'Servings';

  @override
  String get recipeDraftIngredientsLabel => 'Ingredients';

  @override
  String get recipeDraftNewIngredientButton => 'Add Ingredient';

  @override
  String get recipeDraftFavoriteLabel => 'Favorite';

  @override
  String get recipeDraftTagsLabel => 'Tags';

  @override
  String get recipeDraftAddTagButton => 'Add Tag';

  @override
  String get recipeDraftNewTagPlaceholder => 'New tag';

  @override
  String get recipeDraftNewIngredientPlaceholder => 'New Ingredient';

  @override
  String get recipePreparationTitle => 'Instructions';

  @override
  String get recipePreparationBody => 'Recipe Preparation';

  @override
  String get recipeListEmpty =>
      'No recipes yet. Start with the one you make most.';

  @override
  String get recipeListCreate => 'Create recipe';

  @override
  String get recipeListError => 'Failed to load recipes';

  @override
  String get recipeListRetry => 'Try again';

  @override
  String get recipeDetailError => 'Failed to load recipe';

  @override
  String get recipeDetailRetry => 'Try again';

  @override
  String get recipeDetailNoCost => 'Cost unavailable';

  @override
  String get recipeDetailCostExplain =>
      'Missing prices for too many ingredients.';

  @override
  String get recipeDetailRegisterPrices => 'Register prices';

  @override
  String recipeDetailEstimatedCost(String amount) {
    return 'Estimated cost: $amount';
  }

  @override
  String recipeDetailCostMissing(int count) {
    return '$count ingredient(s) without price';
  }

  @override
  String get recipeDetailTitle => 'Recipe Card';

  @override
  String get recipeListSearchHint => 'Search recipes';

  @override
  String get recipeListFavoriteFilter => 'Favorites';

  @override
  String get recipeDetailIngredients => 'Ingredients';

  @override
  String get recipeDetailPreparation => 'Instructions';

  @override
  String recipeDetailTime(int time) {
    return '$time min';
  }

  @override
  String recipeDetailServings(int servings) {
    return '$servings servings';
  }

  @override
  String get taskQuickAddTitle => 'New Task';

  @override
  String get taskQuickAddSave => 'Save';

  @override
  String taskQuickAddError(Object error) {
    return 'Error: $error';
  }

  @override
  String get taskQuickAddPlaceholder => 'Task title';

  @override
  String get billsEmpty =>
      'Add your recurring bills and never pay a late fee again.';

  @override
  String get billsCreate => 'Add bill';

  @override
  String get billsAllPaid => 'Nothing to pay this month';

  @override
  String get billsError => 'Failed to load';

  @override
  String get billsRetry => 'Try again';

  @override
  String get billsNotificationWarning => 'Notifications aren\'t arriving?';

  @override
  String get billsNotificationWarningExplanation =>
      'Your phone may be blocking My Sweet Home alerts to save battery. You can turn off battery optimization in your device settings to make sure you\'re reminded on the due date. Even if a notification fails, due dates remain visible here on the bills screen.';

  @override
  String get billsNotificationAllow => 'Fix';

  @override
  String get billsBatteryOptimizationDialogTitle => 'Important notices';

  @override
  String get billsStatusOverdue => 'Overdue';

  @override
  String get billsStatusPaid => 'Paid';

  @override
  String get billsStatusPending => 'Pending';

  @override
  String billsMarkAsPaid(String billName) {
    return 'Mark $billName as paid';
  }

  @override
  String get productSearchHint => 'Search products';

  @override
  String get productEmptyState => 'No products found.';

  @override
  String get productNew => 'New Product';

  @override
  String get productName => 'Name';

  @override
  String get productCategory => 'Category';

  @override
  String get productUnit => 'Unit';

  @override
  String get productAliases => 'Aliases and variations';

  @override
  String get productAddAlias => 'Add alias';

  @override
  String get productAliasPlaceholder => 'New alias';

  @override
  String get productAliasesEmpty => 'No aliases registered.';

  @override
  String get productError => 'Error loading products.';

  @override
  String get productDetailError => 'Error loading details.';

  @override
  String get productRemoveAliasConfirm => 'Remove alias?';

  @override
  String productRemoveAliasA11y(String alias) {
    return 'Remove alias $alias';
  }

  @override
  String productSuggestionTitle(String productName) {
    return 'Is this the same as $productName?';
  }

  @override
  String productSuggestionYes(String alias, String productName) {
    return 'Yes, $alias is the same as $productName';
  }

  @override
  String get productSuggestionNo => 'No, they are different things';

  @override
  String get productSave => 'Save';

  @override
  String get productCancel => 'Cancel';

  @override
  String get expensesEmpty => 'No expenses this month.';

  @override
  String get expensesError => 'Error loading expense summary.';

  @override
  String get expensesRetry => 'Try again';

  @override
  String get expensesChartAltText => 'Donut chart showing budget usage.';

  @override
  String expensesTotal(String amount) {
    return 'Spent: $amount';
  }

  @override
  String expensesBudgetSet(String amount) {
    return 'Budget: $amount';
  }

  @override
  String expensesRemaining(String amount) {
    return 'Remaining: $amount';
  }

  @override
  String expensesOverBudget(String amount) {
    return 'Over budget: $amount';
  }

  @override
  String get billHistoryTitle => 'Payment history';

  @override
  String get expenseDeleted => 'Expense deleted';

  @override
  String get billHistoryEmpty => 'No payments recorded for this bill.';

  @override
  String get billHistoryError => 'Failed to load history.';

  @override
  String get billHistoryRetry => 'Try again';

  @override
  String billHistoryDueOn(String date) {
    return 'Due date: $date';
  }

  @override
  String billHistoryPaidOn(String date) {
    return 'Paid on: $date';
  }

  @override
  String get expensesEmptyCallToAction =>
      'No expenses this month. How about adding your first one?';

  @override
  String get expensesLaunchFirst => 'add expense';

  @override
  String get expensesNoBudgetInvite => 'prompt to set a budget';

  @override
  String get expensesSetBudget => 'set budget';

  @override
  String get expensesForecastNoHistory =>
      'Not enough history yet to forecast month-end.';

  @override
  String get expensesForecastExplanation =>
      'The forecast considers your current spending, pending recurring bills, and average spending from recent months.';

  @override
  String get expensesForecastTitle => 'Month-end forecast';

  @override
  String expensesForecastAmount(String amount) {
    return 'Forecast: $amount';
  }

  @override
  String expensesChartCategoryAlt(
    String category,
    String amount,
    String percent,
  ) {
    return '$category: $amount ($percent%)';
  }

  @override
  String get expensesByCategoryTitle => 'Expenses by category';

  @override
  String get billsNotificationPermissionDeniedWarning =>
      'Without permission, you won\'t be notified before the due date and may incur late fees.';

  @override
  String get billsNotificationPermissionDeniedSettings => 'Go to Settings';

  @override
  String get billsNotificationPermissionDeniedDismiss => 'Got it';

  @override
  String get shoppingListsTitle => 'Shopping lists';

  @override
  String get shoppingListEmpty => 'Empty list. Add what you need at home.';

  @override
  String get shoppingListAllDone => 'All bought 🎉';

  @override
  String get shoppingListRegisterPurchase => 'record purchase';

  @override
  String shoppingListMarkAsBought(String item) {
    return 'Mark $item as bought';
  }

  @override
  String shoppingListUnmarkAsBought(String item) {
    return 'Unmark $item as bought';
  }

  @override
  String get shoppingListAddItemLabel => 'Add item';

  @override
  String get shoppingListAddItemHint => 'e.g. 2kg of rice';

  @override
  String get shoppingListUndo => 'Undo';

  @override
  String shoppingListEstimateWithUnknowns(String total, int count) {
    return '$total + $count items without price';
  }

  @override
  String shoppingListEstimateWithOneUnknown(String total) {
    return '$total + 1 item without price';
  }

  @override
  String shoppingListEstimateExact(String total) {
    return 'Estimate: $total';
  }

  @override
  String shoppingListItemQuantity(String quantity, String unit) {
    return 'Qty: $quantity $unit';
  }

  @override
  String get shoppingListError => 'Failed to load shopping list';

  @override
  String get shoppingListRetry => 'Try again';

  @override
  String get purchasesTitle => 'Purchases';

  @override
  String get purchaseNew => 'New Purchase';

  @override
  String get pricesTitle => 'Price History';

  @override
  String get pricesEmpty => 'No prices yet. Record a purchase to get started.';

  @override
  String get pricesFewData => 'too few observations to conclude';

  @override
  String get pricesLoadError => 'failed to load history';

  @override
  String get pricesRetry => 'try again';

  @override
  String get pricesRankingTitle => 'Store ranking';

  @override
  String get storeTitle => 'Store';

  @override
  String cheapestStore(String store) {
    return 'Cheapest at $store';
  }

  @override
  String get notEnoughData => 'not enough data';

  @override
  String priceAverage(String amount) {
    return 'Usually costs $amount';
  }

  @override
  String priceAverageObservations(int count) {
    return 'based on $count observations';
  }

  @override
  String get priceVariationAlert => 'Price variation alert';

  @override
  String priceVariationUp(String percent) {
    return 'Up $percent% above the 30-day average';
  }

  @override
  String priceVariationDown(String percent) {
    return 'Down $percent% below the 30-day average';
  }

  @override
  String purchaseTotalMismatch(String amount) {
    return 'Difference of $amount. The system does not adjust automatically.';
  }

  @override
  String get purchaseInvalidCnpj => 'Invalid CNPJ. Enter a valid CNPJ.';

  @override
  String purchaseChartA11y(
    String amount,
    String minAmount,
    String store,
    String date,
  ) {
    return '$amount on average in the last 30 days, lowest price $minAmount at $store on $date';
  }

  @override
  String get ocrTitle => 'Receipt Scanner';

  @override
  String get ocrCameraPermissionDenied => 'Camera permission denied';

  @override
  String get ocrCameraPermissionSettings => 'Go to Settings';

  @override
  String get ocrFlashOn => 'Turn flash on';

  @override
  String get ocrFlashOff => 'Turn flash off';

  @override
  String get ocrReviewTitle => 'Review';

  @override
  String get ocrReviewSave => 'Save';

  @override
  String get ocrReviewAdd => 'Add';

  @override
  String get ocrReviewDelete => 'Delete';

  @override
  String get ocrTotalMismatch => 'Sum of items differs from total';

  @override
  String get ocrItemLowConfidence => 'Check this item';

  @override
  String get ocrGalleryOption => 'Gallery';

  @override
  String get purchaseDate => 'Purchase Date';

  @override
  String get purchaseItemsSection => 'Items';

  @override
  String get purchaseAddItem => 'Add Item';

  @override
  String get purchaseNoStores =>
      'No stores registered. (Add one on the stores screen)';

  @override
  String purchaseLoadStoresError(String error) {
    return 'Error loading stores: $error';
  }

  @override
  String get purchaseProductLabel => 'Product';

  @override
  String get purchaseLoadProductsError => 'Error loading products';

  @override
  String get purchaseQuantityLabel => 'Quantity';

  @override
  String get purchaseTotalPriceLabel => 'Total Price';

  @override
  String get purchaseDiscountLabel => 'Total Discount';

  @override
  String get purchaseDeclaredTotalLabel => 'Declared Total (Receipt)';

  @override
  String purchaseItemsSum(String amount) {
    return 'Items Sum: $amount';
  }

  @override
  String get purchaseFormError => 'Fill in all fields correctly';

  @override
  String get priceTrendUp => 'Price increase in the period';

  @override
  String get priceTrendDown => 'Price decrease in the period';

  @override
  String get priceHistoryTitle => 'Price history';

  @override
  String get checklistTitle => 'Home checklist';

  @override
  String get checklistEmpty => 'No items in checklist.';

  @override
  String get checklistCategoryAll => 'All rooms';

  @override
  String get checklistSendToShoppingList => 'Send to shopping list';

  @override
  String get stockTitle => 'Home stock';

  @override
  String get stockEmpty => 'No products in stock.';

  @override
  String get stockLowAlert => 'Running low';

  @override
  String get stockUnitUn => 'un';

  @override
  String get stockUnitPack => 'pk';

  @override
  String get stockDecreaseTooltip => 'Decrease quantity';

  @override
  String get stockIncreaseTooltip => 'Increase quantity';

  @override
  String get stockAddToListTooltip => 'Add to shopping list';

  @override
  String get stockDefaultShoppingList => 'Shopping list';

  @override
  String stockAddedToList(String product, String list) {
    return '$product added to $list.';
  }

  @override
  String get stockSaveError => 'Could not update stock item.';

  @override
  String get stockAddToListError => 'Could not add item to shopping list.';

  @override
  String get stockEstimateNotice => 'Consumption estimate';

  @override
  String get searchGlobalTitle => 'Search';

  @override
  String get searchGlobalHint => 'Search across the app...';

  @override
  String get searchGlobalNoResults => 'No results found.';

  @override
  String get economyTitle => 'Economy Mode';

  @override
  String get economyMetaTitle => 'Savings goal';

  @override
  String get economyProgressLabel => 'Goal progress';

  @override
  String get widgetsTitle => 'Widgets';

  @override
  String get backupTitle => 'Backup & Export';

  @override
  String get backupExportSection => 'Export Data';

  @override
  String get backupImportSection => 'Import Data';

  @override
  String get backupClearAllSection => 'Clear All';

  @override
  String get backupCloudSection => 'Cloud Backup';

  @override
  String get mascotDefaultName => 'Momo';

  @override
  String get mascotCustomizeTitle => 'Customize Mascot';

  @override
  String get mascotCustomizeSave => 'Save and apply';

  @override
  String get mascotCustomizeCancel => 'Cancel';

  @override
  String get mascotCustomizeRetry => 'Try again';

  @override
  String get mascotCustomizeNameLabel => 'Mascot name';

  @override
  String get mascotCustomizeNameHint => 'e.g. Momo';

  @override
  String get mascotCustomizePreview => 'Preview';

  @override
  String get mascotCustomizeAnimalSection => 'Animal';

  @override
  String get mascotCustomizePaletteSection => 'Color palette';

  @override
  String get mascotCustomizeAccessorySection => 'Accessory';

  @override
  String get mascotAnimalCat => 'Cat';

  @override
  String get mascotAnimalDog => 'Dog';

  @override
  String get mascotAnimalBunny => 'Bunny';

  @override
  String get mascotPaletteRose => 'Rose';

  @override
  String get mascotPaletteLavender => 'Lavender';

  @override
  String get mascotPaletteMint => 'Mint';

  @override
  String get mascotAccessoryNone => 'None';

  @override
  String get mascotAccessoryBow => 'Bow';

  @override
  String get mascotAccessoryCollar => 'Collar';

  @override
  String get mascotAccessoryScarf => 'Scarf';

  @override
  String get mascotSaveSuccess => 'Customization saved with care!';

  @override
  String get mascotSaveError => 'Error saving customization. Try again.';

  @override
  String get settingsMascotOption => 'Customize Momo';

  @override
  String get settingsMascotSubtitle =>
      'Choose your companion\'s animal, colors, and accessories';

  @override
  String get settingsTutorialOption => 'View tutorial with Momo';

  @override
  String get settingsTutorialSubtitle =>
      'Review how the app works with the mascot';

  @override
  String get onboardingSkip => 'Skip intro';

  @override
  String get onboardingNext => 'Next';

  @override
  String get onboardingStart => 'Get started';

  @override
  String get onboardingStep1Title => 'Hi! I\'m Momo 💕';

  @override
  String get onboardingStep1Description =>
      'I\'m here to help take care of your cozy home and make everything lighter!';

  @override
  String get onboardingStep2Title => 'Here we look after your money together';

  @override
  String get onboardingStep2Description =>
      'Track your expenses, log purchases, and keep your budget on track without end-of-month surprises.';

  @override
  String get onboardingStep3Title => 'And your shopping too!';

  @override
  String get onboardingStep3Description =>
      'Build your grocery list at the store and scan receipts in the blink of an eye.';

  @override
  String get onboardingStep4Title => 'Don\'t forget your daily chores';

  @override
  String get onboardingStep4Description =>
      'Organize cleaning tasks, home care, and routines to keep your place welcoming.';

  @override
  String get onboardingStep5Title =>
      'I\'ll remind you when something needs attention';

  @override
  String get onboardingStep5Description =>
      'Stay calm with upcoming bill reminders so you never pay interest or late fees again.';

  @override
  String get onboardingStep6Title => 'You can customize my look anytime!';

  @override
  String get onboardingStep6Description =>
      'You can switch my animal, add accessories, and pick the colors that match you best.';

  @override
  String get onboardingCustomizePrompt => 'Want to customize my look now?';

  @override
  String get onboardingCustomizeButton => 'Customize now';

  @override
  String get dashboardMonthBalanceTitle => 'Your money this month';

  @override
  String get dashboardDueBillsTitle => 'Bills that need attention';

  @override
  String get dashboardTodayTasksTitle => 'Today\'s tasks';

  @override
  String get momoGreeting => 'Hi! I\'m Momo 💕';

  @override
  String get momoShoppingAllBought =>
      'All bought! Want me to log this purchase?';

  @override
  String get momoDayOff => 'Today can be a day off ☕';

  @override
  String get momoEmptyExpenses => 'Momo is thinking — no expenses recorded yet';

  @override
  String get momoEmptyShoppingList =>
      'Momo is ready to shop — no list created yet';

  @override
  String get momoEmptyShoppingListCompleted =>
      'Momo is happy because you completed the list';

  @override
  String get momoEmptyTasks => 'Momo is relaxed — no tasks for today';

  @override
  String get celebrationShoppingCompletedTitle => 'Congratulations!';

  @override
  String get celebrationShoppingCompletedMessage =>
      'All bought! Your list is complete 💕';

  @override
  String get celebrationTasksCompletedTitle => 'All done!';

  @override
  String get celebrationTasksCompletedMessage =>
      'You finished all of today\'s tasks! Get plenty of rest 💕';

  @override
  String get mascotSemanticsNeutral => 'Momo is here with you';

  @override
  String get mascotSemanticsHappy => 'Momo is happy';

  @override
  String get mascotSemanticsWorried => 'Momo is worried about the bills';

  @override
  String get mascotSemanticsSleepy => 'Momo is sleepy';

  @override
  String get mascotSemanticsPointing => 'Momo is pointing out an important tip';

  @override
  String get mascotSemanticsWaving => 'Momo is waving warmly at you';

  @override
  String get mascotSemanticsThinking => 'Momo is thinking';

  @override
  String get mascotSemanticsRelaxed => 'Momo is relaxed and calm';

  @override
  String get mascotSemanticsShopping => 'Momo is ready for shopping';

  @override
  String get mascotSemanticsBudget =>
      'Momo is keeping an eye on this month\'s budget';

  @override
  String get mascotSemanticsPlaceholder => 'Momo mascot illustration';

  @override
  String get taskPresetsTitle => 'Home suggestions';

  @override
  String get taskPresetsSubtitle =>
      'Common task ideas with recommended frequencies';

  @override
  String get taskPresetsSearchHint => 'Search suggestions...';

  @override
  String taskPresetsEmptySearch(String query) {
    return 'No suggestions found for \"$query\"';
  }

  @override
  String get taskPresetsCustomTaskCta => 'Create custom task';

  @override
  String get taskPresetsAreaKitchen => 'Kitchen';

  @override
  String get taskPresetsAreaBathroom => 'Bathroom';

  @override
  String get taskPresetsAreaBedroom => 'Bedroom';

  @override
  String get taskPresetsAreaLaundry => 'Laundry';

  @override
  String get taskPresetsAreaGeneralCleaning => 'General cleaning';

  @override
  String get taskPresetsAreaShopping => 'Shopping';

  @override
  String get taskPresetsAlreadyInRoutine => 'Already in your routine';

  @override
  String get taskPresetsDuplicateTitle => 'Task already in routine';

  @override
  String get taskPresetsDuplicateMessage =>
      'You already have an active task for this preset. Do you want to add another one anyway?';

  @override
  String get taskPresetsDuplicateConfirm => 'Add anyway';

  @override
  String get taskPresetsDuplicateCancel => 'Cancel';

  @override
  String taskPresetsAddSelected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Add $count tasks',
      one: 'Add 1 task',
    );
    return '$_temp0';
  }

  @override
  String taskPresetsSelectedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count selected',
      one: '1 selected',
    );
    return '$_temp0';
  }

  @override
  String get taskPresetsBatchTitle => 'Start dates';

  @override
  String get taskPresetsBatchConfirm => 'Confirm routine';

  @override
  String get taskPresetsBatchUndo => 'Undo';

  @override
  String taskPresetsBatchSuccess(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tasks added!',
      one: '1 task added!',
    );
    return '$_temp0';
  }

  @override
  String taskPresetsBatchStartDateLabel(String task) {
    return 'Start of $task';
  }

  @override
  String get taskPresetsEmptyStatePrompt =>
      'How about seeing suggestions for your home routine?';

  @override
  String get taskPresetsEmptyStateButton => 'See home suggestions';

  @override
  String get onboardingRoutineTitle => 'Build your home routine';

  @override
  String get onboardingRoutineDescription =>
      'Pick common tasks to start your routine effortlessly. You can change everything later!';

  @override
  String get onboardingRoutineSkip => 'Skip this step';

  @override
  String get householdTitle => 'Shared home';

  @override
  String get householdSubtitle => 'Sync tasks and finances over local network';

  @override
  String get householdEmptyTitle => 'Share your home';

  @override
  String get householdEmptyDescription =>
      'Sync with the people you live with—no middlemen, no account needed, and end-to-end encrypted on your local network.';

  @override
  String get householdCreateButton => 'Create home';

  @override
  String get householdJoinButton => 'Join a home';

  @override
  String get householdSyncNowButton => 'Sync now';

  @override
  String get householdGenerateBundleButton => 'Generate bundle';

  @override
  String get householdInviteButton => 'Invite device';

  @override
  String get householdOnlyThisDevice => 'Changes only on this device';

  @override
  String get householdAllSynced => 'All synced';

  @override
  String get householdSyncing => 'Syncing...';

  @override
  String householdLastSync(String time) {
    return 'Last sync: $time';
  }

  @override
  String get householdMembersTitle => 'Devices in home';

  @override
  String get householdAreasTitle => 'Shared areas';

  @override
  String get householdAreaHome => 'Home (Tasks, Stock, Recipes)';

  @override
  String get householdAreaFinance => 'Finances (Expenses, Bills, Prices)';

  @override
  String get householdAreaShopping => 'Shopping';

  @override
  String get householdAreaChecklist => 'Checklist';

  @override
  String get householdAreaTasks => 'Tasks';

  @override
  String get householdAreaRecipes => 'Recipes';

  @override
  String get householdAreaStock => 'Stock';

  @override
  String get householdAreaBills => 'Bills';

  @override
  String get householdAreaExpenses => 'Expenses & Budgets';

  @override
  String get householdAreasCatalogNote =>
      'Catalog metadata (products, aliases, stores, categories) syncs automatically while any domain is enabled.';

  @override
  String get householdPairingTitle => 'Connect device';

  @override
  String get householdPairingScanPrompt =>
      'Point the camera at the QR code on the other device';

  @override
  String get householdPairingShowPrompt =>
      'Show this QR code on the device you want to connect';

  @override
  String householdPairingCodeLabel(String code) {
    return 'Confirmation code: $code';
  }

  @override
  String get householdLeaveButton => 'Leave home';

  @override
  String get householdLeaveKeepData => 'Keep a local copy';

  @override
  String get householdLeaveWipeData => 'Delete shared data';

  @override
  String get householdRemoveMemberTitle => 'Remove device';

  @override
  String get householdRemoveMemberConfirm => 'Remove';

  @override
  String get householdRemoveMemberWarning =>
      'The removed device will lose access and future changes will no longer sync with it.';

  @override
  String get householdErrorIncompatibleProtocol =>
      'Device uses an incompatible sync protocol version.';

  @override
  String get householdErrorInviteExpired =>
      'The invite has expired. Generate a new invite to pair.';

  @override
  String get householdErrorNoNetwork =>
      'No device found on the local network. Check that both are on the same Wi-Fi.';

  @override
  String get customizeDashboardTitle => 'Customize home';

  @override
  String get customizeDashboardAction => 'Customize home';

  @override
  String get customizeDashboardAddCards => 'Add to dashboard';

  @override
  String get customizeDashboardEmptyTitle => 'No visible items on dashboard';

  @override
  String get customizeDashboardEmptyAction => 'Add items to dashboard';

  @override
  String get customizeDashboardRestoreDefault => 'Restore default';

  @override
  String get customizeDashboardMoveUp => 'Move up';

  @override
  String get customizeDashboardMoveDown => 'Move down';

  @override
  String get customizeDashboardHide => 'Hide';

  @override
  String get customizeDashboardAdd => 'Add';

  @override
  String get dashboardCardMascotGreeting => 'Momo\'s Greeting';

  @override
  String get dashboardCardMonthBalance => 'Month Balance';

  @override
  String get dashboardCardDueBills => 'Due Bills';

  @override
  String get dashboardCardTodayTasks => 'Today\'s Tasks';

  @override
  String get dashboardCardShoppingList => 'Shopping List';

  @override
  String get dashboardCardStockAlert => 'Home Stock';

  @override
  String get dashboardCardFirstHomeChecklist => 'First Home Checklist';

  @override
  String get dashboardCardEconomyGoal => 'Economy Mode';

  @override
  String get dashboardCardFavoriteRecipes => 'Favorite Recipes';

  @override
  String get settingsRetentionNotificationsTitle => 'Momo\'s gentle reminders';

  @override
  String get settingsRetentionNotificationsSubtitle =>
      'Notify at spaced intervals if you go days without opening the app';

  @override
  String get retentionNotificationTitle => 'Momo missed you!';

  @override
  String retentionNotificationBody(int days) {
    return 'It\'s been $days days since we organized the house together. How about checking your tasks and bills?';
  }

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonContinue => 'Continue';

  @override
  String get commonSave => 'Save';

  @override
  String get commonDelete => 'Delete';

  @override
  String get commonRetry => 'Try again';

  @override
  String get commonClose => 'Close';

  @override
  String get commonBack => 'Back';

  @override
  String get commonDone => 'Done';

  @override
  String get commonConfirm => 'Confirm';

  @override
  String get navHome => 'Home';

  @override
  String get navShopping => 'Shopping';

  @override
  String get navTasks => 'Tasks';

  @override
  String get navBills => 'Bills';

  @override
  String get navExpenses => 'Expenses';

  @override
  String get navScanReceipt => 'Scan Receipt';

  @override
  String get quickActionOpen => 'Quick actions';

  @override
  String get quickActionClose => 'Close quick actions';

  @override
  String get quickActionNewExpense => 'New expense';

  @override
  String get quickActionShoppingList => 'Shopping list';

  @override
  String get quickActionNewTask => 'New task';

  @override
  String get pageNotFound => 'Page not found';

  @override
  String get dashboardSearchTooltip => 'Global search';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get dashboardEmptyDescription =>
      'Customize your home dashboard by adding the modules you want.';

  @override
  String mascotGreetingNamed(String name) {
    return 'Hi! I\'m $name 💕';
  }

  @override
  String get mascotGreetingSubtitleDefault =>
      'I\'m here to help take care of your cozy home with you!';

  @override
  String get mascotGreetingSubtitleOverBudget =>
      'Watch out for the bills this month! We\'re in this together 💕';

  @override
  String mascotGreetingUrgentBills(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count bills need your attention.',
      one: '1 bill needs your attention.',
    );
    return '$_temp0';
  }

  @override
  String mascotGreetingActionSemantics(String base, String action) {
    return '$base. $action';
  }

  @override
  String get mascotGreetingSubtitleNearBudget =>
      'Almost at the budget limit! Let\'s take care of spending gently 💕';

  @override
  String mascotGreetingSemantics(String name, String title, String subtitle) {
    return 'Mascot $name: $title. $subtitle';
  }

  @override
  String get recoveryResetConfirmTitle => 'Start from scratch?';

  @override
  String get recoveryResetConfirmBody =>
      'All existing local data will be permanently deleted.';

  @override
  String get recoveryResetFinalTitle => 'Final confirmation';

  @override
  String get recoveryResetFinalBody =>
      'This action is irreversible. Are you absolutely sure you want to delete all data and start over?';

  @override
  String get recoveryResetFinalConfirm => 'Confirm and delete';

  @override
  String get recoveryKeyUnavailableAppBar => 'Database key unavailable';

  @override
  String get recoverySecurityFailureAppBar => 'Database security failure';

  @override
  String get recoveryKeyUnavailableTitle => 'Security key unavailable';

  @override
  String get recoveryConversionFailedTitle => 'Security conversion failed';

  @override
  String get recoveryKeyUnavailableBody =>
      'Could not access the security key on this device. To protect your data, no empty database was created.\n\nYou can restore a previous backup or start from scratch.';

  @override
  String get recoveryConversionFailedBody =>
      'Converting the existing database to encrypted format failed, but your data remains intact in the original database.\n\nWe recommend exporting a backup before continuing.';

  @override
  String get recoveryImportBackup => 'Import backup';

  @override
  String get recoveryStartFromScratch => 'Start from scratch';

  @override
  String get recoveryExportBackup => 'Export backup';

  @override
  String get recoveryContinuePlaintextSemantics =>
      'Continue in original format';

  @override
  String get celebrationDefaultTitle => 'Congratulations!';

  @override
  String get celebrationDefaultMessage =>
      'You completed everything successfully! 💕';

  @override
  String get celebrationMascotSemantics =>
      'Happy Momo celebrating your achievement';

  @override
  String get mascotNameFieldSemantics => 'Field to change the mascot\'s name';

  @override
  String mascotNameBlankHelper(String name) {
    return 'If left blank, we\'ll use \"$name\" 💕';
  }

  @override
  String mascotPreviewSemantics(String name, String palette) {
    return 'Preview of mascot $name in $palette palette';
  }

  @override
  String get splashInitError => 'Oops! Something went wrong during startup.';

  @override
  String get onboardingOpenSourceBadge =>
      'Open source, ad-free, and with data saved only on your device';

  @override
  String get onboardingFirstHomeTitle => 'Setting up your new home?';

  @override
  String get onboardingFirstHomeDescription =>
      'If you just moved or are organizing your place for the first time, I can activate a special checklist with essential items to get started!';

  @override
  String get onboardingFirstHomeEnable => 'Yes, enable first home checklist';

  @override
  String get onboardingFirstHomeSkip => 'I have everything / Skip';

  @override
  String onboardingPageIndicatorSemantics(int current, int total) {
    return 'Page $current of $total';
  }

  @override
  String get aboutTitle => 'About My Sweet Home';

  @override
  String get aboutVersionLabel => 'Version ';

  @override
  String get aboutUpToDate => 'You are already on the latest version.';

  @override
  String get aboutUpdateCheckFailed => 'Could not check for updates right now.';

  @override
  String get aboutLicensesTitle => 'Open-source licenses';

  @override
  String get aboutLicensesSubtitle => 'Package and dependency licenses';

  @override
  String get aboutAttributionsTitle => 'Attributions';

  @override
  String get aboutAttributionsSubtitle => 'Asset and third-party attributions';

  @override
  String get aboutGithubTitle => 'Source code on GitHub';

  @override
  String get aboutGithubCopied => 'GitHub link copied to clipboard.';

  @override
  String get aboutDocsTitle => 'Documentation and privacy';

  @override
  String get aboutDocsCopied => 'Documentation link copied to clipboard.';

  @override
  String get aboutCheckUpdatesTitle => 'Check for updates';

  @override
  String get aboutCheckUpdatesSubtitle =>
      'Search for new versions in the app store';

  @override
  String get aboutCheckUpdatesPlayStoreOnly =>
      'Available only for Google Play installations';

  @override
  String aboutAttributionsError(String error) {
    return 'Error loading attributions: $error';
  }

  @override
  String get settingsSectionAppearance => 'Appearance & Experience';

  @override
  String get settingsMascotShortSubtitle =>
      'Animal, color palette, and accessory';

  @override
  String get settingsVisualEffectsTitle => 'Visual effects and particles';

  @override
  String get settingsVisualEffectsSubtitle =>
      'Particles, confetti, and continuous animations';

  @override
  String get settingsLanguageTitle => 'App language';

  @override
  String get settingsLanguageSystem => 'Automatic (system)';

  @override
  String get settingsLanguageSystemSubtitle =>
      'Follows the language set on your device';

  @override
  String get settingsThemeModeTitle => 'Theme';

  @override
  String get settingsThemeModeSystem => 'System default';

  @override
  String get settingsThemeModeLight => 'Light';

  @override
  String get settingsThemeModeDark => 'Dark';

  @override
  String get settingsOcrFormatTitle => 'Receipt model (OCR)';

  @override
  String get settingsOcrFormatAuto => 'Automatic (best model)';

  @override
  String get settingsOcrFormatAutoSubtitle =>
      'Automatically selects the highest-scoring format';

  @override
  String get settingsSectionModules => 'Your Home & Modules';

  @override
  String get settingsRecipesSubtitle => 'Recipe book and ingredients';

  @override
  String get settingsStockTitle => 'Stock';

  @override
  String get settingsStockSubtitle => 'Pantry and essential items';

  @override
  String get settingsEconomySubtitle => 'Savings tips and goals';

  @override
  String get settingsChecklistTitle => '1st Home Checklist';

  @override
  String get settingsChecklistSubtitle => 'Essential items for a new home';

  @override
  String get settingsSuggestionsTitle => 'Maintenance Suggestions';

  @override
  String get settingsSuggestionsSubtitle => 'Catalog of suggested home tasks';

  @override
  String get settingsProductsTitle => 'Products & Aliases';

  @override
  String get settingsProductsSubtitle => 'Manage product catalog';

  @override
  String get settingsSectionPrivacy => 'Privacy, Security & Data';

  @override
  String get settingsHideWidgetValuesTitle => 'Hide values on widgets';

  @override
  String get settingsHideWidgetValuesSubtitle =>
      'Mask monetary amounts on home screen widgets';

  @override
  String get settingsDeleteReceiptPhotoTitle =>
      'Delete receipt photo after scanning';

  @override
  String get settingsDeleteReceiptPhotoSubtitle =>
      'Delete image file after OCR processing';

  @override
  String get settingsBackupSubtitle => 'Export, import, and manage data';

  @override
  String get settingsSectionHelp => 'Help & About';

  @override
  String get settingsAboutTitle => 'About';

  @override
  String get settingsAboutSubtitle => 'Information about the app';

  @override
  String get settingsSaveError => 'Could not save setting. Please try again.';

  @override
  String get backupMenuExportTitle => 'Export Backup';

  @override
  String get backupMenuExportSubtitle =>
      'Generate an encrypted file with your data';

  @override
  String get backupMenuImportTitle => 'Import Backup';

  @override
  String get backupMenuImportSubtitle =>
      'Restore or merge data from a backup file';

  @override
  String get backupMenuWipeSubtitle => 'Permanently delete all stored data';

  @override
  String get backupExportShareText => 'My Sweet Home encrypted backup';

  @override
  String get backupExportEncryptedTitle => 'Export Encrypted Data';

  @override
  String get backupExportEncryptedSubtitle =>
      'Generate a secure backup file of all your data and photos to save locally or share.';

  @override
  String backupExportError(String error) {
    return 'Error generating backup: $error';
  }

  @override
  String get backupExportSuccess =>
      'Backup generated and exported successfully!';

  @override
  String get backupExportCreateButton => 'Create & Export Backup';

  @override
  String get backupStageCollecting => 'Collecting app data...';

  @override
  String get backupStageEncrypting => 'Encrypting with AES-256 and Argon2id...';

  @override
  String get backupStageWriting => 'Finalizing backup file...';

  @override
  String get backupStageDone => 'Done!';

  @override
  String get backupEncryptedTitle => 'Encrypted Backup';

  @override
  String get backupWarningTitle => 'Important Warning (RN-234)';

  @override
  String get backupWarningLostPassword =>
      'If you lose the password, the backup is lost.';

  @override
  String get backupWarningNoRecovery =>
      'The app does not save your password and cannot read the backup without it. There is no recovery option.';

  @override
  String get backupPasswordLabel => 'Backup Password *';

  @override
  String get backupPasswordRequired => 'Enter a password to protect the backup';

  @override
  String get backupPasswordMinLength =>
      'Password must be at least 4 characters';

  @override
  String get backupConfirmPasswordLabel => 'Confirm Password *';

  @override
  String get backupPasswordsMismatch => 'Passwords do not match';

  @override
  String get backupIncludePhotosTitle => 'Include photos in backup (RN-237)';

  @override
  String backupIncludePhotosWithSize(String size) {
    return 'Receipt and recipe photos (Estimated size: $size)';
  }

  @override
  String get backupIncludePhotosDefault =>
      'Receipt and recipe photos are excluded from backup by default';

  @override
  String get backupExportEncryptedButton => 'Export Encrypted';

  @override
  String get backupRestoreEncryptedTitle => 'Restore Encrypted Backup';

  @override
  String get backupRestoreEncryptedBody =>
      'This backup file is password-protected. Enter the password set during export to continue.';

  @override
  String get backupRestorePasswordRequired => 'Enter the backup password';

  @override
  String get backupRestoreEncryptedButton => 'Decrypt & Restore';

  @override
  String get backupImportProcessing => 'Processing backup...';

  @override
  String get backupImportReplacedTitle => 'Backup restored successfully!';

  @override
  String get backupImportMergedTitle => 'Data merged successfully!';

  @override
  String get backupImportReplacedBody =>
      'App data was completely replaced by the backup.';

  @override
  String get backupImportMergedBody =>
      'Backup records were merged with existing data.';

  @override
  String get backupImportFailedTitle => 'Import failed';

  @override
  String get backupPreviewTitle => 'Backup Preview';

  @override
  String backupPreviewAffectedRecords(int count) {
    return '$count affected records';
  }

  @override
  String backupPreviewSchemaVersion(int version) {
    return 'Schema version: v$version';
  }

  @override
  String backupPreviewExportedAt(String date) {
    return 'Export date: $date';
  }

  @override
  String get backupImportModeTitle => 'Choose import method:';

  @override
  String get backupImportModeReplace => 'Replace all';

  @override
  String get backupImportModeMerge => 'Merge';

  @override
  String get backupImportConfirmReplace => 'Replace and restore backup';

  @override
  String get backupImportConfirmMerge => 'Merge backup data';

  @override
  String get backupImportNoFile => 'No backup selected for preview.';

  @override
  String get backupImportSelectFile => 'Select backup file';

  @override
  String get backupImportPasswordField => 'Backup password';

  @override
  String get backupImportRestoreButton => 'Restore';

  @override
  String get wipeConfirmFirstTitle => 'Confirm data deletion';

  @override
  String get wipeConfirmFirstBody =>
      'Are you sure you want to delete all app data? This is the first confirmation.';

  @override
  String get wipeConfirmSecondTitle => 'Final Confirmation';

  @override
  String get wipeConfirmSecondBody =>
      'THIS ACTION IS FINAL AND IRREVERSIBLE. All your records, photos, tasks, expenses, and settings will be deleted without a trace.';

  @override
  String get wipeConfirmSecondButton => 'Delete everything permanently';

  @override
  String get wipeLoading => 'Deleting all data...';

  @override
  String get wipeSuccessTitle => 'All data has been permanently deleted.';

  @override
  String get wipeSuccessBody =>
      'The database, files, and settings have been wiped cleanly.';

  @override
  String get wipeWarningTitle => 'Warning: Irreversible Action';

  @override
  String get wipeWarningBody =>
      'By deleting everything, all saved records (products, expenses, recurring bills, tasks, recipes, purchases, and stock), receipt photos, and app preferences will be permanently erased.';

  @override
  String get wipeWarningTokens =>
      'No tokens or temporary files will remain on the device.';

  @override
  String get wipeDeleteAllButton => 'Delete all data';

  @override
  String get monthJanuary => 'January';

  @override
  String get monthFebruary => 'February';

  @override
  String get monthMarch => 'March';

  @override
  String get monthApril => 'April';

  @override
  String get monthMay => 'May';

  @override
  String get monthJune => 'June';

  @override
  String get monthJuly => 'July';

  @override
  String get monthAugust => 'August';

  @override
  String get monthSeptember => 'September';

  @override
  String get monthOctober => 'October';

  @override
  String get monthNovember => 'November';

  @override
  String get monthDecember => 'December';

  @override
  String monthYearFormat(String month, String year) {
    return '$month $year';
  }

  @override
  String get commonPreviousMonth => 'Previous month';

  @override
  String get commonNextMonth => 'Next month';

  @override
  String get commonInvalidValue => 'Invalid value';

  @override
  String get commonEnterAmount => 'Enter an amount';

  @override
  String get commonNotesOptional => 'Notes (optional)';

  @override
  String get commonRepeatDaily => 'Daily';

  @override
  String get commonRepeatWeekly => 'Weekly';

  @override
  String get commonRepeatMonthly => 'Monthly';

  @override
  String get commonRepeatCustomDays => 'Every X days';

  @override
  String get commonDaysCountLabel => 'Number of days *';

  @override
  String billsUnpayTooltip(String title) {
    return 'Unmark payment for $title';
  }

  @override
  String get billsOptionsTooltip => 'Bill options';

  @override
  String get billsDeleteConfirmTitle => 'Delete bill?';

  @override
  String billsDeleteConfirmBody(String title) {
    return 'Are you sure you want to delete the bill \"$title\"?';
  }

  @override
  String get billsMarkUnpaid => 'Mark as unpaid';

  @override
  String get billsPauseAction => 'Pause bill';

  @override
  String get billsDeleteAction => 'Delete bill';

  @override
  String billsCreateSuccess(String title) {
    return 'Bill \"$title\" created successfully!';
  }

  @override
  String billsCreateError(String error) {
    return 'Error creating bill: $error';
  }

  @override
  String billsPaidSuccess(String title) {
    return 'Bill \"$title\" marked as paid!';
  }

  @override
  String billsUnpaidSuccess(String title) {
    return 'Bill \"$title\" marked as unpaid!';
  }

  @override
  String billsPausedSuccess(String title) {
    return 'Bill \"$title\" paused successfully!';
  }

  @override
  String billsDeletedSuccess(String title) {
    return 'Bill \"$title\" deleted successfully!';
  }

  @override
  String billsDeleteError(String error) {
    return 'Error deleting bill: $error';
  }

  @override
  String get billsNewDialogTitle => 'New Recurring Bill';

  @override
  String get billsTitleFieldLabel =>
      'Title * (e.g. Rent, Electricity, Internet)';

  @override
  String get billsTitleRequired => 'Enter a title';

  @override
  String get billsAmountFieldLabel => 'Amount * (e.g. 150.00)';

  @override
  String get billsDueDayFieldLabel => 'Due Day * (1 to 31)';

  @override
  String get billsDueDayInvalid => 'Enter a day between 1 and 31';

  @override
  String get billsFrequencyLabel => 'Bill Frequency';

  @override
  String get billsFrequencyMonthly => 'Monthly';

  @override
  String get billsFrequencyBiweekly => 'Biweekly';

  @override
  String get billsFrequencyWeekly => 'Weekly';

  @override
  String get billsFrequencyAnnual => 'Annual';

  @override
  String get billsCategoryLabel => 'Category *';

  @override
  String get billsSaveButton => 'Save Bill';

  @override
  String expensesExportError(String error) {
    return 'Error exporting expenses: $error';
  }

  @override
  String get expensesMonthBudgetTooltip => 'Monthly budget';

  @override
  String get expensesPurchasesReceiptsTooltip => 'Purchases & Receipts';

  @override
  String get expensesExportTooltip => 'Export expenses';

  @override
  String get expensesMoreOptionsTooltip => 'More options';

  @override
  String get expensesExportCsv => 'Export CSV';

  @override
  String get expensesExportPdf => 'Export PDF';

  @override
  String get expensesDeleteConfirmTitle => 'Delete expense?';

  @override
  String get expensesDeleteConfirmBody =>
      'Are you sure you want to delete this expense?';

  @override
  String get expensesViewPurchaseTooltip => 'View Purchase / Receipt';

  @override
  String get expensesViewBillTooltip => 'View Bill';

  @override
  String get expensesEditBudget => 'Edit Budget';

  @override
  String get expensesEditTitle => 'Edit Expense';

  @override
  String get expensesDeleteTooltip => 'Delete expense';

  @override
  String get expensesAmountLabel => 'Amount *';

  @override
  String get expensesNameDescriptionLabel => 'Name / Description';

  @override
  String get expensesNameDescriptionHint =>
      'e.g. Grocery store, Rent, Pharmacy';

  @override
  String get expensesNotesHint => 'Additional details...';

  @override
  String get expensesRepeatExpense => 'Repeat expense';

  @override
  String get expensesRepeatFrequency => 'Repeat frequency';

  @override
  String get expensesCustomDaysHint => 'e.g. 4';

  @override
  String get expensesCustomDaysRequired =>
      'Enter the number of days (between 1 and 365)';

  @override
  String get expensesCustomDaysInvalid =>
      'Enter a valid number of days between 1 and 365';

  @override
  String budgetCategoryDialogTitle(String category) {
    return 'Budget for $category';
  }

  @override
  String get budgetCategoryLimitLabel => 'Limit * (e.g. 500.00)';

  @override
  String budgetTotalDialogTitle(String month) {
    return 'Total Budget for $month';
  }

  @override
  String get budgetBaseIncomeLabel => 'Recurring base income *';

  @override
  String get budgetBaseIncomeHint => 'e.g. 3000.00';

  @override
  String get budgetIncomeRequired => 'Enter at least one income';

  @override
  String get budgetExtraIncomeLabel => 'Additional one-off income in the month';

  @override
  String get budgetExtraIncomeHint => 'e.g. 500.00';

  @override
  String get budgetTotalSumLabel => 'Total budget sum:';

  @override
  String get budgetMonthTotalCardTitle => 'Total Monthly Budget';

  @override
  String get budgetEditIncomeTooltip => 'Edit income and budget';

  @override
  String get budgetNoCategories => 'No categories registered.';

  @override
  String get commonAdd => 'Add';

  @override
  String get checklistGenerateShoppingList => 'Generate shopping list';

  @override
  String get checklistNewItem => 'New item';

  @override
  String checklistLoadError(String error) {
    return 'Error loading checklist: $error';
  }

  @override
  String get checklistEmptyDescription => 'Add items or select another room.';

  @override
  String get checklistProgressTitle => 'Home progress';

  @override
  String checklistMarkedCount(int marked, int total) {
    return '$marked of $total items checked';
  }

  @override
  String checklistCreateListCount(int count) {
    return 'Create list ($count)';
  }

  @override
  String get checklistAddItemTitle => 'Add item to checklist';

  @override
  String get checklistItemLabel => 'Item *';

  @override
  String get checklistItemHint => 'e.g. Hand towel';

  @override
  String get checklistRoomLabel => 'Room / Category *';

  @override
  String get checklistRoomHint => 'e.g. Bathroom';

  @override
  String get checklistEditItemTitle => 'Edit item';

  @override
  String get checklistItemTitleLabel => 'Item title *';

  @override
  String get checklistDeleteItemTitle => 'Delete item?';

  @override
  String checklistDeleteItemBody(String title) {
    return 'Remove \"$title\" from checklist?';
  }

  @override
  String checklistDefaultListNameCategory(String category) {
    return 'Home List - $category';
  }

  @override
  String get checklistDefaultListName => 'Home List (Checklist)';

  @override
  String checklistExportBody(int count) {
    return 'Create a shopping list with the $count pending checklist items.';
  }

  @override
  String get checklistListNameLabel => 'List name *';

  @override
  String checklistListCreated(String name, int count) {
    return 'List \"$name\" created with $count items!';
  }

  @override
  String checklistListCreateError(String error) {
    return 'Failed to create list: $error';
  }

  @override
  String get checklistGenerateListButton => 'Generate list';

  @override
  String checklistCardSemantics(String title, String percent) {
    return '$title, $percent% completed, tap to view details';
  }

  @override
  String customizeVisibleCardsCount(int count) {
    return 'Visible cards ($count)';
  }

  @override
  String get customizeReorderHint =>
      'Drag to reorder or use the accessible buttons.';

  @override
  String get customizeNoVisibleCards => 'No cards visible right now.';

  @override
  String get customizeAvailableModulesHint =>
      'Modules available to add to your home screen.';

  @override
  String get customizeAllCardsVisible =>
      'All cards are already visible on the dashboard.';

  @override
  String customizeDragSemantics(String title) {
    return 'Drag $title to reorder';
  }

  @override
  String customizeMoveUpSemantics(String title) {
    return 'Move $title up';
  }

  @override
  String customizeMoveDownSemantics(String title) {
    return 'Move $title down';
  }

  @override
  String customizeHideSemantics(String title) {
    return 'Hide $title';
  }

  @override
  String customizeAddSemantics(String title) {
    return 'Add $title to dashboard';
  }

  @override
  String get dueBillsWidgetSemantics => 'Due bills widget';

  @override
  String get dueBillsDefaultTitle => 'Due bills';

  @override
  String get dueBillsEmptyTitle => 'No bills due';

  @override
  String get dueBillsEmptyDescription =>
      'All your bills this month are up to date.';

  @override
  String get dueBillsVariableAmount => 'Variable';

  @override
  String dueBillsItemSemanticsHidden(String title, String dueLabel) {
    return '$title, $dueLabel, amount hidden';
  }

  @override
  String dueBillsItemSemanticsVisible(
    String title,
    String dueLabel,
    String amount,
  ) {
    return '$title, $dueLabel, amount $amount';
  }

  @override
  String get dueBillsViewAll => 'View all bills';

  @override
  String get dueBillsPayAction => 'Pay';

  @override
  String dueBillsPaidMessage(String title) {
    return 'Bill \"$title\" marked as paid.';
  }

  @override
  String get dueBillsPayError => 'Could not mark bill as paid.';

  @override
  String get dueBillsUndoError => 'Could not undo bill payment.';

  @override
  String get economySetGoalTitle => 'Set Savings Goal';

  @override
  String get economySetGoalFieldLabel => 'Monthly Savings Goal';

  @override
  String get economySaveGoalButton => 'Save Goal';

  @override
  String economyLoadError(String error) {
    return 'Error loading data: $error';
  }

  @override
  String economyMonthGoalTitle(String month) {
    return 'Month Goal ($month)';
  }

  @override
  String get economySetGoalFallback => 'Set savings goal';

  @override
  String economyCardSemantics(String title, String goalText) {
    return '$title, $goalText, tap to view details';
  }

  @override
  String get searchGlobalScreenTitle => 'Global Search';

  @override
  String get searchGlobalLabel => 'Search across the app';

  @override
  String get searchGlobalInputHint => 'Type products, expenses, tasks...';

  @override
  String get searchGlobalEmptyTitle => 'App search';

  @override
  String get searchGlobalEmptyDescription =>
      'Search for products, expenses, tasks, recipes, and lists.';

  @override
  String get searchGlobalNoResultsTitle => 'No results';

  @override
  String searchGlobalNoResultsForQuery(String query) {
    return 'Nothing found for \"$query\". Try another term.';
  }

  @override
  String monthBalanceLoadError(String error) {
    return 'Error loading month balance: $error';
  }

  @override
  String get monthBalanceNotSet => 'Not set';

  @override
  String get monthBalanceSemanticsHidden =>
      'Month balance widget, amount hidden';

  @override
  String monthBalanceSemanticsVisible(String actual, String budget) {
    return 'Month balance widget, spent $actual of $budget';
  }

  @override
  String get monthBalanceDefaultTitle => 'Month balance';

  @override
  String get monthBalanceSpentLabel => 'Spent this month';

  @override
  String monthBalanceBudgetedLabel(String budget) {
    return 'Budgeted: $budget';
  }

  @override
  String get monthBalanceViewDetails => 'View financial summary';

  @override
  String recipesCardSemantics(String title, int count) {
    return '$title, $count favorite recipes, tap to view details';
  }

  @override
  String get shoppingWidgetSemantics => 'Shopping lists widget';

  @override
  String get shoppingWidgetEmptyTitle => 'No shopping lists';

  @override
  String get shoppingWidgetEmptyDescription =>
      'Create a list to track your shopping.';

  @override
  String get shoppingWidgetOnePending => '1 pending item';

  @override
  String shoppingWidgetPendingOfTotal(int pending, int total) {
    return '$pending of $total items pending';
  }

  @override
  String get shoppingWidgetViewAll => 'View all lists';

  @override
  String get shoppingWidgetLoadError => 'Could not load your shopping lists.';

  @override
  String stockCardSemantics(String title) {
    return '$title, tap to view details';
  }

  @override
  String get stockCardEmpty => 'No products tracked in stock.';

  @override
  String stockCardCount(int count) {
    return '$count product(s) in home stock';
  }

  @override
  String get stockRegisterTitle => 'Add to Stock';

  @override
  String get stockProductNameLabel => 'Product Name *';

  @override
  String get stockProductNameHint => 'e.g. White Rice';

  @override
  String get stockApproxQuantityLabel => 'Approximate quantity *';

  @override
  String get stockApproxQuantityHint => 'e.g. 4';

  @override
  String get stockAddProductButton => 'Add product';

  @override
  String stockLoadError(String error) {
    return 'Error loading stock: $error';
  }

  @override
  String get stockEmptyTitle => 'Empty stock';

  @override
  String get stockEmptyDescription => 'No products registered in home stock.';

  @override
  String stockNoEstimate(int count) {
    return 'No consumption estimate (purchases in history: $count, minimum: 3)';
  }

  @override
  String stockAvgInterval(String days) {
    return 'Average purchase interval: $days days';
  }

  @override
  String stockEstimatedRemaining(int days) {
    return 'Estimated remaining: ~$days days';
  }

  @override
  String get todayTasksWidgetSemantics => 'Today\'s tasks widget';

  @override
  String get todayTasksDefaultTitle => 'Today\'s tasks';

  @override
  String get todayTasksEmptyTitle => 'No tasks for today';

  @override
  String get todayTasksEmptyDescription =>
      'You have no tasks scheduled for today.';

  @override
  String get todayTasksDoneStatus => 'done';

  @override
  String get todayTasksPendingStatus => 'pending';

  @override
  String get todayTasksAllDoneMessage => 'All of today\'s tasks are done! 🎉';

  @override
  String get todayTasksViewAll => 'View all tasks';

  @override
  String get todayTasksWidgetLoadError => 'Could not load today\'s tasks.';

  @override
  String get commonAll => 'All';

  @override
  String get economyNoGoalSet => 'No goal set';

  @override
  String get economyChangeGoalButton => 'Change Goal';

  @override
  String get economyGoalProgressTitle => 'Goal Progress';

  @override
  String get economyContextualTipsTitle => 'Contextual Tips';

  @override
  String stockProductFallback(String id) {
    return 'Product: $id';
  }

  @override
  String stockReportedQuantity(String quantity, String unit) {
    return 'Reported quantity: $quantity $unit';
  }

  @override
  String dueBillsWidgetLoadError(String error) {
    return 'Error loading due bills: $error';
  }

  @override
  String get shoppingListCompletedCelebration =>
      'You completed the shopping list! 💕';

  @override
  String get shoppingListRegisterPurchaseTitle => 'Register purchase';

  @override
  String get shoppingListManageLists => 'Manage lists';

  @override
  String get shoppingListClearPurchased => 'Clear purchased';

  @override
  String shoppingListItemsMarkedCount(int marked, int total) {
    return '$marked of $total items marked';
  }

  @override
  String get shoppingListEmptyDescription =>
      'Add items so you don\'t forget anything at the store.';

  @override
  String get shoppingShortcutPurchases => 'Purchases';

  @override
  String get shoppingShortcutPrices => 'Prices';

  @override
  String get shoppingShortcutStock => 'Stock';

  @override
  String get shoppingQuantitySemantics => 'Quantity';

  @override
  String get shoppingQuantityShortLabel => 'Qty';

  @override
  String get shoppingUnitSemantics => 'Unit of measure';

  @override
  String get shoppingUnitUnShort => 'Un';

  @override
  String get shoppingErrorSaveChange => 'Failed to save change';

  @override
  String get shoppingErrorAddItem => 'Failed to add item';

  @override
  String get shoppingErrorRemoveItem => 'Failed to remove item';

  @override
  String get shoppingErrorClearCompleted => 'Failed to clear completed items';

  @override
  String get shoppingTileRegisterSingle => 'Register purchase of this item';

  @override
  String get shoppingTileRemoveItem => 'Remove item';

  @override
  String get shoppingSheetsMyListsTitle => 'My Shopping Lists';

  @override
  String get shoppingSheetsNewList => 'New List';

  @override
  String get shoppingSheetsNoLists => 'No lists found.';

  @override
  String shoppingSheetsArchivedCount(int count) {
    return 'Archived • $count items';
  }

  @override
  String shoppingSheetsItemsCount(int count) {
    return '$count items';
  }

  @override
  String get shoppingSheetsListOptions => 'List options';

  @override
  String get shoppingSheetsDuplicate => 'Duplicate';

  @override
  String get shoppingSheetsRename => 'Rename';

  @override
  String get shoppingSheetsDuplicateSuccess => 'List duplicated successfully.';

  @override
  String get shoppingSheetsDuplicateError => 'Failed to duplicate list.';

  @override
  String get shoppingSheetsRenameTitle => 'Rename List';

  @override
  String get shoppingSheetsListNameLabel => 'List name *';

  @override
  String get shoppingSheetsArchivedSuccess => 'List archived successfully.';

  @override
  String get shoppingSheetsUnarchivedSuccess => 'List unarchived successfully.';

  @override
  String get shoppingSheetsCreateTitle => 'New Shopping List';

  @override
  String get shoppingSheetsCreateHint => 'e.g.: Market, Pharmacy, BBQ';

  @override
  String get shoppingSheetsCreateButton => 'Create';

  @override
  String taskPresetsAreaSemantics(String area) {
    return 'area $area';
  }

  @override
  String get calendarTabDay => 'Day';

  @override
  String get calendarTabWeek => 'Week';

  @override
  String get calendarTabMonth => 'Month';

  @override
  String get calendarMaintenanceSuggestions => 'Maintenance suggestions';

  @override
  String get calendarSyncGoogle => 'Sync with Google';

  @override
  String get calendarSyncStarting => 'Starting sync...';

  @override
  String get calendarSyncDone => 'Sync complete!';

  @override
  String get calendarTodayTooltip => 'Today';

  @override
  String get calendarShowingToday => 'Showing today';

  @override
  String get calendarNewTask => 'New task';

  @override
  String get calendarEditTaskTitle => 'Edit Task';

  @override
  String get calendarTaskTitleLabel => 'Title *';

  @override
  String calendarDayBillsCount(int count) {
    return '$count bill(s)';
  }

  @override
  String calendarBillsDueToday(int count) {
    return 'Bills due today ($count):';
  }

  @override
  String get calendarBillPaidStatus => '(Paid)';

  @override
  String get calendarBillPendingStatus => '(Pending)';

  @override
  String get calendarDeleteTaskTitle => 'Delete task?';

  @override
  String calendarDeleteTaskConfirm(String title) {
    return 'Are you sure you want to delete \"$title\"?';
  }

  @override
  String get commonEdit => 'Edit';

  @override
  String get taskAllDayLabel => 'All day';

  @override
  String get taskRepeatLabel => 'Repeat';

  @override
  String get taskRepeatNone => 'Does not repeat';

  @override
  String get calendarEditTaskAction => 'Edit task';

  @override
  String get calendarDeleteTaskAction => 'Delete task';

  @override
  String get priceSearchProductLabel => 'Search product';

  @override
  String get priceSearchProductHint => 'Type to search for a product...';

  @override
  String get priceClearSearchTooltip => 'Clear search';

  @override
  String get purchaseSaveTooltip => 'Save purchase';

  @override
  String get purchaseNewProductTooltip => 'New product';

  @override
  String get purchaseRemoveItemTooltip => 'Remove item';

  @override
  String get purchasesHistoryTitle => 'Purchases and Receipts';

  @override
  String get purchasesPriceHistoryTooltip => 'Price History';

  @override
  String purchasesLoadError(String error) {
    return 'Error loading purchases: $error';
  }

  @override
  String get purchasesEmptyTitle => 'No purchases recorded';

  @override
  String get purchasesRegisterButton => 'Register Purchase';

  @override
  String get purchasesDeleteTooltip => 'Delete purchase';

  @override
  String get purchasesNewTooltip => 'New Purchase';

  @override
  String get purchasesDeleteDialogTitle => 'Delete purchase?';

  @override
  String get purchasesDeleteDialogBody =>
      'This purchase and its price points will be deleted.';

  @override
  String get purchasesDeleteSuccess => 'Purchase deleted successfully';

  @override
  String get purchasesDeleteError => 'Error deleting purchase';

  @override
  String get purchasesTotalLabel => 'Total';

  @override
  String get purchasesDiscountLabel => 'Discount';

  @override
  String purchasesItemsCount(int count) {
    return 'Items ($count)';
  }

  @override
  String get purchasesNoDetailedItems => 'No detailed items in this purchase.';

  @override
  String get purchasesProductFallback => 'Product';

  @override
  String get purchasesItemPriceHistoryTooltip => 'Price history';

  @override
  String priceChartSemantics(String price, String store, String date) {
    return '$price at $store on $date';
  }

  @override
  String get productTrackPricesTooltip => 'Track prices';

  @override
  String get productMergeTooltip => 'Merge with another product';

  @override
  String get productTrackPriceHistoryButton => 'Track price history';

  @override
  String productPreferredNameSet(String alias) {
    return '\"$alias\" set as default display name.';
  }

  @override
  String productSeparateAliasDescription(String alias) {
    return 'You can separate \"$alias\" as an independent product (with its own price history) or just remove the alias.';
  }

  @override
  String get productSeparateAliasAction => 'Separate as another product';

  @override
  String get productNoMergeCandidates => 'No other product available to merge.';

  @override
  String get productMergeSearchLabel => 'Search target product';

  @override
  String get productMergeNoneFound => 'No product found.';

  @override
  String get productMergeConfirmTitle => 'Confirm merge';

  @override
  String productMergeConfirmBody(String source, String target) {
    return 'Do you want to merge \"$source\" with \"$target\"?\n\nAll purchases, items, prices, and aliases will be transferred to \"$target\" and this product will be archived.';
  }

  @override
  String get productMergeConfirmButton => 'Merge products';

  @override
  String productMergeSuccess(String target) {
    return 'Product merged with \"$target\".';
  }

  @override
  String get productNewDialogTitle => 'New Product';

  @override
  String get productCanonicalNameRequiredLabel => 'Canonical Name *';

  @override
  String get productCanonicalNameError => 'Enter the name';

  @override
  String get productDefaultUnitRequiredLabel => 'Default Unit *';

  @override
  String get productAliasesLabel => 'Aliases / Synonyms';

  @override
  String get productAliasesHint => 'Comma-separated (optional)';

  @override
  String get productCreateError => 'Error creating product';

  @override
  String get recipeListServiceUnavailable => 'Lists service unavailable';

  @override
  String get recipeNoActiveShoppingLists => 'No active shopping lists found.';

  @override
  String get recipeSelectShoppingListTitle => 'Select shopping list';

  @override
  String get recipeIngredientsSentSuccess =>
      'Ingredients sent to shopping list!';

  @override
  String recipeIngredientsSentError(String error) {
    return 'Failed to send ingredients: $error';
  }

  @override
  String get recipeDecreaseServingsTooltip => 'Decrease servings';

  @override
  String get recipeIncreaseServingsTooltip => 'Increase servings';

  @override
  String get recipeSendIngredientsButton => 'Send ingredients to shopping list';

  @override
  String get recipeDraftTitleRequiredError => 'Title is required.';

  @override
  String get recipeDraftIngredientsRequiredError =>
      'Add at least one ingredient.';

  @override
  String recipeDraftSaveError(String error) {
    return 'Failed to save recipe: $error';
  }

  @override
  String get recipePasteTitle => 'Paste recipe';

  @override
  String get recipePasteHint =>
      'Paste the recipe here (title, ingredients, preparation)...';

  @override
  String get recipeImportButton => 'Import';

  @override
  String get recipeIngredientNameLabel => 'Ingredient name';

  @override
  String get recipeIngredientNameHint => 'E.g.: 2 cups of flour';

  @override
  String get recipeTagNameLabel => 'Tag name';

  @override
  String get recipeTagNameHint => 'E.g.: Dessert, Quick, Vegan';

  @override
  String get recipeSaveTooltip => 'Save recipe';

  @override
  String recipeRemoveIngredientSemantics(String name) {
    return 'Remove ingredient $name';
  }

  @override
  String get recipeRemoveIngredientTooltip => 'Remove ingredient';

  @override
  String get recipeAddPhotoButton => 'Add photo';

  @override
  String get recipePhotoAttached => 'Photo attached to recipe.';

  @override
  String recipeSpinDecrease(String label) {
    return 'Decrease $label';
  }

  @override
  String recipeSpinIncrease(String label) {
    return 'Increase $label';
  }

  @override
  String recipeListTimeAndServings(int minutes, int servings) {
    return '$minutes min • $servings servings';
  }

  @override
  String get recipeUnfavoriteTooltip => 'Unfavorite';

  @override
  String get recipeFavoriteTooltip => 'Favorite';

  @override
  String get recipeRepoUnavailable => 'Recipes repository unavailable';

  @override
  String get recipeNotFound => 'Recipe not found';

  @override
  String get recipeNoInstructions => 'No instructions registered.';

  @override
  String get ocrScanReceiptTitle => 'Scan receipt';

  @override
  String get ocrDisableFlashTooltip => 'Disable flash';

  @override
  String get ocrEnableFlashTooltip => 'Enable flash';

  @override
  String get ocrBenchmarkTooltip => 'OCR Accuracy Benchmark';

  @override
  String get ocrGalleryTooltip => 'Choose photo from gallery';

  @override
  String get ocrGalleryLabel => 'Gallery';

  @override
  String get ocrTakePhotoSemantics => 'Take photo of receipt';

  @override
  String get ocrManualEntryTooltip => 'Enter manually';

  @override
  String get ocrReceiptSavedSuccess => 'Receipt saved successfully!';

  @override
  String ocrReceiptSaveError(String error) {
    return 'Error saving receipt: $error';
  }

  @override
  String get ocrRecognizeError => 'Failed to recognize receipt.';

  @override
  String get ocrTotalDivergenceTitle => 'Total divergence';

  @override
  String ocrTotalDivergenceBody(
    String itemsSum,
    String total,
    String divergence,
  ) {
    return 'The sum of selected items ($itemsSum) differs from the read total ($total).\n\nDivergence of $divergence. Save anyway?';
  }

  @override
  String get ocrWriteOffTitle => 'Check off shopping list items';

  @override
  String ocrWriteOffSingleConfirm(String listName) {
    return 'Check off items from this purchase in shopping list \"$listName\"?';
  }

  @override
  String get commonNo => 'No';

  @override
  String get ocrWriteOffYes => 'Yes, check off';

  @override
  String get ocrWriteOffSelectPrompt =>
      'Select the shopping list to check off purchased items:';

  @override
  String get ocrSaveWithoutWriteOff => 'Save without checking off';

  @override
  String get ocrWriteOffButton => 'Check off';

  @override
  String ocrCouponItemsHeader(int selected, int total) {
    return 'Receipt items ($selected/$total)';
  }

  @override
  String get ocrAddItemButton => 'Add item';

  @override
  String get ocrNoItemsPlaceholder => 'No items. Tap Add item.';

  @override
  String get ocrCloudConsentBody =>
      'On-device reading had low accuracy. Since you allowed cloud OCR in settings, do you want to improve the reading by sending this receipt to the cloud service for this operation?';

  @override
  String get ocrRetakePhotoButton => 'Take another photo';

  @override
  String get ocrContinueWithoutCloud => 'Continue without cloud';

  @override
  String get ocrUseCloudOcr => 'Use cloud OCR';

  @override
  String get ocrLowPrecisionTitle => 'Low accuracy reading';

  @override
  String get ocrLowPrecisionBody =>
      'On-device receipt reading had low accuracy. We recommend taking a new photo with better lighting and framing.';

  @override
  String get ocrContinueWithData => 'Continue with this data';

  @override
  String ocrFramingGuideSemantics(String instruction) {
    return 'Receipt framing guide. $instruction';
  }

  @override
  String get ocrFramingDefaultInstruction =>
      'Position the receipt vertically inside the guide';

  @override
  String get ocrTotalFailureTitle => 'Could not read receipt';

  @override
  String ocrAttachedPhoto(String path) {
    return 'Attached photo: $path';
  }

  @override
  String get ocrQualityContinueAnyway => 'Continue anyway';

  @override
  String get ocrQualityBlur => 'Blurry image. Try holding the camera steady.';

  @override
  String get ocrQualityTooDark =>
      'Lighting too low. Turn on flash or light up the receipt.';

  @override
  String get ocrQualityTooBright =>
      'Too much light or bright glare in the image.';

  @override
  String get ocrQualityBadFraming => 'Poor framing or photo too small.';

  @override
  String get ocrQualityInvalidImage => 'Could not decode image data.';

  @override
  String get ocrStoreUnknown => 'Unidentified store';

  @override
  String get ocrEditStoreTooltip => 'Edit store';

  @override
  String ocrCnpjLabel(String cnpj) {
    return 'CNPJ: $cnpj';
  }

  @override
  String get ocrNotInformed => 'Not informed';

  @override
  String get ocrCnpjUnconfirmed => 'Unconfirmed CNPJ';

  @override
  String get ocrTotalDivergenceCardTitle => 'Total amount divergence';

  @override
  String ocrTotalDivergenceCardBody(
    String absDiv,
    String itemsSum,
    String total,
  ) {
    return 'Divergence of $absDiv. The system does not adjust automatically.\nItems sum: $itemsSum | Read total: $total';
  }

  @override
  String ocrLowConfidenceBanner(int count) {
    return 'There are $count low-confidence item(s) read from the receipt. Check and mark the correct ones.';
  }

  @override
  String get ocrReceiptTotalsTitle => 'Receipt Totals';

  @override
  String get ocrEditTotalsTooltip => 'Edit totals';

  @override
  String get ocrSubtotalLabel => 'Subtotal:';

  @override
  String get ocrDiscountLabel => 'Discount:';

  @override
  String get ocrOriginExactAlias => 'exact (alias)';

  @override
  String get ocrOriginSeed => 'seed';

  @override
  String ocrOriginFuzzy(int percent) {
    return 'fuzzy ($percent%)';
  }

  @override
  String get ocrOriginUnknown => 'unidentified';

  @override
  String get ocrItemSelectedStatus => 'selected';

  @override
  String get ocrItemUnselectedStatus => 'unselected';

  @override
  String get ocrItemLowConfidenceHint => ', low confidence, check this item';

  @override
  String ocrItemDetectedAs(String raw) {
    return 'detected as $raw';
  }

  @override
  String ocrItemUncheckHint(String title) {
    return 'Uncheck $title';
  }

  @override
  String ocrItemLinkOrigin(String origin) {
    return 'Link: $origin';
  }

  @override
  String get ocrEditItemTooltip => 'Edit item';

  @override
  String get ocrDeleteItemTooltip => 'Delete item';

  @override
  String get ocrEditHeaderTitle => 'Edit header';

  @override
  String get ocrStoreRequiredLabel => 'Store *';

  @override
  String get ocrStoreHint => 'Supermarket or store name';

  @override
  String get ocrStoreError => 'Enter the store name';

  @override
  String get ocrCnpjOptionalLabel => 'Tax ID / CNPJ (optional)';

  @override
  String get ocrDateTimeRequiredLabel => 'Date/Time (dd/MM/yyyy HH:mm) *';

  @override
  String get ocrDateTimeRequiredError => 'Enter the purchase date';

  @override
  String get ocrDateTimeInvalidError =>
      'Invalid format (e.g. 21/09/2026 14:30)';

  @override
  String get ocrNfceKeyOptionalLabel => 'Receipt key (optional)';

  @override
  String get ocrNfceKeyHint => '44 receipt digits';

  @override
  String get ocrSubtotalInputLabel => 'Subtotal';

  @override
  String get ocrDiscountInputLabel => 'Discount';

  @override
  String get ocrReadTotalInputLabel => 'Read total';

  @override
  String get ocrRegisterNewProductTitle => 'Register new product';

  @override
  String get ocrCanonicalNameRequiredLabel => 'Canonical name *';

  @override
  String get ocrCanonicalNameHint => 'E.g.: Whole Milk 1L';

  @override
  String get ocrCanonicalNameRequiredError => 'Enter the canonical name';

  @override
  String get ocrCategoryRequiredLabel => 'Category *';

  @override
  String get ocrCategoryHint => 'E.g.: Food, Cleaning, etc.';

  @override
  String get ocrCategoryRequiredError => 'Enter the category';

  @override
  String get ocrDefaultUnitRequiredLabel => 'Default unit *';

  @override
  String get ocrAliasesOptionalLabel => 'Aliases / Synonyms (optional)';

  @override
  String get ocrAliasesHint => 'Comma-separated';

  @override
  String get ocrLinkProductTitle => 'Link product';

  @override
  String get ocrProductNameSearchLabel => 'Product name';

  @override
  String get ocrProductNameSearchHint => 'Type product name';

  @override
  String ocrRegisterNamedAsNew(String name) {
    return 'Register \"$name\" as new product';
  }

  @override
  String get ocrSuggestedProductsLabel => 'Suggested products:';

  @override
  String ocrProductMetaRow(String category, String unit) {
    return 'Category: $category | Unit: $unit';
  }

  @override
  String get ocrNoExistingProductFound =>
      'No existing product found with that name.';

  @override
  String get ocrNoneLinked => 'None';

  @override
  String get ocrItemDescriptionLabel => 'Read description / Name *';

  @override
  String get ocrItemDescriptionError => 'Enter name or description';

  @override
  String get ocrQuantityRequiredLabel => 'Quantity *';

  @override
  String get ocrQuantityRequiredError => 'Enter qty';

  @override
  String get ocrQuantityInvalidError => 'Invalid qty';

  @override
  String get ocrUnitRequiredLabel => 'Unit *';

  @override
  String get ocrUnitPriceRequiredLabel => 'Unit price *';

  @override
  String get ocrTotalPriceRequiredLabel => 'Total price *';

  @override
  String get ocrIncludeItemInPurchase => 'Include item in purchase';

  @override
  String get ocrLinkedProductLabel => 'Linked product:';

  @override
  String get ocrChangeOrLinkButton => 'Change / Link';

  @override
  String get ocrRegisterProductButton => 'Register product';

  @override
  String get ocrUnlinkTooltip => 'Remove link';

  @override
  String get ocrUnnamedItemFallback => 'Unnamed item';

  @override
  String get ocrTotalReadColonLabel => 'Receipt total read:';

  @override
  String get ocrSelectedItemsSumColonLabel => 'Selected items sum:';

  @override
  String ocrItemSelectHint(String title) {
    return 'Select $title';
  }

  @override
  String householdSyncFailure(String error) {
    return 'Sync failed: $error';
  }

  @override
  String householdSyncAppliedSuffix(int count) {
    return ' ($count changes applied).';
  }

  @override
  String householdSyncSentSuffix(int count) {
    return ' ($count changes sent).';
  }

  @override
  String householdSyncCompleted(int sent, int applied) {
    return 'Sync completed: $sent changes sent, $applied applied.';
  }

  @override
  String get householdCloudSyncNoChanges =>
      'Cloud sync completed. No pending changes.';

  @override
  String householdSyncUnexpectedError(String error) {
    return 'Unexpected sync error: $error';
  }

  @override
  String get householdHowSyncWorksTooltip => 'How sync works';

  @override
  String get householdImportBundleButton => 'Import bundle';

  @override
  String get householdCloudSyncTitle => 'Allow remote household sync (cloud)';

  @override
  String get householdCloudSyncSubtitle =>
      'Sync outside home Wi-Fi with end-to-end encryption';

  @override
  String get householdDriveFolderTitle => 'Shared Google Drive folder';

  @override
  String householdDriveFolderLinked(String folderId) {
    return 'Linked folder: $folderId';
  }

  @override
  String get householdDriveFolderUnlinked =>
      'Share with a member email or link a folder ID';

  @override
  String get householdDriveShareButton => 'Share';

  @override
  String get householdDriveLinkButton => 'Link ID';

  @override
  String get householdDriveShareTitle => 'Share sync folder';

  @override
  String get householdDriveEmailLabel => 'Member Google email';

  @override
  String get householdDriveLinkTitle => 'Link shared Drive folder';

  @override
  String get householdDriveFolderIdLabel => 'Drive folder ID or URL';

  @override
  String householdDriveSharedSuccess(String email) {
    return 'Sync folder shared with $email.';
  }

  @override
  String get householdDriveLinkedSuccess => 'Shared Drive folder linked.';

  @override
  String get householdCalendarLocalTitle => 'Sync calendar on this device';

  @override
  String get householdCalendarLocalSubtitle =>
      'Avoids duplicates by syncing Google Calendar tasks only here';

  @override
  String householdMembersLoadError(String error) {
    return 'Error loading members: $error';
  }

  @override
  String get householdThisDevice => 'This device';

  @override
  String householdLastSeen(String time) {
    return 'Last seen: $time';
  }

  @override
  String get householdNeverSynced => 'Never synced';

  @override
  String get householdRemoveMemberTooltip => 'Remove member';

  @override
  String get householdDefaultDeviceName => 'My phone';

  @override
  String get householdJoinDialogTitle => 'Join a household';

  @override
  String get householdScanQrButton => 'Scan QR Code with camera';

  @override
  String get householdInviteCodeLabel => 'Invite code or link';

  @override
  String get householdInviteCodeHint =>
      'Paste the mshsync:// link or scan the QR Code';

  @override
  String get householdPasteCodeTooltip => 'Paste code';

  @override
  String get householdDeviceNameLabel => 'Name of this device';

  @override
  String get householdInvalidInviteError =>
      'Invalid invite code. Check the link or QR Code.';

  @override
  String get householdHostDeviceFallback => 'Host Device';

  @override
  String get householdInviteGenerateError =>
      'Could not generate pairing invite.';

  @override
  String get householdInviteDialogTitle => 'Invite device';

  @override
  String get householdInviteDialogPrompt =>
      'Scan this QR Code on the other device or send the link below:';

  @override
  String get householdCopyLinkButton => 'Copy link';

  @override
  String get householdInviteLinkCopied => 'Invite link copied!';

  @override
  String get householdSasCodeLabel => 'SAS authentication code (6 digits):';

  @override
  String householdRemoveMemberDialogTitle(String name) {
    return 'Remove \"$name\"?';
  }

  @override
  String get householdRemoveMemberDialogBody =>
      'When removing the device, the household key will be rotated and it will no longer be able to sync new data.';

  @override
  String get householdDefaultHouseName => 'My Home';

  @override
  String get householdDefaultDeviceNameAlt => 'My Device';

  @override
  String get householdEmptyHouseNameError => 'Household name cannot be empty.';

  @override
  String get householdEmptyDeviceNameError => 'Device name cannot be empty.';

  @override
  String householdUnexpectedErrorWithDetail(String error) {
    return 'Unexpected error: $error';
  }

  @override
  String get householdHouseNameLabel => 'Household name';

  @override
  String get householdCreatingProgress =>
      'Creating household and preparing data...';

  @override
  String get householdCreateShortButton => 'Create';

  @override
  String get householdErrorUnknown => 'Unknown error.';

  @override
  String get householdErrorStorageDetail =>
      'Could not save or load data. Please try again.';

  @override
  String get householdErrorStorageAccess => 'Could not access storage.';

  @override
  String get householdErrorNoInternet => 'No internet connection.';

  @override
  String get householdErrorNetwork => 'Network communication failure.';

  @override
  String householdErrorPermissionRequired(String permission) {
    return 'Permission required: $permission.';
  }

  @override
  String get householdErrorCancelled => 'Operation cancelled.';

  @override
  String get householdErrorGeneric => 'An unexpected error occurred.';

  @override
  String get householdTutorialWelcomeTitle => 'Welcome to Shared Household!';

  @override
  String get householdTutorialWelcomeBody =>
      'Here you share shopping lists, tasks, stock, recipes, and finances with the people you live with, without creating a server account and with end-to-end encryption.';

  @override
  String get householdTutorialPairingTitle =>
      'Secure pairing with QR Code and 6 digits';

  @override
  String get householdTutorialPairingBody =>
      'The new device scans the QR Code with its camera (or uses the invite link) and both confirm the same 6-digit authentication code.';

  @override
  String get householdTutorialWifiTitle => 'Wi-Fi and Bundle Sync';

  @override
  String get householdTutorialWifiBody =>
      'When devices are on the same Wi-Fi with the app open, changes sync directly on the local network. You can also tap \"Generate bundle\" to send updates via any messaging app.';

  @override
  String get householdTutorialCloudTitle => 'Away-from-home Sync (Cloud)';

  @override
  String get householdTutorialCloudBody =>
      'When you\'re not on the same Wi-Fi (e.g., someone at the grocery store), the app can use an encrypted mailbox in your cloud to deliver changes securely.';

  @override
  String get householdTutorialCloseTooltip => 'Close tutorial';

  @override
  String get householdTutorialRemoteQuestion =>
      'Do you want to enable remote sync now?';

  @override
  String get householdTutorialRemoteYesTitle => 'Yes, enable remote sync';

  @override
  String get householdTutorialRemoteYesSubtitle =>
      'Syncs outside Wi-Fi with end-to-end encryption';

  @override
  String get householdTutorialRemoteNoTitle =>
      'No, use local Wi-Fi and bundles only';

  @override
  String get householdTutorialRemoteNoSubtitle =>
      'You can enable it later inside the Shared Household screen';

  @override
  String get householdTutorialPrevious => 'Previous';

  @override
  String get householdTutorialFinish => 'Finish';

  @override
  String get householdTutorialNext => 'Next';

  @override
  String householdJoinPreviewError(String error) {
    return 'Failed to load preview: $error';
  }

  @override
  String get householdJoinPreviewMergeInfo =>
      'When joining the household, your local data will be merged with the household\'s data. None of your data will be deleted or duplicated.';

  @override
  String get householdJoinPreviewSasLabel => 'Authentication code (6 digits):';

  @override
  String get householdJoinPreviewSasHint =>
      'Verify that this code matches the one displayed on the other device.';

  @override
  String get householdJoinPreviewFinanceLabel => 'Finances (expenses, bills):';

  @override
  String get householdJoinPreviewProductsLabel => 'Product catalog:';

  @override
  String get householdJoinPreviewBackupNotice =>
      'An automatic safety backup will be created before joining.';

  @override
  String get householdJoinPreviewDeviceNameLabel =>
      'Name of this device in the household';

  @override
  String get householdJoinPreviewDeviceNameHint => 'E.g.: Alex\'s Phone';

  @override
  String get householdJoinPreviewJoining => 'Joining...';

  @override
  String get householdJoinPreviewJoinButton => 'Join household';

  @override
  String get householdLeaveDeleteConfirmTitle => 'Confirm data deletion';

  @override
  String get householdLeaveDeleteIrreversible =>
      'This action cannot be undone.';

  @override
  String get householdLeaveDeleteAndExit => 'Delete and leave';

  @override
  String get householdLeaveDialogTitle => 'Leave shared household';

  @override
  String get householdLeaveDialogBody =>
      'When leaving the household, this device will no longer receive or send sync updates.';

  @override
  String get householdLeaveKeepLocalTitle => 'Keep a local copy (recommended)';

  @override
  String get householdLeaveKeepLocalSubtitle =>
      'You keep all expenses and tasks created so far.';

  @override
  String get householdQrCloseTooltip => 'Close camera';

  @override
  String get householdQrScanPrompt =>
      'Point the camera at the QR Code displayed on the other device.';

  @override
  String get householdQrCameraUnavailable =>
      'Camera unavailable on this device/emulator.\nUse the option to paste the invite link.';

  @override
  String get householdQrManualEntry => 'Type or paste code manually';

  @override
  String get householdBundleAlreadyApplied =>
      'This bundle has already been applied';

  @override
  String get householdBundleAppliedSuccess => 'Bundle applied successfully!';

  @override
  String get householdBundleImportTitle => 'Import .mshsync bundle';

  @override
  String get householdBundleContentLabel => 'Bundle content or path';

  @override
  String get householdBundleContentHint => 'Paste the .mshsync file data';

  @override
  String get householdBundleImportAction => 'Import';

  @override
  String get householdBundleShareTitle => 'Sync bundle';

  @override
  String get householdBundleShareDescription =>
      'Generate an encrypted file with this device\'s changes to send via WhatsApp, Telegram, or email.';

  @override
  String get householdBundleShareAction => 'Share';

  @override
  String householdBundleGeneratedSuccess(int bytes) {
    return 'Bundle generated successfully! ($bytes bytes)';
  }

  @override
  String get householdQrScanTitle => 'Scan household QR Code';

  @override
  String get householdLeaveDeleteConfirmBody =>
      'Are you sure you want to delete all shared household data on this device?\n\nThis action cannot be undone.';

  @override
  String get householdLeaveWipeSubtitle =>
      'Removes shared expenses, bills, and tasks from this device.';

  @override
  String householdTutorialStepOf(int current, int total) {
    return 'Step $current of $total';
  }

  @override
  String get householdJoinPreviewEmptyDeviceError => 'Enter the device name';

  @override
  String householdJoinPreviewTitle(String name) {
    return 'Join \"$name\"';
  }

  @override
  String get householdJoinPreviewLocalRecordsTitle => 'Local records to merge:';

  @override
  String get householdJoinPreviewHomeLabel => 'Home (lists, tasks, recipes):';

  @override
  String householdSyncBothSuffix(int sent, int applied) {
    return ' ($sent sent, $applied applied).';
  }

  @override
  String householdSyncPeersCompleted(int peers, String summary) {
    return 'Synced with $peers device(s)$summary';
  }

  @override
  String get householdSyncNoPeersFound =>
      'No other devices found on the local network right now.';

  @override
  String get householdSyncPhaseConnecting => 'Connecting...';

  @override
  String get householdSyncPhaseSending => 'Sending changes...';

  @override
  String get householdSyncPhaseReceiving => 'Receiving changes...';

  @override
  String householdSyncLastSyncedAt(String time) {
    return 'Last synced at $time';
  }

  @override
  String householdSyncSummarySent(String items) {
    return 'Sent: $items';
  }

  @override
  String householdSyncSummaryReceived(String items) {
    return 'Received: $items';
  }

  @override
  String get householdSyncSummaryNoChanges => 'No changes sent or received.';

  @override
  String get householdSyncRetryButton => 'Retry';

  @override
  String get householdSyncAreaOther => 'Other';

  @override
  String householdLoadError(String error) {
    return 'Error loading household data: $error';
  }

  @override
  String get notificationChannelRemindersName => 'Reminders';

  @override
  String get notificationChannelRemindersDescription =>
      'Due date reminders and notifications';

  @override
  String get taskReminderNotificationTitle => 'Task reminder';

  @override
  String get billReminderAdvanceTitle => 'Bill due soon';

  @override
  String billReminderAdvanceBody(String title, int days) {
    return '$title is due in $days days.';
  }

  @override
  String get billReminderDueTodayTitle => 'Bill due today';

  @override
  String billReminderDueTodayBody(String title) {
    return '$title is due today.';
  }

  @override
  String get settingsSyncNotificationsTitle => 'Household sync notifications';

  @override
  String get settingsSyncNotificationsSubtitle =>
      'Alert when updates arrive, sync fails repeatedly, or a member joins';

  @override
  String get syncNotificationUpdatedTitle => 'Household updated';

  @override
  String syncNotificationUpdatedBody(int count) {
    return '$count changes received from your household.';
  }

  @override
  String get syncNotificationFailedTitle => 'Household sync failed';

  @override
  String get syncNotificationFailedBody =>
      'Could not sync your household after multiple attempts.';

  @override
  String get syncNotificationMemberJoinedTitle => 'New household member';

  @override
  String syncNotificationMemberJoinedBody(String name) {
    return '$name joined your household.';
  }

  @override
  String get purchaseUpdateStockTitle => 'Update pantry stock';

  @override
  String get purchaseUpdateStockSubtitle =>
      'Add linked purchased items to pantry stock after saving.';

  @override
  String get purchaseStockSyncWarning =>
      'Purchase saved, but some items could not be updated in stock.';

  @override
  String get recipeStockReadyToCook =>
      'Ready to cook! All ingredients are in your pantry.';

  @override
  String get recipeStockAvailable => 'In stock';

  @override
  String get recipeStockInsufficient => 'Low stock';

  @override
  String get recipeStockMissing => 'Missing';

  @override
  String get recipeStockUnknown => 'Unknown';

  @override
  String get recipeSendMissingIngredientsButton => 'Send missing only';

  @override
  String get shoppingMarketModeTooltip => 'Market mode';

  @override
  String get shoppingMarketModeOther => 'Other';

  @override
  String get aboutLegalese => 'Made by Innominata Ltda';

  @override
  String get ocrDefaultCategoryFood => 'Food';

  @override
  String get commonDiscardTitle => 'Discard changes?';

  @override
  String get commonDiscardMessage =>
      'You have unsaved changes. If you leave now, they will be lost.';

  @override
  String get commonDiscardAction => 'Discard';

  @override
  String get commonKeepEditing => 'Keep editing';
}
