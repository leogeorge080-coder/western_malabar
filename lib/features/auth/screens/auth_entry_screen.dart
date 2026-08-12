import 'package:flutter/material.dart';
import 'package:western_malabar/features/auth/screens/checkout_login_gate_sheet.dart';

class AuthEntryScreen extends StatelessWidget {
  const AuthEntryScreen({
    super.key,
    this.title = 'Sign in to your account',
    this.subtitle =
        'Use your phone, Google, or email to save addresses, track orders, and access rewards.',
  });

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F8F8),
      appBar: AppBar(
        title: const Text('Sign In'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        iconTheme: const IconThemeData(color: Colors.black87),
        titleTextStyle: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w900,
          color: Colors.black87,
        ),
      ),
      body: CheckoutLoginGateSheet(
        title: title,
        subtitle: subtitle,
        showTopHandle: false,
        showDismissAction: false,
        includeTopSafeArea: false,
      ),
    );
  }
}
