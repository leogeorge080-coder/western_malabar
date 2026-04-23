class SavedPaymentMethodModel {
  final String id;
  final String brand;
  final String last4;
  final int? expMonth;
  final int? expYear;
  final String? funding;
  final String? country;

  const SavedPaymentMethodModel({
    required this.id,
    required this.brand,
    required this.last4,
    required this.expMonth,
    required this.expYear,
    required this.funding,
    required this.country,
  });

  factory SavedPaymentMethodModel.fromMap(Map<String, dynamic> map) {
    return SavedPaymentMethodModel(
      id: (map['id'] ?? '').toString(),
      brand: (map['brand'] ?? 'card').toString(),
      last4: (map['last4'] ?? '').toString(),
      expMonth: (map['expMonth'] as num?)?.toInt(),
      expYear: (map['expYear'] as num?)?.toInt(),
      funding: map['funding']?.toString(),
      country: map['country']?.toString(),
    );
  }

  String get displayBrand {
    final normalized = brand.trim().toLowerCase();
    switch (normalized) {
      case 'visa':
        return 'Visa';
      case 'mastercard':
        return 'Mastercard';
      case 'amex':
        return 'American Express';
      case 'discover':
        return 'Discover';
      default:
        if (normalized.isEmpty) return 'Card';
        return normalized[0].toUpperCase() + normalized.substring(1);
    }
  }

  String get expiryLabel {
    if (expMonth == null || expYear == null) return 'Expiry unavailable';
    final month = expMonth!.toString().padLeft(2, '0');
    final year = expYear!.toString();
    final shortYear = year.length > 2 ? year.substring(year.length - 2) : year;
    return 'Exp $month/$shortYear';
  }
}
