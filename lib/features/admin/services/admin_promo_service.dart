import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:western_malabar/features/admin/models/admin_promo_model.dart';

class AdminPromoService {
  final SupabaseClient supabase;

  const AdminPromoService(this.supabase);

  Future<AdminPromoDashboard> fetchDashboard() async {
    final campaignRows = await supabase
        .from('promo_campaigns')
        .select('''
          id,
          name,
          description,
          status,
          benefit_type,
          amount_off_cents,
          percent_off_basis_points,
          max_discount_cents,
          bonus_points,
          min_subtotal_cents,
          allowed_delivery_type,
          stack_mode,
          usage_limit_total,
          usage_limit_per_user,
          starts_at,
          ends_at,
          created_at,
          updated_at
        ''')
        .order('created_at', ascending: false);

    final codeRows = await supabase
        .from('promo_codes')
        .select('''
          id,
          campaign_id,
          code,
          normalized_code,
          status,
          usage_limit_total,
          usage_limit_per_user,
          starts_at,
          ends_at,
          created_at
        ''')
        .order('created_at', ascending: false);

    final codesByCampaignId = <String, List<AdminPromoCodeModel>>{};
    for (final raw in codeRows as List) {
      final code = AdminPromoCodeModel.fromMap(Map<String, dynamic>.from(raw as Map));
      codesByCampaignId.putIfAbsent(code.campaignId, () => []).add(code);
    }

    final campaigns = (campaignRows as List)
        .map((raw) {
          final map = Map<String, dynamic>.from(raw as Map);
          final id = (map['id'] ?? '').toString();
          return AdminPromoCampaignModel.fromMap(
            map,
            codes: codesByCampaignId[id] ?? const [],
          );
        })
        .toList();

    return AdminPromoDashboard(campaigns: campaigns);
  }

  Future<void> upsertPromo(AdminPromoUpsertInput input) async {
    final cleanDescription = (input.description ?? '').trim();
    final campaignPayload = {
      'name': input.name.trim(),
      'description': cleanDescription.isEmpty ? null : cleanDescription,
      'status': input.campaignStatus.value,
      'benefit_type': input.benefitType.value,
      'amount_off_cents': input.benefitType == AdminPromoBenefitType.amountOff
          ? input.amountOffCents
          : null,
      'percent_off_basis_points':
          input.benefitType == AdminPromoBenefitType.percentOff
              ? input.percentOffBasisPoints
              : null,
      'max_discount_cents':
          input.benefitType == AdminPromoBenefitType.percentOff
              ? input.maxDiscountCents
              : null,
      'bonus_points': input.benefitType == AdminPromoBenefitType.bonusPoints
          ? input.bonusPoints
          : null,
      'min_subtotal_cents': input.minSubtotalCents,
      'allowed_delivery_type': input.allowedDeliveryType.value.isEmpty
          ? null
          : input.allowedDeliveryType.value,
      'stack_mode': input.stackMode.value,
      'usage_limit_total': input.usageLimitTotal,
      'usage_limit_per_user': input.usageLimitPerUser,
      'starts_at': input.startsAt?.toIso8601String(),
      'ends_at': input.endsAt?.toIso8601String(),
    };

    String campaignId = input.campaignId ?? '';

    if (campaignId.isEmpty) {
      final inserted = await supabase
          .from('promo_campaigns')
          .insert(campaignPayload)
          .select('id')
          .single();
      campaignId = (inserted['id'] ?? '').toString();
    } else {
      await supabase
          .from('promo_campaigns')
          .update(campaignPayload)
          .eq('id', campaignId);
    }

    final cleanCode = input.code.trim().toUpperCase();
    final codePayload = {
      'campaign_id': campaignId,
      'code': cleanCode,
      'normalized_code': cleanCode,
      'status': input.codeStatus.value,
      'usage_limit_total': input.codeUsageLimitTotal,
      'usage_limit_per_user': input.codeUsageLimitPerUser,
      'starts_at': input.codeStartsAt?.toIso8601String(),
      'ends_at': input.codeEndsAt?.toIso8601String(),
    };

    if ((input.promoCodeId ?? '').isEmpty) {
      await supabase.from('promo_codes').insert(codePayload);
    } else {
      await supabase
          .from('promo_codes')
          .update(codePayload)
          .eq('id', input.promoCodeId!);
    }
  }

  Future<void> updateCampaignStatus({
    required String campaignId,
    required AdminPromoCampaignStatus status,
  }) async {
    await supabase
        .from('promo_campaigns')
        .update({'status': status.value}).eq('id', campaignId);
  }

  Future<void> updateCodeStatus({
    required String promoCodeId,
    required AdminPromoCodeStatus status,
  }) async {
    await supabase
        .from('promo_codes')
        .update({'status': status.value}).eq('id', promoCodeId);
  }
}
