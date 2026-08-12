import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:western_malabar/features/orders/models/order_detail_model.dart';
import 'package:western_malabar/features/orders/models/order_history_model.dart';
import 'package:western_malabar/features/orders/models/order_item_model.dart';

class OrdersService {
  final SupabaseClient supabase;

  OrdersService(this.supabase);

  /// ✅ Fetch all orders for current user
  Future<List<OrderHistoryModel>> fetchMyOrders() async {
    final user = supabase.auth.currentUser;

    if (user == null || user.isAnonymous) {
      return const <OrderHistoryModel>[];
    }

    final response = await supabase
        .from('v_order_history_with_counts')
        .select()
        .eq('user_id', user.id)
        .order('created_at', ascending: false);

    if (response == null) return const [];

    final list = (response as List)
        .map((e) => OrderHistoryModel.fromMap(
              Map<String, dynamic>.from(e as Map),
            ))
        .toList();

    return list;
  }

  /// ✅ Fetch single order detail (secure)
  Future<OrderDetailModel> fetchOrderDetail(String orderId) async {
    final user = supabase.auth.currentUser;

    if (user == null || user.isAnonymous) {
      throw Exception('User not signed in');
    }

    final data = await supabase
        .from('v_order_history')
        .select()
        .eq('id', orderId)
        .eq('user_id', user.id)
        .single();

    return OrderDetailModel.fromMap(
      Map<String, dynamic>.from(data),
    );
  }

  /// ✅ Fetch order items (secure + validated)
  Future<List<OrderItemModel>> fetchOrderItems(String orderId) async {
    final user = supabase.auth.currentUser;

    if (user == null || user.isAnonymous) {
      return const <OrderItemModel>[];
    }

    /// Verify ownership (important for security)
    final orderExists = await supabase
        .from('orders')
        .select('id')
        .eq('id', orderId)
        .eq('user_id', user.id)
        .maybeSingle();

    if (orderExists == null) {
      throw Exception('Order not found');
    }

    final response =
        await supabase.from('order_items').select().eq('order_id', orderId);

    if (response == null) return const [];

    final list = (response as List)
        .map((e) => OrderItemModel.fromMap(
              Map<String, dynamic>.from(e as Map),
            ))
        .toList();

    return list;
  }

  Future<void> cancelOrder(String orderId) async {
    final user = supabase.auth.currentUser;

    if (user == null || user.isAnonymous) {
      throw Exception('User not signed in');
    }

    await supabase.rpc(
      'cancel_order_atomic',
      params: {'p_order_id': orderId},
    );
  }

  Future<Map<String, int>> fetchMyRatingsForOrder(String orderId) async {
    final user = supabase.auth.currentUser;
    if (user == null || user.isAnonymous) {
      return const <String, int>{};
    }

    final items = await fetchOrderItems(orderId);
    if (items.isEmpty) return const <String, int>{};

    final productIds = items
        .map((item) => item.productId.trim())
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();
    if (productIds.isEmpty) return const <String, int>{};

    try {
      final data = await supabase
          .from('product_ratings')
          .select('product_id,rating')
          .eq('user_id', user.id)
          .inFilter('product_id', productIds);

      final out = <String, int>{};
      for (final row in (data as List<dynamic>)) {
        final map = Map<String, dynamic>.from(row as Map);
        final productId = (map['product_id'] ?? '').toString().trim();
        final rating = (map['rating'] as num?)?.toInt();
        if (productId.isEmpty || rating == null) continue;
        out[productId] = rating.clamp(1, 5);
      }
      return out;
    } catch (_) {
      return const <String, int>{};
    }
  }

  Future<void> submitProductRating({
    required String orderId,
    required String productId,
    required int rating,
    String? review,
  }) async {
    final user = supabase.auth.currentUser;
    if (user == null || user.isAnonymous) {
      throw Exception('User not signed in');
    }

    final safeRating = rating.clamp(1, 5);
    final safeReview = review?.trim();

    try {
      await supabase.rpc(
        'submit_product_rating',
        params: <String, dynamic>{
          'p_order_id': orderId,
          'p_product_id': productId,
          'p_rating': safeRating,
          'p_review': (safeReview == null || safeReview.isEmpty)
              ? null
              : safeReview,
        },
      );
      return;
    } catch (_) {
      // Fallback for projects without RPC.
    }

    final payload = <String, dynamic>{
      'user_id': user.id,
      'order_id': orderId,
      'product_id': productId,
      'rating': safeRating,
      'review': (safeReview == null || safeReview.isEmpty) ? null : safeReview,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };

    try {
      await supabase
          .from('product_ratings')
          .upsert(payload, onConflict: 'user_id,product_id');
      return;
    } catch (_) {
      // Some schemas use "stars" instead of "rating".
    }

    final starsPayload = <String, dynamic>{
      'user_id': user.id,
      'order_id': orderId,
      'product_id': productId,
      'stars': safeRating,
      'review': (safeReview == null || safeReview.isEmpty) ? null : safeReview,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };

    await supabase
        .from('product_ratings')
        .upsert(starsPayload, onConflict: 'user_id,product_id');
  }
}
