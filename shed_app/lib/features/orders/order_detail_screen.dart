import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/money.dart';
import '../../core/widgets/brand_widgets.dart';
import '../../core/widgets/status_badge.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import 'order_providers.dart';
import 'orders_screen.dart';

class OrderDetailScreen extends ConsumerWidget {
  const OrderDetailScreen({super.key, required this.orderId});

  final String orderId;

  static const _flow = [
    OrderStatus.pending,
    OrderStatus.accepted,
    OrderStatus.preparing,
    OrderStatus.ready,
    OrderStatus.outForDelivery,
    OrderStatus.delivered,
  ];

  Future<void> _cancelOrder(BuildContext context, WidgetRef ref, Order order) async {
    // Not disposed here: the dialog still uses it while it animates closed.
    final reasonController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text('Cancel order #${order.orderNo}?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Cancellation is free before the shop starts preparing.'),
            const SizedBox(height: 12),
            TextField(
              controller: reasonController,
              maxLength: 100,
              decoration: const InputDecoration(
                labelText: 'Reason (optional)',
                hintText: 'Changed my mind',
                counterText: '',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Keep order'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Cancel order'),
          ),
        ],
      ),
    );
    final reason = reasonController.text.trim();
    if (confirmed != true) return;

    try {
      await ref.read(repositoryProvider).cancelOrder(order.id, reason: reason);
      ref.invalidate(orderDetailProvider(order.id));
      ref.invalidate(ordersProvider);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Order cancelled')),
      );
    } on RepositoryException catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orderAsync = ref.watch(orderDetailProvider(orderId));

    return Scaffold(
      appBar: AppBar(
        title: Text(orderAsync.value != null ? 'Order #${orderAsync.value!.orderNo}' : 'Order details'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/orders');
            }
          },
        ),
      ),
      body: orderAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => EmptyStateView(
          icon: Icons.error_outline,
          title: 'Could not load order',
          subtitle: '$e',
          actionLabel: 'Back to orders',
          onAction: () => context.go('/orders'),
        ),
        data: (order) {
          final isClosedNegative =
              order.status == OrderStatus.cancelled || order.status == OrderStatus.rejected;
          final currentStepIndex = _flow.indexOf(order.status);

          return ListView(
            padding: const EdgeInsets.all(14),
            children: [
              Card(
                color: orderStatusColor(order.status),
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              order.vendorName,
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              order.status.isActive
                                  ? 'ETA: ${order.etaMinMins}-${order.etaMaxMins} min · ${order.distanceKm.toStringAsFixed(1)} km'
                                  : 'Order ${order.status.label.toLowerCase()}',
                              style: const TextStyle(fontSize: 13, color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                      StatusBadge(
                        label: order.status.label,
                        color: orderStatusColor(order.status),
                        backgroundColor: Colors.white,
                      ),
                    ],
                  ),
                ),
              ),
              if (order.status == OrderStatus.pending)
                const Padding(
                  padding: EdgeInsets.only(top: 10),
                  child: Text(
                    'Waiting for the shop to accept. If it does not accept within 10 minutes, the order is cancelled automatically.',
                    style: TextStyle(fontSize: 12.5, color: ShedTheme.mutedText),
                  ),
                ),
              if (order.status.isActive) ...[
                const SizedBox(height: 12),
                Card(
                  color: ShedTheme.surfaceTint,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Icon(Icons.lock_outline, color: Theme.of(context).colorScheme.primary),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Delivery OTP',
                                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                              ),
                              const Text(
                                'Share this 4-digit code with the rider when your order arrives.',
                                style: TextStyle(fontSize: 12, color: ShedTheme.mutedText),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.4),
                            ),
                          ),
                          child: Text(
                            order.deliveryOtp,
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 3,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const CardHeading(Icons.timeline, 'Status timeline'),
                      const SizedBox(height: 10),
                      if (isClosedNegative) ...[
                        Row(
                          children: [
                            const Icon(Icons.cancel, color: ShedTheme.nonVegRed, size: 22),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                '${order.status.label}${order.cancelReason != null ? ' — ${order.cancelReason}' : ''}',
                                style: const TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ] else
                        for (final (i, step) in _flow.indexed)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 5),
                            child: Row(
                              children: [
                                Icon(
                                  i <= currentStepIndex
                                      ? Icons.check_circle
                                      : Icons.radio_button_unchecked,
                                  size: 20,
                                  color: i <= currentStepIndex
                                      ? ShedTheme.vegGreen
                                      : const Color(0xFFADB5BD),
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  step.label,
                                  style: TextStyle(
                                    fontWeight: i == currentStepIndex
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: i <= currentStepIndex ? null : ShedTheme.mutedText,
                                  ),
                                ),
                              ],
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
                      const CardHeading(Icons.shopping_bag_outlined, 'Items'),
                      const SizedBox(height: 8),
                      for (final item in order.items)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${item.quantity}× ${item.nameSnapshot} (${item.variantSnapshot})',
                                ),
                              ),
                              Text(
                                rupees(item.lineTotalPaise),
                                style: const TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 8),
                        child: Divider(),
                      ),
                      _SummaryRow('Item total', order.itemTotalPaise),
                      _SummaryRow('Delivery fee', order.deliveryFeePaise),
                      if (order.codFeePaise > 0)
                        _SummaryRow('Cash handling fee', order.codFeePaise),
                      const SizedBox(height: 4),
                      _SummaryRow('Total', order.totalPaise, bold: true),
                      const SizedBox(height: 8),
                      Text(
                        'Payment: ${order.paymentMethod == PaymentMethod.upi ? 'UPI (PhonePe)' : 'Cash on Delivery'} · ${order.paymentStatus.name.toUpperCase()}',
                        style: const TextStyle(fontSize: 12.5, color: ShedTheme.mutedText),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: ListTile(
                  leading: const TintedIcon(Icons.location_on_outlined),
                  title: const Text('Delivery landmark', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(
                    order.note == null ? order.landmark : '${order.landmark}\nNote: ${order.note}',
                  ),
                ),
              ),
              if (order.status.canCustomerCancel) ...[
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: ShedTheme.nonVegRed,
                    side: const BorderSide(color: ShedTheme.nonVegRed),
                  ),
                  onPressed: () => _cancelOrder(context, ref, order),
                  icon: const Icon(Icons.cancel_outlined),
                  label: const Text('Cancel order'),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow(this.label, this.paise, {this.bold = false});

  final String label;
  final int paise;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
      fontSize: bold ? 15 : 13.5,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(rupees(paise), style: style),
        ],
      ),
    );
  }
}

