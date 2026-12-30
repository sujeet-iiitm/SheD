import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/config.dart';
import '../../app/theme.dart';
import '../../core/idempotency.dart';
import '../../core/money.dart';
import '../../core/validators.dart';
import '../../core/widgets/brand_widgets.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../addresses/address_providers.dart';
import '../addresses/map_pin_picker.dart';
import '../auth/session.dart';
import '../cart/cart_controller.dart';
import '../orders/order_providers.dart';

class Payment extends Notifier<PaymentMethod> {
  @override
  PaymentMethod build() => PaymentMethod.upi;

  void select(PaymentMethod method) => state = method;
}

final paymentProvider = NotifierProvider<Payment, PaymentMethod>(Payment.new);

/// True once the server says it can take UPI payments.
final upiEnabledProvider = Provider<bool>(
  (ref) => ref.watch(settingsProvider).value?.upiEnabled ?? AppConfig.demoMode,
);

/// The method actually used: the customer's choice, limited to what is available.
final effectivePaymentProvider = Provider<PaymentMethod>((ref) {
  if (!ref.watch(upiEnabledProvider)) return PaymentMethod.cod;
  final codBlocked = ref.watch(sessionProvider)?.codBlocked ?? false;
  return codBlocked ? PaymentMethod.upi : ref.watch(paymentProvider);
});

class DropPin {
  const DropPin(this.lat, this.lng);

  final double lat;
  final double lng;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DropPin && other.lat == lat && other.lng == lng;

  @override
  int get hashCode => Object.hash(lat, lng);
}

final checkoutQuoteProvider = FutureProvider.autoDispose.family<Quote?, DropPin>((ref, pin) async {
  final cart = ref.watch(cartProvider);
  final method = ref.watch(effectivePaymentProvider);
  if (cart.vendorId == null || cart.lines.isEmpty) return null;
  return ref.watch(repositoryProvider).quote(
        cart.vendorId!,
        cart.quantities,
        method,
        dropLat: pin.lat,
        dropLng: pin.lng,
      );
});

