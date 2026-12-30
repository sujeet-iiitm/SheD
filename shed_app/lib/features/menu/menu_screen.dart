import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/auto_refresh.dart';
import '../../core/money.dart';
import '../../core/widgets/status_badge.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../addresses/address_providers.dart';
import '../cart/cart_button.dart';
import '../cart/cart_controller.dart';

final vendorProvider = FutureProvider.autoDispose.family<Vendor, String>((ref, id) {
  autoRefresh(ref, every: shopRefresh);
  final address = ref.watch(activeAddressProvider);
  return ref.watch(repositoryProvider).vendor(
        id,
        nearLat: address?.lat,
        nearLng: address?.lng,
      );
});

final productsProvider = FutureProvider.autoDispose.family<List<Product>, String>((ref, id) {
  autoRefresh(ref, every: shopRefresh);
  return ref.watch(repositoryProvider).products(id);
});

class MenuScreen extends ConsumerWidget {
  const MenuScreen({super.key, required this.vendorId});

  final String vendorId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shopAsync = ref.watch(vendorProvider(vendorId));
    final shop = shopAsync.value;
    final productsAsync = ref.watch(productsProvider(vendorId));
    final cart = ref.watch(cartProvider);
    final accent = shop == null ? ShedTheme.orange : ShedTheme.accentFor(shop.type);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: accent,
        title: Text(shop?.name ?? 'Menu'),
        actions: const [CartButton(), SizedBox(width: 4)],
      ),
      body: productsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => EmptyStateView(
          icon: Icons.error_outline,
          title: 'Could not load menu',
          subtitle: '$e',
          actionLabel: 'Retry',
          onAction: () => ref.invalidate(productsProvider(vendorId)),
        ),
        data: (list) {
          final grouped = <String, List<Product>>{};
          for (final product in list) {
            grouped.putIfAbsent(product.categoryName, () => []).add(product);
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 92),
            children: [
              if (shop != null) _ShopHeader(shop: shop),
              if (shop != null && !shop.isOpen)
                Container(
                  margin: const EdgeInsets.only(top: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF4E6),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.schedule, color: Color(0xFFD9480F), size: 18),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'This shop is closed right now. You can browse items, but ordering is paused.',
                          style: TextStyle(fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              if (list.isEmpty)
                const SizedBox(
                  height: 300,
                  child: EmptyStateView(
                    icon: Icons.menu_book_outlined,
                    title: 'Menu coming soon',
                    subtitle: 'This shop has not added any items with a price yet.',
                  ),
                ),
              for (final entry in grouped.entries) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 10, 4, 8),
                  child: Row(
                    children: [
                      Container(
                        width: 5,
                        height: 20,
                        decoration: BoxDecoration(
                          color: accent,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          entry.key,
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                ),
                Card(
                  child: Column(
                    children: [
                      for (final (i, product) in entry.value.indexed) ...[
                        if (i > 0) const Divider(),
                        _ProductTile(
                          product: product,
                          shopOpen: shop?.isOpen ?? false,
                          vendorName: shop?.name,
                          accent: accent,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ],
          );
        },
      ),
      bottomNavigationBar: cart.count == 0
          ? null
          : Container(
              color: Colors.white,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: accent),
                    onPressed: () => context.push('/cart'),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('${cart.count} ${cart.count == 1 ? 'item' : 'items'} · ${rupees(cart.itemTotalPaise)}'),
                        const Row(
                          children: [
                            Text('View cart'),
                            SizedBox(width: 4),
                            Icon(Icons.arrow_forward, size: 18),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}

class _ShopHeader extends StatelessWidget {
  const _ShopHeader({required this.shop});

  final Vendor shop;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: ShedTheme.gradientFor(shop.type),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    shop.name,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                  ),
                ),
                StatusBadge(
                  label: shop.isOpen ? 'Open' : 'Closed',
                  color: shop.isOpen ? ShedTheme.vegGreen : ShedTheme.mutedText,
                  backgroundColor: Colors.white,
                ),
              ],
            ),
            if (shop.tagline.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(shop.tagline, style: const TextStyle(color: Colors.white)),
            ],
            const SizedBox(height: 8),
            Wrap(
              spacing: 14,
              runSpacing: 6,
              children: [
                Text(
                  'Prep: ~${shop.prepTimeMins} min',
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Colors.white),
                ),
                Text(
                  'Distance: ${shop.distanceKm.toStringAsFixed(1)} km',
                  style: const TextStyle(fontSize: 12.5, color: Colors.white),
                ),
                if (shop.fssaiNo != null)
                  Text(
                    'FSSAI: ${shop.fssaiNo}',
                    style: const TextStyle(fontSize: 12, color: Colors.white),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ProductTile extends ConsumerWidget {
  const _ProductTile({
    required this.product,
    required this.shopOpen,
    required this.vendorName,
    required this.accent,
  });

  final Product product;
  final bool shopOpen;
  final String? vendorName;
  final Color accent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(cartProvider);
    final controller = ref.read(cartProvider.notifier);

    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (product.isVeg != null) ...[
                VegMark(isVeg: product.isVeg!),
                const SizedBox(width: 8),
              ] else ...[
                const Icon(Icons.inventory_2_outlined, size: 17, color: ShedTheme.mutedText),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                  product.name,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          if (product.description.isNotEmpty) ...[
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.only(left: 24),
              child: Text(
                product.description,
                style: const TextStyle(fontSize: 12.5, color: ShedTheme.mutedText),
              ),
            ),
          ],
          const SizedBox(height: 10),
          for (final variant in product.variants)
            Padding(
              padding: const EdgeInsets.only(left: 24, bottom: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${variant.label} · ${rupees(variant.pricePaise)}',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: variant.inStock ? null : ShedTheme.mutedText,
                      ),
                    ),
                  ),
                  if (!product.inStock || !variant.inStock)
                    const StatusBadge(label: 'Out of stock', color: ShedTheme.mutedText)
                  else if (cart.qtyOf(variant.id) > 0 && cart.vendorId == product.vendorId)
                    Container(
                      decoration: BoxDecoration(
                        color: accent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            iconSize: 18,
                            color: Colors.white,
                            disabledColor: Colors.white38,
                            icon: const Icon(Icons.remove),
                            onPressed: () => controller.removeOne(variant.id),
                          ),
                          Text(
                            '${cart.qtyOf(variant.id)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            iconSize: 18,
                            color: Colors.white,
                            disabledColor: Colors.white38,
                            icon: const Icon(Icons.add),
                            onPressed: cart.qtyOf(variant.id) >= CartController.maxQty
                                ? null
                                : () => controller.add(product, variant, vendorName: vendorName),
                          ),
                        ],
                      ),
                    )
                  else
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: accent,
                        backgroundColor: accent.withValues(alpha: 0.08),
                        side: BorderSide(color: accent.withValues(alpha: 0.5)),
                      ),
                      onPressed: shopOpen
                          ? () => _add(context, ref, product, variant)
                          : null,
                      child: const Text('Add'),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _add(BuildContext context, WidgetRef ref, Product p, Variant v) async {
    final cart = ref.read(cartProvider.notifier);
    if (!cart.add(p, v, vendorName: vendorName)) {
      final replace = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const Text('Start a new cart?'),
          content: const Text(
            'Your cart has items from another shop. You can order from one shop at a time.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('Yes, clear cart'),
            ),
          ],
        ),
      );
      if (replace != true) return;
      cart.clear();
      cart.add(p, v, vendorName: vendorName);
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text('Added ${p.name} (${v.label})'),
          duration: const Duration(seconds: 1),
        ),
      );
  }
}
