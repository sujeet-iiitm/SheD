import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/geo.dart';
import '../../core/widgets/brand_widgets.dart';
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
    final accent = ShedTheme.accentFor(tab);

    void search(String value) {
      if (tab == VendorType.food) {
        ref.read(foodSearchProvider.notifier).set(value);
      } else {
        ref.read(grocerySearchProvider.notifier).set(value);
      }
    }

    return Scaffold(
      body: Column(
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: ShedTheme.gradientFor(tab),
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(26)),
            ),
            child: Column(
              children: [
                AppBar(
                  backgroundColor: Colors.transparent,
                  titleSpacing: 16,
                  title: _AddressButton(address: address),
                  actions: const [CartButton(), SizedBox(width: 8)],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
                  child: Column(
                    children: [
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<VendorType>(
                          showSelectedIcon: false,
                          style: SegmentedButton.styleFrom(
                            minimumSize: const Size(0, 44),
                            backgroundColor: Colors.white.withValues(alpha: 0.14),
                            foregroundColor: Colors.white,
                            selectedBackgroundColor: Colors.white,
                            selectedForegroundColor: accent,
                            side: BorderSide(color: Colors.white.withValues(alpha: 0.4)),
                            textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                          ),
                          segments: const [
                            ButtonSegment(
                              value: VendorType.food,
                              icon: Icon(Icons.restaurant, size: 18),
                              label: Text('Food & Items'),
                            ),
                            ButtonSegment(
                              value: VendorType.grocery,
                              icon: Icon(Icons.local_grocery_store, size: 18),
                              label: Text('Groceries'),
                            ),
                          ],
                          selected: {tab},
                          onSelectionChanged: (s) => ref.read(tabProvider.notifier).select(s.first),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: controller,
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          prefixIcon: Icon(Icons.search, color: accent),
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
                                    search('');
                                  },
                                ),
                        ),
                        onChanged: search,
                      ),
                    ],
                  ),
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
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                    children: [
                      if (query.isEmpty) ...[
                        _QuickPicks(
                          type: tab,
                          onPick: (term) {
                            controller.text = term;
                            search(term);
                          },
                        ),
                        const SizedBox(height: 18),
                      ],
                      Text(
                        query.isNotEmpty
                            ? 'Results for "$query"'
                            : (tab == VendorType.food ? 'Food shops near you' : 'Kirana near you'),
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 10),
                      for (final vendor in list) ...[
                        _VendorCard(vendor: vendor),
                        const SizedBox(height: 12),
                      ],
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: const CustomerNavBar(selectedIndex: 0),
    );
  }
}

class _AddressButton extends StatelessWidget {
  const _AddressButton({required this.address});

  final Address? address;

  @override
  Widget build(BuildContext context) {
    return InkWell(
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
                const Icon(Icons.location_on, size: 18, color: ShedTheme.yellow),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    address?.label ?? 'Sherghati',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                ),
                const Icon(Icons.keyboard_arrow_down, size: 20),
              ],
            ),
            Text(
              address?.landmark ?? 'Tap to pin your delivery spot',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w400),
            ),
          ],
        ),
      ),
    );
  }
}

/// Colourful shortcuts that fill the search box.
class _QuickPicks extends StatelessWidget {
  const _QuickPicks({required this.type, required this.onPick});

  final VendorType type;
  final ValueChanged<String> onPick;

  static const _food = [
    ('Thali', Icons.rice_bowl, Color(0xFFC2410C)),
    ('Roll', Icons.kebab_dining, Color(0xFF9C36B5)),
    ('Samosa', Icons.bakery_dining, Color(0xFFB35900)),
    ('Sweets', Icons.cake, Color(0xFFC2255C)),
  ];
  static const _grocery = [
    ('Rice', Icons.rice_bowl, Color(0xFF1B7F3B)),
    ('Atta', Icons.grain, Color(0xFFB35900)),
    ('Oil', Icons.water_drop, Color(0xFF8A6D00)),
    ('Sugar', Icons.coffee, Color(0xFF1864AB)),
  ];

  @override
  Widget build(BuildContext context) {
    final picks = type == VendorType.food ? _food : _grocery;
    return Row(
      children: [
        for (final (i, (label, icon, color)) in picks.indexed) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(
            child: Material(
              color: Color.alphaBlend(color.withValues(alpha: 0.13), Colors.white),
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => onPick(label),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Column(
                    children: [
                      Icon(icon, size: 28, color: color),
                      const SizedBox(height: 6),
                      Text(
                        label,
                        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: color),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _VendorCard extends StatelessWidget {
  const _VendorCard({required this.vendor});

  final Vendor vendor;

  @override
  Widget build(BuildContext context) {
    final accent = ShedTheme.accentFor(vendor.type);
    final (etaMin, etaMax) = computeEtaRange(vendor.prepTimeMins, vendor.distanceKm);
    final isFood = vendor.type == VendorType.food;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        // A closed shop's menu can still be browsed; ordering is paused there.
        onTap: () => context.push('/shop/${vendor.id}'),
        child: Opacity(
          opacity: vendor.isOpen ? 1.0 : 0.65,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    gradient: ShedTheme.gradientFor(vendor.type),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(
                    isFood ? Icons.restaurant_rounded : Icons.storefront_rounded,
                    size: 32,
                    color: Colors.white,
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
                          Icon(Icons.schedule, size: 15, color: accent),
                          const SizedBox(width: 4),
                          Text(
                            '$etaMin-$etaMax min',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: accent,
                            ),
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
