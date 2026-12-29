import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Kept for backward compatibility; new orders navigate straight to /orders/:id.
class OrderPlacedScreen extends StatelessWidget {
  const OrderPlacedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Order placed'), automaticallyImplyLeading: false),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.check_circle, size: 64, color: Color(0xFF1B8A3D)),
              const SizedBox(height: 16),
              const Text(
                'Your order has been placed!',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () => context.go('/orders'),
                child: const Text('Track my orders'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
