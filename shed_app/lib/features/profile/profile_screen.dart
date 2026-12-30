import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/config.dart';
import '../../app/theme.dart';
import '../../core/widgets/brand_widgets.dart';
import '../../core/widgets/status_badge.dart';
import '../auth/session.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(sessionProvider);
    final name = user?.name?.trim() ?? '';
    final initial = name.isEmpty ? 'S' : name.characters.first.toUpperCase();

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: ShedTheme.foodGradient,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 32,
                    backgroundColor: Colors.white,
                    child: Text(
                      initial,
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        color: ShedTheme.orange,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user?.name ?? 'Customer',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white),
                        ),
                        if (user?.email != null)
                          Text(
                            user!.email!,
                            style: const TextStyle(fontSize: 13, color: Colors.white),
                          ),
                        const SizedBox(height: 6),
                        StatusBadge(
                          label: user?.isPhoneVerified == true
                              ? 'Phone verified'
                              : 'Phone not verified',
                          color: user?.isPhoneVerified == true
                              ? ShedTheme.vegGreen
                              : ShedTheme.orange,
                          backgroundColor: Colors.white,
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
                  leading: const TintedIcon(Icons.phone_android_outlined),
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
                  leading: const TintedIcon(Icons.location_on_outlined, color: ShedTheme.green),
                  title: const Text('Saved addresses'),
                  subtitle: const Text('Manage delivery pins in Sherghati'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/addresses'),
                ),
                const Divider(),
                ListTile(
                  leading: const TintedIcon(Icons.receipt_long_outlined, color: ShedTheme.blue),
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
                  'Using local sample data. Orders and shops here are not real.',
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
      bottomNavigationBar: const CustomerNavBar(selectedIndex: 2),
    );
  }
}

