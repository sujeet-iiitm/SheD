import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models.dart';
import '../../data/repository.dart';

final ordersProvider = FutureProvider<List<Order>>((ref) {
  return ref.watch(repositoryProvider).orders();
});

final orderDetailProvider = FutureProvider.autoDispose.family<Order, String>((ref, id) {
  return ref.watch(repositoryProvider).order(id);
});

