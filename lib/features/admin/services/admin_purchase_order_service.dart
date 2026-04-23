import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:western_malabar/features/admin/models/admin_purchase_order_model.dart';

class AdminPurchaseOrderService {
  final SupabaseClient supabase;

  const AdminPurchaseOrderService(this.supabase);

  Future<AdminPurchaseOrderDashboard> buildDashboard(
    AdminPurchaseOrderQuery query,
  ) async {
    final now = DateTime.now().toUtc();
    final oldestCutoff = now.subtract(const Duration(days: 30));

    final brandsById = await _fetchBrandsById();
    final products = await _fetchProducts();
    final orders = await _fetchOrdersSince(oldestCutoff);
    final orderItems = await _fetchOrderItemsForOrderIds(orders.keys.toList());

    final statsByProduct = <String, _ProductDemandStats>{};

    for (final row in orderItems) {
      final orderId = (row['order_id'] ?? '').toString();
      final productId = (row['product_id'] ?? '').toString();
      if (orderId.isEmpty || productId.isEmpty) continue;

      final order = orders[orderId];
      if (order == null) continue;

      final qty = (row['qty'] as num?)?.toInt() ?? 0;
      if (qty <= 0) continue;

      final product = products[productId];
      final fallbackBrandName = (row['brand_name'] ?? '').toString().trim();
      final fallbackProductName = (row['product_name'] ?? '').toString().trim();
      final productName = product?.name.trim();
      final resolvedProductName = productName != null && productName.isNotEmpty
          ? productName
          : (fallbackProductName.isNotEmpty ? fallbackProductName : 'Unknown Product');
      final productBrandId = (product?.brandId ?? '').trim();
      final resolvedBrandId = productBrandId.isNotEmpty ? productBrandId : 'unbranded';
      final productBrandName = product != null
          ? product.resolvedBrandName(brandsById).trim()
          : null;
      final resolvedBrandName =
          productBrandName != null && productBrandName.isNotEmpty
              ? productBrandName
              : (fallbackBrandName.isNotEmpty ? fallbackBrandName : 'Unbranded');

      final ageDays = now.difference(order.createdAt).inDays;
      final stats = statsByProduct.putIfAbsent(
        productId,
        () => _ProductDemandStats(
          productId: productId,
          productName: resolvedProductName,
          brandId: resolvedBrandId,
          brandName: resolvedBrandName,
          barcode: product?.barcode,
          stockQty: product?.stockQty ?? 0,
          availableQty: product?.availableQty,
          unitCostCents: product?.unitCostCents,
        ),
      );

      stats.record(
        isDelivered: order.isDelivered,
        ageDays: ageDays,
        qty: qty,
      );
    }

    final sectionsByBrand = <String, List<AdminPurchaseOrderLine>>{};

    for (final stats in statsByProduct.values) {
      final line = stats.toLine(query);
      if (line == null) continue;
      sectionsByBrand.putIfAbsent(line.brandId, () => []).add(line);
    }

    final brandSections = sectionsByBrand.entries
        .map((entry) {
          final lines = entry.value
            ..sort((a, b) {
              if (a.suggestedOrderQty != b.suggestedOrderQty) {
                return b.suggestedOrderQty.compareTo(a.suggestedOrderQty);
              }
              if (a.totalDemand != b.totalDemand) {
                return b.totalDemand.compareTo(a.totalDemand);
              }
              return a.productName.toLowerCase().compareTo(
                    b.productName.toLowerCase(),
                  );
            });

          final brandName =
              lines.isNotEmpty ? lines.first.brandName : brandsById[entry.key] ?? 'Unbranded';

          return AdminPurchaseOrderBrandSection(
            brandId: entry.key,
            brandName: brandName,
            lines: lines,
          );
        })
        .toList()
      ..sort((a, b) => a.brandName.toLowerCase().compareTo(b.brandName.toLowerCase()));

    return AdminPurchaseOrderDashboard(
      query: query,
      brands: brandSections,
    );
  }

  Future<Map<String, String>> _fetchBrandsById() async {
    final rows = await supabase
        .from('brands')
        .select('id, name')
        .order('name', ascending: true);

    final map = <String, String>{};
    for (final raw in rows as List) {
      final row = Map<String, dynamic>.from(raw as Map);
      final id = (row['id'] ?? '').toString();
      final name = (row['name'] ?? '').toString().trim();
      if (id.isEmpty) continue;
      map[id] = name.isEmpty ? 'Unbranded' : name;
    }
    return map;
  }

  Future<Map<String, _PurchaseOrderProductRow>> _fetchProducts() async {
    final rows = await supabase.from('products').select('''
          id,
          name,
          brand_id,
          barcode,
          stock_qty,
          available_qty,
          seller_base_price_cents
        ''').order('name', ascending: true);

    final map = <String, _PurchaseOrderProductRow>{};
    for (final raw in rows as List) {
      final row = Map<String, dynamic>.from(raw as Map);
      final product = _PurchaseOrderProductRow.fromMap(row);
      map[product.id] = product;
    }
    return map;
  }

  Future<Map<String, _PurchaseOrderOrderRow>> _fetchOrdersSince(
    DateTime cutoff,
  ) async {
    final rows = await supabase
        .from('orders')
        .select('id, status, created_at')
        .gte('created_at', cutoff.toIso8601String())
        .neq('status', 'cancelled');

    final map = <String, _PurchaseOrderOrderRow>{};
    for (final raw in rows as List) {
      final row = Map<String, dynamic>.from(raw as Map);
      final order = _PurchaseOrderOrderRow.fromMap(row);
      map[order.id] = order;
    }
    return map;
  }

