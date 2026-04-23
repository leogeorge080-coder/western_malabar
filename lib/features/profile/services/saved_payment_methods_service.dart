import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:western_malabar/app/env.dart';
import 'package:western_malabar/features/profile/models/saved_payment_method_model.dart';

class SavedPaymentMethodsService {
  const SavedPaymentMethodsService();

  Future<String> _accessToken() async {
    final token = Supabase.instance.client.auth.currentSession?.accessToken;
    if (token == null || token.isEmpty) {
      throw Exception('User session not available');
    }
    return token;
  }

  Uri _functionUri(String functionName) {
    return Uri.parse('${Env.supabaseUrl}/functions/v1/$functionName');
  }

  Future<Map<String, dynamic>> _post(
    String functionName, {
    Map<String, dynamic>? body,
  }) async {
    final response = await http.post(
      _functionUri(functionName),
      headers: {
        'Content-Type': 'application/json',
        'apikey': Env.supabaseAnonKey,
        'Authorization': 'Bearer ${await _accessToken()}',
      },
      body: jsonEncode(body ?? const <String, dynamic>{}),
    );

    final raw = response.body.trim();
    final decoded = raw.isEmpty
        ? <String, dynamic>{}
        : Map<String, dynamic>.from(jsonDecode(raw) as Map);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception((decoded['error'] ?? raw).toString());
    }

    return decoded;
  }

  Future<List<SavedPaymentMethodModel>> listSavedPaymentMethods() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null || user.isAnonymous) {
      return const <SavedPaymentMethodModel>[];
    }

    final response = await _post('list-saved-payment-methods');
    final items = (response['paymentMethods'] as List<dynamic>? ?? const []);

    return items
        .map(
          (item) => SavedPaymentMethodModel.fromMap(
            Map<String, dynamic>.from(item as Map),
          ),
        )
        .toList();
  }

  Future<void> detachSavedPaymentMethod(String paymentMethodId) async {
    await _post(
      'detach-saved-payment-method',
      body: {
        'payment_method_id': paymentMethodId,
      },
    );
  }

  Future<void> addCardWithPaymentSheet() async {
    final response = await _post('create-saved-payment-setup-intent');

    final customerId = (response['customerId'] ?? '').toString();
    final customerEphemeralKeySecret =
        (response['customerEphemeralKeySecret'] ?? '').toString();
    final setupIntentClientSecret =
        (response['setupIntentClientSecret'] ?? '').toString();

    if (customerId.isEmpty ||
        customerEphemeralKeySecret.isEmpty ||
        setupIntentClientSecret.isEmpty) {
      throw Exception('Invalid setup intent response');
    }

    await Stripe.instance.initPaymentSheet(
      paymentSheetParameters: SetupPaymentSheetParameters(
        merchantDisplayName: 'Malabar Hub',
        customerId: customerId,
        customerEphemeralKeySecret: customerEphemeralKeySecret,
        setupIntentClientSecret: setupIntentClientSecret,
        style: ThemeMode.light,
        appearance: const PaymentSheetAppearance(
          colors: PaymentSheetAppearanceColors(
            primary: Color(0xFF5A2D82),
          ),
        ),
      ),
    );

    await Stripe.instance.presentPaymentSheet();
  }
}
