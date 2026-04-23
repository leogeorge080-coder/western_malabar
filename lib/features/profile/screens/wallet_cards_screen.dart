import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:western_malabar/features/profile/models/saved_payment_method_model.dart';
import 'package:western_malabar/features/profile/services/saved_payment_methods_service.dart';

const _walletBg = Color(0xFFF7F7F7);
const _walletSurface = Colors.white;
const _walletBorder = Color(0xFFE5E7EB);
const _walletTextStrong = Color(0xFF111827);
const _walletTextSoft = Color(0xFF6B7280);
const _walletPrimary = Color(0xFF2A2F3A);
const _walletDanger = Color(0xFFDC2626);
const _walletSuccessSoft = Color(0xFFECFDF5);

class WalletCardsScreen extends StatefulWidget {
  const WalletCardsScreen({super.key});

  @override
  State<WalletCardsScreen> createState() => _WalletCardsScreenState();
}

class _WalletCardsScreenState extends State<WalletCardsScreen> {
  final SavedPaymentMethodsService _service = const SavedPaymentMethodsService();
  late Future<List<SavedPaymentMethodModel>> _future;
  bool _busy = false;

  bool get _isGuest {
    final user = Supabase.instance.client.auth.currentUser;
    return user == null || user.isAnonymous;
  }

  @override
  void initState() {
    super.initState();
    _future = _service.listSavedPaymentMethods();
  }

  Future<void> _reload() async {
    final future = _service.listSavedPaymentMethods();
    setState(() {
      _future = future;
    });
    await future;
  }

  Future<void> _addCard() async {
    setState(() => _busy = true);

    try {
      await _service.addCardWithPaymentSheet();
      await _reload();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Card saved successfully')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save card: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _removeCard(SavedPaymentMethodModel item) async {
    setState(() => _busy = true);

    try {
      await _service.detachSavedPaymentMethod(item.id);
      await _reload();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${item.displayBrand} ending ${item.last4} removed')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not remove card: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _walletBg,
      appBar: AppBar(
        backgroundColor: _walletBg,
        elevation: 0,
        foregroundColor: _walletPrimary,
        title: const Text(
          'Wallet & Cards',
          style: TextStyle(
            fontWeight: FontWeight.w900,
            color: _walletTextStrong,
          ),
        ),
        actions: [
          IconButton(
            onPressed: _busy ? null : () => _reload(),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _isGuest
          ? const _WalletGuestState()
          : FutureBuilder<List<SavedPaymentMethodModel>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const Center(
                    child: CircularProgressIndicator(color: _walletPrimary),
                  );
                }

                if (snapshot.hasError) {
                  return _WalletErrorState(
                    message: snapshot.error.toString(),
                    onRetry: _busy ? null : _reload,
                  );
                }

                final cards = snapshot.data ?? const <SavedPaymentMethodModel>[];

                return RefreshIndicator(
                  onRefresh: _reload,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                    children: [
                      const _WalletHeroCard(),
                      const SizedBox(height: 16),
                      _WalletActionCard(
                        busy: _busy,
                        onAddCard: _busy ? null : _addCard,
                      ),
                      const SizedBox(height: 16),
                      if (cards.isEmpty)
                        const _WalletEmptyState()
                      else
                        ...cards.map(
                          (card) => Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: _SavedCardTile(
                              item: card,
                              busy: _busy,
                              onDelete: () => _removeCard(card),
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}

class _WalletHeroCard extends StatelessWidget {
  const _WalletHeroCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF171A20),
            Color(0xFF2A2F3A),
          ],
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x18000000),
            blurRadius: 16,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Faster checkout, securely stored',
            style: TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w900,
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Save cards with Stripe, reuse them at checkout, and keep Google Pay ready on supported devices.',
            style: TextStyle(
              color: Color(0xFFE5E7EB),
              fontSize: 13,
              fontWeight: FontWeight.w600,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _WalletActionCard extends StatelessWidget {
  final bool busy;
  final VoidCallback? onAddCard;

  const _WalletActionCard({
    required this.busy,
    required this.onAddCard,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _walletSurface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _walletBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Add a card',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color: _walletTextStrong,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Cards are saved by Stripe and will appear automatically in future checkouts.',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: _walletTextSoft,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: onAddCard,
              icon: busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.add_card_rounded),
              label: Text(busy ? 'Working...' : 'Add Secure Card'),
              style: ElevatedButton.styleFrom(
                backgroundColor: _walletPrimary,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(52),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _walletSuccessSoft,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Text(
              'Google Pay remains available in checkout. Apple Pay can be enabled later once the iOS merchant identifier is configured.',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Color(0xFF166534),
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SavedCardTile extends StatelessWidget {
  final SavedPaymentMethodModel item;
  final bool busy;
  final VoidCallback onDelete;

  const _SavedCardTile({
    required this.item,
    required this.busy,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _walletSurface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _walletBorder),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A000000),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: const Color(0xFFF3F4F6),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              Icons.credit_card_rounded,
              color: _walletPrimary,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${item.displayBrand} •••• ${item.last4}',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: _walletTextStrong,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  item.expiryLabel,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: _walletTextSoft,
                  ),
                ),
                if ((item.country ?? '').trim().isNotEmpty ||
                    (item.funding ?? '').trim().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    [
                      if ((item.country ?? '').trim().isNotEmpty) item.country,
                      if ((item.funding ?? '').trim().isNotEmpty) item.funding,
                    ].join(' • '),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _walletTextSoft,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          TextButton.icon(
            onPressed: busy ? null : onDelete,
            icon: const Icon(Icons.delete_outline_rounded, size: 18),
            label: const Text('Remove'),
            style: TextButton.styleFrom(
              foregroundColor: _walletDanger,
            ),
          ),
        ],
      ),
    );
  }
}

class _WalletGuestState extends StatelessWidget {
  const _WalletGuestState();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: const [
        _WalletHeroCard(),
        SizedBox(height: 16),
        _WalletErrorBox(
          title: 'Sign in required',
          message:
              'Please sign in with your customer account before saving cards or using wallet features.',
        ),
      ],
    );
  }
}

class _WalletEmptyState extends StatelessWidget {
  const _WalletEmptyState();

  @override
  Widget build(BuildContext context) {
    return const _WalletErrorBox(
      title: 'No saved cards yet',
      message:
          'Save your first card here and it will show up automatically the next time you choose card payment at checkout.',
    );
  }
}

class _WalletErrorState extends StatelessWidget {
  final String message;
  final Future<void> Function()? onRetry;

  const _WalletErrorState({
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const _WalletHeroCard(),
        const SizedBox(height: 16),
        _WalletErrorBox(
          title: 'Could not load saved cards',
          message: message,
          onRetry: onRetry,
        ),
      ],
    );
  }
}

class _WalletErrorBox extends StatelessWidget {
  final String title;
  final String message;
  final Future<void> Function()? onRetry;

  const _WalletErrorBox({
    required this.title,
    required this.message,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _walletSurface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _walletBorder),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.account_balance_wallet_outlined,
            size: 36,
            color: _walletPrimary,
          ),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: _walletTextStrong,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: _walletTextSoft,
              height: 1.4,
            ),
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 14),
            ElevatedButton(
              onPressed: () => onRetry!(),
              style: ElevatedButton.styleFrom(
                backgroundColor: _walletPrimary,
                foregroundColor: Colors.white,
              ),
              child: const Text('Retry'),
            ),
          ],
        ],
      ),
    );
  }
}
