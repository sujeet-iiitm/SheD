import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/models.dart';
import '../auth/session.dart';
import '../cart/cart_button.dart';
import 'home_providers.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tab = ref.watch(tabProvider);
    final vendors = ref.watch(vendorsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('SheD · Sherghati'),
        actions: [
          const CartButton(),
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(sessionProvider.notifier).signOut(),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<VendorType>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: VendorType.food, label: Text('Food & Items')),
                  ButtonSegment(value: VendorType.grocery, label: Text('Groceries')),
                ],
                selected: {tab},
                onSelectionChanged: (s) => ref.read(tabProvider.notifier).select(s.first),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: TextFormField(
              initialValue: ref.read(searchProvider),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search shops or items',
                border: OutlineInputBorder(),
              ),
              onChanged: (v) => ref.read(searchProvider.notifier).set(v),
            ),
          ),
          Expanded(
            child: vendors.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Could not load shops: $e')),
              data: (list) => list.isEmpty
                  ? const Center(child: Text('Nothing found'))
                  : ListView(
                      children: [
                        for (final v in list)
                          ListTile(
                            enabled: v.isOpen,
                            leading: CircleAvatar(
                              child: Icon(v.type == VendorType.food ? Icons.restaurant : Icons.local_grocery_store),
                            ),
                            title: Text(v.name),
                            subtitle: Text(v.isOpen
                                ? '${v.distanceKm} km · ready in ${v.prepTimeMins} min'
                                : 'Closed now'),
                            onTap: () => context.push('/shop/${v.id}'),
                          ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
