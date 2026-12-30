import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/money.dart';
import '../../core/widgets/status_badge.dart';
import '../../core/widgets/try_action.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../auth/session.dart';
import '../orders/orders_screen.dart';
import 'admin_dialogs.dart';
import 'admin_providers.dart';
import 'customers_screen.dart';

class AdminDashboardScreen extends ConsumerWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tab = ref.watch(adminTabProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('SheD Admin'),
        actions: [
          IconButton(
            tooltip: 'Customers',
            icon: const Icon(Icons.people_outline),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const AdminCustomersScreen()),
            ),
          ),
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: () => invalidateAdminData(ref),
          ),
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(sessionProvider.notifier).signOut(),
          ),
        ],
      ),
      body: switch (tab) {
        0 => const _OverviewTab(),
        1 => const _OrdersTab(),
        2 => const _ShopsTab(),
        3 => const _RidersTab(),
        _ => const _FinanceTab(),
      },
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (idx) => ref.read(adminTabProvider.notifier).select(idx),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.analytics_outlined),
            selectedIcon: Icon(Icons.analytics),
            label: 'Overview',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'Orders',
          ),
          NavigationDestination(
            icon: Icon(Icons.storefront_outlined),
            selectedIcon: Icon(Icons.storefront),
            label: 'Shops',
          ),
          NavigationDestination(
            icon: Icon(Icons.two_wheeler_outlined),
            selectedIcon: Icon(Icons.two_wheeler),
            label: 'Riders',
          ),
          NavigationDestination(
            icon: Icon(Icons.account_balance_outlined),
            selectedIcon: Icon(Icons.account_balance),
            label: 'Finance',
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// 1. OVERVIEW TAB (Profit, GMV, Operational Health & Alerts)
// -----------------------------------------------------------------------------

class _OverviewTab extends ConsumerWidget {
  const _OverviewTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final range = ref.watch(adminRangeProvider);
    final overviewAsync = ref.watch(adminOverviewProvider);

    return RefreshIndicator(
      onRefresh: () async => invalidateAdminData(ref),
      child: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final r in AdminDateRange.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(r.label),
                      selected: range == r,
                      onSelected: (_) => ref.read(adminRangeProvider.notifier).select(r),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          overviewAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (e, _) => EmptyStateView(
              icon: Icons.error_outline,
              title: 'Could not load metrics',
              subtitle: '$e',
              actionLabel: 'Retry',
              onAction: () => ref.invalidate(adminOverviewProvider),
            ),
            data: (m) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (m.unassignedOrders > 0 ||
                    m.pendingVerificationRiders > 0 ||
                    m.pendingRefundOrders > 0)
                  Card(
                    color: const Color(0xFFFFF4E6),
                    margin: const EdgeInsets.only(bottom: 12),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.notifications_active_outlined,
                                  color: Color(0xFFD9480F), size: 18),
                              SizedBox(width: 6),
                              Text('Needs attention',
                                  style: TextStyle(fontWeight: FontWeight.w800)),
                            ],
                          ),
                          const SizedBox(height: 6),
                          if (m.unassignedOrders > 0)
                            Text('• ${m.unassignedOrders} active order(s) waiting for a rider'),
                          if (m.pendingVerificationRiders > 0)
                            Text('• ${m.pendingVerificationRiders} rider(s) awaiting document verification'),
                          if (m.pendingRefundOrders > 0)
                            Text(
                              '• ${m.pendingRefundOrders} refund(s) pending (${rupees(m.pendingRefundPaise)})',
                            ),
                        ],
                      ),
                    ),
                  ),
                const _SectionTitle('Revenue & Profit'),
                Row(
                  children: [
                    Expanded(
                      child: _KpiCard(
                        label: 'Platform Profit',
                        value: rupees(m.commissionProfitPaise),
                        sub: 'Commission (${m.takeRatePercent.toStringAsFixed(1)}% take rate)',
                        accent: ShedTheme.vegGreen,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _KpiCard(
                        label: 'Total Revenue',
                        value: rupees(m.totalPlatformRevenuePaise),
                        sub: 'Comm + Del ${rupees(m.deliveryFeesPaise)} + COD ${rupees(m.codFeesPaise)}',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _KpiCard(
                        label: 'Delivered GMV',
                        value: rupees(m.gmvPaise),
                        sub: '${m.deliveredOrders} delivered · AOV ${rupees(m.aovPaise)}',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _KpiCard(
                        label: 'Pending Payouts',
                        value: rupees(m.pendingVendorPayoutsPaise),
                        sub: 'Cash w/ riders: ${rupees(m.totalRiderCashInHandPaise)}',
                        accent: const Color(0xFFD9480F),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const _SectionTitle('Operational Health'),
                Row(
                  children: [
                    Expanded(
                      child: _KpiCard(
                        label: 'Fulfillment',
                        value: '${m.fulfillmentRatePercent.toStringAsFixed(0)}%',
                        sub: '${m.activeOrders} active / ${m.totalOrders} total',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _KpiCard(
                        label: 'Cancel / Reject',
                        value: '${m.cancellationRatePercent.toStringAsFixed(0)}%',
                        sub: 'Cust: ${m.customerCancelledOrders} · Shop: ${m.vendorRejectedOrders}',
                        accent: ShedTheme.nonVegRed,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _MiniStat('Open shops', '${m.openVendors}/${m.totalVendors}'),
                        _MiniStat('Online riders', '${m.onlineVerifiedRiders}/${m.totalVerifiedRiders}'),
                        _MiniStat('Refund queue', '${m.pendingRefundOrders}'),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const _SectionTitle('Profit by Vendor / Restaurant'),
                Card(
                  child: Column(
                    children: [
                      for (final (i, va) in m.vendorBreakdown.indexed) ...[
                        if (i > 0) const Divider(),
                        ListTile(
                          title: Text(va.vendor.name,
                              style: const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text(
                            '${va.deliveredOrders}/${va.totalOrders} delivered · GMV ${rupees(va.itemGmvPaise)} · Due ${rupees(va.pendingPayoutPaise > 0 ? va.pendingPayoutPaise : 0)}',
                            style: const TextStyle(fontSize: 12),
                          ),
                          trailing: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                rupees(va.commissionProfitPaise),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: ShedTheme.vegGreen,
                                ),
                              ),
                              Text(
                                '${(va.vendor.commissionBps / 100).toStringAsFixed(1)}% fee',
                                style: const TextStyle(fontSize: 11, color: ShedTheme.mutedText),
                              ),
                            ],
                          ),
                          onTap: () {
                            ref
                                .read(adminOrderVendorFilterProvider.notifier)
                                .select(va.vendor.id);
                            ref.read(adminTabProvider.notifier).select(1);
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// 2. ORDERS TAB (Full History across All / Selected Vendor)
// -----------------------------------------------------------------------------

enum _AdminOrderFilter { all, unassigned, active, delivered, cancelled, refunds }

class _OrdersTab extends ConsumerStatefulWidget {
  const _OrdersTab();

  @override
  ConsumerState<_OrdersTab> createState() => _OrdersTabState();
}

class _OrdersTabState extends ConsumerState<_OrdersTab> {
  _AdminOrderFilter _statusFilter = _AdminOrderFilter.all;
  String _search = '';

  Future<void> _assignRiderDialog(Order order) async {
    final user = ref.read(sessionProvider);
    if (user == null) return;
    final riders = await ref.read(adminRidersProvider.future);
    final verified = riders.where((r) => r.rider.isVerified && r.rider.isActive).toList();
    if (!mounted) return;
    final chosenId = await showDialog<String>(
      context: context,
      builder: (dialog) => SimpleDialog(
        title: Text('Assign rider · #${order.orderNo}'),
        children: [
          if (verified.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('No verified riders available.'),
            ),
          for (final snap in verified)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialog, snap.rider.id),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(snap.rider.name,
                            style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text(
                          '${snap.rider.isAvailable ? 'Online' : 'Offline'} · ${snap.activeOrdersCount} active',
                          style: const TextStyle(fontSize: 12, color: ShedTheme.mutedText),
                        ),
                      ],
                    ),
                  ),
                  if (order.riderId == snap.rider.id)
                    const Icon(Icons.check, color: ShedTheme.vegGreen),
                ],
              ),
            ),
        ],
      ),
    );
    if (chosenId == null) return;
    try {
      await ref.read(repositoryProvider).adminAssignRider(
            callerRole: user.role,
            actorId: user.id,
            orderId: order.id,
            riderId: chosenId,
          );
      invalidateAdminData(ref);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Rider assigned to #${order.orderNo}')),
      );
    } on RepositoryException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _markRefunded(Order order) async {
    final user = ref.read(sessionProvider);
    if (user == null) return;
    try {
      await ref.read(repositoryProvider).adminMarkRefunded(
            callerRole: user.role,
            actorId: user.id,
            orderId: order.id,
          );
      invalidateAdminData(ref);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Refund marked processed for #${order.orderNo}')),
      );
    } on RepositoryException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final vendors = ref.watch(adminVendorsProvider).value ?? const <Vendor>[];
    final selectedVendorId = ref.watch(adminOrderVendorFilterProvider);
    final ordersAsync = ref.watch(adminOrdersProvider);

    return Column(
      children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
          child: Column(
            children: [
              DropdownButtonFormField<String?>(
                initialValue: selectedVendorId,
                decoration: const InputDecoration(
                  labelText: 'Filter by shop / restaurant',
                  isDense: true,
                ),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('All shops & restaurants'),
                  ),
                  for (final v in vendors)
                    DropdownMenuItem<String?>(
                      value: v.id,
                      child: Text(v.name),
                    ),
                ],
                onChanged: (v) =>
                    ref.read(adminOrderVendorFilterProvider.notifier).select(v),
              ),
              const SizedBox(height: 8),
              TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search, size: 19),
                  hintText: 'Search order #, shop, landmark...',
                  isDense: true,
                ),
                onChanged: (v) => setState(() => _search = v.trim().toLowerCase()),
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final (value, label) in const [
                      (_AdminOrderFilter.all, 'All'),
                      (_AdminOrderFilter.unassigned, 'Unassigned'),
                      (_AdminOrderFilter.active, 'Active'),
                      (_AdminOrderFilter.delivered, 'Delivered'),
                      (_AdminOrderFilter.cancelled, 'Cancelled'),
                      (_AdminOrderFilter.refunds, 'Refunds'),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(label),
                          selected: _statusFilter == value,
                          onSelected: (_) => setState(() => _statusFilter = value),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ordersAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => EmptyStateView(
              icon: Icons.error_outline,
              title: 'Could not load orders',
              subtitle: '$e',
            ),
            data: (all) {
              final vendorMap = {for (final v in vendors) v.id: v};
              final list = all.where((o) {
                final statusOk = switch (_statusFilter) {
                  _AdminOrderFilter.all => true,
                  _AdminOrderFilter.unassigned => o.status.isActive && o.riderId == null,
                  _AdminOrderFilter.active => o.status.isActive,
                  _AdminOrderFilter.delivered => o.status == OrderStatus.delivered,
                  _AdminOrderFilter.cancelled =>
                    o.status == OrderStatus.cancelled || o.status == OrderStatus.rejected,
                  _AdminOrderFilter.refunds => o.paymentStatus == PaymentStatus.refundPending,
                };
                if (!statusOk) return false;
                if (_search.isEmpty) return true;
                return '#${o.orderNo}'.contains(_search) ||
                    o.vendorName.toLowerCase().contains(_search) ||
                    o.landmark.toLowerCase().contains(_search);
              }).toList();

              if (list.isEmpty) {
                return const EmptyStateView(
                  icon: Icons.inbox_outlined,
                  title: 'No matching orders',
                  subtitle: 'Adjust the shop, date range, or status filter.',
                );
              }

              return ListView.separated(
                padding: const EdgeInsets.all(12),
                itemCount: list.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (_, idx) {
                  final o = list[idx];
                  final bps = vendorMap[o.vendorId]?.commissionBps ?? 1200;
                  final comm = o.commissionPaise ?? (o.itemTotalPaise * bps / 10000).round();
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '#${o.orderNo} · ${o.vendorName}',
                                  style: const TextStyle(fontWeight: FontWeight.w800),
                                ),
                              ),
                              StatusBadge(
                                label: o.status.label,
                                color: orderStatusColor(o.status),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Total ${rupees(o.totalPaise)} · Items ${rupees(o.itemTotalPaise)} · Profit ${rupees(comm)}',
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                          ),
                          Text(
                            '${o.paymentMethod == PaymentMethod.upi ? 'UPI' : 'COD'} (${o.paymentStatus.name.toUpperCase()}) · Rider: ${o.riderName ?? 'Unassigned'}',
                            style: TextStyle(
                              fontSize: 12,
                              color: (o.status.isActive && o.riderId == null)
                                  ? ShedTheme.nonVegRed
                                  : ShedTheme.mutedText,
                            ),
                          ),
                          Text(
                            o.landmark,
                            style: const TextStyle(fontSize: 12, color: ShedTheme.mutedText),
                          ),
                          if (o.status.isActive ||
                              o.paymentStatus == PaymentStatus.refundPending) ...[
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              children: [
                                if (o.status.isActive)
                                  OutlinedButton(
                                    onPressed: () => _assignRiderDialog(o),
                                    child: Text(o.riderId == null ? 'Assign rider' : 'Reassign rider'),
                                  ),
                                if (o.paymentStatus == PaymentStatus.refundPending)
                                  FilledButton(
                                    onPressed: () => _markRefunded(o),
                                    child: const Text('Mark refunded'),
                                  ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// 3. SHOPS TAB (Vendor CRUD, Commission, Profit & History Shortcut)
// -----------------------------------------------------------------------------

class _ShopsTab extends ConsumerWidget {
  const _ShopsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overviewAsync = ref.watch(adminOverviewProvider);
    final user = ref.watch(sessionProvider);

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: user == null
            ? null
            : () async {
                final settings = await ref.read(adminSettingsProvider.future);
                if (!context.mounted) return;
                final created = await showDialog<bool>(
                  context: context,
                  builder: (_) => AddVendorDialog(
                    settings: settings,
                    onSubmit: ({
                      required type,
                      required name,
                      required ownerEmail,
                      required contactPhone,
                      required address,
                      required lat,
                      required lng,
                      required prepTimeMins,
                      required commissionBps,
                      fssaiNo,
                      tagline,
                    }) async {
                      await ref.read(repositoryProvider).adminCreateVendor(
                            callerRole: user.role,
                            actorId: user.id,
                            type: type,
                            name: name,
                            ownerEmail: ownerEmail,
                            contactPhone: contactPhone,
                            address: address,
                            lat: lat,
                            lng: lng,
                            prepTimeMins: prepTimeMins,
                            commissionBps: commissionBps,
                            fssaiNo: fssaiNo,
                            tagline: tagline,
                          );
                    },
                  ),
                );
                if (created == true) invalidateAdminData(ref);
              },
        icon: const Icon(Icons.add_business_outlined),
        label: const Text('Add shop'),
      ),
      body: overviewAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => EmptyStateView(
          icon: Icons.error_outline,
          title: 'Could not load shops',
          subtitle: '$e',
        ),
        data: (overview) => ListView.separated(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 92),
          itemCount: overview.vendorBreakdown.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, idx) {
            final va = overview.vendorBreakdown[idx];
            final v = va.vendor;
            return Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(v.name,
                                  style: const TextStyle(
                                      fontSize: 15.5, fontWeight: FontWeight.w800)),
                              Text(
                                '${v.type == VendorType.food ? 'Food' : 'Grocery'} · Comm ${(v.commissionBps / 100).toStringAsFixed(2)}%',
                                style: const TextStyle(fontSize: 12, color: ShedTheme.mutedText),
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          value: v.isActive,
                          onChanged: user == null
                              ? null
                              : (active) => tryAction(context, () async {
                                  await ref.read(repositoryProvider).adminUpdateVendor(
                                        callerRole: user.role,
                                        actorId: user.id,
                                        vendorId: v.id,
                                        isActive: active,
                                      );
                                  invalidateAdminData(ref);
                                }),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 12,
                      runSpacing: 4,
                      children: [
                        Text('Orders: ${va.totalOrders} (${va.deliveredOrders} delivered)'),
                        Text('GMV: ${rupees(va.itemGmvPaise)}'),
                        Text(
                          'Profit: ${rupees(va.commissionProfitPaise)}',
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, color: ShedTheme.vegGreen),
                        ),
                        Text('Pending due: ${rupees(va.pendingPayoutPaise > 0 ? va.pendingPayoutPaise : 0)}'),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      children: [
                        OutlinedButton(
                          onPressed: () {
                            ref
                                .read(adminOrderVendorFilterProvider.notifier)
                                .select(v.id);
                            ref.read(adminTabProvider.notifier).select(1);
                          },
                          child: const Text('Order history'),
                        ),
                        OutlinedButton(
                          onPressed: user == null
                              ? null
                              : () async {
                                  final updated = await showDialog<bool>(
                                    context: context,
                                    builder: (_) => EditCommissionDialog(
                                      vendor: v,
                                      onSubmit: (bps) async {
                                        await ref.read(repositoryProvider).adminUpdateVendor(
                                              callerRole: user.role,
                                              actorId: user.id,
                                              vendorId: v.id,
                                              commissionBps: bps,
                                            );
                                      },
                                    ),
                                  );
                                  if (updated == true) invalidateAdminData(ref);
                                },
                          child: const Text('Edit fee %'),
                        ),
                        FilledButton.tonal(
                          onPressed: user == null
                              ? null
                              : () async {
                                  final recorded = await showDialog<bool>(
                                    context: context,
                                    builder: (_) => RecordPayoutDialog(
                                      vendorName: v.name,
                                      suggestedPaise: va.pendingPayoutPaise,
                                      onSubmit: (amountPaise, reference) async {
                                        final now = DateTime.now();
                                        await ref.read(repositoryProvider).adminRecordPayout(
                                              callerRole: user.role,
                                              actorId: user.id,
                                              vendorId: v.id,
                                              amountPaise: amountPaise,
                                              reference: reference,
                                              periodFrom: now.subtract(const Duration(days: 7)),
                                              periodTo: now,
                                            );
                                      },
                                    ),
                                  );
                                  if (recorded == true) invalidateAdminData(ref);
                                },
                          child: const Text('Pay out'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// 4. RIDERS TAB (Add, Verify, GPS Freshness & Cash Deposits)
// -----------------------------------------------------------------------------

class _RidersTab extends ConsumerWidget {
  const _RidersTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ridersAsync = ref.watch(adminRidersProvider);
    final user = ref.watch(sessionProvider);

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: user == null
            ? null
            : () async {
                final created = await showDialog<bool>(
                  context: context,
                  builder: (_) => AddRiderDialog(
                    onSubmit: ({
                      required name,
                      required email,
                      required contactPhone,
                      required vehicleNumber,
                      required dlNumber,
                      required aadhaarLast4,
                    }) async {
                      await ref.read(repositoryProvider).adminCreateRider(
                            callerRole: user.role,
                            actorId: user.id,
                            name: name,
                            email: email,
                            contactPhone: contactPhone,
                            vehicleNumber: vehicleNumber,
                            dlNumber: dlNumber,
                            aadhaarLast4: aadhaarLast4,
                          );
                    },
                  ),
                );
                if (created == true) invalidateAdminData(ref);
              },
        icon: const Icon(Icons.person_add_alt_1_outlined),
        label: const Text('Add rider'),
      ),
      body: ridersAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => EmptyStateView(
          icon: Icons.error_outline,
          title: 'Could not load riders',
          subtitle: '$e',
        ),
        data: (list) => ListView.separated(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 92),
          itemCount: list.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, idx) {
            final snap = list[idx];
            final r = snap.rider;
            final cash = snap.cashSummary.cashInHandPaise;
            final gpsFresh = r.locationAt != null &&
                DateTime.now().difference(r.locationAt!).inMinutes < 5;
            return Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(r.name,
                              style: const TextStyle(
                                  fontSize: 15.5, fontWeight: FontWeight.w800)),
                        ),
                        StatusBadge(
                          label: !r.isActive ? 'Blocked' : (r.isVerified ? 'Verified' : 'Unverified'),
                          color: !r.isActive
                              ? ShedTheme.nonVegRed
                              : (r.isVerified ? ShedTheme.vegGreen : const Color(0xFFE67700)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${r.vehicleNumber} · DL ${r.dlNumber} · Aadhaar XXXX-${r.aadhaarLast4}',
                      style: const TextStyle(fontSize: 12, color: ShedTheme.mutedText),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${r.isAvailable ? 'Online' : 'Offline'} · GPS: ${r.locationAt == null ? 'None' : (gpsFresh ? 'Live' : 'Stale >5m')} · Active: ${snap.activeOrdersCount} · Done: ${snap.deliveredOrdersCount}',
                      style: const TextStyle(fontSize: 12.5),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'COD cash in hand: ${rupees(cash)}',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: cash > 0 ? const Color(0xFFD9480F) : ShedTheme.vegGreen,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      children: [
                        if (!r.isVerified)
                          FilledButton(
                            onPressed: user == null
                                ? null
                                : () => tryAction(context, () async {
                                    await ref.read(repositoryProvider).adminVerifyRider(
                                          callerRole: user.role,
                                          actorId: user.id,
                                          riderId: r.id,
                                        );
                                    invalidateAdminData(ref);
                                  }),
                            child: const Text('Verify rider'),
                          ),
                        OutlinedButton(
                          onPressed: user == null
                              ? null
                              : () async {
                                  final saved = await showDialog<bool>(
                                    context: context,
                                    builder: (_) => RecordCashDepositDialog(
                                      riderName: r.name,
                                      cashInHandPaise: cash,
                                      onSubmit: (amountPaise, note) async {
                                        await ref.read(repositoryProvider).adminRecordCashDeposit(
                                              callerRole: user.role,
                                              actorId: user.id,
                                              riderId: r.id,
                                              amountPaise: amountPaise,
                                              note: note,
                                            );
                                      },
                                    ),
                                  );
                                  if (saved == true) invalidateAdminData(ref);
                                },
                          child: const Text('Record deposit'),
                        ),
                        OutlinedButton(
                          onPressed: () => confirmUserUpdate(
                            context,
                            ref,
                            userId: r.userId,
                            title: r.isActive ? 'Block ${r.name}?' : 'Unblock ${r.name}?',
                            message: r.isActive
                                ? 'Orders not picked up yet go to another rider. Reassign or cancel any order already picked up.'
                                : 'This rider can go online again.',
                            isActive: !r.isActive,
                          ),
                          child: Text(r.isActive ? 'Block' : 'Unblock'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// 5. FINANCE TAB (Payouts, Settings, Audit Log)
// -----------------------------------------------------------------------------

class _FinanceTab extends ConsumerWidget {
  const _FinanceTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final payoutsAsync = ref.watch(adminPayoutsProvider);
    final settingsAsync = ref.watch(adminSettingsProvider);
    final auditAsync = ref.watch(adminAuditLogsProvider);
    final user = ref.watch(sessionProvider);

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        const _SectionTitle('Platform Settings'),
        settingsAsync.when(
          loading: () => const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            ),
          ),
          error: (e, _) => Text('Settings error: $e'),
          data: (s) => Card(
            child: Column(
              children: [
                ListTile(
                  title: const Text('Service geofence & road factor',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(
                    'Centre (${s.centerLat}, ${s.centerLng}) · Radius ${s.radiusKm} km · Road ×${s.roadFactor}',
                  ),
                ),
                const Divider(),
                ListTile(
                  title: const Text('COD rules',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(
                    'Base ${rupees(s.codBasePaise)} (≤${s.codBaseKm} km) · +${rupees(s.codPerKmPaise)}/km · Max ${rupees(s.codMaxPaise)}',
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: OutlinedButton.icon(
                      onPressed: user == null
                          ? null
                          : () async {
                              final updated = await showDialog<bool>(
                                context: context,
                                builder: (_) => EditSettingsDialog(
                                  current: s,
                                  onSubmit: (next) async {
                                    await ref.read(repositoryProvider).adminUpdateSettings(
                                          callerRole: user.role,
                                          actorId: user.id,
                                          next: next,
                                        );
                                  },
                                ),
                              );
                              if (updated == true) invalidateAdminData(ref);
                            },
                      icon: const Icon(Icons.edit_outlined, size: 17),
                      label: const Text('Edit settings'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        const _SectionTitle('Vendor Payout History'),
        payoutsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Text('Payouts error: $e'),
          data: (list) => Card(
            child: list.isEmpty
                ? const ListTile(title: Text('No payouts recorded yet'))
                : Column(
                    children: [
                      for (final (i, p) in list.indexed) ...[
                        if (i > 0) const Divider(),
                        ListTile(
                          leading: const Icon(Icons.payments_outlined, color: ShedTheme.vegGreen),
                          title: Text('${p.vendorName} · ${rupees(p.amountPaise)}',
                              style: const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text('Ref: ${p.reference}'),
                        ),
                      ],
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 14),
        const _SectionTitle('Recent Audit Log'),
        auditAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Text('Audit error: $e'),
          data: (logs) => Card(
            child: Column(
              children: [
                for (final (i, log) in logs.take(10).indexed) ...[
                  if (i > 0) const Divider(),
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.history_edu_outlined, size: 18),
                    title: Text(log.summary, style: const TextStyle(fontSize: 13)),
                    subtitle: Text(log.action, style: const TextStyle(fontSize: 11)),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// SMALL REUSABLE WIDGETS
// -----------------------------------------------------------------------------

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 2, bottom: 8),
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.label,
    required this.value,
    required this.sub,
    this.accent,
  });

  final String label;
  final String value;
  final String sub;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Color.alphaBlend((accent ?? ShedTheme.blue).withValues(alpha: 0.1), Colors.white),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontSize: 12, color: ShedTheme.mutedText)),
            const SizedBox(height: 4),
            Text(
              value,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: accent ?? ShedTheme.blue,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              sub,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11.5, color: ShedTheme.mutedText),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        Text(label, style: const TextStyle(fontSize: 11.5, color: ShedTheme.mutedText)),
      ],
    );
  }
}

