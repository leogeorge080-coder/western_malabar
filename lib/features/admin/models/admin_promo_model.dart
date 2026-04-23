enum AdminPromoCampaignStatus {
  draft('draft', 'Draft'),
  active('active', 'Active'),
  paused('paused', 'Paused'),
  archived('archived', 'Archived');

  const AdminPromoCampaignStatus(this.value, this.label);

  final String value;
  final String label;

  static AdminPromoCampaignStatus fromValue(String raw) {
    return AdminPromoCampaignStatus.values.firstWhere(
      (status) => status.value == raw,
      orElse: () => AdminPromoCampaignStatus.draft,
    );
  }
}

enum AdminPromoBenefitType {
  amountOff('amount_off', 'Amount Off'),
  percentOff('percent_off', 'Percent Off'),
  freeDelivery('free_delivery', 'Free Delivery'),
  bonusPoints('bonus_points', 'Bonus Points');

  const AdminPromoBenefitType(this.value, this.label);

  final String value;
  final String label;

  static AdminPromoBenefitType fromValue(String raw) {
    return AdminPromoBenefitType.values.firstWhere(
      (type) => type.value == raw,
      orElse: () => AdminPromoBenefitType.amountOff,
    );
  }
}

enum AdminPromoStackMode {
  exclusive('exclusive', 'Exclusive'),
  stackableWithLoyalty('stackable_with_loyalty', 'Stack With Loyalty'),
  stackableAll('stackable_all', 'Stack With All');

  const AdminPromoStackMode(this.value, this.label);

  final String value;
  final String label;

  static AdminPromoStackMode fromValue(String raw) {
    return AdminPromoStackMode.values.firstWhere(
      (mode) => mode.value == raw,
      orElse: () => AdminPromoStackMode.exclusive,
    );
  }
}

enum AdminPromoDeliveryType {
  all('', 'All Delivery Types'),
  homeDelivery('home_delivery', 'Home Delivery'),
  localPickup('local_pickup', 'Local Pickup');

  const AdminPromoDeliveryType(this.value, this.label);

  final String value;
  final String label;

  static AdminPromoDeliveryType fromValue(String? raw) {
    return AdminPromoDeliveryType.values.firstWhere(
      (type) => type.value == (raw ?? ''),
      orElse: () => AdminPromoDeliveryType.all,
    );
  }
}

enum AdminPromoCodeStatus {
  active('active', 'Active'),
  disabled('disabled', 'Disabled');

  const AdminPromoCodeStatus(this.value, this.label);

  final String value;
  final String label;

  static AdminPromoCodeStatus fromValue(String raw) {
    return AdminPromoCodeStatus.values.firstWhere(
      (status) => status.value == raw,
      orElse: () => AdminPromoCodeStatus.active,
    );
  }
}

class AdminPromoCodeModel {
  final String id;
  final String campaignId;
  final String code;
  final String normalizedCode;
  final AdminPromoCodeStatus status;
  final int? usageLimitTotal;
  final int? usageLimitPerUser;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final DateTime createdAt;

  const AdminPromoCodeModel({
    required this.id,
    required this.campaignId,
    required this.code,
    required this.normalizedCode,
    required this.status,
    required this.usageLimitTotal,
    required this.usageLimitPerUser,
    required this.startsAt,
    required this.endsAt,
    required this.createdAt,
  });

