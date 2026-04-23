import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:western_malabar/features/cart/screens/cart_screen.dart';
import 'package:western_malabar/features/orders/models/order_history_model.dart';
import 'package:western_malabar/features/orders/providers/orders_provider.dart';
import 'package:western_malabar/features/orders/screens/order_detail_screen.dart';
import 'package:western_malabar/features/orders/services/reorder_service.dart';

const _wmOrdersBg = Color(0xFFF7F7F7);
const _wmOrdersSurface = Colors.white;
const _wmOrdersBorder = Color(0xFFE5E7EB);

const _wmOrdersTextStrong = Color(0xFF111827);
const _wmOrdersTextSoft = Color(0xFF6B7280);
const _wmOrdersTextMuted = Color(0xFF9CA3AF);

const _wmOrdersPrimary = Color(0xFF2A2F3A);
const _wmOrdersPrimaryDark = Color(0xFF171A20);

const _wmOrdersSuccess = Color(0xFF15803D);
const _wmOrdersInfo = Color(0xFF1D4ED8);
const _wmOrdersWarning = Color(0xFFB45309);
const _wmOrdersDanger = Color(0xFFDC2626);

class MyOrdersScreen extends ConsumerWidget {
  const MyOrdersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ordersAsync = ref.watch(myOrdersProvider);

    Future<void> refresh() async {
      ref.invalidate(myOrdersProvider);
      await ref.read(myOrdersProvider.future);
    }

