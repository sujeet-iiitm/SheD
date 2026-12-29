import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models.dart';
import '../auth/session.dart';

/// Placeholder until F2 (Vendor), F3 (Rider), and F4 (Admin) dashboards are built.
class StaffScreen extends ConsumerWidget {
  const StaffScreen(this.role, {super.key});

  final Role role;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final planned = switch (role) {
      Role.vendor => ['Shop open/close', 'Menu and stock', 'Order queue'],
      Role.rider => ['Availability', 'Assigned deliveries', 'Cash to collect'],
      _ => ['Add vendors', 'Verify riders', 'Settlements'],
    };
    return Scaffold(
      appBar: AppBar(
        title: Text('${role.name[0].toUpperCase()}${role.name.substring(1)} dashboard'),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(sessionProvider.notifier).signOut(),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Card(
            child: Column(
              children: [
                for (final (i, item) in planned.indexed) ...[
                  if (i > 0) const Divider(),
                  ListTile(
                    leading: const Icon(Icons.construction_outlined),
                    title: Text(item, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: const Text('Scheduled for the next frontend milestone'),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
