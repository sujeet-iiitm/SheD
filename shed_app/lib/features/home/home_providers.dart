import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/auto_refresh.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../addresses/address_providers.dart';

class HomeTab extends Notifier<VendorType> {
  @override
  VendorType build() => VendorType.food;

  void select(VendorType type) => state = type;
}

class FoodSearchQuery extends Notifier<String> {
  @override
  String build() => '';

  void set(String value) => state = value;
}

class GrocerySearchQuery extends Notifier<String> {
  @override
  String build() => '';

  void set(String value) => state = value;
}

final tabProvider = NotifierProvider<HomeTab, VendorType>(HomeTab.new);
final foodSearchProvider = NotifierProvider<FoodSearchQuery, String>(FoodSearchQuery.new);
final grocerySearchProvider = NotifierProvider<GrocerySearchQuery, String>(GrocerySearchQuery.new);

final activeSearchQueryProvider = Provider<String>((ref) {
  final tab = ref.watch(tabProvider);
  return tab == VendorType.food
      ? ref.watch(foodSearchProvider)
      : ref.watch(grocerySearchProvider);
});

final vendorsProvider = FutureProvider<List<Vendor>>((ref) {
  autoRefresh(ref, every: shopRefresh);
  final tab = ref.watch(tabProvider);
  final query = ref.watch(activeSearchQueryProvider);
  final address = ref.watch(activeAddressProvider);
  return ref.watch(repositoryProvider).vendors(
        tab,
        query,
        nearLat: address?.lat,
        nearLng: address?.lng,
      );
});
