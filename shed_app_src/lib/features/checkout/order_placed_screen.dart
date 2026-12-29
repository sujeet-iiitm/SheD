import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class OrderPlacedScreen extends StatelessWidget {
  const OrderPlacedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    const steps = ['Placed', 'Accepted', 'Preparing', 'Ready', 'Out for delivery', 'Delivered'];
    return Scaffold(
      appBar: AppBar(title: const Text('Order status (demo)'), automaticallyImplyLeading: false),
      body: ListView(
        children: [
          for (final (i, step) in steps.indexed)
            ListTile(
              leading: Icon(i == 0 ? Icons.check_circle : Icons.radio_button_unchecked),
              title: Text(step),
            ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: FilledButton(onPressed: () => context.go('/'), child: const Text('Back to home')),
          ),
        ],
      ),
    );
  }
}
