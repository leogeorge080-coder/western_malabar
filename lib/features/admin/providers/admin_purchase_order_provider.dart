import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:western_malabar/features/admin/models/admin_purchase_order_model.dart';
import 'package:western_malabar/features/admin/services/admin_purchase_order_pdf_service.dart';
import 'package:western_malabar/features/admin/services/admin_purchase_order_service.dart';

final adminPurchaseOrderWindowProvider =
    StateProvider<AdminPurchaseOrderDemandWindow>(
  (ref) => AdminPurchaseOrderDemandWindow.days14,
);

final adminPurchaseOrderCoverDaysProvider = StateProvider<int>(
  (ref) => 7,
);

final adminPurchaseOrderSafetyStockProvider = StateProvider<int>(
  (ref) => 3,
);

final adminPurchaseOrderQueryProvider = Provider<AdminPurchaseOrderQuery>((ref) {
  return AdminPurchaseOrderQuery(
    demandWindow: ref.watch(adminPurchaseOrderWindowProvider),
    coverDays: ref.watch(adminPurchaseOrderCoverDaysProvider),
    safetyStock: ref.watch(adminPurchaseOrderSafetyStockProvider),
  );
});

final adminPurchaseOrderServiceProvider =
    Provider<AdminPurchaseOrderService>((ref) {
  return AdminPurchaseOrderService(Supabase.instance.client);
});

final adminPurchaseOrderPdfServiceProvider =
    Provider<AdminPurchaseOrderPdfService>((ref) {
  return const AdminPurchaseOrderPdfService();
});

final adminPurchaseOrderDashboardProvider =
    FutureProvider<AdminPurchaseOrderDashboard>((ref) async {
  final query = ref.watch(adminPurchaseOrderQueryProvider);
  return ref.read(adminPurchaseOrderServiceProvider).buildDashboard(query);
});
