import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/geo.dart';
import '../../core/widgets/status_badge.dart';
import '../../data/models.dart';
import '../addresses/address_providers.dart';
import '../cart/cart_button.dart';
import 'home_providers.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final _foodController = TextEditingController();
  final _groceryController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _foodController.text = ref.read(foodSearchProvider);
    _groceryController.text = ref.read(grocerySearchProvider);
  }

  @override
  void dispose() {
    _foodController.dispose();
    _groceryController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tab = ref.watch(tabProvider);
    final vendorsAsync = ref.watch(vendorsProvider);
    final address = ref.watch(activeAddressProvider);
    final controller = tab == VendorType.food ? _foodController : _groceryController;
    final query = ref.watch(activeSearchQueryProvider);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => context.push('/addresses'),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.location_on, size: 16, color: scheme.primary),
                    const SizedBox(width: 4),
                    Text(
                      address?.label ?? 'Sherghati',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                    const Icon(Icons.keyboard_arrow_down, size: 18),
                  ],
                ),
                Text(
                  address?.landmark ?? 'Tap to pin your delivery spot',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w400,
                    color: ShedTheme.mutedText,
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: const [
          CartButton(),
          SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            child: Column(
              children: [
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<VendorType>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: VendorType.food,
                        icon: Icon(Icons.restaurant_outlined, size: 18),
                        label: Text('Food & Items'),
                      ),
                      ButtonSegment(
                        value: VendorType.grocery,
                        icon: Icon(Icons.local_grocery_store_outlined, size: 18),
                        label: Text('Groceries'),
                      ),
                    ],
                    selected: {tab},
                    onSelectionChanged: (s) => ref.read(tabProvider.notifier).select(s.first),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: controller,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: tab == VendorType.food
                        ? 'Search restaurants, dishes...'
                        : 'Search kirana, rice, oil...',
                    suffixIcon: query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            icon: const Icon(Icons.close, size: 18),
                            onPressed: () {
                              controller.clear();
                              if (tab == VendorType.food) {
                                ref.read(foodSearchProvider.notifier).set('');
                              } else {
                                ref.read(grocerySearchProvider.notifier).set('');
                              }
                            },
                          ),
                  ),
                  onChanged: (value) {
                    if (tab == VendorType.food) {
                      ref.read(foodSearchProvider.notifier).set(value);
                    } else {
                      ref.read(grocerySearchProvider.notifier).set(value);
                    }
                  },
                ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => ref.refresh(vendorsProvider.future),
              child: vendorsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => EmptyStateView(
                  icon: Icons.wifi_off_outlined,
                  title: 'Could not load shops',
                  subtitle: '$e',
                  actionLabel: 'Retry',
                  onAction: () => ref.invalidate(vendorsProvider),
                ),
                data: (list) {
                  if (list.isEmpty) {
                    return ListView(
                      children: [
                        SizedBox(
                          height: 320,
                          child: EmptyStateView(
                            icon: Icons.search_off,
                            title: query.isEmpty ? 'No shops available' : 'No matches for "$query"',
                            subtitle: 'Try another search term or switch tabs.',
                          ),
                        ),
                      ],
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.all(12),
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) => _VendorCard(vendor: list[index]),
                  );
                },
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: 0,
        onDestinationSelected: (idx) {
          if (idx == 1) context.go('/orders');
          if (idx == 2) context.go('/profile');
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'Orders',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

class _VendorCard extends StatelessWidget {
  const _VendorCard({required this.vendor});

  final Vendor vendor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (etaMin, etaMax) = computeEtaRange(vendor.prepTimeMins, vendor.distanceKm);
    final isFood = vendor.type == VendorType.food;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: vendor.isOpen ? () => context.push('/shop/${vendor.id}') : null,
        child: Opacity(
          opacity: vendor.isOpen ? 1.0 : 0.65,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: isFood
                        ? scheme.primaryContainer.withValues(alpha: 0.7)
                        : const Color(0xFFE7F5FF),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    isFood ? Icons.restaurant_rounded : Icons.storefront_rounded,
                    size: 28,
                    color: isFood ? scheme.primary : const Color(0xFF1971C2),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              vendor.name,
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          StatusBadge(
                            label: vendor.isOpen ? 'Open' : 'Closed',
                            color: vendor.isOpen ? ShedTheme.vegGreen : ShedTheme.mutedText,
                          ),
                        ],
                      ),
                      if (vendor.tagline.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          vendor.tagline,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12.5, color: ShedTheme.mutedText),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(Icons.schedule, size: 14, color: ShedTheme.mutedText),
                          const SizedBox(width: 4),
                          Text(
                            '$etaMin-$etaMax min',
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(width: 12),
                          const Icon(Icons.place_outlined, size: 14, color: ShedTheme.mutedText),
                          const SizedBox(width: 3),
                          Text(
                            '${vendor.distanceKm.toStringAsFixed(1)} km',
                            style: const TextStyle(fontSize: 12.5, color: ShedTheme.mutedText),
                          ),
                        ],
                      ),
                      if (vendor.address.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          vendor.address,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11.5, color: ShedTheme.mutedText),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
