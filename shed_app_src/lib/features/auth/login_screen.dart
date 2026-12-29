import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models.dart';
import 'session.dart';

class LoginScreen extends ConsumerWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const labels = {
      Role.user: 'Continue as Customer',
      Role.vendor: 'Vendor view',
      Role.rider: 'Rider view',
      Role.admin: 'Admin view',
    };
    return Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('SheD', textAlign: TextAlign.center, style: Theme.of(context).textTheme.displayMedium),
            const Text('Sherghati Delivery', textAlign: TextAlign.center),
            const SizedBox(height: 32),
            for (final entry in labels.entries)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: FilledButton.tonal(
                  onPressed: () => ref.read(sessionProvider.notifier).signIn(entry.key),
                  child: Text(entry.value),
                ),
              ),
            const Text('Demo mode: Google login and OTP come with the backend.', textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
