import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/auto_refresh.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../auth/session.dart';

final ownedVendorProvider = FutureProvider<Vendor>((ref) async {
  autoRefresh(ref, every: shopRefresh);
  final user = ref.watch(sessionProvider);
  if (user == null || user.role != Role.vendor) {
    throw const RepositoryException('Vendor session required', code: 'FORBIDDEN');
  }
  return ref.watch(repositoryProvider).vendorByOwner(user.id);
});

final vendorOrdersProvider = FutureProvider<List<Order>>((ref) async {
  autoRefresh(ref);
  final user = ref.watch(sessionProvider);
  final shop = await ref.watch(ownedVendorProvider.future);
  return ref.watch(repositoryProvider).vendorOrders(shop.id, ownerId: user!.id);
});

final vendorCategoriesProvider = FutureProvider<List<Category>>((ref) async {
  final user = ref.watch(sessionProvider);
  final shop = await ref.watch(ownedVendorProvider.future);
  return ref.watch(repositoryProvider).vendorCategories(shop.id, ownerId: user!.id);
});

final vendorMenuProvider = FutureProvider<List<Product>>((ref) async {
  final shop = await ref.watch(ownedVendorProvider.future);
  return ref.watch(repositoryProvider).products(shop.id);
});

