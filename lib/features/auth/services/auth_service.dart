import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:western_malabar/app/env.dart';

class AuthService {
  AuthService(this.supabase);

  final SupabaseClient supabase;

  void _logDebug(String message) {
    if (kDebugMode) debugPrint(message);
  }

  String _requiredGoogleServerClientId() {
    final clientId = Env.googleWebServerClientId;
    if (clientId == null || clientId.isEmpty) {
      throw Exception(
        'Google sign-in is not configured. Missing GOOGLE_WEB_SERVER_CLIENT_ID in .env.',
      );
    }
    return clientId;
  }

  bool get isSignedIn {
    final user = supabase.auth.currentUser;
    return user != null && !user.isAnonymous;
  }

  bool get isGuestUser {
    final user = supabase.auth.currentUser;
    return user == null || user.isAnonymous;
  }

  User? get currentUser => supabase.auth.currentUser;

  GoogleSignIn _buildGoogleSignIn() {
    return GoogleSignIn(
      scopes: const ['email'],
      serverClientId: _requiredGoogleServerClientId(),
    );
  }

  Future<void> signInWithGoogle() async {
    try {
      final googleSignIn = _buildGoogleSignIn();

      // Force the account picker so the user can choose the correct account
      // instead of silently reusing a cached session.
      await googleSignIn.signOut();
      await googleSignIn.disconnect().catchError((_) {});

      final GoogleSignInAccount? googleUser = await googleSignIn.signIn();
      if (googleUser == null) {
        throw Exception('Google sign-in was cancelled');
      }

      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;

      final String? idToken = googleAuth.idToken;
      final String? accessToken = googleAuth.accessToken;

      if (idToken == null || accessToken == null) {
        throw Exception('Missing Google auth tokens');
      }

      await supabase.auth.signInWithIdToken(
        provider: OAuthProvider.google,
        idToken: idToken,
      );

      await ensureProfileExists();
    } catch (e, st) {
      _logDebug('Auth: Google sign-in failed: $e');
      _logDebug(st.toString());
      rethrow;
    }
  }

