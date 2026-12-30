import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/config.dart';
import '../../app/theme.dart';
import '../../core/money.dart';
import '../../core/validators.dart';
import '../../core/widgets/status_badge.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../auth/session.dart';
import '../orders/orders_screen.dart';
import 'rider_providers.dart';

class RiderDashboardScreen extends ConsumerStatefulWidget {
  const RiderDashboardScreen({super.key});

  @override
  ConsumerState<RiderDashboardScreen> createState() => _RiderDashboardScreenState();
}

class _RiderDashboardScreenState extends ConsumerState<RiderDashboardScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final riderAsync = ref.watch(ownedRiderProvider);
    final rider = riderAsync.value;

    return Scaffold(
      appBar: AppBar(
        title: Text(rider?.name ?? 'Rider dashboard'),
        actions: [
          if (rider != null)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: StatusBadge(
                label: !rider.isVerified
                    ? 'Pending'
                    : (rider.isAvailable ? 'Online' : 'Offline'),
                color: !rider.isVerified
                    ? const Color(0xFFE67700)
                    : (rider.isAvailable ? ShedTheme.vegGreen : ShedTheme.mutedText),
                backgroundColor: Colors.white,
              ),
            ),
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(sessionProvider.notifier).signOut(),
          ),
        ],
      ),
      body: riderAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => EmptyStateView(
          icon: Icons.two_wheeler_outlined,
          title: 'Could not load rider profile',
          subtitle: '$e',
          actionLabel: 'Retry',
          onAction: () => ref.invalidate(ownedRiderProvider),
        ),
        data: (r) => switch (_tab) {
          0 => _RiderActiveTab(rider: r),
          1 => const _RiderHistoryTab(),
          _ => _RiderCashTab(rider: r),
        },
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (idx) => setState(() => _tab = idx),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.delivery_dining_outlined),
            selectedIcon: Icon(Icons.delivery_dining),
            label: 'Active',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_outlined),
            selectedIcon: Icon(Icons.history),
            label: 'History',
          ),
          NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_outlined),
            selectedIcon: Icon(Icons.account_balance_wallet),
            label: 'Cash',
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// ACTIVE TAB
// -----------------------------------------------------------------------------

class _RiderActiveTab extends ConsumerStatefulWidget {
  const _RiderActiveTab({required this.rider});

  final Rider rider;

  @override
  ConsumerState<_RiderActiveTab> createState() => _RiderActiveTabState();
}

class _RiderActiveTabState extends ConsumerState<_RiderActiveTab> {
  String? _busyOrderId;
  bool _updatingLocation = false;

