// lib/app/env.dart
import 'package:flutter_dotenv/flutter_dotenv.dart';

class Env {
  static String get supabaseUrl => dotenv.env['SUPABASE_URL']!;
  static String get supabaseAnonKey => dotenv.env['SUPABASE_ANON_KEY']!;
  static String get postcodeApiKey => dotenv.env['POSTCODE_API_KEY']!;
  static String get stripePublishableKey =>
      dotenv.env['STRIPE_PUBLISHABLE_KEY']!;
  static String? get googleWebServerClientId {
    final value = dotenv.env['GOOGLE_WEB_SERVER_CLIENT_ID']?.trim();
    if (value == null || value.isEmpty) return null;
    return value;
  }
  static String? get stripeMerchantIdentifier {
    final value = dotenv.env['STRIPE_MERCHANT_IDENTIFIER']?.trim();
    if (value == null || value.isEmpty) return null;
    return value;
  }
  static String? get sentryDsn {
    final value = dotenv.env['SENTRY_DSN']?.trim();
    if (value == null || value.isEmpty) return null;
    return value;
  }

  static String get sentryEnvironment {
    final value = dotenv.env['SENTRY_ENVIRONMENT']?.trim();
    if (value == null || value.isEmpty) {
      return 'development';
    }
    return value;
  }
}
