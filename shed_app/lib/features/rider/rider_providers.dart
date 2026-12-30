import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/auto_refresh.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../auth/session.dart';

final ownedRiderProvider = FutureProvider<Rider>((ref) async {
  autoRefresh(ref, every: shopRefresh); // e.g. the admin has just verified this rider
  final user = ref.watch(sessionProvider);
  if (user == null || user.role != Role.rider) {
    throw const RepositoryException('Rider session required', code: 'FORBIDDEN');
  }
  return ref.watch(repositoryProvider).riderByUser(user.id);
});

final riderOrdersProvider = FutureProvider<List<Order>>((ref) async {
  autoRefresh(ref);
  final user = ref.watch(sessionProvider);
  final rider = await ref.watch(ownedRiderProvider.future);
  return ref.watch(repositoryProvider).riderOrders(rider.id, userId: user!.id);
});

final riderCashSummaryProvider = FutureProvider<RiderCashSummary>((ref) async {
  final user = ref.watch(sessionProvider);
  final rider = await ref.watch(ownedRiderProvider.future);
  return ref.watch(repositoryProvider).riderCashSummary(rider.id, userId: user!.id);
});