class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({super.key});

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  final _form = GlobalKey<FormState>();
  final _landmarkController = TextEditingController();
  final _noteController = TextEditingController();
  final String _idempotencyKey = generateIdempotencyKey();

  double _dropLat = AppConfig.defaultCenterLat;
  double _dropLng = AppConfig.defaultCenterLng;
  bool _pinInitialized = false;
  bool _showMap = false;
  bool _submitting = false;
  String? _submitError;

  @override
  void dispose() {
    _landmarkController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _applyAddress(Address address) {
    setState(() {
      _dropLat = address.lat;
      _dropLng = address.lng;
      _landmarkController.text = address.landmark;
      _pinInitialized = true;
      _submitError = null;
    });
  }

  Future<void> _placeOrder(Quote quote) async {
    final user = ref.read(sessionProvider);
    if (user == null) {
      context.go('/login');
      return;
    }
    if (!user.isPhoneVerified) {
      context.push('/verify-phone?next=/checkout');
      return;
    }
    if (!_form.currentState!.validate()) return;

    final cart = ref.read(cartProvider);
    if (cart.vendorId == null || cart.lines.isEmpty) return;

    final method = ref.read(effectivePaymentProvider);
    setState(() {
      _submitting = true;
      _submitError = null;
    });
    try {
      final order = await ref.read(repositoryProvider).placeOrder(
            vendorId: cart.vendorId!,
            qtyByVariant: cart.quantities,
            paymentMethod: method,
            dropLat: _dropLat,
            dropLng: _dropLng,
            landmark: _landmarkController.text.trim(),
            customerPhone: user.phone!,
            idempotencyKey: _idempotencyKey,
            note: _noteController.text.trim(),
          );
      ref.read(cartProvider.notifier).clear();
      ref.invalidate(ordersProvider);
      if (!mounted) return;
      context.go('/orders/${order.id}');
    } on RepositoryException catch (e) {
      if (mounted) setState(() => _submitError = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _submitError = 'Could not place order. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(sessionProvider);
    final cart = ref.watch(cartProvider);
    final upiEnabled = ref.watch(upiEnabledProvider);
    final effectiveMethod = ref.watch(effectivePaymentProvider);
    final settingsAsync = ref.watch(settingsProvider);
    final addressesAsync = ref.watch(addressesProvider);
    final activeAddress = ref.watch(activeAddressProvider);

    if (!_pinInitialized && activeAddress != null) {
      _dropLat = activeAddress.lat;
      _dropLng = activeAddress.lng;
      _landmarkController.text = activeAddress.landmark;
      _pinInitialized = true;
    }

    final shopFuture = cart.vendorId == null
        ? null
        : ref.watch(repositoryProvider).vendor(cart.vendorId!);
    final quoteAsync = ref.watch(checkoutQuoteProvider(DropPin(_dropLat, _dropLng)));
    final quote = quoteAsync.value;
    final codBlocked = user?.codBlocked ?? false;

    return Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: cart.lines.isEmpty
          ? const Center(child: Text('Your cart is empty'))
          : Form(
              key: _form,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 100),
                children: [
                  if (user != null && !user.isPhoneVerified)
                    Card(
                      color: const Color(0xFFFFF4E6),
                      margin: const EdgeInsets.only(bottom: 12),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            const Icon(Icons.phone_android, color: Color(0xFFD9480F)),
                            const SizedBox(width: 10),
                            const Expanded(
                              child: Text(
                                'Verify your mobile number once before placing your first order.',
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                              ),
                            ),
                            TextButton(
                              onPressed: () => context.push('/verify-phone?next=/checkout'),
                              child: const Text('Verify'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Expanded(
                                child: CardHeading(Icons.location_on_outlined, 'Delivery location'),
                              ),
                              TextButton.icon(
                                onPressed: () => setState(() => _showMap = !_showMap),
                                icon: Icon(_showMap ? Icons.expand_less : Icons.map_outlined, size: 18),
                                label: Text(_showMap ? 'Hide map' : 'Adjust pin'),
                              ),
                            ],
                          ),
                          addressesAsync.when(
                            loading: () => const SizedBox.shrink(),
                            error: (_, _) => const SizedBox.shrink(),
                            data: (list) => list.isEmpty
                                ? const SizedBox.shrink()
                                : Padding(
                                    padding: const EdgeInsets.only(top: 10, bottom: 14),
                                    child: Wrap(
                                      spacing: 8,
                                      runSpacing: 6,
                                      children: [
                                        for (final addr in list)
                                          ChoiceChip(
                                            label: Text(addr.label),
                                            selected: addr.lat == _dropLat && addr.lng == _dropLng,
                                            onSelected: (_) => _applyAddress(addr),
                                          ),
                                      ],
                                    ),
                                  ),
                          ),
                          if (_showMap)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: settingsAsync.when(
                                loading: () => const SizedBox(
                                  height: 200,
                                  child: Center(child: CircularProgressIndicator()),
                                ),
                                error: (e, _) => Text('Map unavailable: $e'),
                                data: (settings) => FutureBuilder<Vendor>(
                                  future: shopFuture,
                                  builder: (_, snap) => MapPinPicker(
                                    settings: settings,
                                    pinLat: _dropLat,
                                    pinLng: _dropLng,
                                    shopLat: snap.data?.lat,
                                    shopLng: snap.data?.lng,
                                    shopName: snap.data?.name,
                                    height: 220,
                                    onChanged: (lat, lng) => setState(() {
                                      _dropLat = lat;
                                      _dropLng = lng;
                                      _submitError = null;
                                    }),
                                  ),
                                ),
                              ),
                            ),
                          TextFormField(
                            controller: _landmarkController,
                            maxLength: 120,
                            decoration: const InputDecoration(
                              labelText: 'Landmark (required)',
                              hintText: 'Near Govt. Hospital, NH19 Chowk',
                            ),
                            validator: Validators.validateLandmark,
                          ),
                          const SizedBox(height: 10),
                          TextFormField(
                            controller: _noteController,
                            maxLength: 160,
                            decoration: const InputDecoration(
                              labelText: 'Delivery note (optional)',
                              hintText: 'Call when you reach the gate',
                              counterText: '',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const CardHeading(Icons.account_balance_wallet_outlined, 'Payment method'),
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            child: SegmentedButton<PaymentMethod>(
                              segments: [
                                ButtonSegment(
                                  value: PaymentMethod.upi,
                                  enabled: upiEnabled,
                                  icon: const Icon(Icons.qr_code_2, size: 18),
                                  label: Text(upiEnabled ? 'UPI · PhonePe' : 'UPI · soon'),
                                ),
                                ButtonSegment(
                                  value: PaymentMethod.cod,
                                  enabled: !codBlocked,
                                  icon: const Icon(Icons.payments_outlined, size: 18),
                                  label: const Text('Cash on Delivery'),
                                ),
                              ],
                              selected: {effectiveMethod},
                              onSelectionChanged: (s) =>
                                  ref.read(paymentProvider.notifier).select(s.first),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            effectiveMethod == PaymentMethod.upi
                                ? 'No extra fee with PhonePe UPI.'
                                : 'COD fee: ₹5 up to 2 km, then +₹1.25/km rounded to rupee.',
                            style: const TextStyle(fontSize: 12.5, color: ShedTheme.mutedText),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const CardHeading(Icons.receipt_outlined, 'Bill summary'),
                          const SizedBox(height: 10),
                          if (quoteAsync.isLoading) const LinearProgressIndicator(),
                          if (quoteAsync.hasError)
                            Text(
                              '${quoteAsync.error}',
                              style: TextStyle(color: Theme.of(context).colorScheme.error),
                            ),
                          if (quote != null) ...[
                            _BillRow('Items (${cart.count})', quote.itemTotalPaise),
                            _BillRow(
                              'Delivery fee (${quote.distanceKm.toStringAsFixed(1)} km)',
                              quote.deliveryFeePaise,
                            ),
                            if (quote.codFeePaise > 0)
                              _BillRow('Cash handling fee', quote.codFeePaise),
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 8),
                              child: Divider(),
                            ),
                            _BillRow('To pay', quote.totalPaise, bold: true),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                const Icon(Icons.schedule, size: 16, color: ShedTheme.vegGreen),
                                const SizedBox(width: 6),
                                Text(
                                  'Estimated delivery: ${quote.etaMin}-${quote.etaMax} min',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: ShedTheme.vegGreen,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (_submitError != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _submitError!,
                      style: TextStyle(color: Theme.of(context).colorScheme.error),
                    ),
                  ],
                ],
              ),
            ),
      bottomNavigationBar: Container(
        color: Colors.white,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: FilledButton(
              onPressed: (quote == null ||
                      quoteAsync.isLoading ||
                      quoteAsync.hasError ||
                      _submitting)
                  ? null
                  : () => _placeOrder(quote),
              child: _submitting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(
                      user != null && !user.isPhoneVerified
                          ? 'Verify phone to place order'
                          : (effectiveMethod == PaymentMethod.upi
                              ? 'Pay ${quote != null ? rupees(quote.totalPaise) : ''} via PhonePe'
                              : 'Place COD order${quote != null ? ' · ${rupees(quote.totalPaise)}' : ''}'),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BillRow extends StatelessWidget {
  const _BillRow(this.label, this.paise, {this.bold = false});

  final String label;
  final int paise;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: bold ? 15.5 : 14,
      fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(rupees(paise), style: style),
        ],
      ),
    );
  }
}
