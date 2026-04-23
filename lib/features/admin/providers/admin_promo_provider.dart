import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:western_malabar/features/admin/models/admin_promo_model.dart';
import 'package:western_malabar/features/admin/services/admin_promo_service.dart';

final adminPromoServiceProvider = Provider<AdminPromoService>((ref) {
  return AdminPromoService(Supabase.instance.client);
});

final adminPromoDashboardProvider = FutureProvider<AdminPromoDashboard>((ref) async {
  return ref.read(adminPromoServiceProvider).fetchDashboard();
});
