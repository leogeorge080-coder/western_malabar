class AdminOrderItemModel {
  final String id;
  final String orderId;
  final String? productId;
  final String productName;
  final String? brandName;
  final String? image;
  final int qty;
  final int? unitPriceCents;
  final int? lineTotalCents;
  final bool isFrozen;
  final String pickingStatus;
  final int pickedQty;
  final int shortPickQty;
  final String? shortPickReason;
  final int packedQty;
  final String approvalStatus;
  final String? approvalContactMethod;
  final String? approvalNotes;
  final DateTime? pickedAt;
  final DateTime? shortPickedAt;
  final DateTime? packedAt;
  final DateTime? approvalRequestedAt;
  final DateTime? approvalResolvedAt;
  final String? replacementOrderItemId;
  final String? replacementProductId;
  final String? replacementProductName;
  final String? replacementBarcode;
  final String? replacedOrderItemId;
  final bool isReplacement;

  const AdminOrderItemModel({
    required this.id,
    required this.orderId,
    this.productId,
    required this.productName,
    this.brandName,
    this.image,
    required this.qty,
    this.unitPriceCents,
    this.lineTotalCents,
    this.isFrozen = false,
    this.pickingStatus = 'pending',
    this.pickedQty = 0,
    this.shortPickQty = 0,
    this.shortPickReason,
    this.packedQty = 0,
    this.approvalStatus = 'not_requested',
    this.approvalContactMethod,
    this.approvalNotes,
    this.pickedAt,
    this.shortPickedAt,
    this.packedAt,
    this.approvalRequestedAt,
    this.approvalResolvedAt,
    this.replacementOrderItemId,
    this.replacementProductId,
    this.replacementProductName,
    this.replacementBarcode,
    this.replacedOrderItemId,
    this.isReplacement = false,
  });

  factory AdminOrderItemModel.fromMap(Map<String, dynamic> map) {
    return AdminOrderItemModel(
      id: (map['id'] ?? '').toString(),
      orderId: (map['order_id'] ?? '').toString(),
      productId: map['product_id']?.toString(),
      productName: (map['product_name'] ?? 'Unknown Product').toString(),
      brandName: map['brand_name']?.toString(),
      image: map['image']?.toString(),
      qty: (map['qty'] as num?)?.toInt() ?? 1,
      unitPriceCents: (map['unit_price_cents'] as num?)?.toInt(),
      lineTotalCents: (map['line_total_cents'] as num?)?.toInt(),
      isFrozen: map['is_frozen'] == true,
      pickingStatus: (map['picking_status'] ?? 'pending').toString(),
      pickedQty: (map['picked_qty'] as num?)?.toInt() ?? 0,
      shortPickQty: (map['short_pick_qty'] as num?)?.toInt() ?? 0,
      shortPickReason: map['short_pick_reason']?.toString(),
      packedQty: (map['packed_qty'] as num?)?.toInt() ?? 0,
      approvalStatus: (map['approval_status'] ?? 'not_requested').toString(),
      approvalContactMethod: map['approval_contact_method']?.toString(),
      approvalNotes: map['approval_notes']?.toString(),
      pickedAt: map['picked_at'] != null
          ? DateTime.tryParse(map['picked_at'].toString())
          : null,
      shortPickedAt: map['short_picked_at'] != null
          ? DateTime.tryParse(map['short_picked_at'].toString())
          : null,
      packedAt: map['packed_at'] != null
          ? DateTime.tryParse(map['packed_at'].toString())
          : null,
      approvalRequestedAt: map['approval_requested_at'] != null
          ? DateTime.tryParse(map['approval_requested_at'].toString())
          : null,
      approvalResolvedAt: map['approval_resolved_at'] != null
          ? DateTime.tryParse(map['approval_resolved_at'].toString())
          : null,
      replacementOrderItemId: map['replacement_order_item_id']?.toString(),
      replacementProductId: map['replacement_product_id']?.toString(),
      replacementProductName: map['replacement_product_name']?.toString(),
      replacementBarcode: map['replacement_barcode']?.toString(),
      replacedOrderItemId: map['replaced_order_item_id']?.toString(),
      isReplacement: map['is_replacement'] == true,
    );
  }

  int get resolvedQty => pickedQty + shortPickQty;
  bool get isFullyPicked => pickedQty >= qty;
  bool get isResolved => resolvedQty >= qty;
  bool get isPartiallyPicked => pickedQty > 0 && pickedQty < qty;
  bool get isShortPicked => shortPickQty > 0;
  String get safeApprovalStatus => approvalStatus.trim().toLowerCase();
  bool get isApprovalRequired => safeApprovalStatus == 'approval_required';
  bool get hasApprovedReplacement =>
      safeApprovalStatus == 'approved_replacement_added' ||
      (replacementOrderItemId ?? '').trim().isNotEmpty;
  bool get canRequestApproval =>
      !isReplacement && !isResolved && !hasApprovedReplacement;
}
