import 'package:flutter/material.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:my_sweet_home/app/l10n/app_localizations.dart';
import 'package:my_sweet_home/core/providers/core_providers.dart';

import 'package:my_sweet_home/app/dashboard_screen.dart';
import 'package:my_sweet_home/app/main_shell_page.dart';
import 'package:my_sweet_home/features/onboarding/presentation/onboarding_page.dart';
import 'package:my_sweet_home/features/settings/presentation/settings_page.dart';
import 'package:my_sweet_home/features/settings/presentation/about_page.dart';
import 'package:my_sweet_home/features/tasks/presentation/calendar_page.dart';
import 'package:my_sweet_home/features/products/presentation/products_page.dart';
import 'package:my_sweet_home/features/products/presentation/product_detail_page.dart';
import 'package:my_sweet_home/features/expenses/presentation/expenses_screen.dart';
import 'package:my_sweet_home/features/shopping/domain/models/shopping_item.dart';
import 'package:my_sweet_home/features/shopping/presentation/shopping_list_screen.dart';
import 'package:my_sweet_home/features/ocr/presentation/ocr_capture_screen.dart';
import 'package:my_sweet_home/features/backup/presentation/backup_menu_page.dart';
import 'package:my_sweet_home/features/backup/presentation/import_backup_screen.dart';
import 'package:my_sweet_home/features/backup/presentation/wipe_all_data_screen.dart';
import 'package:my_sweet_home/features/extras/presentation/economy_screen.dart';
import 'package:my_sweet_home/features/extras/presentation/checklist_screen.dart';
import 'package:my_sweet_home/features/stock/data/stock_repository_provider.dart';
import 'package:my_sweet_home/features/stock/domain/sync_purchase_to_stock_usecase.dart';
import 'package:my_sweet_home/core/quantity/quantity.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/products/data/product_repository_provider.dart';
import 'package:my_sweet_home/features/products/domain/product.dart';
import 'package:my_sweet_home/features/shopping/data/shopping_repository_provider.dart';
import 'package:my_sweet_home/features/shopping/domain/models/shopping_list.dart';
import 'package:my_sweet_home/features/stock/presentation/stock_screen.dart';
import 'package:my_sweet_home/features/extras/presentation/global_search_screen.dart';
import 'package:my_sweet_home/app/dashboard/domain/dashboard_layout.dart';
import 'package:my_sweet_home/app/dashboard/presentation/dashboard_layout_providers.dart';
import 'package:my_sweet_home/features/recipes/presentation/recipe_preparation_screen.dart';
import 'package:my_sweet_home/features/recipes/presentation/recipe_draft_screen.dart';
import 'package:my_sweet_home/core/id/id_generator.dart';
import 'package:my_sweet_home/features/prices/presentation/purchase_registration_page.dart';
import 'package:my_sweet_home/features/prices/presentation/providers/purchase_registration_state.dart';
import 'package:my_sweet_home/features/prices/presentation/price_history_page.dart';

import 'package:my_sweet_home/app/containers/bills_page_container.dart';
import 'package:my_sweet_home/features/expenses/domain/models/expense.dart';
import 'package:my_sweet_home/features/expenses/presentation/quick_add_expense_container.dart';

import 'package:my_sweet_home/features/backup/presentation/export_backup_screen.dart';
import 'package:my_sweet_home/app/containers/recipe_containers.dart';
import 'package:my_sweet_home/app/containers/ocr_review_container.dart';
import 'package:my_sweet_home/features/ocr/presentation/ocr_benchmark_page.dart';
import 'package:my_sweet_home/features/expenses/presentation/budget_screen.dart';
import 'package:my_sweet_home/features/prices/presentation/purchases_history_screen.dart';
import 'package:my_sweet_home/features/mascot/presentation/pages/mascot_customization_page.dart';
import 'package:my_sweet_home/features/mascot/presentation/pages/splash_screen.dart';
import 'package:my_sweet_home/features/tasks/data/task_repository_provider.dart';
import 'package:my_sweet_home/features/tasks/presentation/quick_add_task_sheet.dart';
import 'package:my_sweet_home/features/task_presets/presentation/task_preset_catalog_page.dart';
import 'package:my_sweet_home/features/sync/presentation/household_screen.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_deep_link.dart';

part 'router.g.dart';

final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>();
final GlobalKey<NavigatorState> _shellNavigatorKey =
    GlobalKey<NavigatorState>();

final initialRouteProvider = Provider<String>((ref) => '/');