  Future<void> signInWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      final AuthResponse result = await supabase.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );

      if (result.user == null) {
        throw Exception('Unable to sign in');
      }

      await ensureProfileExists();
    } catch (e, st) {
      _logDebug('Auth: Email sign-in failed: $e');
      _logDebug(st.toString());
      rethrow;
    }
  }

  Future<void> signUpWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      final AuthResponse result = await supabase.auth.signUp(
        email: email.trim(),
        password: password,
      );

      if (result.user == null) {
        throw Exception('Unable to create account');
      }

      await ensureProfileExists();
    } catch (e, st) {
      _logDebug('Auth: Email sign-up failed: $e');
      _logDebug(st.toString());
      rethrow;
    }
  }

  Future<void> sendPhoneOtp({
    required String phone,
  }) async {
    final normalizedPhone = normalizePhoneNumber(phone);
    if (normalizedPhone == null) {
      throw Exception('Enter a valid mobile number');
    }

    try {
      await supabase.auth.signInWithOtp(
        phone: normalizedPhone,
        shouldCreateUser: true,
      );
    } catch (e, st) {
      _logDebug('Auth: Phone OTP send failed: $e');
      _logDebug(st.toString());
      rethrow;
    }
  }

  Future<void> verifyPhoneOtp({
    required String phone,
    required String token,
  }) async {
    final normalizedPhone = normalizePhoneNumber(phone);
    final cleanToken = token.trim();

    if (normalizedPhone == null) {
      throw Exception('Enter a valid mobile number');
    }

    if (cleanToken.length < 4) {
      throw Exception('Enter the OTP code');
    }

    try {
      final result = await supabase.auth.verifyOTP(
        phone: normalizedPhone,
        token: cleanToken,
        type: OtpType.sms,
      );

      if (result.user == null) {
        throw Exception('Unable to verify phone number');
      }

      await ensureProfileExists();
    } catch (e, st) {
      _logDebug('Auth: Phone OTP verify failed: $e');
      _logDebug(st.toString());
      rethrow;
    }
  }

  Future<void> sendPasswordReset({
    required String email,
  }) async {
    try {
      await supabase.auth.resetPasswordForEmail(email.trim());
    } catch (e, st) {
      _logDebug('Auth: Password reset failed: $e');
      _logDebug(st.toString());
      rethrow;
    }
  }

  Future<void> ensureProfileExists() async {
    final User? user = supabase.auth.currentUser;
    if (user == null) {
      throw Exception('No authenticated user found');
    }

    final Map<String, dynamic>? existing = await supabase
        .from('profiles')
        .select('id')
        .eq('id', user.id)
        .maybeSingle();

    final String fullName = (user.userMetadata?['full_name'] ??
            user.userMetadata?['name'] ??
            user.email?.split('@').first ??
            'User')
        .toString();

    final String email = user.email ?? '';
    final String phone = (user.phone ?? '').trim();
    final Map<String, dynamic> profilePayload = {
      'id': user.id,
      'full_name': fullName,
      'email': email,
      'reward_points': 0,
      'next_reward_at': 200,
      'total_orders': 0,
      'saved_addresses': 0,
      'is_premium': false,
      'role': 'customer',
    };

    final Map<String, dynamic> profilePayloadWithOptionalPhone = {
      ...profilePayload,
      if (phone.isNotEmpty) 'phone': phone,
    };

    try {
      if (existing == null) {
        await supabase.from('profiles').insert(profilePayloadWithOptionalPhone);
      } else {
        await supabase
            .from('profiles')
            .update({
              'full_name': fullName,
              'email': email,
              if (phone.isNotEmpty) 'phone': phone,
            })
            .eq('id', user.id);
      }
    } on PostgrestException catch (e) {
      if (!_isMissingProfilesPhoneColumn(e)) {
        rethrow;
      }

      _logDebug(
        'profiles.phone column missing in backend; retrying profile sync without phone field.',
      );

      if (existing == null) {
        await supabase.from('profiles').insert(profilePayload);
      } else {
        await supabase.from('profiles').update({
          'full_name': fullName,
          'email': email,
        }).eq('id', user.id);
      }
    }
  }

  Future<void> signOut() async {
    final googleSignIn = _buildGoogleSignIn();

    try {
      await googleSignIn.signOut();
    } catch (_) {}

    await supabase.auth.signOut(scope: SignOutScope.global);
  }

  Future<bool> needsProfileNameCompletion() async {
    final user = supabase.auth.currentUser;
    if (user == null) return false;

    final profile = await supabase
        .from('profiles')
        .select('full_name')
        .eq('id', user.id)
        .maybeSingle();

    final fullName = (profile?['full_name'] ?? '').toString().trim();
    return fullName.isEmpty || fullName.toLowerCase() == 'user';
  }

  Future<void> updateProfileName({
    required String fullName,
  }) async {
    final user = supabase.auth.currentUser;
    if (user == null) {
      throw Exception('No authenticated user found');
    }

    final trimmedName = fullName.trim();
    if (trimmedName.isEmpty) {
      throw Exception('Enter your name');
    }

    await supabase
        .from('profiles')
        .update({'full_name': trimmedName}).eq('id', user.id);

    await supabase.auth.updateUser(
      UserAttributes(
        data: {
          'full_name': trimmedName,
          'name': trimmedName,
        },
      ),
    );
  }

  String? normalizePhoneNumber(String raw) {
    final input = raw.trim();
    if (input.isEmpty) return null;

    final hasPlus = input.startsWith('+');
    final digits = input.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return null;

    if (hasPlus) {
      return '+$digits';
    }

    if (digits.startsWith('44') && digits.length >= 11) {
      return '+$digits';
    }

    if (digits.startsWith('0') && digits.length >= 10) {
      return '+44${digits.substring(1)}';
    }

    if (digits.length == 10) {
      return '+44$digits';
    }

    return digits.length >= 11 ? '+$digits' : null;
  }

  bool _isMissingProfilesPhoneColumn(PostgrestException error) {
    final message = error.message.toLowerCase();
    return error.code == 'PGRST204' &&
        message.contains("'phone'") &&
        message.contains("'profiles'");
  }
}
