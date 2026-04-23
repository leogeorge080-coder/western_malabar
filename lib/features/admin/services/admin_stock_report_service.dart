import 'package:western_malabar/features/admin/models/admin_product_edit_model.dart';
import 'package:western_malabar/features/admin/models/admin_stock_report_model.dart';
import 'package:western_malabar/features/admin/services/admin_products_service.dart';

class AdminStockReportService {
  final AdminProductsService productsService;

  const AdminStockReportService(this.productsService);

  Future<AdminStockReportDashboard> buildDashboard(
    AdminStockReportQuery query,
  ) async {
    final products = await productsService.fetchProducts();
    final brands = await productsService.fetchBrands();
    final brandsById = {
      for (final brand in brands) brand.id: brand.name.trim(),
    };

    final rows = products
        .map((product) => _toRow(product, brandsById))
        .where((row) => _matchesFilter(row, query))
        .toList()
      ..sort((a, b) {
        final aRank = _priorityRank(a, query.lowStockThreshold);
        final bRank = _priorityRank(b, query.lowStockThreshold);
        if (aRank != bRank) return aRank.compareTo(bRank);
        if (a.stockQty != b.stockQty) return a.stockQty.compareTo(b.stockQty);
        return a.productName.toLowerCase().compareTo(
              b.productName.toLowerCase(),
            );
      });

    return AdminStockReportDashboard(
      query: query,
      rows: rows,
    );
  }

  AdminStockReportRow _toRow(
    AdminProductEditModel product,
    Map<String, String> brandsById,
  ) {
    final brandId = (product.brandId ?? '').trim();
    final brandName = brandId.isEmpty
        ? 'Unbranded'
        : (brandsById[brandId]?.trim().isNotEmpty ?? false)
            ? brandsById[brandId]!.trim()
            : 'Unbranded';

    return AdminStockReportRow(
      productId: product.id,
      productName: product.name.trim().isEmpty ? 'Unnamed Product' : product.name,
      brandName: brandName,
      slug: product.slug,
      barcode: product.barcode,
      stockQty: product.stockQty ?? 0,
      availableQty: product.availableQty,
      isActive: product.isActive,
      isAvailable: product.isAvailable,
      hasImage: product.hasImage,
      hasBarcode: product.hasBarcode,
      unitCostCents: product.sellerBasePriceCents,
    );
  }

  bool _matchesFilter(
    AdminStockReportRow row,
    AdminStockReportQuery query,
  ) {
    return switch (query.filter) {
      AdminStockReportFilter.all => true,
      AdminStockReportFilter.outOfStock => row.isOutOfStock(query.lowStockThreshold),
      AdminStockReportFilter.lowStock => row.isLowStock(query.lowStockThreshold),
      AdminStockReportFilter.healthy => row.isHealthy(query.lowStockThreshold),
      AdminStockReportFilter.hidden => !row.isCustomerVisible,
    };
  }

  int _priorityRank(AdminStockReportRow row, int threshold) {
    if (row.isOutOfStock(threshold)) return 0;
    if (row.isLowStock(threshold)) return 1;
    if (!row.isCustomerVisible) return 2;
    if (!row.hasBarcode || !row.hasImage) return 3;
    return 4;
  }
}
