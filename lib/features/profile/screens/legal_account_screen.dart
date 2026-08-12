import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

const _wmLegalBg = Color(0xFFF7F7F7);
const _wmLegalSurface = Colors.white;
const _wmLegalBorder = Color(0xFFE5E7EB);
const _wmLegalPrimary = Color(0xFF2A2F3A);
const _wmLegalTextStrong = Color(0xFF111827);
const _wmLegalTextSoft = Color(0xFF6B7280);
const _wmLegalDanger = Color(0xFFDC2626);

class LegalAccountScreen extends StatelessWidget {
  const LegalAccountScreen({super.key});

  static final Uri _privacyUrl = Uri.parse(
    'https://westernmalabar.com/privacy',
  );
  static final Uri _termsUrl = Uri.parse(
    'https://westernmalabar.com/terms',
  );
  static final Uri _deletionEmail = Uri(
    scheme: 'mailto',
    path: 'support@westernmalabar.com',
    query:
        'subject=Account%20Deletion%20Request&body=Please%20delete%20my%20account.%0A%0ARegistered%20email%20or%20phone:%20',
  );

  Future<void> _openExternalUri(
    BuildContext context,
    Uri uri, {
    required String fallbackMessage,
  }) async {
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (launched || !context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(fallbackMessage)),
    );
  }

  Future<void> _requestDeletion(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Request account deletion'),
          content: const Text(
            'For MVP, deletion requests are handled manually by support. '
            'Continue to open your email app with a prefilled request?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: FilledButton.styleFrom(backgroundColor: _wmLegalPrimary),
              child: const Text('Continue'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) return;
    await _openExternalUri(
      context,
      _deletionEmail,
      fallbackMessage:
          'Could not open email app. Please contact support@westernmalabar.com.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _wmLegalBg,
      appBar: AppBar(
        backgroundColor: _wmLegalBg,
        elevation: 0,
        title: const Text(
          'Legal & Account',
          style: TextStyle(
            color: _wmLegalTextStrong,
            fontWeight: FontWeight.w900,
          ),
        ),
        iconTheme: const IconThemeData(color: _wmLegalPrimary),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _wmLegalSurface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _wmLegalBorder),
            ),
            child: const Text(
              'Review legal policies and manage account-level requests.',
              style: TextStyle(
                color: _wmLegalTextSoft,
                fontWeight: FontWeight.w600,
                height: 1.4,
              ),
            ),
          ),
          const SizedBox(height: 14),
          _SectionCard(
            title: 'Legal documents',
            children: [
              _ActionTile(
                icon: Icons.privacy_tip_outlined,
                title: 'Privacy Policy',
                subtitle: 'How we process and protect customer data.',
                onTap: () {
                  _openExternalUri(
                    context,
                    _privacyUrl,
                    fallbackMessage: 'Could not open Privacy Policy.',
                  );
                },
              ),
              const SizedBox(height: 10),
              _ActionTile(
                icon: Icons.description_outlined,
                title: 'Terms & Conditions',
                subtitle: 'Rules for ordering, delivery, and refunds.',
                onTap: () {
                  _openExternalUri(
                    context,
                    _termsUrl,
                    fallbackMessage: 'Could not open Terms & Conditions.',
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 14),
          _SectionCard(
            title: 'Account controls',
            children: [
              _ActionTile(
                icon: Icons.person_remove_outlined,
                iconColor: _wmLegalDanger,
                title: 'Request account deletion',
                subtitle:
                    'Send a deletion request to support. Final deletion is manual in MVP.',
                onTap: () => _requestDeletion(context),
              ),
              const SizedBox(height: 10),
              const _ActionTile(
                icon: Icons.schedule_rounded,
                title: 'Data export',
                subtitle: 'Self-serve export will be available in a later release.',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.children,
  });

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _wmLegalSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _wmLegalBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: _wmLegalTextStrong,
            ),
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
    this.iconColor = _wmLegalPrimary,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFF9FAFB),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _wmLegalBorder),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: iconColor),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: _wmLegalTextStrong,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: _wmLegalTextSoft,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                onTap == null
                    ? Icons.schedule_rounded
                    : Icons.chevron_right_rounded,
                color: _wmLegalTextSoft,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
