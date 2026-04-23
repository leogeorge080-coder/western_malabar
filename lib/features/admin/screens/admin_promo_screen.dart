import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:western_malabar/features/admin/models/admin_promo_model.dart';
import 'package:western_malabar/features/admin/providers/admin_promo_provider.dart';
import 'package:western_malabar/shared/theme/theme.dart';
import 'package:western_malabar/shared/theme/wm_gradients.dart';

class AdminPromoScreen extends ConsumerWidget {
  const AdminPromoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboardAsync = ref.watch(adminPromoDashboardProvider);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        decoration: const BoxDecoration(
          gradient: WMGradients.pageBackground,
        ),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.maybePop(context),
                      icon: const Icon(Icons.arrow_back_ios_new_rounded),
                    ),
                    const Expanded(
                      child: Text(
                        'Promo Engine',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => ref.invalidate(adminPromoDashboardProvider),
                      icon: const Icon(Icons.refresh_rounded),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: dashboardAsync.when(
                  loading: () => const Center(
                    child: CircularProgressIndicator(
                      color: WMTheme.royalPurple,
                    ),
                  ),
                  error: (e, _) => Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'Failed to load promo engine\n$e',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  data: (dashboard) {
                    return RefreshIndicator(
                      onRefresh: () async {
                        ref.invalidate(adminPromoDashboardProvider);
                        await ref.read(adminPromoDashboardProvider.future);
                      },
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                        children: [
                          _PromoHero(dashboard: dashboard),
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            onPressed: () => _openPromoEditor(context, ref),
                            icon: const Icon(Icons.add_rounded),
                            label: const Text('Create Offer'),
                          ),
                          const SizedBox(height: 16),
                          if (dashboard.campaigns.isEmpty)
                            const _PromoEmptyState()
                          else
                            ...dashboard.campaigns.map(
                              (campaign) => Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: _CampaignCard(
                                  campaign: campaign,
                                  onEdit: () =>
                                      _openPromoEditor(context, ref, campaign: campaign),
                                  onStatusChange: (status) async {
                                    await ref
                                        .read(adminPromoServiceProvider)
                                        .updateCampaignStatus(
                                          campaignId: campaign.id,
                                          status: status,
                                        );
                                    ref.invalidate(adminPromoDashboardProvider);
                                  },
                                  onCodeStatusChange: campaign.codes.isEmpty
                                      ? null
                                      : (status) async {
                                          await ref
                                              .read(adminPromoServiceProvider)
                                              .updateCodeStatus(
                                                promoCodeId: campaign.codes.first.id,
                                                status: status,
                                              );
                                          ref.invalidate(adminPromoDashboardProvider);
                                        },
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openPromoEditor(
    BuildContext context,
    WidgetRef ref, {
    AdminPromoCampaignModel? campaign,
  }) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _PromoEditorSheet(campaign: campaign),
    );

    if (result == true) {
      ref.invalidate(adminPromoDashboardProvider);
    }
  }
}

class _PromoHero extends StatelessWidget {
  final AdminPromoDashboard dashboard;

  const _PromoHero({
    required this.dashboard,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            WMTheme.royalPurple,
            Color(0xFF8A56C9),
          ],
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x22000000),
            blurRadius: 16,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Create Offers Easily',
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Manage campaigns and promo codes on top of the promo backend foundation already in Supabase.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.84),
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _HeroPill(label: '${dashboard.totalCampaigns} campaigns'),
              _HeroPill(label: '${dashboard.activeCampaigns} active'),
              _HeroPill(label: '${dashboard.draftCampaigns} drafts'),
              _HeroPill(label: '${dashboard.totalCodes} codes'),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroPill extends StatelessWidget {
  final String label;

  const _HeroPill({
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _CampaignCard extends StatelessWidget {
  final AdminPromoCampaignModel campaign;
  final VoidCallback onEdit;
  final Future<void> Function(AdminPromoCampaignStatus status) onStatusChange;
  final Future<void> Function(AdminPromoCodeStatus status)? onCodeStatusChange;

  const _CampaignCard({
    required this.campaign,
    required this.onEdit,
    required this.onStatusChange,
    required this.onCodeStatusChange,
  });

  @override
  Widget build(BuildContext context) {
    final code = campaign.codes.isEmpty ? null : campaign.codes.first;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x10000000),
            blurRadius: 12,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      campaign.name,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    if ((campaign.description ?? '').trim().isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        campaign.description!.trim(),
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: Colors.black54,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              OutlinedButton.icon(
                onPressed: onEdit,
                icon: const Icon(Icons.edit_rounded, size: 18),
                label: const Text('Edit'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _MetricBadge(
                label: campaign.status.label,
                color: _campaignStatusBg(campaign.status),
                foreground: _campaignStatusColor(campaign.status),
              ),
              _MetricBadge(
                label: campaign.benefitSummary,
                color: const Color(0xFFF5F1FB),
                foreground: WMTheme.royalPurple,
              ),
              _MetricBadge(
                label: code == null ? 'No code' : code.code,
                color: const Color(0xFFEAF5FF),
                foreground: const Color(0xFF1565C0),
              ),
              _MetricBadge(
                label: campaign.allowedDeliveryType.label,
                color: const Color(0xFFFFF8E7),
                foreground: const Color(0xFF8A6700),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _ValueTile(
                  label: 'Min Spend',
                  value: _money(campaign.minSubtotalCents),
                  tone: _TileTone.warning,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ValueTile(
                  label: 'Stacking',
                  value: campaign.stackMode.label,
                  tone: _TileTone.info,
                ),
              ),
            ],
          ),
          if (code != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _ValueTile(
                    label: 'Code Status',
                    value: code.status.label,
                    tone: code.status == AdminPromoCodeStatus.active
                        ? _TileTone.success
                        : _TileTone.neutral,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _ValueTile(
                    label: 'Active Window',
                    value: _windowText(
                      startsAt: campaign.startsAt,
                      endsAt: campaign.endsAt,
                    ),
                    tone: _TileTone.neutral,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final status in AdminPromoCampaignStatus.values)
                _ChoiceChip(
                  label: status.label,
                  selected: status == campaign.status,
                  onTap: () {
                    onStatusChange(status);
                  },
                ),
            ],
          ),
          if (code != null && onCodeStatusChange != null) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final status in AdminPromoCodeStatus.values)
                  _ChoiceChip(
                    label: 'Code ${status.label}',
                    selected: status == code.status,
                    onTap: () {
                      onCodeStatusChange!(status);
                    },
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  static String _money(int cents) => 'GBP ${(cents / 100).toStringAsFixed(2)}';

  static String _windowText({
    required DateTime? startsAt,
    required DateTime? endsAt,
  }) {
    final format = DateFormat('dd MMM');
    if (startsAt == null && endsAt == null) return 'Always on';
    if (startsAt != null && endsAt == null) return 'From ${format.format(startsAt)}';
    if (startsAt == null && endsAt != null) return 'Until ${format.format(endsAt)}';
    return '${format.format(startsAt!)} - ${format.format(endsAt!)}';
  }

  static Color _campaignStatusBg(AdminPromoCampaignStatus status) {
    switch (status) {
      case AdminPromoCampaignStatus.active:
        return const Color(0xFFEAF8EE);
      case AdminPromoCampaignStatus.paused:
        return const Color(0xFFFFF8E7);
      case AdminPromoCampaignStatus.archived:
        return const Color(0xFFF3F4F6);
      case AdminPromoCampaignStatus.draft:
        return const Color(0xFFF5F1FB);
    }
  }

  static Color _campaignStatusColor(AdminPromoCampaignStatus status) {
    switch (status) {
      case AdminPromoCampaignStatus.active:
        return const Color(0xFF1B8E3E);
      case AdminPromoCampaignStatus.paused:
        return const Color(0xFF8A6700);
      case AdminPromoCampaignStatus.archived:
        return const Color(0xFF6B7280);
      case AdminPromoCampaignStatus.draft:
        return WMTheme.royalPurple;
    }
  }
}

class _PromoEditorSheet extends ConsumerStatefulWidget {
  final AdminPromoCampaignModel? campaign;

  const _PromoEditorSheet({
    this.campaign,
  });

  @override
  ConsumerState<_PromoEditorSheet> createState() => _PromoEditorSheetState();
}

class _PromoEditorSheetState extends ConsumerState<_PromoEditorSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _codeController;
  late final TextEditingController _valueController;
  late final TextEditingController _maxDiscountController;
  late final TextEditingController _minSpendController;
  late final TextEditingController _campaignUsageTotalController;
  late final TextEditingController _campaignUsagePerUserController;
  late final TextEditingController _codeUsageTotalController;
  late final TextEditingController _codeUsagePerUserController;

  late AdminPromoCampaignStatus _campaignStatus;
  late AdminPromoBenefitType _benefitType;
  late AdminPromoStackMode _stackMode;
  late AdminPromoDeliveryType _deliveryType;
  late AdminPromoCodeStatus _codeStatus;
  DateTime? _startsAt;
  DateTime? _endsAt;
  DateTime? _codeStartsAt;
  DateTime? _codeEndsAt;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final campaign = widget.campaign;
    final code =
        campaign == null || campaign.codes.isEmpty ? null : campaign.codes.first;

    _nameController = TextEditingController(text: campaign?.name ?? '');
    _descriptionController =
        TextEditingController(text: campaign?.description ?? '');
    _codeController = TextEditingController(text: code?.code ?? '');
    _valueController = TextEditingController(
      text: () {
        if (campaign == null) return '';
        switch (campaign.benefitType) {
          case AdminPromoBenefitType.amountOff:
            return ((campaign.amountOffCents ?? 0) / 100).toStringAsFixed(2);
          case AdminPromoBenefitType.percentOff:
            return ((campaign.percentOffBasisPoints ?? 0) / 100)
                .toStringAsFixed(0);
          case AdminPromoBenefitType.bonusPoints:
            return '${campaign.bonusPoints ?? 0}';
          case AdminPromoBenefitType.freeDelivery:
            return '';
        }
      }(),
    );
    _maxDiscountController = TextEditingController(
      text: campaign?.maxDiscountCents == null
          ? ''
          : ((campaign!.maxDiscountCents!) / 100).toStringAsFixed(2),
    );
    _minSpendController = TextEditingController(
      text: ((campaign?.minSubtotalCents ?? 0) / 100).toStringAsFixed(2),
    );
    _campaignUsageTotalController = TextEditingController(
      text: campaign?.usageLimitTotal?.toString() ?? '',
    );
    _campaignUsagePerUserController = TextEditingController(
      text: campaign?.usageLimitPerUser?.toString() ?? '',
    );
    _codeUsageTotalController = TextEditingController(
      text: code?.usageLimitTotal?.toString() ?? '',
    );
    _codeUsagePerUserController = TextEditingController(
      text: code?.usageLimitPerUser?.toString() ?? '',
    );

    _campaignStatus = campaign?.status ?? AdminPromoCampaignStatus.draft;
    _benefitType = campaign?.benefitType ?? AdminPromoBenefitType.amountOff;
    _stackMode = campaign?.stackMode ?? AdminPromoStackMode.exclusive;
    _deliveryType =
        campaign?.allowedDeliveryType ?? AdminPromoDeliveryType.all;
    _codeStatus = code?.status ?? AdminPromoCodeStatus.active;
    _startsAt = campaign?.startsAt;
    _endsAt = campaign?.endsAt;
    _codeStartsAt = code?.startsAt;
    _codeEndsAt = code?.endsAt;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _codeController.dispose();
    _valueController.dispose();
    _maxDiscountController.dispose();
    _minSpendController.dispose();
    _campaignUsageTotalController.dispose();
    _campaignUsagePerUserController.dispose();
    _codeUsageTotalController.dispose();
    _codeUsagePerUserController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.campaign != null;
    final insets = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + insets),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 5,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD9D9E3),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  isEditing ? 'Edit Offer' : 'Create Offer',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Create a campaign and one promo code in a single admin flow.',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.black54,
                  ),
                ),
                const SizedBox(height: 18),
                _TextInput(
                  controller: _nameController,
                  label: 'Campaign Name',
                ),
                const SizedBox(height: 12),
                _TextInput(
                  controller: _descriptionController,
                  label: 'Description',
                  maxLines: 3,
                ),
                const SizedBox(height: 12),
                _TextInput(
                  controller: _codeController,
                  label: 'Promo Code',
                  textCapitalization: TextCapitalization.characters,
                ),
                const SizedBox(height: 14),
                const Text(
                  'Benefit Type',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: AdminPromoBenefitType.values
                      .map(
                        (type) => _ChoiceChip(
                          label: type.label,
                          selected: type == _benefitType,
                          onTap: () => setState(() => _benefitType = type),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 12),
                if (_benefitType != AdminPromoBenefitType.freeDelivery)
                  _TextInput(
                    controller: _valueController,
                    label: _benefitLabel(_benefitType),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                  ),
                if (_benefitType == AdminPromoBenefitType.percentOff) ...[
                  const SizedBox(height: 12),
                  _TextInput(
                    controller: _maxDiscountController,
                    label: 'Max Discount (GBP, optional)',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                _TextInput(
                  controller: _minSpendController,
                  label: 'Minimum Spend (GBP)',
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                ),
                const SizedBox(height: 14),
                _EnumDropdown<AdminPromoDeliveryType>(
                  label: 'Delivery Type',
                  value: _deliveryType,
                  values: AdminPromoDeliveryType.values,
                  itemLabel: (value) => value.label,
                  onChanged: (value) => setState(() => _deliveryType = value),
                ),
                const SizedBox(height: 12),
                _EnumDropdown<AdminPromoStackMode>(
                  label: 'Stacking Mode',
                  value: _stackMode,
                  values: AdminPromoStackMode.values,
                  itemLabel: (value) => value.label,
                  onChanged: (value) => setState(() => _stackMode = value),
                ),
                const SizedBox(height: 12),
                _EnumDropdown<AdminPromoCampaignStatus>(
                  label: 'Campaign Status',
                  value: _campaignStatus,
                  values: AdminPromoCampaignStatus.values,
                  itemLabel: (value) => value.label,
                  onChanged: (value) => setState(() => _campaignStatus = value),
                ),
                const SizedBox(height: 12),
                _EnumDropdown<AdminPromoCodeStatus>(
                  label: 'Code Status',
                  value: _codeStatus,
                  values: AdminPromoCodeStatus.values,
                  itemLabel: (value) => value.label,
                  onChanged: (value) => setState(() => _codeStatus = value),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _TextInput(
                        controller: _campaignUsageTotalController,
                        label: 'Campaign Total Limit',
                        keyboardType: TextInputType.number,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _TextInput(
                        controller: _campaignUsagePerUserController,
                        label: 'Campaign Per User',
                        keyboardType: TextInputType.number,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _TextInput(
                        controller: _codeUsageTotalController,
                        label: 'Code Total Limit',
                        keyboardType: TextInputType.number,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _TextInput(
                        controller: _codeUsagePerUserController,
                        label: 'Code Per User',
                        keyboardType: TextInputType.number,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _DateRow(
                  label: 'Campaign Window',
                  start: _startsAt,
                  end: _endsAt,
                  onPickStart: () async {
                    final value = await _pickDate(context, _startsAt);
                    if (value == null) return;
                    setState(() => _startsAt = value);
                  },
                  onPickEnd: () async {
                    final value = await _pickDate(context, _endsAt);
                    if (value == null) return;
                    setState(() => _endsAt = value);
                  },
                  onClear: () => setState(() {
                    _startsAt = null;
                    _endsAt = null;
                  }),
                ),
                const SizedBox(height: 12),
                _DateRow(
                  label: 'Code Window',
                  start: _codeStartsAt,
                  end: _codeEndsAt,
                  onPickStart: () async {
                    final value = await _pickDate(context, _codeStartsAt);
                    if (value == null) return;
                    setState(() => _codeStartsAt = value);
                  },
                  onPickEnd: () async {
                    final value = await _pickDate(context, _codeEndsAt);
                    if (value == null) return;
                    setState(() => _codeEndsAt = value);
                  },
                  onClear: () => setState(() {
                    _codeStartsAt = null;
                    _codeEndsAt = null;
                  }),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.save_rounded),
                    label: Text(_saving ? 'Saving' : 'Save Offer'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    final code = _codeController.text.trim().toUpperCase();
    if (name.isEmpty || code.isEmpty) {
      _showError('Campaign name and promo code are required');
      return;
    }

    final valueInput = _valueController.text.trim();
    final amountOffCents = _benefitType == AdminPromoBenefitType.amountOff
        ? _moneyToCents(valueInput)
        : null;
    final percentOffBasisPoints =
        _benefitType == AdminPromoBenefitType.percentOff
            ? _percentToBasisPoints(valueInput)
            : null;
    final bonusPoints = _benefitType == AdminPromoBenefitType.bonusPoints
        ? int.tryParse(valueInput)
        : null;

    if (_benefitType != AdminPromoBenefitType.freeDelivery &&
        (valueInput.isEmpty ||
            (amountOffCents == null &&
                percentOffBasisPoints == null &&
                bonusPoints == null))) {
      _showError('Enter a valid benefit value');
      return;
    }

    setState(() => _saving = true);
    try {
      await ref.read(adminPromoServiceProvider).upsertPromo(
            AdminPromoUpsertInput(
              campaignId: widget.campaign?.id,
              promoCodeId: widget.campaign == null || widget.campaign!.codes.isEmpty
                  ? null
                  : widget.campaign!.codes.first.id,
              name: name,
              description: _descriptionController.text.trim(),
              campaignStatus: _campaignStatus,
              benefitType: _benefitType,
              amountOffCents: amountOffCents,
              percentOffBasisPoints: percentOffBasisPoints,
              maxDiscountCents: _benefitType == AdminPromoBenefitType.percentOff
                  ? _moneyToCents(_maxDiscountController.text.trim())
                  : null,
              bonusPoints: bonusPoints,
              minSubtotalCents: _moneyToCents(_minSpendController.text.trim()) ?? 0,
              allowedDeliveryType: _deliveryType,
              stackMode: _stackMode,
              usageLimitTotal:
                  int.tryParse(_campaignUsageTotalController.text.trim()),
              usageLimitPerUser:
                  int.tryParse(_campaignUsagePerUserController.text.trim()),
              startsAt: _startsAt,
              endsAt: _endsAt,
              code: code,
              codeStatus: _codeStatus,
              codeUsageLimitTotal:
                  int.tryParse(_codeUsageTotalController.text.trim()),
              codeUsageLimitPerUser:
                  int.tryParse(_codeUsagePerUserController.text.trim()),
              codeStartsAt: _codeStartsAt,
              codeEndsAt: _codeEndsAt,
            ),
          );

      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      _showError('Failed to save offer: $e');
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  static String _benefitLabel(AdminPromoBenefitType type) {
    switch (type) {
      case AdminPromoBenefitType.amountOff:
        return 'Amount Off (GBP)';
      case AdminPromoBenefitType.percentOff:
        return 'Percent Off';
      case AdminPromoBenefitType.bonusPoints:
        return 'Bonus Points';
      case AdminPromoBenefitType.freeDelivery:
        return 'Benefit Value';
    }
  }

  static int? _moneyToCents(String raw) {
    if (raw.trim().isEmpty) return null;
    final value = double.tryParse(raw.trim());
    if (value == null) return null;
    return (value * 100).round();
  }

  static int? _percentToBasisPoints(String raw) {
    if (raw.trim().isEmpty) return null;
    final value = double.tryParse(raw.trim());
    if (value == null) return null;
    return (value * 100).round();
  }

  static Future<DateTime?> _pickDate(
    BuildContext context,
    DateTime? initial,
  ) async {
    final now = DateTime.now();
    return showDatePicker(
      context: context,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 3),
      initialDate: initial ?? now,
    );
  }
}

class _TextInput extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final int maxLines;
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;

  const _TextInput({
    required this.controller,
    required this.label,
    this.maxLines = 1,
    this.keyboardType,
    this.textCapitalization = TextCapitalization.none,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: keyboardType,
      textCapitalization: textCapitalization,
      decoration: InputDecoration(
        labelText: label,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
    );
  }
}

class _EnumDropdown<T> extends StatelessWidget {
  final String label;
  final T value;
  final List<T> values;
  final String Function(T value) itemLabel;
  final ValueChanged<T> onChanged;

  const _EnumDropdown({
    required this.label,
    required this.value,
    required this.values,
    required this.itemLabel,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<T>(
      value: value,
      decoration: InputDecoration(
        labelText: label,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      items: values
          .map(
            (item) => DropdownMenuItem<T>(
              value: item,
              child: Text(itemLabel(item)),
            ),
          )
          .toList(),
      onChanged: (next) {
        if (next == null) return;
        onChanged(next);
      },
    );
  }
}

class _DateRow extends StatelessWidget {
  final String label;
  final DateTime? start;
  final DateTime? end;
  final VoidCallback onPickStart;
  final VoidCallback onPickEnd;
  final VoidCallback onClear;

  const _DateRow({
    required this.label,
    required this.start,
    required this.end,
    required this.onPickStart,
    required this.onPickEnd,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final format = DateFormat('dd MMM yyyy');
    final text = [
      if (start != null) 'From ${format.format(start!)}',
      if (end != null) 'Until ${format.format(end!)}',
      if (start == null && end == null) 'Always on',
    ].join('  ');

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            text,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: Colors.black54,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton(
                onPressed: onPickStart,
                child: const Text('Pick Start'),
              ),
              OutlinedButton(
                onPressed: onPickEnd,
                child: const Text('Pick End'),
              ),
              TextButton(
                onPressed: onClear,
                child: const Text('Clear'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ValueTile extends StatelessWidget {
  final String label;
  final String value;
  final _TileTone tone;

  const _ValueTile({
    required this.label,
    required this.value,
    required this.tone,
  });

  @override
  Widget build(BuildContext context) {
    late final Color background;
    late final Color foreground;

    switch (tone) {
      case _TileTone.neutral:
        background = const Color(0xFFF3F4F6);
        foreground = const Color(0xFF374151);
        break;
      case _TileTone.success:
        background = const Color(0xFFEAF8EE);
        foreground = const Color(0xFF1B8E3E);
        break;
      case _TileTone.info:
        background = const Color(0xFFEAF5FF);
        foreground = const Color(0xFF1565C0);
        break;
      case _TileTone.warning:
        background = const Color(0xFFFFF8E7);
        foreground = const Color(0xFF8A6700);
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color: Colors.black54,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: foreground,
            ),
          ),
        ],
      ),
    );
  }
}

enum _TileTone { neutral, success, info, warning }

class _MetricBadge extends StatelessWidget {
  final String label;
  final Color color;
  final Color foreground;

  const _MetricBadge({
    required this.label,
    required this.color,
    required this.foreground,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: foreground,
        ),
      ),
    );
  }
}

class _ChoiceChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ChoiceChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? WMTheme.royalPurple : Colors.white,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected ? WMTheme.royalPurple : const Color(0xFFE3DAEF),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: selected ? Colors.white : WMTheme.royalPurple,
            ),
          ),
        ),
      ),
    );
  }
}

class _PromoEmptyState extends StatelessWidget {
  const _PromoEmptyState();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x10000000),
            blurRadius: 12,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: const Text(
        'No campaigns yet. Create your first offer and it will appear here.',
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: Colors.black54,
          height: 1.4,
        ),
      ),
    );
  }
}
