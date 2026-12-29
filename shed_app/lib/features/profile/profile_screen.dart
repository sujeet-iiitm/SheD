import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/config.dart';
import '../../app/theme.dart';
import '../../core/widgets/status_badge.dart';
import '../auth/session.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(sessionProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                    child: Icon(
                      Icons.person,
                      size: 30,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user?.name ?? 'Customer',
                          style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
                        ),
                        if (user?.email != null)
                          Text(
                            user!.email!,
                            style: const TextStyle(fontSize: 13, color: ShedTheme.mutedText),
                          ),
                        const SizedBox(height: 6),
                        StatusBadge(
                          label: user?.isPhoneVerified == true
                              ? 'Phone verified'
                              : 'Phone not verified',
                          color: user?.isPhoneVerified == true
                              ? ShedTheme.vegGreen
                              : const Color(0xFFD9480F),
                          icon: user?.isPhoneVerified == true
                              ? Icons.verified
                              : Icons.warning_amber_rounded,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.phone_android_outlined),
                  title: const Text('Verify phone number'),
                  subtitle: Text(
                    user?.isPhoneVerified == true
                        ? 'Verified mobile ending in ${user!.phone!.substring(user.phone!.length - 4)}'
                        : 'Required before your first order',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/verify-phone'),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.location_on_outlined),
                  title: const Text('Saved addresses'),
                  subtitle: const Text('Manage delivery pins in Sherghati'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/addresses'),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.receipt_long_outlined),
                  title: const Text('My orders'),
                  subtitle: const Text('Track active orders and past receipts'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.go('/orders'),
                ),
              ],
            ),
          ),
          if (AppConfig.demoMode) ...[
            const SizedBox(height: 12),
            Card(
              color: ShedTheme.surfaceTint,
              child: const ListTile(
                leading: Icon(Icons.developer_mode),
                title: Text('Demo mode active'),
                subtitle: Text(
                  'Using local sample data. Backend API endpoints will plug in via ShedRepository.',
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () => ref.read(sessionProvider.notifier).signOut(),
            icon: const Icon(Icons.logout),
            label: const Text('Sign out'),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: 2,
        onDestinationSelected: (idx) {
          if (idx == 0) context.go('/');
          if (idx == 1) context.go('/orders');
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'Orders',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

