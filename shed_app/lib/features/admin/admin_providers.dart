import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/auto_refresh.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../auth/session.dart';

class AdminRangeNotifier extends Notifier<AdminDateRange> {
  @override
  AdminDateRange build() => AdminDateRange.allTime;

  void select(AdminDateRange range) => state = range;
}

class AdminOrderVendorFilterNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String? vendorId) => state = vendorId;
}

class AdminTabNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void select(int index) => state = index;
}

final adminRangeProvider = NotifierProvider<AdminRangeNotifier, AdminDateRange>(
  AdminRangeNotifier.new,
);

final adminOrderVendorFilterProvider =
    NotifierProvider<AdminOrderVendorFilterNotifier, String?>(
  AdminOrderVendorFilterNotifier.new,
);

final adminTabProvider = NotifierProvider<AdminTabNotifier, int>(
  AdminTabNotifier.new,
);

Role _requireAdminRole(Ref ref) {
  final user = ref.watch(sessionProvider);
  if (user == null || user.role != Role.admin) {
    throw const RepositoryException('Admin session required', code: 'FORBIDDEN');
  }
  return user.role;
}

final adminOverviewProvider = FutureProvider<AdminOverviewMetrics>((ref) {
  autoRefresh(ref, every: shopRefresh);
  final role = _requireAdminRole(ref);
  final range = ref.watch(adminRangeProvider);
  return ref.watch(repositoryProvider).adminOverview(callerRole: role, range: range);
});

final adminOrdersProvider = FutureProvider<List<Order>>((ref) {
  autoRefresh(ref, every: shopRefresh);
  final role = _requireAdminRole(ref);
  final range = ref.watch(adminRangeProvider);
  final vendorId = ref.watch(adminOrderVendorFilterProvider);
  return ref.watch(repositoryProvider).adminOrders(
        callerRole: role,
        vendorId: vendorId,
        range: range,
      );
});

final adminVendorsProvider = FutureProvider<List<Vendor>>((ref) {
  final role = _requireAdminRole(ref);
  return ref.watch(repositoryProvider).adminVendors(callerRole: role);
});

final adminCustomersProvider =
    FutureProvider.autoDispose.family<List<AdminCustomer>, String>((ref, query) {
  final role = _requireAdminRole(ref);
  return ref.watch(repositoryProvider).adminCustomers(callerRole: role, query: query);
});

final adminRidersProvider = FutureProvider<List<AdminRiderSnapshot>>((ref) {
  autoRefresh(ref, every: shopRefresh);
  final role = _requireAdminRole(ref);
  return ref.watch(repositoryProvider).adminRiders(callerRole: role);
});

final adminPayoutsProvider = FutureProvider<List<VendorPayout>>((ref) {
  final role = _requireAdminRole(ref);
  return ref.watch(repositoryProvider).adminPayouts(callerRole: role);
});

final adminAuditLogsProvider = FutureProvider<List<AdminAuditEntry>>((ref) {
  final role = _requireAdminRole(ref);
  return ref.watch(repositoryProvider).adminAuditLogs(callerRole: role);
});

final adminSettingsProvider = FutureProvider<PlatformSettings>((ref) {
  _requireAdminRole(ref);
  return ref.watch(repositoryProvider).settings();
});

void invalidateAdminData(WidgetRef ref) {
  ref.invalidate(adminOverviewProvider);
  ref.invalidate(adminOrdersProvider);
  ref.invalidate(adminVendorsProvider);
  ref.invalidate(adminCustomersProvider);
  ref.invalidate(adminRidersProvider);
  ref.invalidate(adminPayoutsProvider);
  ref.invalidate(adminAuditLogsProvider);
  ref.invalidate(adminSettingsProvider);
}

