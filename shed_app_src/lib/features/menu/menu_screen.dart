import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/money.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../cart/cart_button.dart';
import '../cart/cart_controller.dart';

final vendorProvider = FutureProvider.family<Vendor, String>(
    (ref, id) => ref.watch(repositoryProvider).vendor(id));
final productsProvider = FutureProvider.family<List<Product>, String>(
    (ref, id) => ref.watch(repositoryProvider).products(id));

class MenuScreen extends ConsumerWidget {
  const MenuScreen({super.key, required this.vendorId});
  final String vendorId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shop = ref.watch(vendorProvider(vendorId)).value;
    final products = ref.watch(productsProvider(vendorId));
    return Scaffold(
      appBar: AppBar(title: Text(shop?.name ?? 'Menu'), actions: const [CartButton()]),
      body: products.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Could not load menu: $e')),
        data: (list) => ListView(
          children: [
            for (final p in list) ...[
              ListTile(
                leading: p.isVeg == null
                    ? const Icon(Icons.inventory_2_outlined)
                    : Icon(Icons.circle, color: p.isVeg! ? Colors.green : Colors.red),
                title: Text(p.name),
                subtitle: Text(p.isVeg == null
                    ? p.description
                    : '${p.isVeg! ? 'Veg' : 'Non-veg'} · ${p.description}'),
              ),
              for (final v in p.variants)
                Padding(
                  padding: const EdgeInsets.fromLTRB(72, 0, 16, 8),
                  child: Row(
                    children: [
                      Expanded(child: Text('${v.label} · ${rupees(v.pricePaise)}')),
                      OutlinedButton(
                        onPressed: v.inStock && (shop?.isOpen ?? false)
                            ? () => _add(context, ref, p, v)
                            : null,
                        child: Text(v.inStock ? 'Add' : 'Out of stock'),
                      ),
                    ],
                  ),
                ),
              const Divider(),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _add(BuildContext context, WidgetRef ref, Product p, Variant v) async {
    final cart = ref.read(cartProvider.notifier);
    if (!cart.add(p, v)) {
      final replace = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const Text('Start a new cart?'),
          content: const Text('Your cart has items from another shop. You can order from one shop at a time.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('Yes, clear cart')),
          ],
        ),
      );
      if (replace != true) return;
      cart.clear();
      cart.add(p, v);
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text('Added ${p.name} (${v.label})'), duration: const Duration(seconds: 1)));
  }
}
