import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/config.dart';
import '../../app/theme.dart';
import '../../data/models.dart';
import 'session.dart';

class LoginScreen extends ConsumerWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 24),
              Center(
                child: Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [scheme.primary, const Color(0xFFF76707)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: [
                      BoxShadow(
                        color: scheme.primary.withValues(alpha: 0.28),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: const Icon(Icons.delivery_dining_rounded, size: 42, color: Colors.white),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'SheD',
                textAlign: TextAlign.center,
                style: textTheme.displaySmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Sherghati Delivery · Food & Groceries',
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(color: ShedTheme.mutedText),
              ),
              const SizedBox(height: 28),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: ShedTheme.surfaceTint,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: scheme.primary.withValues(alpha: 0.16)),
                ),
                child: const Column(
                  children: [
                    _HighlightRow(
                      icon: Icons.location_on_outlined,
                      text: 'Delivering across Sherghati within 6 km',
                    ),
                    SizedBox(height: 10),
                    _HighlightRow(
                      icon: Icons.verified_user_outlined,
                      text: 'Verified phone OTP & 4-digit delivery code',
                    ),
                    SizedBox(height: 10),
                    _HighlightRow(
                      icon: Icons.payments_outlined,
                      text: 'Pay via PhonePe UPI (no fee) or Cash on Delivery',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              FilledButton.icon(
                onPressed: () {
                  if (AppConfig.demoMode) {
                    ref.read(sessionProvider.notifier).signInDemo(Role.user);
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Firebase Google Sign-In will be wired in the API milestone.'),
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.account_circle_outlined),
                label: const Text('Continue with Google'),
              ),
              const SizedBox(height: 8),
              Text(
                'You will verify your mobile number once by OTP before your first order.',
                textAlign: TextAlign.center,
                style: textTheme.bodySmall?.copyWith(color: ShedTheme.mutedText),
              ),
              if (AppConfig.demoMode) ...[
                const SizedBox(height: 32),
                Row(
                  children: [
                    const Expanded(child: Divider()),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Text(
                        'DEMO MODE ONLY',
                        style: textTheme.labelSmall?.copyWith(
                          color: ShedTheme.mutedText,
                          letterSpacing: 0.8,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const Expanded(child: Divider()),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final (role, label, icon) in const [
                      (Role.user, 'Customer', Icons.shopping_bag_outlined),
                      (Role.vendor, 'Vendor', Icons.storefront_outlined),
                      (Role.rider, 'Rider', Icons.two_wheeler_outlined),
                      (Role.admin, 'Admin', Icons.admin_panel_settings_outlined),
                    ])
                      OutlinedButton.icon(
                        onPressed: () => ref.read(sessionProvider.notifier).signInDemo(role),
                        icon: Icon(icon, size: 18),
                        label: Text(label),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Preview UI without backend. Pass --dart-define=DEMO_MODE=false for release builds.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodySmall?.copyWith(color: ShedTheme.mutedText),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _HighlightRow extends StatelessWidget {
  const _HighlightRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500),
          ),
        ),
      ],
    );
  }
}
