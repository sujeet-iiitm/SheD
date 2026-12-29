import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models.dart';
import '../auth/session.dart';

/// Placeholder until each dashboard is built.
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
        children: [
          for (final item in planned) ListTile(title: Text(item), subtitle: const Text('Coming next')),
        ],
      ),
    );
  }
}