  Future<List<Map<String, dynamic>>> _fetchOrderItemsForOrderIds(
    List<String> orderIds,
  ) async {
    if (orderIds.isEmpty) return const [];

    final result = <Map<String, dynamic>>[];
    const chunkSize = 150;

    for (int i = 0; i < orderIds.length; i += chunkSize) {
      final chunk = orderIds.skip(i).take(chunkSize).toList();
      final rows = await supabase
          .from('order_items')
          .select('order_id, product_id, product_name, brand_name, qty')
          .inFilter('order_id', chunk);

      for (final raw in rows as List) {
        result.add(Map<String, dynamic>.from(raw as Map));
      }
    }

    return result;
  }
}

class _PurchaseOrderProductRow {
  final String id;
  final String name;
  final String brandId;
  final String? barcode;
  final int stockQty;
  final int? availableQty;
  final int? unitCostCents;

  const _PurchaseOrderProductRow({
    required this.id,
    required this.name,
    required this.brandId,
    required this.barcode,
    required this.stockQty,
    required this.availableQty,
    required this.unitCostCents,
  });

  factory _PurchaseOrderProductRow.fromMap(Map<String, dynamic> map) {
    return _PurchaseOrderProductRow(
      id: (map['id'] ?? '').toString(),
      name: (map['name'] ?? '').toString(),
      brandId: (map['brand_id'] ?? '').toString(),
      barcode: map['barcode']?.toString(),
      stockQty: (map['stock_qty'] as num?)?.toInt() ?? 0,
      availableQty: (map['available_qty'] as num?)?.toInt(),
      unitCostCents: (map['seller_base_price_cents'] as num?)?.toInt(),
    );
  }

  String resolvedBrandName(Map<String, String> brandsById) {
    return brandsById[brandId] ?? 'Unbranded';
  }
}

class _PurchaseOrderOrderRow {
  final String id;
  final String status;
  final DateTime createdAt;

  const _PurchaseOrderOrderRow({
    required this.id,
    required this.status,
    required this.createdAt,
  });

  factory _PurchaseOrderOrderRow.fromMap(Map<String, dynamic> map) {
    return _PurchaseOrderOrderRow(
      id: (map['id'] ?? '').toString(),
      status: (map['status'] ?? '').toString().trim().toLowerCase(),
      createdAt: DateTime.tryParse((map['created_at'] ?? '').toString())?.toUtc() ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    );
  }

  bool get isDelivered => status == 'delivered' || status == 'collected';
}

class _ProductDemandStats {
  final String productId;
  final String productName;
  final String brandId;
  final String brandName;
  final String? barcode;
  final int stockQty;
  final int? availableQty;
  final int? unitCostCents;

  int delivered7 = 0;
  int delivered14 = 0;
  int delivered30 = 0;
  int pipeline7 = 0;
  int pipeline14 = 0;
  int pipeline30 = 0;

  _ProductDemandStats({
    required this.productId,
    required this.productName,
    required this.brandId,
    required this.brandName,
    required this.barcode,
    required this.stockQty,
    required this.availableQty,
    required this.unitCostCents,
  });

  void record({
    required bool isDelivered,
    required int ageDays,
    required int qty,
  }) {
    if (ageDays > 30) return;

    if (isDelivered) {
      delivered30 += qty;
      if (ageDays < 14) delivered14 += qty;
      if (ageDays < 7) delivered7 += qty;
      return;
    }

    pipeline30 += qty;
    if (ageDays < 14) pipeline14 += qty;
    if (ageDays < 7) pipeline7 += qty;
  }

  AdminPurchaseOrderLine? toLine(AdminPurchaseOrderQuery query) {
    final deliveredDemand = switch (query.demandWindow) {
      AdminPurchaseOrderDemandWindow.days7 => delivered7,
      AdminPurchaseOrderDemandWindow.days14 => delivered14,
      AdminPurchaseOrderDemandWindow.days30 => delivered30,
    };
    final pipelineDemand = switch (query.demandWindow) {
      AdminPurchaseOrderDemandWindow.days7 => pipeline7,
      AdminPurchaseOrderDemandWindow.days14 => pipeline14,
      AdminPurchaseOrderDemandWindow.days30 => pipeline30,
    };

    final avgDailyDemand = deliveredDemand / query.demandWindow.days;
    final targetCoverageQty = avgDailyDemand == 0
        ? 0
        : (avgDailyDemand * query.coverDays).ceil();
    final suggestedQty =
        targetCoverageQty + pipelineDemand + query.safetyStock - stockQty;

    if (suggestedQty <= 0) return null;

    return AdminPurchaseOrderLine(
      productId: productId,
      productName: productName,
      barcode: barcode,
      brandId: brandId,
      brandName: brandName,
      stockQty: stockQty,
      availableQty: availableQty,
      deliveredDemand: deliveredDemand,
      pipelineDemand: pipelineDemand,
      totalDemand: deliveredDemand + pipelineDemand,
      targetCoverageQty: targetCoverageQty,
      suggestedOrderQty: suggestedQty,
      unitCostCents: unitCostCents,
    );
  }
}