    Future<void> cancelOrder(OrderHistoryModel order) async {
      final confirmed = await showDialog<bool>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              title: const Text('Cancel this order?'),
              content: const Text(
                'Are you sure you want to cancel this order?',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: const Text('Keep order'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                  child: const Text('Confirm cancellation'),
                ),
              ],
            ),
          ) ??
          false;

      if (!confirmed) return;

      try {
        await ref.read(ordersServiceProvider).cancelOrder(order.id);
        ref.invalidate(myOrdersProvider);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Your order has been cancelled.')),
          );
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('We could not cancel this order: $e')),
          );
        }
      }
    }

    Future<void> buyAgain(OrderHistoryModel order) async {
      try {
        final items = await ref.read(ordersServiceProvider).fetchOrderItems(
              order.id,
            );
        final result = await ref
            .read(reorderServiceProvider)
            .replaceCartWithOrderItems(items);

        if (!context.mounted) return;

        if (!result.hasItems) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'None of the items from this order are available right now.',
              ),
            ),
          );
          return;
        }

        final skippedSuffix = result.skippedLineCount > 0
            ? ' ${result.skippedLineCount} item(s) were unavailable.'
            : '';

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Added ${result.addedLineCount} item(s) back to your cart.$skippedSuffix',
            ),
            action: SnackBarAction(
              label: 'View cart',
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const CartScreen(),
                  ),
                );
              },
            ),
          ),
        );
      } catch (e) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not reorder this order: $e')),
        );
      }
    }

    return Scaffold(
      backgroundColor: _wmOrdersBg,
      body: SafeArea(
        child: Column(
          children: [
            const _OrdersHeader(),
            Expanded(
              child: ordersAsync.when(
                loading: () => RefreshIndicator(
                  color: _wmOrdersPrimary,
                  onRefresh: refresh,
                  child: const _OrdersLoadingView(),
                ),
                error: (error, _) => RefreshIndicator(
                  color: _wmOrdersPrimary,
                  onRefresh: refresh,
                  child: _OrdersErrorView(
                    message: error.toString(),
                    onRetry: () => ref.invalidate(myOrdersProvider),
                  ),
                ),
                data: (orders) {
                  return RefreshIndicator(
                    color: _wmOrdersPrimary,
                    onRefresh: refresh,
                    child: orders.isEmpty
                        ? const _OrdersEmptyView()
                        : ListView(
                            physics: const AlwaysScrollableScrollPhysics(
                              parent: BouncingScrollPhysics(),
                            ),
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                            children: [
                              _OrdersOverviewCard(orders: orders),
                              const SizedBox(height: 14),
                              ...List.generate(orders.length, (index) {
                                final order = orders[index];
                                return Padding(
                                  padding: EdgeInsets.only(
                                    bottom: index == orders.length - 1 ? 0 : 14,
                                  ),
                                  child: _OrderHistoryCard(
                                    order: order,
                                    onTap: () {
                                      Navigator.of(context).push(
                                        MaterialPageRoute<void>(
                                          builder: (_) => OrderDetailScreen(
                                            orderId: order.id,
                                          ),
                                        ),
                                      );
                                    },
                                    onCancel: order.canCustomerCancel
                                        ? () => cancelOrder(order)
                                        : null,
                                    onBuyAgain: () => buyAgain(order),
                                  ),
                                );
                              }),
                            ],
                          ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OrdersHeader extends StatelessWidget {
  const _OrdersHeader();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
      child: Row(
        children: [
          Material(
            color: _wmOrdersSurface,
            borderRadius: BorderRadius.circular(18),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => Navigator.maybePop(context),
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: _wmOrdersBorder),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x0C000000),
                      blurRadius: 10,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: _wmOrdersPrimary,
                  size: 20,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'My Orders',
                  style: TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.w900,
                    color: _wmOrdersTextStrong,
                    letterSpacing: -0.3,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'View updates, reorder essentials, and manage recent purchases',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _wmOrdersTextSoft,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OrdersOverviewCard extends StatelessWidget {
  final List<OrderHistoryModel> orders;

  const _OrdersOverviewCard({
    required this.orders,
  });

  @override
  Widget build(BuildContext context) {
    final totalOrders = orders.length;
    final deliveredCount = orders.where((o) {
      final status = o.customerDisplayStatus.trim().toLowerCase();
      return status == 'delivered' || status == 'collected';
    }).length;

    final activeCount = orders.where((o) {
      final status = o.customerDisplayStatus.trim().toLowerCase();
      return status == 'order received' ||
          status == 'on the way' ||
          status == 'ready for pickup';
    }).length;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            _wmOrdersPrimaryDark,
            _wmOrdersPrimary,
          ],
        ),
        borderRadius: BorderRadius.circular(26),
        boxShadow: const [
          BoxShadow(
            color: Color(0x16000000),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: Colors.white.withOpacity(0.12),
                  ),
                ),
                child: const Icon(
                  Icons.receipt_long_rounded,
                  color: Colors.white,
                  size: 28,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Order History',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'A complete view of your recent and past orders',
                      style: TextStyle(
                        color: Color(0xFFD1D5DB),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _OverviewPill(
                  label: 'Total',
                  value: '$totalOrders',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _OverviewPill(
                  label: 'Active',
                  value: '$activeCount',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _OverviewPill(
                  label: 'Completed',
                  value: '$deliveredCount',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OverviewPill extends StatelessWidget {
  final String label;
  final String value;

  const _OverviewPill({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 74,
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.10),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Colors.white.withOpacity(0.12),
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFFE5E7EB),
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _OrderHistoryCard extends StatelessWidget {
  final OrderHistoryModel order;
  final VoidCallback onTap;
  final VoidCallback? onCancel;
  final VoidCallback onBuyAgain;

  const _OrderHistoryCard({
    required this.order,
    required this.onTap,
    this.onCancel,
    required this.onBuyAgain,
  });

  @override
  Widget build(BuildContext context) {
    final statusColor = _statusColor(order.customerDisplayStatus);
    final statusBg = statusColor.withOpacity(0.10);
    final orderNumber =
        order.orderNumber.trim().isEmpty ? 'Order' : order.orderNumber.trim();

    return Material(
      color: _wmOrdersSurface,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: _wmOrdersBorder),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0C000000),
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
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF3F4F6),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(
                      Icons.shopping_bag_outlined,
                      color: _wmOrdersPrimary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          orderNumber,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: _wmOrdersTextStrong,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _dateText(order.createdAt),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: _wmOrdersTextSoft,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: statusBg,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: statusColor.withOpacity(0.18),
                      ),
                    ),
                    child: Text(
                      order.customerDisplayStatus,
                      style: TextStyle(
                        color: statusColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _MetaPill(
                    icon: Icons.shopping_bag_outlined,
                    label: order.itemCountLabel,
                  ),
                  _MetaPill(
                    icon: order.deliveryType == 'local_pickup'
                        ? Icons.storefront_outlined
                        : Icons.local_shipping_outlined,
                    label: order.deliveryTypeLabel,
                  ),
                  _MetaPill(
                    icon: Icons.payments_outlined,
                    label: order.paymentMethodLabel,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF9FAFB),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: _wmOrdersBorder),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Order Total',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: _wmOrdersTextSoft,
                            ),
                          ),
                        ),
                        Text(
                          order.totalFormatted,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: _wmOrdersPrimary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Divider(height: 1, color: _wmOrdersBorder),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Icon(
                          _statusIcon(order.customerDisplayStatus),
                          size: 18,
                          color: statusColor,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _statusMessage(order),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: _wmOrdersTextStrong,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  if (onCancel != null) ...[
                    Expanded(
                      child: FilledButton(
                        onPressed: onCancel,
                        style: FilledButton.styleFrom(
                          backgroundColor: _wmOrdersDanger,
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(48),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: const Text(
                          'Cancel',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: OutlinedButton(
                      onPressed: onBuyAgain,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _wmOrdersPrimary,
                        side: const BorderSide(color: _wmOrdersPrimary),
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: const Text(
                        'Buy again',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: onTap,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _wmOrdersPrimary,
                        side: const BorderSide(color: _wmOrdersPrimary),
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: const Text(
                        'View details',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _dateText(DateTime? dt) {
    if (dt == null) return 'Recently placed';

    const months = <String>[
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    final month = months[dt.month - 1];
    final hour = dt.hour == 0
        ? 12
        : dt.hour > 12
            ? dt.hour - 12
            : dt.hour;
    final minute = dt.minute.toString().padLeft(2, '0');
    final suffix = dt.hour >= 12 ? 'PM' : 'AM';

    return 'Placed on ${dt.day} $month ${dt.year} - $hour:$minute $suffix';
  }

  static Color _statusColor(String status) {
    switch (status) {
      case 'Delivered':
      case 'Collected':
        return _wmOrdersSuccess;
      case 'On the way':
      case 'Ready for Pickup':
        return _wmOrdersInfo;
      case 'Order received':
        return _wmOrdersWarning;
      case 'Cancelled':
        return _wmOrdersDanger;
      default:
        return _wmOrdersPrimary;
    }
  }

  static IconData _statusIcon(String status) {
    switch (status) {
      case 'Delivered':
      case 'Collected':
        return Icons.check_circle_rounded;
      case 'On the way':
        return Icons.local_shipping_rounded;
      case 'Ready for Pickup':
        return Icons.store_mall_directory_rounded;
      case 'Order received':
        return Icons.inventory_2_rounded;
      case 'Cancelled':
        return Icons.cancel_rounded;
      default:
        return Icons.receipt_long_rounded;
    }
  }

  static String _statusMessage(OrderHistoryModel order) {
    switch (order.customerDisplayStatus) {
      case 'Delivered':
        return 'This order has been delivered successfully.';
      case 'Collected':
        return 'This order was collected successfully.';
      case 'On the way':
        return 'Your order is on the way to you.';
      case 'Ready for Pickup':
        return 'Your order is ready for collection.';
      case 'Order received':
        return 'Your order has been received and will be processed soon.';
      case 'Cancelled':
        return 'This order was cancelled.';
      default:
        return 'Tap to view full order details and updates.';
    }
  }
}

class _MetaPill extends StatelessWidget {
  final IconData icon;
  final String label;

  const _MetaPill({
    required this.icon,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 15,
            color: _wmOrdersPrimary,
          ),
          const SizedBox(width: 7),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: _wmOrdersTextStrong,
            ),
          ),
        ],
      ),
    );
  }
}

class _OrdersLoadingView extends StatelessWidget {
  const _OrdersLoadingView();

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: const [
        _OrdersOverviewSkeleton(),
        SizedBox(height: 14),
        _OrderCardSkeleton(),
        SizedBox(height: 14),
        _OrderCardSkeleton(),
        SizedBox(height: 14),
        _OrderCardSkeleton(),
      ],
    );
  }
}

class _OrdersOverviewSkeleton extends StatelessWidget {
  const _OrdersOverviewSkeleton();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 162,
      decoration: BoxDecoration(
        color: const Color(0xFFE5E7EB),
        borderRadius: BorderRadius.circular(26),
      ),
    );
  }
}

class _OrderCardSkeleton extends StatelessWidget {
  const _OrderCardSkeleton();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 228,
      decoration: BoxDecoration(
        color: const Color(0xFFEDEDED),
        borderRadius: BorderRadius.circular(24),
      ),
    );
  }
}

class _OrdersEmptyView extends StatelessWidget {
  const _OrdersEmptyView();

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      padding: const EdgeInsets.all(24),
      children: [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: _wmOrdersSurface,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: _wmOrdersBorder),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0C000000),
                blurRadius: 12,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            children: [
              Container(
                width: 92,
                height: 92,
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F4F6),
                  borderRadius: BorderRadius.circular(28),
                ),
                child: const Icon(
                  Icons.shopping_bag_outlined,
                  size: 44,
                  color: _wmOrdersPrimary,
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'No orders yet',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  color: _wmOrdersTextStrong,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Your recent orders and delivery updates will appear here once you complete your first purchase.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.5,
                  fontWeight: FontWeight.w600,
                  color: _wmOrdersTextSoft,
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => Navigator.maybePop(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _wmOrdersPrimary,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(52),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  icon: const Icon(Icons.storefront_outlined),
                  label: const Text(
                    'Start Shopping',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _OrdersErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _OrdersErrorView({
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      padding: const EdgeInsets.all(24),
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: _wmOrdersSurface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: _wmOrdersBorder),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0C000000),
                blurRadius: 12,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            children: [
              const Icon(
                Icons.error_outline_rounded,
                size: 42,
                color: _wmOrdersDanger,
              ),
              const SizedBox(height: 12),
              const Text(
                'Unable to load orders',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: _wmOrdersTextStrong,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  color: _wmOrdersTextSoft,
                  fontWeight: FontWeight.w600,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: onRetry,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _wmOrdersPrimary,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(50),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: const Text(
                    'Retry',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
