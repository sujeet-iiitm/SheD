import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/money.dart';
import '../../core/widgets/brand_widgets.dart';
import '../../core/widgets/status_badge.dart';
import '../../data/models.dart';
import 'order_providers.dart';

Color orderStatusColor(OrderStatus status) => switch (status) {
      OrderStatus.delivered => ShedTheme.vegGreen,
      OrderStatus.cancelled || OrderStatus.rejected => ShedTheme.nonVegRed,
      OrderStatus.outForDelivery => const Color(0xFF1971C2),
      OrderStatus.preparing || OrderStatus.ready => ShedTheme.orange,
      OrderStatus.accepted => const Color(0xFF7048E8),
      OrderStatus.pending => const Color(0xFFB35900),
    };

class OrdersScreen extends ConsumerWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ordersAsync = ref.watch(ordersProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('My orders')),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(ordersProvider.future),
        child: ordersAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => EmptyStateView(
            icon: Icons.error_outline,
            title: 'Could not load orders',
            subtitle: '$e',
            actionLabel: 'Retry',
            onAction: () => ref.invalidate(ordersProvider),
          ),
          data: (list) {
            if (list.isEmpty) {
              return ListView(
                children: [
                  SizedBox(
                    height: 360,
                    child: EmptyStateView(
                      icon: Icons.receipt_long_outlined,
                      title: 'No orders yet',
                      subtitle: 'Place your first order from a shop in Sherghati.',
                      actionLabel: 'Explore shops',
                      onAction: () => context.go('/'),
                    ),
                  ),
                ],
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.all(14),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final order = list[index];
                final summary = order.items
                    .map((i) => '${i.quantity}× ${i.nameSnapshot}')
                    .join(', ');
                return Card(
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => context.push('/orders/${order.id}'),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              TintedIcon(
                                Icons.shopping_bag_outlined,
                                color: orderStatusColor(order.status),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  order.vendorName,
                                  style: const TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              StatusBadge(
                                label: order.status.label,
                                color: orderStatusColor(order.status),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Order #${order.orderNo} · ${order.paymentMethod == PaymentMethod.upi ? 'UPI' : 'COD'}',
                            style: const TextStyle(fontSize: 12.5, color: ShedTheme.mutedText),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            summary,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13.5),
                          ),
                          const SizedBox(height: 10),
                          const Divider(),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Text(
                                rupees(order.totalPaise),
                                style: const TextStyle(fontWeight: FontWeight.w800),
                              ),
                              const Spacer(),
                              if (order.status.isActive)
                                Text(
                                  'OTP: ${order.deliveryOtp}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: Theme.of(context).colorScheme.primary,
                                  ),
                                )
                              else
                                const Text(
                                  'View receipt',
                                  style: TextStyle(fontSize: 12.5, color: ShedTheme.mutedText),
                                ),
                              const SizedBox(width: 4),
                              const Icon(Icons.chevron_right, size: 18, color: ShedTheme.mutedText),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
      bottomNavigationBar: const CustomerNavBar(selectedIndex: 1),
    );
  }
}