  Future<void> _toggleAvailable(bool next) async {
    final user = ref.read(sessionProvider);
    if (user == null) return;
    try {
      await ref.read(repositoryProvider).setRiderAvailable(
            widget.rider.id,
            next,
            userId: user.id,
          );
      ref.invalidate(ownedRiderProvider);
    } on RepositoryException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _pingLocation() async {
    final user = ref.read(sessionProvider);
    if (user == null) return;
    setState(() => _updatingLocation = true);
    try {
      await ref.read(repositoryProvider).updateRiderLocation(
            widget.rider.id,
            userId: user.id,
            lat: widget.rider.lastLat ?? AppConfig.defaultCenterLat,
            lng: widget.rider.lastLng ?? AppConfig.defaultCenterLng,
          );
      ref.invalidate(ownedRiderProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Location updated')),
      );
    } on RepositoryException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _updatingLocation = false);
    }
  }

  Future<void> _pickUp(Order order) async {
    final user = ref.read(sessionProvider);
    if (user == null) return;
    setState(() => _busyOrderId = order.id);
    try {
      await ref.read(repositoryProvider).riderPickUpOrder(
            riderId: widget.rider.id,
            userId: user.id,
            orderId: order.id,
          );
      ref.invalidate(riderOrdersProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Order #${order.orderNo} picked up')),
      );
    } on RepositoryException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _busyOrderId = null);
    }
  }

  Future<void> _reportFailed(Order order) async {
    final user = ref.read(sessionProvider);
    if (user == null) return;
    final reason = await showDialog<DeliveryFailReason>(
      context: context,
      builder: (dialog) => SimpleDialog(
        title: Text('Could not deliver #${order.orderNo}?'),
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Text('Call the customer first. This cancels the order. Return the items to the shop.'),
          ),
          for (final r in DeliveryFailReason.values)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialog, r),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(r.label, style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Go back'),
          ),
        ],
      ),
    );
    if (reason == null || !mounted) return;
    setState(() => _busyOrderId = order.id);
    try {
      await ref.read(repositoryProvider).riderFailDelivery(
            riderId: widget.rider.id,
            userId: user.id,
            orderId: order.id,
            reason: reason,
          );
      ref.invalidate(riderOrdersProvider);
    } on RepositoryException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _busyOrderId = null);
    }
  }

  Future<void> _deliverWithOtp(Order order) async {
    final user = ref.read(sessionProvider);
    if (user == null) return;

    final delivered = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _DeliverOtpDialog(
        order: order,
        onVerify: (otp) => ref.read(repositoryProvider).riderDeliverOrder(
              riderId: widget.rider.id,
              userId: user.id,
              orderId: order.id,
              otp: otp,
            ),
      ),
    );

    if (delivered == true) {
      ref.invalidate(riderOrdersProvider);
      ref.invalidate(riderCashSummaryProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(content: Text('Order #${order.orderNo} delivered')),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final ordersAsync = ref.watch(riderOrdersProvider);
    final rider = widget.rider;

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(ownedRiderProvider);
        ref.invalidate(riderOrdersProvider);
      },
      child: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          if (!rider.isVerified)
            Card(
              color: const Color(0xFFFFF4E6),
              margin: const EdgeInsets.only(bottom: 10),
              child: const ListTile(
                leading: Icon(Icons.verified_user_outlined, color: Color(0xFFD9480F)),
                title: Text('Verification pending', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('Admin must verify your documents before you can go online.'),
              ),
            ),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: Text(
                    rider.isAvailable ? 'You are ONLINE' : 'You are OFFLINE',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: Text(
                    rider.isAvailable
                        ? 'New orders go to riders who have not had one recently.'
                        : 'Turn on to receive new deliveries.',
                  ),
                  value: rider.isAvailable,
                  onChanged: rider.isVerified ? _toggleAvailable : null,
                ),
                // Demo only: the button does not read the real GPS yet, and dispatch does not need it.
                if (AppConfig.demoMode) const Divider(),
                if (AppConfig.demoMode)
                  Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  child: Row(
                    children: [
                      const Icon(Icons.my_location, size: 16, color: ShedTheme.mutedText),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          rider.locationAt == null
                              ? 'Location not sent yet'
                              : 'Location active',
                          style: const TextStyle(fontSize: 12.5, color: ShedTheme.mutedText),
                        ),
                      ),
                      TextButton(
                        onPressed: _updatingLocation ? null : _pingLocation,
                        child: Text(_updatingLocation ? 'Updating...' : 'Ping GPS'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          ordersAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (e, _) => EmptyStateView(
              icon: Icons.error_outline,
              title: 'Could not load deliveries',
              subtitle: '$e',
              actionLabel: 'Retry',
              onAction: () => ref.invalidate(riderOrdersProvider),
            ),
            data: (all) {
              final active = all.where((o) => o.status.isActive).toList();
              if (active.isEmpty) {
                return const SizedBox(
                  height: 260,
                  child: EmptyStateView(
                    icon: Icons.two_wheeler_outlined,
                    title: 'No active deliveries',
                    subtitle: 'Stay online to receive the next order.',
                  ),
                );
              }
              return Column(
                children: [
                  for (final order in active)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _ActiveDeliveryCard(
                        order: order,
                        busy: _busyOrderId == order.id,
                        onPickUp: () => _pickUp(order),
                        onDeliver: () => _deliverWithOtp(order),
                        onFailed: () => _reportFailed(order),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _DeliverOtpDialog extends StatefulWidget {
  const _DeliverOtpDialog({
    required this.order,
    required this.onVerify,
  });

  final Order order;
  final Future<Order> Function(String otp) onVerify;

  @override
  State<_DeliverOtpDialog> createState() => _DeliverOtpDialogState();
}

class _DeliverOtpDialogState extends State<_DeliverOtpDialog> {
  final _form = GlobalKey<FormState>();
  final _otpController = TextEditingController();
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _otpController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.onVerify(_otpController.text.trim());
      if (mounted) Navigator.pop(context, true);
    } on RepositoryException catch (e) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _error = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _error = 'Could not complete delivery. Try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    return AlertDialog(
      title: Text('Deliver order #${order.orderNo}'),
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (order.paymentMethod == PaymentMethod.cod)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF4E6),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Collect ${rupees(order.totalPaise)} cash before handing over the order.',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
              ),
            const Text(
              'Ask the customer for their 4-digit delivery OTP:',
              style: TextStyle(fontSize: 13, color: ShedTheme.mutedText),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _otpController,
              keyboardType: TextInputType.number,
              maxLength: 4,
              autofocus: true,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 24, letterSpacing: 8, fontWeight: FontWeight.w800),
              decoration: const InputDecoration(
                labelText: '4-digit OTP',
                hintText: '••••',
                counterText: '',
              ),
              validator: Validators.validateDeliveryOtp,
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 12.5),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submitting ? null : _submit,
          child: const Text('Confirm delivered'),
        ),
      ],
    );
  }
}

