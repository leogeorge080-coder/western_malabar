import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:western_malabar/features/admin/models/admin_purchase_order_model.dart';
import 'package:western_malabar/features/admin/providers/admin_purchase_order_provider.dart';
import 'package:western_malabar/shared/theme/theme.dart';
import 'package:western_malabar/shared/theme/wm_gradients.dart';

class AdminPurchaseOrdersScreen extends ConsumerStatefulWidget {
  const AdminPurchaseOrdersScreen({super.key});

  @override
  ConsumerState<AdminPurchaseOrdersScreen> createState() =>
      _AdminPurchaseOrdersScreenState();
}

class _AdminPurchaseOrdersScreenState
    extends ConsumerState<AdminPurchaseOrdersScreen> {
  final TextEditingController _searchController = TextEditingController();
  final Map<String, int> _editedQuantities = <String, int>{};
  String? _exportingBrandId;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  int _effectiveQty(AdminPurchaseOrderLine line) {
    return _editedQuantities[line.productId] ?? line.suggestedOrderQty;
  }

  void _setQty(AdminPurchaseOrderLine line, int qty) {
    final safeQty = qty < 0 ? 0 : qty;
    setState(() {
      _editedQuantities[line.productId] = safeQty;
    });
  }

  List<AdminPurchaseOrderBrandSection> _filteredBrands(
    List<AdminPurchaseOrderBrandSection> brands,
  ) {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) return brands;

    return brands
        .map((brand) {
          final matchingLines = brand.lines.where((line) {
            final searchable = [
              brand.brandName,
              line.productName,
              line.barcode ?? '',
            ].join(' ').toLowerCase();
            return searchable.contains(query);
          }).toList();

          if (matchingLines.isEmpty) return null;

          return AdminPurchaseOrderBrandSection(
            brandId: brand.brandId,
            brandName: brand.brandName,
            lines: matchingLines,
          );
        })
        .whereType<AdminPurchaseOrderBrandSection>()
        .toList();
  }

  Future<void> _editQtyDialog(AdminPurchaseOrderLine line) async {
    final controller = TextEditingController(text: '${_effectiveQty(line)}');
    final parsed = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Edit Order Qty'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              line.productName,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Final Qty',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(context).pop(int.tryParse(controller.text.trim()) ?? 0);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (parsed == null) return;
    _setQty(line, parsed);
  }

  Future<void> _exportBrandPdf(
    AdminPurchaseOrderBrandSection brand,
    AdminPurchaseOrderQuery query,
  ) async {
    setState(() => _exportingBrandId = brand.brandId);
    try {
      await ref.read(adminPurchaseOrderPdfServiceProvider).exportBrandSectionPdf(
            section: brand,
            query: query,
            editedQuantities: _editedQuantities,
          );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('PDF export failed: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _exportingBrandId = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final dashboardAsync = ref.watch(adminPurchaseOrderDashboardProvider);
    final query = ref.watch(adminPurchaseOrderQueryProvider);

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
                        'Purchase Orders',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () =>
                          ref.invalidate(adminPurchaseOrderDashboardProvider),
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
                        'Failed to load purchase order demand\n$e',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  data: (dashboard) {
                    final visibleBrands = _filteredBrands(dashboard.brands);
                    final totals = _DashboardTotals.fromBrands(
                      brands: visibleBrands,
                      editedQuantities: _editedQuantities,
                    );

                    return RefreshIndicator(
                      onRefresh: () async {
                        ref.invalidate(adminPurchaseOrderDashboardProvider);
                        await ref.read(adminPurchaseOrderDashboardProvider.future);
                      },
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                        children: [
                          _PurchaseOrderHero(
                            query: query,
                            totals: totals,
                          ),
                          const SizedBox(height: 16),
                          _ControlsCard(
                            searchController: _searchController,
                            onSearchChanged: (_) => setState(() {}),
                            window: query.demandWindow,
                            onWindowChanged: (window) {
                              ref.read(adminPurchaseOrderWindowProvider.notifier).state =
                                  window;
                            },
                            coverDays: query.coverDays,
                            onCoverDaysChanged: (value) {
                              ref.read(adminPurchaseOrderCoverDaysProvider.notifier).state =
                                  value;
                            },
                            safetyStock: query.safetyStock,
                            onIncreaseSafety: () {
                              ref.read(adminPurchaseOrderSafetyStockProvider.notifier).state =
                                  query.safetyStock + 1;
                            },
                            onDecreaseSafety: () {
                              if (query.safetyStock <= 0) return;
                              ref.read(adminPurchaseOrderSafetyStockProvider.notifier).state =
                                  query.safetyStock - 1;
                            },
                          ),
                          const SizedBox(height: 16),
                          if (visibleBrands.isEmpty)
                            const _EmptyStateCard()
                          else
                            ...visibleBrands.map(
                              (brand) => Padding(
                                padding: const EdgeInsets.only(bottom: 14),
                                child: _BrandSectionCard(
                                  brand: brand,
                                  exporting: _exportingBrandId == brand.brandId,
                                  effectiveQty: _effectiveQty,
                                  onDecreaseQty: (line) =>
                                      _setQty(line, _effectiveQty(line) - 1),
                                  onIncreaseQty: (line) =>
                                      _setQty(line, _effectiveQty(line) + 1),
                                  onEditQty: _editQtyDialog,
                                  onExportTap: () => _exportBrandPdf(brand, query),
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
}

class _PurchaseOrderHero extends StatelessWidget {
  final AdminPurchaseOrderQuery query;
  final _DashboardTotals totals;

  const _PurchaseOrderHero({
    required this.query,
    required this.totals,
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
            'Demand-Based Replenishment',
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Buffered planning using delivered demand, pipeline orders, stock on hand, and editable reorder quantities.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.82),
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
              _HeroPill(label: query.demandWindow.label),
              _HeroPill(label: '${query.coverDays}-day cover'),
              _HeroPill(label: 'Safety stock ${query.safetyStock}'),
              _HeroPill(label: '${totals.brandCount} brands'),
              _HeroPill(label: '${totals.skuCount} SKUs'),
              _HeroPill(label: '${totals.finalQty} units'),
              _HeroPill(label: _money(totals.finalCostCents)),
            ],
          ),
        ],
      ),
    );
  }

  static String _money(int cents) => 'GBP ${(cents / 100).toStringAsFixed(2)}';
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

class _ControlsCard extends StatelessWidget {
  final TextEditingController searchController;
  final ValueChanged<String> onSearchChanged;
  final AdminPurchaseOrderDemandWindow window;
  final ValueChanged<AdminPurchaseOrderDemandWindow> onWindowChanged;
  final int coverDays;
  final ValueChanged<int> onCoverDaysChanged;
  final int safetyStock;
  final VoidCallback onIncreaseSafety;
  final VoidCallback onDecreaseSafety;

  const _ControlsCard({
    required this.searchController,
    required this.onSearchChanged,
    required this.window,
    required this.onWindowChanged,
    required this.coverDays,
    required this.onCoverDaysChanged,
    required this.safetyStock,
    required this.onIncreaseSafety,
    required this.onDecreaseSafety,
  });

  @override
  Widget build(BuildContext context) {
    return _SectionCard(
      title: 'Planning Controls',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: searchController,
            onChanged: onSearchChanged,
            decoration: InputDecoration(
              hintText: 'Search by brand, product, or barcode',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: searchController.text.isEmpty
                  ? null
                  : IconButton(
                      onPressed: () {
                        searchController.clear();
                        onSearchChanged('');
                      },
                      icon: const Icon(Icons.close_rounded),
                    ),
              filled: true,
              fillColor: const Color(0xFFF9FAFB),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Demand Window',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: AdminPurchaseOrderDemandWindow.values
                .map(
                  (option) => _ChoiceChip(
                    label: option.label,
                    selected: option == window,
                    onTap: () => onWindowChanged(option),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 14),
          const Text(
            'Cover Days',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [5, 6, 7]
                .map(
                  (value) => _ChoiceChip(
                    label: '$value Days',
                    selected: value == coverDays,
                    onTap: () => onCoverDaysChanged(value),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 14),
          const Text(
            'Safety Stock',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              IconButton.filledTonal(
                onPressed: onDecreaseSafety,
                icon: const Icon(Icons.remove_rounded),
              ),
              const SizedBox(width: 12),
              Text(
                '$safetyStock',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(width: 12),
              IconButton.filled(
                onPressed: onIncreaseSafety,
                icon: const Icon(Icons.add_rounded),
              ),
            ],
          ),
        ],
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
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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

class _BrandSectionCard extends StatelessWidget {
  final AdminPurchaseOrderBrandSection brand;
  final bool exporting;
  final int Function(AdminPurchaseOrderLine line) effectiveQty;
  final ValueChanged<AdminPurchaseOrderLine> onDecreaseQty;
  final ValueChanged<AdminPurchaseOrderLine> onIncreaseQty;
  final ValueChanged<AdminPurchaseOrderLine> onEditQty;
  final VoidCallback onExportTap;

  const _BrandSectionCard({
    required this.brand,
    required this.exporting,
    required this.effectiveQty,
    required this.onDecreaseQty,
    required this.onIncreaseQty,
    required this.onEditQty,
    required this.onExportTap,
  });

  @override
  Widget build(BuildContext context) {
    final totalQty =
        brand.lines.fold<int>(0, (sum, line) => sum + effectiveQty(line));
    final totalCost = brand.lines.fold<int>(
      0,
      (sum, line) => sum + line.estimatedCostForQty(effectiveQty(line)),
    );

    return _SectionCard(
      title: brand.brandName,
      trailing: FilledButton.icon(
        onPressed: exporting ? null : onExportTap,
        icon: exporting
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : const Icon(Icons.picture_as_pdf_rounded),
        label: Text(exporting ? 'Exporting' : 'Export PDF'),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _MetricBadge(
                label: '${brand.lines.length} items',
                color: const Color(0xFFF5F1FB),
                foreground: WMTheme.royalPurple,
              ),
              _MetricBadge(
                label: '$totalQty units',
                color: const Color(0xFFEAF8EE),
                foreground: const Color(0xFF1B8E3E),
              ),
              _MetricBadge(
                label: _money(totalCost),
                color: const Color(0xFFFFF8E7),
                foreground: const Color(0xFF8A6700),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...brand.lines.map(
            (line) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _PurchaseOrderLineCard(
                line: line,
                effectiveQty: effectiveQty(line),
                onDecreaseQty: () => onDecreaseQty(line),
                onIncreaseQty: () => onIncreaseQty(line),
                onEditQty: () => onEditQty(line),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _money(int cents) => 'GBP ${(cents / 100).toStringAsFixed(2)}';
}

class _PurchaseOrderLineCard extends StatelessWidget {
  final AdminPurchaseOrderLine line;
  final int effectiveQty;
  final VoidCallback onDecreaseQty;
  final VoidCallback onIncreaseQty;
  final VoidCallback onEditQty;

  const _PurchaseOrderLineCard({
    required this.line,
    required this.effectiveQty,
    required this.onDecreaseQty,
    required this.onIncreaseQty,
    required this.onEditQty,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFCFBFE),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE9E2F4)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x08000000),
            blurRadius: 8,
            offset: Offset(0, 4),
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
                      line.productName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      line.barcode?.trim().isNotEmpty == true
                          ? 'Barcode: ${line.barcode}'
                          : 'Barcode not set',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: Colors.black54,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFF5F1FB),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'Suggested ${line.suggestedOrderQty}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: WMTheme.royalPurple,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final tiles = [
                _ValueTile(
                  label: 'Stock',
                  value: '${line.stockQty}',
                  tone: _TileTone.warning,
                ),
                _ValueTile(
                  label: 'Delivered',
                  value: '${line.deliveredDemand}',
                  tone: _TileTone.success,
                ),
                _ValueTile(
                  label: 'Pipeline',
                  value: '${line.pipelineDemand}',
                  tone: _TileTone.info,
                ),
                _ValueTile(
                  label: 'Unit Cost',
                  value: _money(line.unitCostCents ?? 0),
                  tone: _TileTone.neutral,
                ),
              ];

              if (constraints.maxWidth < 420) {
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: tiles
                      .map(
                        (tile) => SizedBox(
                          width: (constraints.maxWidth - 8) / 2,
                          child: tile,
                        ),
                      )
                      .toList(),
                );
              }

              return Row(
                children: [
                  for (int index = 0; index < tiles.length; index++) ...[
                    Expanded(child: tiles[index]),
                    if (index < tiles.length - 1) const SizedBox(width: 8),
                  ],
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFAF8FD),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE7E1F1)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Reorder Plan',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: Colors.black54,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Cover ${line.targetCoverageQty} + pipeline ${line.pipelineDemand} + buffer',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: Colors.black87,
                              height: 1.25,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0E9FB),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const Text(
                            'Final Cost',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Colors.black54,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _money(line.estimatedCostForQty(effectiveQty)),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFEEE7F7)),
                  ),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      IconButton.outlined(
                        onPressed: onDecreaseQty,
                        icon: const Icon(Icons.remove_rounded),
                        style: IconButton.styleFrom(
                          backgroundColor: const Color(0xFFFFFBF0),
                        ),
                      ),
                      GestureDetector(
                        onTap: onEditQty,
                        child: Container(
                          width: 78,
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8F6FC),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '$effectiveQty',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w900,
                              color: WMTheme.royalPurple,
                            ),
                          ),
                        ),
                      ),
                      IconButton.filled(
                        onPressed: onIncreaseQty,
                        icon: const Icon(Icons.add_rounded),
                      ),
                      const SizedBox(width: 4),
                      const Text(
                        'Tap quantity to edit',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.black54,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _money(int cents) => 'GBP ${(cents / 100).toStringAsFixed(2)}';
}

enum _TileTone { neutral, success, info, warning }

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
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: foreground,
            ),
          ),
        ],
      ),
    );
  }
}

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

