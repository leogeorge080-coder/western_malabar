class DeliverySlotOption {
  final String label;
  final String deliveryType;
  final int sortOrder;
  final int? capacity;
  final int bookedCount;
  final bool isActive;
  final String? helperText;

  const DeliverySlotOption({
    required this.label,
    required this.deliveryType,
    required this.sortOrder,
    required this.bookedCount,
    required this.isActive,
    this.capacity,
    this.helperText,
  });

  factory DeliverySlotOption.fromMap(Map<String, dynamic> map) {
    return DeliverySlotOption(
      label: (map['slot_label'] ?? '').toString(),
      deliveryType: (map['delivery_type'] ?? '').toString(),
      sortOrder: (map['sort_order'] as num?)?.toInt() ?? 0,
      capacity: (map['capacity'] as num?)?.toInt(),
      bookedCount: (map['booked_count'] as num?)?.toInt() ?? 0,
      isActive: map['is_active'] != false,
      helperText: map['helper_text']?.toString(),
    );
  }

  int? get remainingCapacity {
    final total = capacity;
    if (total == null) return null;
    final remaining = total - bookedCount;
    return remaining < 0 ? 0 : remaining;
  }

  bool get isAvailable {
    final remaining = remainingCapacity;
    if (!isActive) return false;
    if (remaining == null) return true;
    return remaining > 0;
  }

  String? get availabilityLabel {
    if (!isActive) return 'Unavailable';

    final remaining = remainingCapacity;
    if (remaining == null) return helperText;
    if (remaining <= 0) return 'Fully booked';
    if (remaining <= 3) return 'Only $remaining slot(s) left';
    return helperText ?? '$remaining slot(s) left';
  }
}