class _ActiveDeliveryCard extends StatelessWidget {
  const _ActiveDeliveryCard({
    required this.order,
    required this.busy,
    required this.onPickUp,
    required this.onDeliver,
    required this.onFailed,
  });

  final Order order;
  final bool busy;
  final VoidCallback onPickUp;
  final VoidCallback onDeliver;
  final VoidCallback onFailed;

  @override
  Widget build(BuildContext context) {
    final isCod = order.paymentMethod == PaymentMethod.cod;
    final dropPoint = LatLng(order.dropLat, order.dropLng);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Order #${order.orderNo}',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                ),
                StatusBadge(
                  label: order.status.label,
                  color: orderStatusColor(order.status),
                ),
              ],
            ),
            const SizedBox(height: 8),
            StatusBadge(
              label: isCod
                  ? 'Collect ${rupees(order.totalPaise)} Cash'
                  : 'UPI Paid · Collect ₹0',
              color: isCod ? const Color(0xFFD9480F) : ShedTheme.vegGreen,
              icon: isCod ? Icons.payments_outlined : Icons.check_circle_outline,
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.storefront_outlined, size: 18, color: ShedTheme.mutedText),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pickup: ${order.vendorName}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      if (order.vendorAddress != null) Text(order.vendorAddress!),
                      if (order.vendorPhone != null) SelectableText('Shop: +91 ${order.vendorPhone}'),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.location_on_outlined, size: 18, color: ShedTheme.nonVegRed),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Drop: ${order.landmark}'),
                      if (order.customerPhone.isNotEmpty)
                        SelectableText('Customer: +91 ${order.customerPhone}'),
                      if (order.note != null)
                        Text(
                          'Note: ${order.note}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFFD9480F),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                height: 140,
                child: FlutterMap(
                  options: MapOptions(
                    initialCenter: dropPoint,
                    initialZoom: 14.0,
                    interactionOptions: const InteractionOptions(flags: InteractiveFlag.none),
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: AppConfig.mapTileUrl,
                      userAgentPackageName: AppConfig.mapUserAgent,
                    ),
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: dropPoint,
                          width: 36,
                          height: 36,
                          alignment: Alignment.topCenter,
                          child: const Icon(Icons.location_pin, size: 36, color: Colors.red),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (order.status == OrderStatus.ready)
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: busy ? null : onPickUp,
                  icon: const Icon(Icons.shopping_bag_outlined),
                  label: const Text('Mark picked up'),
                ),
              )
            else if (order.status == OrderStatus.outForDelivery) ...[
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: busy ? null : onDeliver,
                  icon: const Icon(Icons.lock_open_outlined),
                  label: const Text('Complete delivery (OTP)'),
                ),
              ),
              Center(
                child: TextButton(
                  onPressed: busy ? null : onFailed,
                  child: const Text('Could not deliver'),
                ),
              ),
            ] else
              Text(
                'Waiting for shop to mark this order Ready.',
                style: TextStyle(fontSize: 12.5, color: Theme.of(context).colorScheme.primary),
              ),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// HISTORY TAB
