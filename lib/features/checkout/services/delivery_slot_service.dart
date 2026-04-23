import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:western_malabar/features/checkout/models/delivery_slot_option.dart';

class DeliverySlotService {
  DeliverySlotService(this._supabase);

  final SupabaseClient _supabase;

  static const List<String> _fallbackLabels = <String>[
    'Tomorrow • 6 PM - 8 PM',
    'Tomorrow • 8 PM - 10 PM',
    'Saturday • 10 AM - 12 PM',
  ];

  Future<List<DeliverySlotOption>> fetchSlotOptions(String deliveryType) async {
    try {
      final raw = await _supabase.rpc(
        'get_delivery_slot_options',
        params: {
          'p_delivery_type': deliveryType,
        },
      );

      if (raw is! List || raw.isEmpty) {
        return _fallbackOptions(deliveryType);
      }

      final options = raw
          .cast<dynamic>()
          .map((row) => DeliverySlotOption.fromMap(
                Map<String, dynamic>.from(row as Map),
              ))
          .where((option) => option.label.trim().isNotEmpty)
          .toList()
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

      return options.isEmpty ? _fallbackOptions(deliveryType) : options;
    } catch (_) {
      return _fallbackOptions(deliveryType);
    }
  }

  Future<bool> validateSelection({
    required String deliveryType,
    required String slotLabel,
  }) async {
    final options = await fetchSlotOptions(deliveryType);
    final selected = options.cast<DeliverySlotOption?>().firstWhere(
          (option) => option?.label == slotLabel,
          orElse: () => null,
        );

    if (selected == null) return false;
    return selected.isAvailable;
  }

  List<DeliverySlotOption> _fallbackOptions(String deliveryType) {
    return List<DeliverySlotOption>.generate(
      _fallbackLabels.length,
      (index) => DeliverySlotOption(
        label: _fallbackLabels[index],
        deliveryType: deliveryType,
        sortOrder: index,
        bookedCount: 0,
        isActive: true,
      ),
    );
  }
}

final deliverySlotServiceProvider = Provider<DeliverySlotService>((ref) {
  return DeliverySlotService(Supabase.instance.client);
});

final deliverySlotOptionsProvider =
    FutureProvider.family<List<DeliverySlotOption>, String>((ref, deliveryType) {
  return ref.read(deliverySlotServiceProvider).fetchSlotOptions(deliveryType);
});
