import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:western_malabar/features/admin/models/admin_stock_report_model.dart';
import 'package:western_malabar/features/admin/providers/admin_stock_report_provider.dart';
import 'package:western_malabar/shared/theme/theme.dart';
import 'package:western_malabar/shared/theme/wm_gradients.dart';

class AdminStockReportScreen extends ConsumerStatefulWidget {
  const AdminStockReportScreen({super.key});

  @override
  ConsumerState<AdminStockReportScreen> createState() =>
      _AdminStockReportScreenState();
}

class _AdminStockReportScreenState
    extends ConsumerState<AdminStockReportScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<AdminStockReportRow> _filteredRows(List<AdminStockReportRow> rows) {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) return rows;

    return rows.where((row) {
      final searchable = [
        row.productName,
        row.brandName,
        row.slug,
        row.barcode ?? '',
      ].join(' ').toLowerCase();
      return searchable.contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final dashboardAsync = ref.watch(adminStockReportDashboardProvider);
    final query = ref.watch(adminStockReportQueryProvider);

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
                        'Stock Report',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () =>
                          ref.invalidate(adminStockReportDashboardProvider),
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
                        'Failed to load stock report\n$e',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  data: (dashboard) {
                    final visibleRows = _filteredRows(dashboard.rows);
                    final visibleDashboard = AdminStockReportDashboard(
                      query: query,
                      rows: visibleRows,
                    );

                    return RefreshIndicator(
                      onRefresh: () async {
                        ref.invalidate(adminStockReportDashboardProvider);
                        await ref.read(adminStockReportDashboardProvider.future);
                      },
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                        children: [
                          _StockReportHero(
                            dashboard: visibleDashboard,
                          ),
                          const SizedBox(height: 16),
                          _StockReportControls(
                            searchController: _searchController,
                            onSearchChanged: (_) => setState(() {}),
                            threshold: query.lowStockThreshold,
                            onIncreaseThreshold: () {
                              ref
                                  .read(adminStockReportThresholdProvider.notifier)
                                  .state = query.lowStockThreshold + 1;
                            },
                            onDecreaseThreshold: () {
                              if (query.lowStockThreshold <= 1) return;
                              ref
                                  .read(adminStockReportThresholdProvider.notifier)
                                  .state = query.lowStockThreshold - 1;
                            },
                            activeFilter: query.filter,
                            onFilterChanged: (filter) {
                              ref
                                  .read(adminStockReportFilterProvider.notifier)
                                  .state = filter;
                            },
                          ),
                          const SizedBox(height: 16),
                          if (visibleRows.isEmpty)
                            const _StockReportEmptyState()
                          else
                            ...visibleRows.map(
                              (row) => Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: _StockReportRowCard(
                                  row: row,
                                  threshold: query.lowStockThreshold,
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

class _StockReportHero extends StatelessWidget {
  final AdminStockReportDashboard dashboard;

  const _StockReportHero({
    required this.dashboard,
  });

  @override
  Widget build(BuildContext context) {
    final threshold = dashboard.query.lowStockThreshold;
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
            'Low Stock First',
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Backend-aligned inventory report using stock_qty as the operational stock truth. Out-of-stock and low-stock items are prioritised first.',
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
              _HeroPill(label: 'Threshold $threshold'),
              _HeroPill(label: '${dashboard.outOfStockCount(threshold)} out'),
              _HeroPill(label: '${dashboard.lowStockCount(threshold)} low'),
              _HeroPill(label: '${dashboard.healthyCount(threshold)} healthy'),
              _HeroPill(label: '${dashboard.totalProducts} SKUs'),
              _HeroPill(label: '${dashboard.totalUnits} units'),
              _HeroPill(
                label: 'GBP ${(dashboard.totalStockValueCents / 100).toStringAsFixed(2)}',
              ),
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

class _StockReportControls extends StatelessWidget {
  final TextEditingController searchController;
  final ValueChanged<String> onSearchChanged;
  final int threshold;
  final VoidCallback onIncreaseThreshold;
  final VoidCallback onDecreaseThreshold;
  final AdminStockReportFilter activeFilter;
  final ValueChanged<AdminStockReportFilter> onFilterChanged;

  const _StockReportControls({
    required this.searchController,
    required this.onSearchChanged,
    required this.threshold,
    required this.onIncreaseThreshold,
    required this.onDecreaseThreshold,
    required this.activeFilter,
    required this.onFilterChanged,
  });

  @override
  Widget build(BuildContext context) {
    return _SectionCard(
      title: 'Report Controls',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: searchController,
            onChanged: onSearchChanged,
            decoration: InputDecoration(
              hintText: 'Search by brand, product, slug, or barcode',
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
            'Low Stock Threshold',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              IconButton.filledTonal(
                onPressed: onDecreaseThreshold,
                icon: const Icon(Icons.remove_rounded),
              ),
              const SizedBox(width: 12),
              Text(
                '$threshold',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(width: 12),
              IconButton.filled(
                onPressed: onIncreaseThreshold,
                icon: const Icon(Icons.add_rounded),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Text(
            'Report Filter',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: AdminStockReportFilter.values
                .map(
                  (filter) => _ChoiceChip(
                    label: filter.label,
                    selected: filter == activeFilter,
                    onTap: () => onFilterChanged(filter),
                  ),
                )
                .toList(),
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

class _StockReportRowCard extends StatelessWidget {
  final AdminStockReportRow row;
  final int threshold;

  const _StockReportRowCard({
    required this.row,
    required this.threshold,
  });

  @override
  Widget build(BuildContext context) {
    final isOut = row.isOutOfStock(threshold);
    final isLow = row.isLowStock(threshold);
    final statusLabel = isOut
        ? 'Out of Stock'
        : isLow
            ? 'Low Stock'
            : 'Healthy';
    final statusColor = isOut
        ? const Color(0xFFC62828)
        : isLow
            ? const Color(0xFF8A6700)
            : const Color(0xFF1B8E3E);
    final statusBg = isOut
        ? const Color(0xFFFFF1F1)
        : isLow
            ? const Color(0xFFFFF8E7)
            : const Color(0xFFEAF8EE);

    return _SectionCard(
      title: row.productName,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _MetricBadge(
                label: row.brandName,
                color: const Color(0xFFF5F1FB),
                foreground: WMTheme.royalPurple,
              ),
              _MetricBadge(
                label: statusLabel,
                color: statusBg,
                foreground: statusColor,
              ),
              if (!row.isCustomerVisible)
                const _MetricBadge(
                  label: 'Hidden',
                  color: Color(0xFFF3F4F6),
                  foreground: Color(0xFF6B7280),
                ),
              if (!row.hasBarcode)
                const _MetricBadge(
                  label: 'No Barcode',
                  color: Color(0xFFFFF4D9),
                  foreground: Color(0xFF8A6700),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            row.barcode?.trim().isNotEmpty == true
                ? 'Barcode: ${row.barcode}'
                : 'Barcode not set',
            style: const TextStyle(
              fontSize: 12.5,
              color: Colors.black54,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final tiles = [
                _ValueTile(
                  label: 'Stock Qty',
                  value: '${row.stockQty}',
                  tone: isOut
                      ? _TileTone.danger
                      : isLow
                          ? _TileTone.warning
                          : _TileTone.success,
                ),
                _ValueTile(
                  label: 'Available',
                  value: row.availableQty?.toString() ?? '-',
                  tone: _TileTone.info,
                ),
                _ValueTile(
                  label: 'Unit Cost',
                  value: 'GBP ${((row.unitCostCents ?? 0) / 100).toStringAsFixed(2)}',
                  tone: _TileTone.neutral,
                ),
                _ValueTile(
                  label: 'Stock Value',
                  value: 'GBP ${(row.estimatedStockValueCents() / 100).toStringAsFixed(2)}',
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
          Text(
            'Slug: ${row.slug}',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Colors.black54,
            ),
          ),
        ],
      ),
    );
  }
}

enum _TileTone { neutral, success, info, warning, danger }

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
      case _TileTone.danger:
        background = const Color(0xFFFFF1F1);
        foreground = const Color(0xFFC62828);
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

  const _SectionCard({
    required this.title,
    required this.child,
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
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _StockReportEmptyState extends StatelessWidget {
  const _StockReportEmptyState();

  @override
  Widget build(BuildContext context) {
    return const _SectionCard(
      title: 'No Matching Stock Rows',
      child: Text(
        'No products match the current stock-report filter and search terms.',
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
