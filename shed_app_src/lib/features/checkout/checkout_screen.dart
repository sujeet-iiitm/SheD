import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/money.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../cart/cart_controller.dart';

class Payment extends Notifier<PaymentMethod> {
  @override
  PaymentMethod build() => PaymentMethod.upi;
  void select(PaymentMethod method) => state = method;
}

final paymentProvider = NotifierProvider<Payment, PaymentMethod>(Payment.new);

final quoteProvider = FutureProvider.autoDispose<Quote?>((ref) async {
  final cart = ref.watch(cartProvider);
  final method = ref.watch(paymentProvider);
  if (cart.vendorId == null) return null;
  return ref.watch(repositoryProvider).quote(cart.vendorId!, cart.quantities, method);
});

class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({super.key});

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  final _form = GlobalKey<FormState>();
  final _landmark = TextEditingController();

  @override
  void dispose() {
    _landmark.dispose();
    super.dispose();
  }

  void _placeOrder() {
    if (!_form.currentState!.validate()) return;
    ref.read(cartProvider.notifier).clear();
    context.go('/placed');
  }

  @override
  Widget build(BuildContext context) {
    final method = ref.watch(paymentProvider);
    final quote = ref.watch(quoteProvider);
    final q = quote.value;

    Widget row(String label, int paise, {bool bold = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [
            Expanded(child: Text(label)),
            Text(rupees(paise), style: bold ? const TextStyle(fontWeight: FontWeight.bold) : null),
          ]),
        );

    return Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _landmark,
              maxLength: 120,
              decoration: const InputDecoration(
                labelText: 'Landmark (required)',
                hintText: 'Near Govt. Hospital, NH19 Chowk',
                border: OutlineInputBorder(),
              ),
              validator: (v) => (v == null || v.trim().length < 5) ? 'Enter a nearby landmark' : null,
            ),
            const Text('GPS pin picker comes with the location step.'),
            const SizedBox(height: 16),
            SegmentedButton<PaymentMethod>(
              segments: const [
                ButtonSegment(value: PaymentMethod.upi, label: Text('UPI')),
                ButtonSegment(value: PaymentMethod.cod, label: Text('Cash on delivery')),
              ],
              selected: {method},
              onSelectionChanged: (s) => ref.read(paymentProvider.notifier).select(s.first),
            ),
            const SizedBox(height: 16),
            if (quote.isLoading) const LinearProgressIndicator(),
            if (quote.hasError) Text('Could not get the price: ${quote.error}'),
            if (q != null) ...[
              row('Items', q.itemTotalPaise),
              row('Delivery fee', q.deliveryFeePaise),
              if (q.codFeePaise > 0) row('Cash handling fee', q.codFeePaise),
              const Divider(),
              row('To pay', q.totalPaise, bold: true),
              Text('Arrives in ${q.etaMin}-${q.etaMax} min'),
            ],
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton(
            onPressed: q == null || quote.isLoading || quote.hasError ? null : _placeOrder,
            child: Text(method == PaymentMethod.upi ? 'Pay by UPI (demo)' : 'Place order (demo)'),
          ),
        ),
      ),
    );
  }
}
