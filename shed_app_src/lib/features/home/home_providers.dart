import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models.dart';
import '../../data/repository.dart';

class HomeTab extends Notifier<VendorType> {
  @override
  VendorType build() => VendorType.food;
  void select(VendorType type) => state = type;
}

class SearchQuery extends Notifier<String> {
  @override
  String build() => '';
  void set(String value) => state = value;
}

final tabProvider = NotifierProvider<HomeTab, VendorType>(HomeTab.new);
final searchProvider = NotifierProvider<SearchQuery, String>(SearchQuery.new);

final vendorsProvider = FutureProvider<List<Vendor>>((ref) {
  return ref.watch(repositoryProvider).vendors(ref.watch(tabProvider), ref.watch(searchProvider));
});
