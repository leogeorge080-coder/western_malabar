import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:western_malabar/features/admin/models/admin_stock_report_model.dart';
import 'package:western_malabar/features/admin/providers/admin_products_provider.dart';
import 'package:western_malabar/features/admin/services/admin_stock_report_service.dart';

final adminStockReportThresholdProvider = StateProvider<int>(
  (ref) => 5,
);

final adminStockReportFilterProvider = StateProvider<AdminStockReportFilter>(
  (ref) => AdminStockReportFilter.all,
);

final adminStockReportQueryProvider = Provider<AdminStockReportQuery>((ref) {
  return AdminStockReportQuery(
    lowStockThreshold: ref.watch(adminStockReportThresholdProvider),
    filter: ref.watch(adminStockReportFilterProvider),
  );
});

final adminStockReportServiceProvider = Provider<AdminStockReportService>((ref) {
  return AdminStockReportService(ref.read(adminProductsServiceProvider));
});

final adminStockReportDashboardProvider =
    FutureProvider<AdminStockReportDashboard>((ref) async {
  final query = ref.watch(adminStockReportQueryProvider);
  return ref.read(adminStockReportServiceProvider).buildDashboard(query);
});
