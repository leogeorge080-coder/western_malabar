import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:western_malabar/features/cart/providers/cart_provider.dart';
import 'package:western_malabar/features/catalog/providers/related_products_provider.dart';
import 'package:western_malabar/features/orders/models/order_item_model.dart';

class ReorderResult {
  final int addedLineCount;
  final int skippedLineCount;
  final List<String> skippedProductNames;

  const ReorderResult({
    required this.addedLineCount,
    required this.skippedLineCount,
    required this.skippedProductNames,
  });

  bool get hasItems => addedLineCount > 0;
}

class ReorderService {
  ReorderService(this._ref);

  final Ref _ref;

  Future<ReorderResult> replaceCartWithOrderItems(
    List<OrderItemModel> orderItems,
  ) async {
    final uniqueIds = orderItems
        .map((item) => item.productId.trim())
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();

    if (uniqueIds.isEmpty) {
      return const ReorderResult(
        addedLineCount: 0,
        skippedLineCount: 0,
        skippedProductNames: <String>[],
      );
    }

    final products = await _ref
        .read(productServiceProvider)
        .fetchProductModelsByIds(uniqueIds);
    final productsById = {for (final product in products) product.id: product};

    final nextCartItemsByProductId = <String, CartItem>{};
    final skippedNames = <String>{};

    for (final orderItem in orderItems) {
      final product = productsById[orderItem.productId.trim()];
      if (product == null || !product.inStock) {
        skippedNames.add(orderItem.productName);
        continue;
      }

      final requestedQty = orderItem.qty <= 0 ? 1 : orderItem.qty;
      final maxQty = product.maxCartQuantity;
      final existingQty = nextCartItemsByProductId[product.id]?.qty ?? 0;
      final desiredQty = existingQty + requestedQty;
      final nextQty =
          maxQty == null ? desiredQty : desiredQty.clamp(0, maxQty) as int;

      if (nextQty <= existingQty) {
        skippedNames.add(orderItem.productName);
        continue;
      }

      nextCartItemsByProductId[product.id] = CartItem(product, nextQty);
    }

    final nextCartItems = nextCartItemsByProductId.values.toList();
    _ref.read(cartProvider.notifier).replaceWith(nextCartItems);

    return ReorderResult(
      addedLineCount: nextCartItems.length,
      skippedLineCount: skippedNames.length,
      skippedProductNames: skippedNames.toList(),
    );
  }
}

final reorderServiceProvider = Provider<ReorderService>((ref) {
  return ReorderService(ref);
});
