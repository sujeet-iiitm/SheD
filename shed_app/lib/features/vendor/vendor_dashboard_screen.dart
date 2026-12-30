import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/money.dart';
import '../../core/widgets/status_badge.dart';
import '../../core/widgets/try_action.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../auth/session.dart';
import '../orders/orders_screen.dart';
import 'vendor_providers.dart';

class VendorDashboardScreen extends ConsumerStatefulWidget {
  const VendorDashboardScreen({super.key});

  @override
  ConsumerState<VendorDashboardScreen> createState() => _VendorDashboardScreenState();
}

class _VendorDashboardScreenState extends ConsumerState<VendorDashboardScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final shopAsync = ref.watch(ownedVendorProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(shopAsync.value?.name ?? 'Vendor dashboard'),
        actions: [
          if (shopAsync.value != null)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: StatusBadge(
                label: shopAsync.value!.isOpen ? 'Open' : 'Closed',
                color: shopAsync.value!.isOpen ? ShedTheme.vegGreen : ShedTheme.mutedText,
                backgroundColor: Colors.white,
              ),
            ),
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(sessionProvider.notifier).signOut(),
          ),
        ],
      ),
      body: shopAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => EmptyStateView(
          icon: Icons.store_mall_directory_outlined,
          title: 'Could not load shop',
          subtitle: '$e',
          actionLabel: 'Retry',
          onAction: () => ref.invalidate(ownedVendorProvider),
        ),
        data: (shop) => switch (_tab) {
          0 => _VendorOrdersTab(shop: shop),
          1 => _VendorMenuTab(shop: shop),
          _ => _VendorShopTab(shop: shop),
        },
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (idx) => setState(() => _tab = idx),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'Orders',
          ),
          NavigationDestination(
            icon: Icon(Icons.restaurant_menu_outlined),
            selectedIcon: Icon(Icons.restaurant_menu),
            label: 'Menu',
          ),
          NavigationDestination(
            icon: Icon(Icons.storefront_outlined),
            selectedIcon: Icon(Icons.storefront),
            label: 'Shop',
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// ORDERS TAB
// -----------------------------------------------------------------------------

enum _OrderFilter { all, incoming, active, done }

class _VendorOrdersTab extends ConsumerStatefulWidget {
  const _VendorOrdersTab({required this.shop});

  final Vendor shop;

  @override
  ConsumerState<_VendorOrdersTab> createState() => _VendorOrdersTabState();
}

class _VendorOrdersTabState extends ConsumerState<_VendorOrdersTab> {
  _OrderFilter _filter = _OrderFilter.all;
  String? _busyOrderId;

  Future<void> _advance(Order order, OrderStatus next, {String? reason}) async {
    final user = ref.read(sessionProvider);
    if (user == null) return;
    setState(() => _busyOrderId = order.id);
    try {
      await ref.read(repositoryProvider).vendorTransitionOrder(
            vendorId: widget.shop.id,
            ownerId: user.id,
            orderId: order.id,
            nextStatus: next,
            reason: reason,
          );
      ref.invalidate(vendorOrdersProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Order #${order.orderNo} marked ${next.label}')),
      );
    } on RepositoryException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _busyOrderId = null);
    }
  }

  /// Rejects a new order, or cancels one that was already accepted.
  Future<void> _close(Order order) async {
    final isNew = order.status == OrderStatus.pending;
    final verb = isNew ? 'Reject' : 'Cancel';
    // Not disposed here: the dialog still uses it while it animates closed.
    final reasonController = TextEditingController();
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text('$verb order #${order.orderNo}?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('The customer will see this reason. A paid order is marked for refund.'),
            const SizedBox(height: 12),
            TextField(
              controller: reasonController,
              maxLength: 100,
              decoration: InputDecoration(
                labelText: isNew ? 'Reason (optional)' : 'Reason (required)',
                hintText: 'Item unavailable',
                counterText: '',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Go back'),
          ),
          FilledButton(
            onPressed: () {
              if (isNew || reasonController.text.trim().length >= 3) Navigator.pop(dialog, true);
            },
            child: Text('$verb order'),
          ),
        ],
      ),
    );
    final reason = reasonController.text.trim();
    if (confirm == true) {
      await _advance(
        order,
        isNew ? OrderStatus.rejected : OrderStatus.cancelled,
        reason: reason.isEmpty ? 'Rejected by shop' : reason,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final ordersAsync = ref.watch(vendorOrdersProvider);

    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: Row(
            children: [
              for (final (value, label) in const [
                (_OrderFilter.all, 'All'),
                (_OrderFilter.incoming, 'New'),
                (_OrderFilter.active, 'Active'),
                (_OrderFilter.done, 'Completed'),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(label),
                    selected: _filter == value,
                    onSelected: (_) => setState(() => _filter = value),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => ref.refresh(vendorOrdersProvider.future),
            child: ordersAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => EmptyStateView(
                icon: Icons.error_outline,
                title: 'Could not load orders',
                subtitle: '$e',
                actionLabel: 'Retry',
                onAction: () => ref.invalidate(vendorOrdersProvider),
              ),
              data: (all) {
                final filtered = all.where((o) => switch (_filter) {
                      _OrderFilter.all => true,
                      _OrderFilter.incoming => o.status == OrderStatus.pending,
                      _OrderFilter.active => o.status == OrderStatus.accepted ||
                          o.status == OrderStatus.preparing ||
                          o.status == OrderStatus.ready ||
                          o.status == OrderStatus.outForDelivery,
                      _OrderFilter.done => o.status.isTerminal,
                    }).toList();

                if (filtered.isEmpty) {
                  return ListView(
                    children: const [
                      SizedBox(
                        height: 300,
                        child: EmptyStateView(
                          icon: Icons.inbox_outlined,
                          title: 'No orders in this queue',
                          subtitle: 'New customer orders will show up here.',
                        ),
                      ),
                    ],
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.all(12),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, idx) {
                    final order = filtered[idx];
                    final busy = _busyOrderId == order.id;
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Order #${order.orderNo}',
                                    style: const TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                StatusBadge(
                                  label: order.status.label,
                                  color: orderStatusColor(order.status),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${order.paymentMethod == PaymentMethod.upi ? 'UPI' : 'COD'} · ${order.distanceKm.toStringAsFixed(1)} km · Items ${rupees(order.itemTotalPaise)}',
                              style: const TextStyle(fontSize: 12.5, color: ShedTheme.mutedText),
                            ),
                            const SizedBox(height: 10),
                            for (final item in order.items)
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 2),
                                child: Text(
                                  '${item.quantity}× ${item.nameSnapshot} (${item.variantSnapshot})',
                                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                                ),
                              ),
                            const SizedBox(height: 8),
                            Text(
                              'Drop: ${order.landmark}',
                              style: const TextStyle(fontSize: 12.5, color: ShedTheme.mutedText),
                            ),
                            if (order.note != null)
                              Text(
                                'Note: ${order.note}',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFFD9480F),
                                ),
                              ),
                            if (order.status == OrderStatus.pending ||
                                order.status == OrderStatus.accepted ||
                                order.status == OrderStatus.preparing) ...[
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  if (order.status == OrderStatus.pending) ...[
                                    Expanded(
                                      child: OutlinedButton(
                                        onPressed: busy ? null : () => _close(order),
                                        child: const Text('Reject'),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: FilledButton(
                                        onPressed: busy
                                            ? null
                                            : () => _advance(order, OrderStatus.accepted),
                                        child: const Text('Accept'),
                                      ),
                                    ),
                                  ] else if (order.status == OrderStatus.accepted)
                                    Expanded(
                                      child: FilledButton(
                                        onPressed: busy
                                            ? null
                                            : () => _advance(order, OrderStatus.preparing),
                                        child: const Text('Start preparing'),
                                      ),
                                    )
                                  else if (order.status == OrderStatus.preparing)
                                    Expanded(
                                      child: FilledButton(
                                        onPressed: busy
                                            ? null
                                            : () => _advance(order, OrderStatus.ready),
                                        child: const Text('Mark ready for pickup'),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                            if (order.status == OrderStatus.accepted ||
                                order.status == OrderStatus.preparing ||
                                order.status == OrderStatus.ready)
                              Center(
                                child: TextButton(
                                  onPressed: busy ? null : () => _close(order),
                                  child: const Text('Cannot fulfil this order'),
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// MENU TAB
// -----------------------------------------------------------------------------

class _VendorMenuTab extends ConsumerWidget {
  const _VendorMenuTab({required this.shop});

  final Vendor shop;

  Future<void> _addCategory(BuildContext context, WidgetRef ref) async {
    // Not disposed here: the dialog still uses it while it animates closed.
    final controller = TextEditingController();
    final form = GlobalKey<FormState>();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Add category'),
        content: Form(
          key: form,
          child: TextFormField(
            controller: controller,
            maxLength: 50,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Category name',
              hintText: 'Starters, Combos, Dairy...',
            ),
            validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter a category name' : null,
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) Navigator.pop(dialog, true);
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
    final name = controller.text.trim();
    if (saved != true) return;
    final user = ref.read(sessionProvider);
    if (user == null) return;
    try {
      await ref.read(repositoryProvider).addCategory(shop.id, name, ownerId: user.id);
      ref.invalidate(vendorCategoriesProvider);
    } on RepositoryException catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _editItem(
    BuildContext context,
    WidgetRef ref,
    List<Category> categories, {
    Product? existing,
  }) async {
    if (categories.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Create a category first before adding items.')),
      );
      return;
    }
    final form = GlobalKey<FormState>();
    // Not disposed here: the dialog still uses it while it animates closed.
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    String categoryId = existing?.categoryId ?? categories.first.id;
    bool isVeg = existing?.isVeg ?? true;
    final sizeCtrl = TextEditingController(text: 'Regular');
    final priceCtrl = TextEditingController();
    bool inStock = existing?.inStock ?? true;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (dialog, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'Add menu item' : 'Edit menu item'),
          content: SingleChildScrollView(
            child: Form(
              key: form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: categoryId,
                    decoration: const InputDecoration(labelText: 'Category'),
                    items: [
                      for (final c in categories)
                        DropdownMenuItem(value: c.id, child: Text(c.name)),
                    ],
                    onChanged: (v) {
                      if (v != null) setDialogState(() => categoryId = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: nameCtrl,
                    maxLength: 80,
                    decoration: const InputDecoration(labelText: 'Item name', counterText: ''),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter an item name' : null,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: descCtrl,
                    maxLength: 160,
                    decoration: const InputDecoration(labelText: 'Description', counterText: ''),
                  ),
                  if (existing == null) ...[
                    const SizedBox(height: 10),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: sizeCtrl,
                            maxLength: 40,
                            decoration: const InputDecoration(
                              labelText: 'Size',
                              hintText: 'Full, 500g',
                              counterText: '',
                            ),
                            validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter a size' : null,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextFormField(
                            controller: priceCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(labelText: 'Price (₹)', prefixText: '₹ '),
                            validator: (v) =>
                                parseRupeesToPaise(v ?? '') == null ? 'Enter a price' : null,
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (shop.type == VendorType.food) ...[
                    const SizedBox(height: 6),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Vegetarian'),
                      value: isVeg,
                      onChanged: (v) => setDialogState(() => isVeg = v),
                    ),
                  ],
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('In stock'),
                    value: inStock,
                    onChanged: (v) => setDialogState(() => inStock = v),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                if (form.currentState!.validate()) Navigator.pop(dialog, true);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    final name = nameCtrl.text.trim();
    final desc = descCtrl.text.trim();
    final pricePaise = parseRupeesToPaise(priceCtrl.text);
    if (saved != true) return;
    final user = ref.read(sessionProvider);
    if (user == null) return;
    try {
      await ref.read(repositoryProvider).saveMenuItem(
            vendorId: shop.id,
            ownerId: user.id,
            itemId: existing?.id,
            categoryId: categoryId,
            name: name,
            description: desc,
            isVeg: shop.type == VendorType.food ? isVeg : null,
            inStock: inStock,
            price: existing == null && pricePaise != null
                ? NewPrice(sizeCtrl.text.trim(), pricePaise)
                : null,
          );
      ref.invalidate(vendorMenuProvider);
    } on RepositoryException catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _editVariant(
    BuildContext context,
    WidgetRef ref,
    Product item, {
    Variant? existing,
  }) async {
    final form = GlobalKey<FormState>();
    // Not disposed here: the dialog still uses it while it animates closed.
    final labelCtrl = TextEditingController(text: existing?.label ?? (item.variants.isEmpty ? 'Regular' : ''));
    final priceCtrl = TextEditingController(
      text: existing == null
          ? ''
          : (existing.pricePaise / 100).toStringAsFixed(existing.pricePaise % 100 == 0 ? 0 : 2),
    );
    bool inStock = existing?.inStock ?? true;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (dialog, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'Price for ${item.name}' : 'Edit price'),
          content: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: labelCtrl,
                  maxLength: 40,
                  decoration: const InputDecoration(
                    labelText: 'Size',
                    hintText: 'Half, Full, 500g, 1L',
                    counterText: '',
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter a size' : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: priceCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Price (₹)',
                    prefixText: '₹ ',
                  ),
                  validator: (v) =>
                      parseRupeesToPaise(v ?? '') == null ? 'Enter a valid price above ₹0' : null,
                ),
                const SizedBox(height: 6),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('In stock'),
                  value: inStock,
                  onChanged: (v) => setDialogState(() => inStock = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                if (form.currentState!.validate()) Navigator.pop(dialog, true);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    final label = labelCtrl.text.trim();
    final pricePaise = parseRupeesToPaise(priceCtrl.text);
    if (saved != true || pricePaise == null) return;
    final user = ref.read(sessionProvider);
    if (user == null) return;
    try {
      await ref.read(repositoryProvider).saveVariant(
            vendorId: shop.id,
            ownerId: user.id,
            itemId: item.id,
            variantId: existing?.id,
            label: label,
            pricePaise: pricePaise,
            inStock: inStock,
          );
      ref.invalidate(vendorMenuProvider);
    } on RepositoryException catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catsAsync = ref.watch(vendorCategoriesProvider);
    final menuAsync = ref.watch(vendorMenuProvider);
    final user = ref.watch(sessionProvider);

    return menuAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => EmptyStateView(
        icon: Icons.error_outline,
        title: 'Could not load menu',
        subtitle: '$e',
        actionLabel: 'Retry',
        onAction: () => ref.invalidate(vendorMenuProvider),
      ),
      data: (items) {
        final categories = catsAsync.value ?? const <Category>[];
        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _addCategory(context, ref),
                    icon: const Icon(Icons.create_new_folder_outlined, size: 18),
                    label: const Text('Category'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => _editItem(context, ref, categories),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Add item'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            for (final item in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            if (item.isVeg != null) ...[
                              VegMark(isVeg: item.isVeg!),
                              const SizedBox(width: 8),
                            ],
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.name,
                                    style: const TextStyle(fontWeight: FontWeight.w700),
                                  ),
                                  Text(
                                    item.categoryName,
                                    style: const TextStyle(fontSize: 12, color: ShedTheme.mutedText),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Edit item',
                              icon: const Icon(Icons.edit_outlined, size: 19),
                              onPressed: () => _editItem(context, ref, categories, existing: item),
                            ),
                            Switch(
                              value: item.inStock,
                              onChanged: user == null
                                  ? null
                                  : (value) => tryAction(context, () async {
                                      await ref.read(repositoryProvider).toggleItemStock(
                                            shop.id,
                                            item.id,
                                            value,
                                            ownerId: user.id,
                                          );
                                      ref.invalidate(vendorMenuProvider);
                                    }),
                            ),
                          ],
                        ),
                        const Divider(),
                        if (item.variants.isEmpty)
                          const Padding(
                            padding: EdgeInsets.only(top: 8),
                            child: Text(
                              'No price yet, so customers cannot see this item.',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: ShedTheme.nonVegRed,
                              ),
                            ),
                          ),
                        for (final variant in item.variants)
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${variant.label} · ${rupees(variant.pricePaise)}',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    color: variant.inStock ? null : ShedTheme.mutedText,
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Edit variant',
                                icon: const Icon(Icons.edit, size: 16),
                                onPressed: () =>
                                    _editVariant(context, ref, item, existing: variant),
                              ),
                              Switch(
                                value: variant.inStock,
                                onChanged: user == null
                                    ? null
                                    : (value) => tryAction(context, () async {
                                        await ref.read(repositoryProvider).toggleVariantStock(
                                              shop.id,
                                              item.id,
                                              variant.id,
                                              value,
                                              ownerId: user.id,
                                            );
                                        ref.invalidate(vendorMenuProvider);
                                      }),
                              ),
                            ],
                          ),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: () => _editVariant(context, ref, item),
                            icon: const Icon(Icons.add, size: 16),
                            label: Text(item.variants.isEmpty ? 'Set price' : 'Add another size'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

// -----------------------------------------------------------------------------
// SHOP TAB
// -----------------------------------------------------------------------------

class _VendorShopTab extends ConsumerWidget {
  const _VendorShopTab({required this.shop});

  final Vendor shop;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orders = ref.watch(vendorOrdersProvider).value ?? const <Order>[];
    final pendingCount = orders.where((o) => o.status == OrderStatus.pending).length;
    final delivered = orders.where((o) => o.status == OrderStatus.delivered);
    final deliveredGross = delivered.fold(0, (sum, o) => sum + o.itemTotalPaise);
    final commissionPaise = delivered.fold(
      0,
      (sum, o) =>
          sum + (o.commissionPaise ?? (o.itemTotalPaise * shop.commissionBps / 10000).round()),
    );
    final netPayable = deliveredGross - commissionPaise;
    final user = ref.watch(sessionProvider);

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          child: SwitchListTile(
            title: Text(
              shop.isOpen ? 'Shop is OPEN' : 'Shop is CLOSED',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            subtitle: Text(
              !shop.isActive
                  ? 'SheD has switched this shop off. Please contact support.'
                  : shop.isOpen
                  ? 'Customers in Sherghati can place new orders.'
                  : 'New orders are paused until you open again.',
            ),
            value: shop.isOpen,
            onChanged: user == null
                ? null
                : (value) => tryAction(context, () async {
                    await ref.read(repositoryProvider).setVendorOpen(
                          shop.id,
                          value,
                          ownerId: user.id,
                        );
                    ref.invalidate(ownedVendorProvider);
                  }),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'New orders',
                        style: TextStyle(fontSize: 12.5, color: ShedTheme.mutedText),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$pendingCount',
                        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Net delivered',
                        style: TextStyle(fontSize: 12.5, color: ShedTheme.mutedText),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        rupees(netPayable),
                        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.storefront_outlined),
                title: const Text('Address'),
                subtitle: Text(shop.address.isEmpty ? 'Not set' : shop.address),
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.schedule),
                title: const Text('Default prep time'),
                trailing: Text('${shop.prepTimeMins} min'),
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.percent),
                title: const Text('Platform commission'),
                subtitle: const Text('Managed by SheD Admin'),
                trailing: Text('${(shop.commissionBps / 100).toStringAsFixed(2)}%'),
              ),
              if (shop.fssaiNo != null) ...[
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.verified_outlined),
                  title: const Text('FSSAI number'),
                  trailing: Text(shop.fssaiNo!),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