  factory AdminPromoCodeModel.fromMap(Map<String, dynamic> map) {
    return AdminPromoCodeModel(
      id: (map['id'] ?? '').toString(),
      campaignId: (map['campaign_id'] ?? '').toString(),
      code: (map['code'] ?? '').toString(),
      normalizedCode: (map['normalized_code'] ?? '').toString(),
      status: AdminPromoCodeStatus.fromValue(
        (map['status'] ?? '').toString(),
      ),
      usageLimitTotal: (map['usage_limit_total'] as num?)?.toInt(),
      usageLimitPerUser: (map['usage_limit_per_user'] as num?)?.toInt(),
      startsAt: map['starts_at'] != null
          ? DateTime.tryParse(map['starts_at'].toString())
          : null,
      endsAt: map['ends_at'] != null
          ? DateTime.tryParse(map['ends_at'].toString())
          : null,
      createdAt: DateTime.tryParse(
            (map['created_at'] ?? '').toString(),
          ) ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}

class AdminPromoCampaignModel {
  final String id;
  final String name;
  final String? description;
  final AdminPromoCampaignStatus status;
  final AdminPromoBenefitType benefitType;
  final int? amountOffCents;
  final int? percentOffBasisPoints;
  final int? maxDiscountCents;
  final int? bonusPoints;
  final int minSubtotalCents;
  final AdminPromoDeliveryType allowedDeliveryType;
  final AdminPromoStackMode stackMode;
  final int? usageLimitTotal;
  final int? usageLimitPerUser;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<AdminPromoCodeModel> codes;

  const AdminPromoCampaignModel({
    required this.id,
    required this.name,
    required this.description,
    required this.status,
    required this.benefitType,
    required this.amountOffCents,
    required this.percentOffBasisPoints,
    required this.maxDiscountCents,
    required this.bonusPoints,
    required this.minSubtotalCents,
    required this.allowedDeliveryType,
    required this.stackMode,
    required this.usageLimitTotal,
    required this.usageLimitPerUser,
    required this.startsAt,
    required this.endsAt,
    required this.createdAt,
    required this.updatedAt,
    required this.codes,
  });

  factory AdminPromoCampaignModel.fromMap(
    Map<String, dynamic> map, {
    required List<AdminPromoCodeModel> codes,
  }) {
    return AdminPromoCampaignModel(
      id: (map['id'] ?? '').toString(),
      name: (map['name'] ?? '').toString(),
      description: map['description']?.toString(),
      status: AdminPromoCampaignStatus.fromValue(
        (map['status'] ?? '').toString(),
      ),
      benefitType: AdminPromoBenefitType.fromValue(
        (map['benefit_type'] ?? '').toString(),
      ),
      amountOffCents: (map['amount_off_cents'] as num?)?.toInt(),
      percentOffBasisPoints: (map['percent_off_basis_points'] as num?)?.toInt(),
      maxDiscountCents: (map['max_discount_cents'] as num?)?.toInt(),
      bonusPoints: (map['bonus_points'] as num?)?.toInt(),
      minSubtotalCents: (map['min_subtotal_cents'] as num?)?.toInt() ?? 0,
      allowedDeliveryType: AdminPromoDeliveryType.fromValue(
        map['allowed_delivery_type']?.toString(),
      ),
      stackMode: AdminPromoStackMode.fromValue(
        (map['stack_mode'] ?? '').toString(),
      ),
      usageLimitTotal: (map['usage_limit_total'] as num?)?.toInt(),
      usageLimitPerUser: (map['usage_limit_per_user'] as num?)?.toInt(),
      startsAt: map['starts_at'] != null
          ? DateTime.tryParse(map['starts_at'].toString())
          : null,
      endsAt: map['ends_at'] != null
          ? DateTime.tryParse(map['ends_at'].toString())
          : null,
      createdAt: DateTime.tryParse(
            (map['created_at'] ?? '').toString(),
          ) ??
          DateTime.fromMillisecondsSinceEpoch(0),
      updatedAt: DateTime.tryParse(
            (map['updated_at'] ?? '').toString(),
          ) ??
          DateTime.fromMillisecondsSinceEpoch(0),
      codes: codes,
    );
  }

  String get benefitSummary {
    switch (benefitType) {
      case AdminPromoBenefitType.amountOff:
        final value = ((amountOffCents ?? 0) / 100).toStringAsFixed(2);
        return 'GBP $value off';
      case AdminPromoBenefitType.percentOff:
        final value = ((percentOffBasisPoints ?? 0) / 100).toStringAsFixed(0);
        return '$value% off';
      case AdminPromoBenefitType.freeDelivery:
        return 'Free delivery';
      case AdminPromoBenefitType.bonusPoints:
        return '${bonusPoints ?? 0} bonus points';
    }
  }
}

class AdminPromoDashboard {
  final List<AdminPromoCampaignModel> campaigns;

  const AdminPromoDashboard({
    required this.campaigns,
  });

  int get totalCampaigns => campaigns.length;

  int get activeCampaigns =>
      campaigns.where((campaign) => campaign.status == AdminPromoCampaignStatus.active).length;

  int get draftCampaigns =>
      campaigns.where((campaign) => campaign.status == AdminPromoCampaignStatus.draft).length;

  int get totalCodes =>
      campaigns.fold<int>(0, (sum, campaign) => sum + campaign.codes.length);
}

class AdminPromoUpsertInput {
  final String? campaignId;
  final String? promoCodeId;
  final String name;
  final String? description;
  final AdminPromoCampaignStatus campaignStatus;
  final AdminPromoBenefitType benefitType;
  final int? amountOffCents;
  final int? percentOffBasisPoints;
  final int? maxDiscountCents;
  final int? bonusPoints;
  final int minSubtotalCents;
  final AdminPromoDeliveryType allowedDeliveryType;
  final AdminPromoStackMode stackMode;
  final int? usageLimitTotal;
  final int? usageLimitPerUser;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final String code;
  final AdminPromoCodeStatus codeStatus;
  final int? codeUsageLimitTotal;
  final int? codeUsageLimitPerUser;
  final DateTime? codeStartsAt;
  final DateTime? codeEndsAt;

  const AdminPromoUpsertInput({
    required this.campaignId,
    required this.promoCodeId,
    required this.name,
    required this.description,
    required this.campaignStatus,
    required this.benefitType,
    required this.amountOffCents,
    required this.percentOffBasisPoints,
    required this.maxDiscountCents,
    required this.bonusPoints,
    required this.minSubtotalCents,
    required this.allowedDeliveryType,
    required this.stackMode,
    required this.usageLimitTotal,
    required this.usageLimitPerUser,
    required this.startsAt,
    required this.endsAt,
    required this.code,
    required this.codeStatus,
    required this.codeUsageLimitTotal,
    required this.codeUsageLimitPerUser,
    required this.codeStartsAt,
    required this.codeEndsAt,
  });
}