@riverpod
GoRouter appRouter(Ref ref) {
  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: ref.watch(initialRouteProvider),
    redirect: (context, state) {
      if (state.uri.scheme == 'mshsync') {
        return '/ajustes/casa?invite=${Uri.encodeComponent(state.uri.toString())}';
      }
      if (HomeWidgetDeepLink.isWidgetUri(state.uri)) {
        return HomeWidgetDeepLink.resolveRoute(state.uri) ?? '/';
      }
      return null;
    },
    routes: [
      ShellRoute(
        navigatorKey: _shellNavigatorKey,
        builder: (context, state, child) {
          return MainShellPage(child: child);
        },
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => const DashboardScreen(),
          ),

          // 003 & 004 — Purchases / Lists
          GoRoute(
            path: '/compras',
            builder: (context, state) => const PurchasesHistoryScreen(),
            routes: [
              GoRoute(
                path: 'nova',
                builder: (context, state) {
                  final initialItems = (state.extra as List<ShoppingItem>?)
                      ?.map(
                        (item) => InitialPurchaseItemDraft(
                          productId: item.productId,
                          name: item.parsedName,
                          quantity: item.parsedQuantity,
                        ),
                      )
                      .toList();
                  return Consumer(
                    builder: (context, ref, _) => PurchaseRegistrationPage(
                      initialItems: initialItems,
                      onSyncPurchaseToStock: (items) async {
                        final deltas = items
                            .where(
                              (i) => i.product != null && i.quantity != null,
                            )
                            .map(
                              (i) => PurchasedStockDelta(
                                productId: i.product!.id,
                                quantity: i.quantity!,
                              ),
                            )
                            .toList(growable: false);
                        if (deltas.isEmpty) return false;
                        final useCase = SyncPurchaseToStockUseCase(
                          ref.read(stockRepositoryProvider),
                        );
                        final report = await useCase(
                          deltas,
                          restockedAtUtc: ref.read(clockProvider).nowUtc(),
                        );
                        return report.hasWarnings;
                      },
                    ),
                  );
                },
              ),
              GoRoute(
                path: 'historico-precos',
                builder: (context, state) {
                  final productId =
                      state.uri.queryParameters['productId'] ??
                      (state.extra as String?);
                  return PriceHistoryPage(productId: productId);
                },
              ),
            ],
          ),
          GoRoute(
            path: '/precos',
            redirect: (context, state) => state.uri.queryParameters.isNotEmpty
                ? '/compras/historico-precos?${state.uri.query}'
                : '/compras/historico-precos',
          ),
          GoRoute(
            path: '/listas',
            builder: (context, state) => ShoppingListScreen(
              listId: 'default',
              onRegisterItems: (items) =>
                  context.push('/compras/nova', extra: items),
            ),
            routes: [
              GoRoute(
                path: ':id',
                builder: (context, state) {
                  final id = state.pathParameters['id']!;
                  return ShoppingListScreen(
                    listId: id,
                    onRegisterItems: (items) =>
                        context.push('/compras/nova', extra: items),
                  );
                },
              ),
            ],
          ),

          // 005 — Expenses
          GoRoute(
            path: '/despesas',
            builder: (context, state) => const ExpensesScreen(),
            routes: [
              GoRoute(
                path: 'nova',
                builder: (context, state) => QuickAddExpenseContainer(
                  initialExpense: state.extra as Expense?,
                ),
              ),
            ],
          ),
          GoRoute(
            path: '/orcamento',
            builder: (context, state) => const BudgetScreen(),
          ),
          // 006 — Bills
          GoRoute(
            path: '/contas',
            builder: (context, state) => const BillsPageContainer(),
          ),

          // 007 — Tasks / Calendar & 014 — Presets
          GoRoute(
            path: '/tarefas',
            builder: (context, state) => const CalendarPage(),
            routes: [
              GoRoute(
                path: 'sugestoes',
                builder: (context, state) => TaskPresetCatalogPage(
                  onOpenDraft: (draft) async {
                    final container = ProviderScope.containerOf(context);
                    final repository = container.read(taskRepositoryProvider);
                    final clock = container.read(clockProvider);
                    await showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      builder: (ctx) => QuickAddTaskSheet(
                        repository: repository,
                        clock: clock,
                        initialDate: draft.firstOccurrence,
                        initialDraft: draft,
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ],
      ),

      GoRoute(
        path: '/onboarding',
        builder: (context, state) => Consumer(
          builder: (context, ref, _) => OnboardingPage(
            onCompleteWithChecklist: (activate) async {
              if (activate) {
                try {
                  await ref
                      .read(dashboardLayoutControllerProvider)
                      .show(DashboardItemKind.firstHomeChecklist);
                } catch (_) {}
              }
            },
          ),
        ),
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsPage(),
        routes: [
          GoRoute(
            path: 'casa',
            builder: (context, state) => const HouseholdScreen(),
          ),
          GoRoute(
            path: 'backup',
            builder: (context, state) => const BackupMenuPage(),
            routes: [
              GoRoute(
                path: 'exportar',
                builder: (context, state) => const ExportBackupScreen(),
              ),
              GoRoute(
                path: 'importar',
                builder: (context, state) => const ImportBackupScreen(),
              ),
              GoRoute(
                path: 'apagar-tudo',
                builder: (context, state) => const WipeAllDataScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/ajustes/casa',
        builder: (context, state) => HouseholdScreen(
          initialInviteUri: state.uri.queryParameters['invite'],
        ),
      ),
      GoRoute(
        path: '/invite',
        redirect: (context, state) {
          final query = state.uri.query;
          final raw = query.isNotEmpty
              ? 'mshsync://invite?$query'
              : 'mshsync://invite';
          return '/ajustes/casa?invite=${Uri.encodeComponent(raw)}';
        },
      ),
      GoRoute(path: '/about', builder: (context, state) => const AboutPage()),

      // 002 — Products
      GoRoute(
        path: '/produtos',
        builder: (context, state) => const ProductsPage(),
        routes: [
          GoRoute(
            path: ':id',
            builder: (context, state) {
              final id = state.pathParameters['id']!;
              return ProductDetailPage(productId: id);
            },
          ),
        ],
      ),

      GoRoute(
        path: '/calendario',
        builder: (context, state) => const CalendarPage(),
      ),

      // 008 — Recipes
      GoRoute(
        path: '/receitas',
        builder: (context, state) => const RecipeListContainer(),
        routes: [
          GoRoute(
            path: 'nova',
            builder: (context, state) =>
                const RecipeDraftScreen(idGenerator: UuidV7Generator()),
          ),
          GoRoute(
            path: ':id',
            builder: (context, state) {
              final id = state.pathParameters['id']!;
              return RecipeDetailContainer(recipeId: id);
            },
            routes: [
              GoRoute(
                path: 'preparo',
                builder: (context, state) {
                  final id = state.pathParameters['id']!;
                  return RecipePreparationScreen(recipeId: id);
                },
              ),
            ],
          ),
        ],
      ),

      // 009 — OCR
      GoRoute(
        path: '/ocr',
        builder: (context, state) => OcrCaptureScreen(
          onImageCaptured: (path) {
            context.push('/ocr/revisao', extra: path);
          },
          onManualEntry: () {
            context.go('/compras/nova');
          },
        ),
        routes: [
          GoRoute(
            path: 'revisao',
            builder: (context, state) {
              final path = state.extra as String? ?? '';
              return OcrReviewContainer(imagePath: path);
            },
          ),
          GoRoute(
            path: 'benchmark',
            builder: (context, state) => const OcrBenchmarkPage(),
          ),
        ],
      ),

      // 011 — Extras
      GoRoute(
        path: '/checklist',
        builder: (context, state) => const ChecklistScreen(),
      ),
      GoRoute(
        path: '/estoque',
        builder: (context, state) => Consumer(
          builder: (context, ref, _) => StockScreen(
            onResolveOrCreateProductId: ({required name, required unit}) async {
              final productRepo = ref.read(productRepositoryProvider);
              final searchRes = await productRepo.search(name);
              final existing = searchRes.valueOrNull
                  ?.where(
                    (p) => p.canonicalName.toLowerCase() == name.toLowerCase(),
                  )
                  .firstOrNull;
              if (existing != null) return existing.id;
              final created = await productRepo.create(
                NewProduct(
                  canonicalName: name,
                  categoryId: 'cat_food',
                  defaultUnit: unit,
                ),
              );
              return created.valueOrNull?.id ?? name;
            },
            onAddToShoppingList:
                ({
                  required productId,
                  required displayName,
                  required unit,
                  required defaultListName,
                }) async {
                  final now = ref.read(clockProvider).nowUtc();
                  final repo = ref.read(shoppingListRepositoryProvider);
                  final listRes = await repo.getById('default');
                  final currentList =
                      listRes.valueOrNull ??
                      ShoppingList(
                        id: 'default',
                        name: defaultListName,
                        items: const [],
                        createdAt: now,
                      );
                  final newItem = ShoppingItem(
                    id: 'stock-${now.microsecondsSinceEpoch}',
                    rawText: '1 $displayName',
                    parsedName: displayName,
                    parsedQuantity: Quantity(1000, unit),
                    productId: productId,
                  );
                  final saveRes = await repo.save(
                    currentList.copyWith(
                      items: [...currentList.items, newItem],
                    ),
                  );
                  return saveRes.isErr
                      ? Err(saveRes.failureOrNull!)
                      : Ok(currentList.name);
                },
          ),
        ),
      ),
      GoRoute(
        path: '/busca',
        builder: (context, state) => const GlobalSearchScreen(),
      ),
      GoRoute(
        path: '/economia',
        builder: (context, state) => const EconomyScreen(),
      ),

      // 012 — Mascot and Splash
      GoRoute(
        path: '/splash',
        builder: (context, state) {
          final extraMap = state.extra is Map<String, dynamic>
              ? state.extra as Map<String, dynamic>
              : null;
          final autoTransition =
              state.uri.queryParameters['autoTransition'] == 'true' ||
              state.uri.queryParameters['auto'] == 'true' ||
              state.extra == true ||
              (extraMap?['autoTransition'] == true);
          final destination =
              extraMap?['destination'] as String? ??
              state.uri.queryParameters['destination'] ??
              '/';
          return SplashScreen(
            autoTransition: autoTransition,
            destination: destination,
          );
        },
      ),
      GoRoute(
        path: '/mascot',
        redirect: (context, state) =>
            state.matchedLocation == '/mascot' ? '/mascot/customize' : null,
        builder: (context, state) => const MascotCustomizationPage(),
        routes: [
          GoRoute(
            path: 'customize',
            builder: (context, state) => const MascotCustomizationPage(),
          ),
        ],
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      body: Center(child: Text(AppLocalizations.of(context).pageNotFound)),
    ),
  );
}
