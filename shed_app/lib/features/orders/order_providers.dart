import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/auto_refresh.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../auth/session.dart';

final ordersProvider = FutureProvider<List<Order>>((ref) {
  ref.watch(currentUserIdProvider);
  autoRefresh(ref);
  return ref.watch(repositoryProvider).orders();
});

final orderDetailProvider = FutureProvider.autoDispose.family<Order, String>((ref, id) {
  autoRefresh(ref);
  return ref.watch(repositoryProvider).order(id);
});

