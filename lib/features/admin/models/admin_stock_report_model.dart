enum AdminStockReportFilter {
  all('All'),
  outOfStock('Out of Stock'),
  lowStock('Low Stock'),
  healthy('Healthy'),
  hidden('Hidden');

  const AdminStockReportFilter(this.label);

  final String label;
}

class AdminStockReportQuery {
  final int lowStockThreshold;
  final AdminStockReportFilter filter;

  const AdminStockReportQuery({
    required this.lowStockThreshold,
    required this.filter,
  });
}

class AdminStockReportRow {
  final String productId;
  final String productName;
  final String brandName;
  final String slug;
  final String? barcode;
  final int stockQty;
  final int? availableQty;
  final bool isActive;
  final bool isAvailable;
  final bool hasImage;
  final bool hasBarcode;
  final int? unitCostCents;

  const AdminStockReportRow({
    required this.productId,
    required this.productName,
    required this.brandName,
    required this.slug,
    required this.barcode,
    required this.stockQty,
    required this.availableQty,
    required this.isActive,
    required this.isAvailable,
    required this.hasImage,
    required this.hasBarcode,
    required this.unitCostCents,
  });

  bool isOutOfStock(int threshold) => stockQty <= 0;

  bool isLowStock(int threshold) => stockQty > 0 && stockQty <= threshold;

  bool isHealthy(int threshold) => stockQty > threshold;

  bool get isCustomerVisible => isActive && isAvailable;

  int estimatedStockValueCents() => (unitCostCents ?? 0) * stockQty;
}

class AdminStockReportDashboard {
  final AdminStockReportQuery query;
  final List<AdminStockReportRow> rows;

  const AdminStockReportDashboard({
    required this.query,
    required this.rows,
  });

  int get totalProducts => rows.length;

  int get totalUnits =>
      rows.fold<int>(0, (sum, row) => sum + row.stockQty);

  int get totalStockValueCents => rows.fold<int>(
        0,
        (sum, row) => sum + row.estimatedStockValueCents(),
      );

  int outOfStockCount(int threshold) =>
      rows.where((row) => row.isOutOfStock(threshold)).length;

  int lowStockCount(int threshold) =>
      rows.where((row) => row.isLowStock(threshold)).length;

  int healthyCount(int threshold) =>
      rows.where((row) => row.isHealthy(threshold)).length;
}