class _SectionCard extends StatelessWidget {
  final String title;
  final Widget child;
  final Widget? trailing;

  const _SectionCard({
    required this.title,
    required this.child,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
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
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: Colors.black87,
                  ),
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _EmptyStateCard extends StatelessWidget {
  const _EmptyStateCard();

  @override
  Widget build(BuildContext context) {
    return const _SectionCard(
      title: 'No Purchase Orders Needed',
      child: Text(
        'No items currently need replenishment for the selected demand window and stock rules. Try another window or reduce the safety stock.',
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

class _DashboardTotals {
  final int brandCount;
  final int skuCount;
  final int finalQty;
  final int finalCostCents;

  const _DashboardTotals({
    required this.brandCount,
    required this.skuCount,
    required this.finalQty,
    required this.finalCostCents,
  });

  factory _DashboardTotals.fromBrands({
    required List<AdminPurchaseOrderBrandSection> brands,
    required Map<String, int> editedQuantities,
  }) {
    int qty = 0;
    int cost = 0;
    int skuCount = 0;

    for (final brand in brands) {
      skuCount += brand.lines.length;
      for (final line in brand.lines) {
        final lineQty = editedQuantities[line.productId] ?? line.suggestedOrderQty;
        qty += lineQty;
        cost += line.estimatedCostForQty(lineQty);
      }
    }

    return _DashboardTotals(
      brandCount: brands.length,
      skuCount: skuCount,
      finalQty: qty,
      finalCostCents: cost,
    );
  }
}
