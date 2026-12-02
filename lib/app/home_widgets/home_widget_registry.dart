import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_sweet_home/app/home_widgets/builders/due_bills_snapshot_builder.dart';
import 'package:my_sweet_home/app/home_widgets/builders/month_balance_snapshot_builder.dart';
import 'package:my_sweet_home/core/home_widgets/home_widget_sync_coordinator.dart';
import 'package:my_sweet_home/features/bills/data/bills_repository_provider.dart';
import 'package:my_sweet_home/features/expenses/data/expense_providers.dart';

/// Builds the list of [HomeWidgetSnapshotBuilder] instances wired to feature
/// repositories via Riverpod [ref].
List<HomeWidgetSnapshotBuilder> buildAppHomeWidgetSnapshotBuilders(Ref ref) =>
    <HomeWidgetSnapshotBuilder>[
      MonthBalanceSnapshotBuilder(
        monthSummaryRepository: ref.watch(monthSummaryRepositoryProvider),
      ),
      DueBillsSnapshotBuilder(
        billRepository: ref.watch(billRepositoryProvider),
        paymentRepository: ref.watch(billPaymentRepositoryProvider),
      ),
    ];
