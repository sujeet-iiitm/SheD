import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/widgets/status_badge.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../auth/session.dart';
import 'admin_providers.dart';

/// Lets the admin find a customer and block Cash on Delivery or the whole account.
class AdminCustomersScreen extends ConsumerStatefulWidget {
  const AdminCustomersScreen({super.key});

  @override
  ConsumerState<AdminCustomersScreen> createState() => _AdminCustomersScreenState();
}

class _AdminCustomersScreenState extends ConsumerState<AdminCustomersScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final customersAsync = ref.watch(adminCustomersProvider(_query));

    return Scaffold(
      appBar: AppBar(title: const Text('Customers')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search name, email or phone, then press Enter',
              ),
              onSubmitted: (v) => setState(() => _query = v.trim()),
            ),
          ),
          Expanded(
            child: customersAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => EmptyStateView(
                icon: Icons.error_outline,
                title: 'Could not load customers',
                subtitle: '$e',
                actionLabel: 'Retry',
                onAction: () => ref.invalidate(adminCustomersProvider),
              ),
              data: (list) => list.isEmpty
                  ? const EmptyStateView(
                      icon: Icons.person_search_outlined,
                      title: 'No customers found',
                      subtitle: 'Try another name, email or phone number.',
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
                      itemCount: list.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (_, i) => _CustomerCard(list[i]),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CustomerCard extends ConsumerWidget {
  const _CustomerCard(this.customer);

  final AdminCustomer customer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = customer.user;
    final name = user.name ?? user.email ?? 'Customer';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(name, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
                ),
                if (!user.isActive)
                  const StatusBadge(label: 'Blocked', color: ShedTheme.nonVegRed)
                else if (user.codBlocked)
                  const StatusBadge(label: 'No COD', color: Color(0xFFE67700)),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${user.email ?? '-'} · ${user.phone == null ? 'No phone' : '+91 ${user.phone}'}',
              style: const TextStyle(fontSize: 12.5, color: ShedTheme.mutedText),
            ),
            const SizedBox(height: 6),
            Text(
              'Orders: ${customer.totalOrders} · Delivered: ${customer.deliveredOrders} · Cancelled: ${customer.cancelledOrders}',
              style: const TextStyle(fontSize: 12.5),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton(
                  onPressed: () => confirmUserUpdate(
                    context,
                    ref,
                    userId: user.id,
                    title: user.codBlocked ? 'Allow COD for $name?' : 'Block COD for $name?',
                    message: user.codBlocked
                        ? 'They can place Cash on Delivery orders again.'
                        : 'They can no longer place Cash on Delivery orders.',
                    codBlocked: !user.codBlocked,
                  ),
                  child: Text(user.codBlocked ? 'Allow COD' : 'Block COD'),
                ),
                OutlinedButton(
                  onPressed: () => confirmUserUpdate(
                    context,
                    ref,
                    userId: user.id,
                    title: user.isActive ? 'Block $name?' : 'Unblock $name?',
                    message: user.isActive
                        ? 'They will not be able to use SheD. Orders already in progress continue.'
                        : 'They can use SheD again.',
                    isActive: !user.isActive,
                  ),
                  child: Text(user.isActive ? 'Block account' : 'Unblock account'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Asks first, then blocks or unblocks a customer or rider.
Future<void> confirmUserUpdate(
  BuildContext context,
  WidgetRef ref, {
  required String userId,
  required String title,
  required String message,
  bool? isActive,
  bool? codBlocked,
}) async {
  final admin = ref.read(sessionProvider);
  if (admin == null) return;
  final messenger = ScaffoldMessenger.of(context);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('Confirm')),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;
  try {
    await ref.read(repositoryProvider).adminUpdateUser(
          callerRole: admin.role,
          actorId: admin.id,
          userId: userId,
          isActive: isActive,
          codBlocked: codBlocked,
        );
    if (context.mounted) invalidateAdminData(ref);
  } on RepositoryException catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(e.message)));
  }
}
