import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_sweet_home/app/dashboard/data/drift_dashboard_layout_repository.dart';
import 'package:my_sweet_home/app/dashboard/domain/dashboard_layout_repository.dart';
import 'package:my_sweet_home/app/providers.dart';

final dashboardLayoutRepositoryProvider = Provider<DashboardLayoutRepository>((
  ref,
) {
  final db = ref.watch(databaseProvider);
  return DriftDashboardLayoutRepository(db);
});
