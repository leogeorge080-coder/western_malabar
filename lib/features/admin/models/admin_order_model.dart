class AdminOrderModel {
  final String id;
  final String? orderNumber;
  final String? customerName;
  final String? customerEmail;
  final String? phone;
  final String? deliverySlot;
  final String? paymentMethod;
  final String? paymentStatus;
  final String? status;
  final String? adminStatus;
  final int? totalCents;
  final bool hasFrozenItems;
  final int printedLabelCount;
  final String? freezerStatus;
  final String? deliveryStatus;
  final DateTime? createdAt;

  final String? addressLine1;
  final String? addressLine2;
  final String? city;
  final String? postcode;

  final double? latitude;
  final double? longitude;

  final DateTime? outForDeliveryAt;
  final DateTime? deliveredAt;

  const AdminOrderModel({
    required this.id,
    this.orderNumber,
    this.customerName,
    this.customerEmail,
    this.phone,
    this.deliverySlot,
    this.paymentMethod,
    this.paymentStatus,
    this.status,
    this.adminStatus,
    this.totalCents,
    this.hasFrozenItems = false,
    this.printedLabelCount = 1,
    this.freezerStatus,
    this.deliveryStatus,
    this.createdAt,
    this.addressLine1,
    this.addressLine2,
    this.city,
    this.postcode,
    this.latitude,
    this.longitude,
    this.outForDeliveryAt,
    this.deliveredAt,
  });

  factory AdminOrderModel.fromMap(Map<String, dynamic> map) {
    return AdminOrderModel(
      id: map['id'] as String,
      orderNumber: map['order_number'] as String?,
      customerName: map['customer_name'] as String?,
      customerEmail: map['customer_email'] as String?,
      phone: map['phone'] as String?,
      deliverySlot: map['delivery_slot'] as String?,
      paymentMethod: map['payment_method'] as String?,
      paymentStatus: map['payment_status'] as String?,
      status: map['status'] as String?,
      adminStatus: map['admin_status'] as String?,
      totalCents: map['total_cents'] as int?,
      hasFrozenItems: map['has_frozen_items'] as bool? ?? false,
      printedLabelCount: (map['printed_label_count'] as num?)?.toInt() ?? 1,
      freezerStatus: map['freezer_status'] as String?,
      deliveryStatus: map['delivery_status'] as String?,
      createdAt: map['created_at'] != null
          ? DateTime.tryParse(map['created_at'] as String)
          : null,
      addressLine1: map['address_line1'] as String?,
      addressLine2: map['address_line2'] as String?,
      city: map['city'] as String?,
      postcode: map['postcode'] as String?,
      latitude:
          map['latitude'] != null ? (map['latitude'] as num).toDouble() : null,
      longitude: map['longitude'] != null
          ? (map['longitude'] as num).toDouble()
          : null,
      outForDeliveryAt: map['out_for_delivery_at'] != null
          ? DateTime.tryParse(map['out_for_delivery_at'] as String)
          : null,
      deliveredAt: map['delivered_at'] != null
          ? DateTime.tryParse(map['delivered_at'] as String)
          : null,
    );
  }

  String get safeStatus => (status ?? '').trim().toLowerCase();
  String get safeAdminStatus => (adminStatus ?? '').trim().toLowerCase();
  String get safeDeliveryStatus => (deliveryStatus ?? '').trim().toLowerCase();
  String get safePaymentStatus => (paymentStatus ?? '').trim().toLowerCase();

  bool get isDelivered {
    return safeDeliveryStatus == 'delivered' ||
        safeStatus == 'delivered' ||
        safeAdminStatus == 'delivered' ||
        deliveredAt != null;
  }

  bool get isCancelled {
    return safeStatus == 'cancelled' ||
        safeStatus == 'canceled' ||
        safeAdminStatus == 'cancelled' ||
        safeAdminStatus == 'canceled';
  }

  bool get isOutForDelivery {
    if (isDelivered || isCancelled) return false;

    return safeDeliveryStatus == 'out_for_delivery' ||
        safeStatus == 'out_for_delivery' ||
        outForDeliveryAt != null;
  }

  bool get isPacked {
    if (isDelivered || isOutForDelivery || isCancelled) return false;

    return safeStatus == 'packed' ||
        safeAdminStatus == 'packed' ||
        safeAdminStatus == 'frozen_staged';
  }

  bool get isPicked {
    if (isDelivered || isOutForDelivery || isPacked || isCancelled) {
      return false;
    }
    return safeAdminStatus == 'picked' || safeStatus == 'picked';
  }

  bool get isPicking {
    if (isDelivered || isOutForDelivery || isPacked || isPicked || isCancelled) {
      return false;
    }
    return safeAdminStatus == 'picking';
  }

  bool get isPartiallyPicked {
    if (isDelivered || isOutForDelivery || isPacked || isPicked || isCancelled) {
      return false;
    }
    return safeAdminStatus == 'partially_picked';
  }

  bool get isPending {
    return !isCancelled &&
        !isDelivered &&
        !isOutForDelivery &&
        !isPacked &&
        !isPicked &&
        !isPartiallyPicked &&
        !isPicking;
  }

  bool get isFrozenStaged => safeAdminStatus == 'frozen_staged';

  bool get canDispatch => isPacked && !isOutForDelivery && !isDelivered;
  bool get canDeliver => isOutForDelivery && !isDelivered;
  bool get isActiveDeliveryOrder => canDispatch || canDeliver;

  String get displayStatusLabel {
    if (isCancelled) return 'CANCELLED';
    if (isDelivered) return 'DELIVERED';
    if (isOutForDelivery) return 'OUT FOR DELIVERY';
    if (isPacked) return 'PACKED';
    if (isPicked) return 'FULLY PICKED';
    if (isPartiallyPicked) return 'PARTIALLY PICKED';
    if (isPicking) return 'PICKING';
    return 'PENDING';
  }

  String get operationalBucket {
    if (isCancelled) return 'cancelled';
    if (isDelivered) return 'delivered';
    if (isOutForDelivery) return 'out_for_delivery';
    if (isPacked) return 'packed';
    if (isPicked) return 'picked';
    if (isPartiallyPicked) return 'partially_picked';
    if (isPicking) return 'picking';
    return 'pending';
  }

  int get statusPriority {
    if (isCancelled) return 7;
    if (isDelivered) return 0;
    if (isOutForDelivery) return 1;
    if (isPacked) return 2;
    if (isPicked) return 3;
    if (isPartiallyPicked) return 4;
    if (isPicking) return 5;
    return 6;
  }

  bool get hasPinnedLocation => latitude != null && longitude != null;

  String get fullAddress {
    final parts = [
      addressLine1,
      addressLine2,
      city,
      postcode,
    ].where((e) => e != null && e.trim().isNotEmpty).cast<String>().toList();

    return parts.join(', ');
  }
}