// -----------------------------------------------------------------------------

class _RiderHistoryTab extends ConsumerWidget {
  const _RiderHistoryTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ordersAsync = ref.watch(riderOrdersProvider);

    return ordersAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => EmptyStateView(
        icon: Icons.error_outline,
        title: 'Could not load history',
        subtitle: '$e',
      ),
      data: (all) {
        final completed = all.where((o) => o.status.isTerminal).toList();
        if (completed.isEmpty) {
          return const EmptyStateView(
            icon: Icons.history,
            title: 'No completed deliveries yet',
            subtitle: 'Delivered orders will appear here.',
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(12),
          itemCount: completed.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (_, idx) {
            final order = completed[idx];
            return Card(
              child: ListTile(
                title: Text(
                  'Order #${order.orderNo} · ${order.vendorName}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  order.status == OrderStatus.delivered
                      ? '${order.landmark}\n${order.paymentMethod == PaymentMethod.cod ? 'COD collected' : 'UPI'} · ${rupees(order.totalPaise)}'
                      : '${order.landmark}\n${order.cancelReason ?? 'Not delivered'}',
                ),
                isThreeLine: true,
                trailing: StatusBadge(
                  label: order.status.label,
                  color: orderStatusColor(order.status),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

// -----------------------------------------------------------------------------
// CASH & PROFILE TAB
// -----------------------------------------------------------------------------

class _RiderCashTab extends ConsumerWidget {
  const _RiderCashTab({required this.rider});

  final Rider rider;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cashAsync = ref.watch(riderCashSummaryProvider);

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        cashAsync.when(
          loading: () => const Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),
          ),
          error: (e, _) => Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text('Could not load cash summary: $e'),
            ),
          ),
          data: (summary) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                color: ShedTheme.surfaceTint,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Cash in hand to deposit',
                        style: TextStyle(fontSize: 13, color: ShedTheme.mutedText),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        rupees(summary.cashInHandPaise),
                        style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'COD collected: ${rupees(summary.collectedCodPaise)}',
                              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                            ),
                          ),
                          Text(
                            'Deposited: ${rupees(summary.depositedPaise)}',
                            style: const TextStyle(fontSize: 12.5, color: ShedTheme.mutedText),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (summary.deposits.isNotEmpty) ...[
                const Padding(
                  padding: EdgeInsets.only(left: 4, bottom: 8),
                  child: Text(
                    'Recent deposits',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ),
                Card(
                  child: Column(
                    children: [
                      for (final (i, dep) in summary.deposits.indexed) ...[
                        if (i > 0) const Divider(),
                        ListTile(
                          leading: const Icon(Icons.savings_outlined, color: ShedTheme.vegGreen),
                          title: Text(rupees(dep.amountPaise),
                              style: const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text(dep.note ?? 'Admin-recorded deposit'),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            'Rider profile',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
        ),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.two_wheeler_outlined),
                title: const Text('Vehicle number'),
                trailing: Text(rider.vehicleNumber),
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.badge_outlined),
                title: const Text('Driving licence'),
                trailing: Text(rider.dlNumber),
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.shield_outlined),
                title: const Text('Aadhaar (masked)'),
                trailing: Text('XXXX-XXXX-${rider.aadhaarLast4}'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

