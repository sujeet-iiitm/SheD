import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/money.dart';
import '../../core/widgets/brand_widgets.dart';
import '../../core/widgets/status_badge.dart';
import 'cart_controller.dart';

class CartScreen extends ConsumerWidget {
  const CartScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(cartProvider);
    final controller = ref.read(cartProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Your cart'),
        actions: [
          if (cart.lines.isNotEmpty)
            TextButton(
              style: TextButton.styleFrom(foregroundColor: Colors.white),
              onPressed: () async {
                final clear = await showDialog<bool>(
                  context: context,
                  builder: (dialog) => AlertDialog(
                    title: const Text('Clear cart?'),
                    content: const Text('Remove all items from your cart?'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(dialog, false),
                        child: const Text('Cancel'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(dialog, true),
                        child: const Text('Clear'),
                      ),
                    ],
                  ),
                );
                if (clear == true) controller.clear();
              },
              child: const Text('Clear'),
            ),
        ],
      ),
      body: cart.lines.isEmpty
          ? EmptyStateView(
              icon: Icons.shopping_cart_outlined,
              title: 'Your cart is empty',
              subtitle: 'Add dishes or groceries from a shop in Sherghati.',
              actionLabel: 'Browse shops',
              onAction: () => context.go('/'),
            )
          : ListView(
              padding: const EdgeInsets.all(14),
              children: [
                if (cart.vendorName != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        const TintedIcon(Icons.storefront, size: 34),
                        const SizedBox(width: 10),
                        Text(
                          cart.vendorName!,
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                  ),
                Card(
                  child: Column(
                    children: [
                      for (final (i, line) in cart.lines.values.indexed) ...[
                        if (i > 0) const Divider(),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          child: Row(
                            children: [
                              if (line.product.isVeg != null) ...[
                                VegMark(isVeg: line.product.isVeg!, size: 15),
                                const SizedBox(width: 10),
                              ],
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      line.product.name,
                                      style: const TextStyle(fontWeight: FontWeight.w600),
                                    ),
                                    Text(
                                      '${line.variant.label} · ${rupees(line.variant.pricePaise)} each',
                                      style: const TextStyle(fontSize: 12.5, color: ShedTheme.mutedText),
                                    ),
                                  ],
                                ),
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    iconSize: 20,
                                    visualDensity: VisualDensity.compact,
                                    color: ShedTheme.orange,
                                    icon: const Icon(Icons.remove_circle_outline),
                                    onPressed: () => controller.removeOne(line.variant.id),
                                  ),
                                  SizedBox(
                                    width: 24,
                                    child: Text(
                                      '${line.qty}',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(fontWeight: FontWeight.w700),
                                    ),
                                  ),
                                  IconButton(
                                    iconSize: 20,
                                    visualDensity: VisualDensity.compact,
                                    color: ShedTheme.orange,
                                    icon: const Icon(Icons.add_circle),
                                    onPressed: line.qty >= CartController.maxQty
                                        ? null
                                        : () => controller.add(line.product, line.variant),
                                  ),
                                ],
                              ),
                              const SizedBox(width: 6),
                              SizedBox(
                                width: 64,
                                child: Text(
                                  rupees(line.variant.pricePaise * line.qty),
                                  textAlign: TextAlign.end,
                                  style: const TextStyle(fontWeight: FontWeight.w700),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Delivery fee and optional Cash on Delivery fee are calculated at checkout from your drop pin.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: ShedTheme.mutedText),
                ),
              ],
            ),
      bottomNavigationBar: cart.lines.isEmpty
          ? null
          : Container(
              color: Colors.white,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: FilledButton(
                    onPressed: () => context.push('/checkout'),
                    child: Text(
                      'Proceed to checkout · ${rupees(cart.itemTotalPaise)}',
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}
