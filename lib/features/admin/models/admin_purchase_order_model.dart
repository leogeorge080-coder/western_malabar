enum AdminPurchaseOrderDemandWindow {
  days7(7, '7 Days'),
  days14(14, '14 Days'),
  days30(30, '30 Days');

  const AdminPurchaseOrderDemandWindow(this.days, this.label);

  final int days;
  final String label;
}

class AdminPurchaseOrderQuery {
  final AdminPurchaseOrderDemandWindow demandWindow;
  final int coverDays;
  final int safetyStock;

  const AdminPurchaseOrderQuery({
    required this.demandWindow,
    required this.coverDays,
    required this.safetyStock,
  });
}

class AdminPurchaseOrderLine {
  final String productId;
  final String productName;
  final String? barcode;
  final String brandId;
  final String brandName;
  final int stockQty;
  final int? availableQty;
  final int deliveredDemand;
  final int pipelineDemand;
  final int totalDemand;
  final int targetCoverageQty;
  final int suggestedOrderQty;
  final int? unitCostCents;

  const AdminPurchaseOrderLine({
    required this.productId,
    required this.productName,
    required this.barcode,
    required this.brandId,
    required this.brandName,
    required this.stockQty,
    required this.availableQty,
    required this.deliveredDemand,
    required this.pipelineDemand,
    required this.totalDemand,
    required this.targetCoverageQty,
    required this.suggestedOrderQty,
    required this.unitCostCents,
  });

  int estimatedCostForQty(int qty) {
    final safeQty = qty < 0 ? 0 : qty;
    return (unitCostCents ?? 0) * safeQty;
  }
}

class AdminPurchaseOrderBrandSection {
  final String brandId;
  final String brandName;
  final List<AdminPurchaseOrderLine> lines;

  const AdminPurchaseOrderBrandSection({
    required this.brandId,
    required this.brandName,
    required this.lines,
  });

  int get totalSuggestedQty =>
      lines.fold<int>(0, (sum, line) => sum + line.suggestedOrderQty);

  int get estimatedSuggestedCostCents => lines.fold<int>(
        0,
        (sum, line) => sum + line.estimatedCostForQty(line.suggestedOrderQty),
      );
}

class AdminPurchaseOrderDashboard {
  final AdminPurchaseOrderQuery query;
  final List<AdminPurchaseOrderBrandSection> brands;

  const AdminPurchaseOrderDashboard({
    required this.query,
    required this.brands,
  });

  int get brandCount => brands.length;

  int get skuCount =>
      brands.fold<int>(0, (sum, brand) => sum + brand.lines.length);

  int get totalSuggestedQty =>
      brands.fold<int>(0, (sum, brand) => sum + brand.totalSuggestedQty);

  int get estimatedSuggestedCostCents => brands.fold<int>(
        0,
        (sum, brand) => sum + brand.estimatedSuggestedCostCents,
      );
}
