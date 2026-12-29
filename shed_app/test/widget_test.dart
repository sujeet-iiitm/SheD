import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shed_app/data/models.dart';
import 'package:shed_app/features/auth/session.dart';
import 'package:shed_app/features/cart/cart_controller.dart';
import 'package:shed_app/main.dart';

void main() {
  const variant = Variant('v', '1kg', 1000);
  const first = Product(id: 'a', vendorId: 'shop1', name: 'A', description: '', variants: [variant]);
  const second = Product(id: 'b', vendorId: 'shop2', name: 'B', description: '', variants: [variant]);

  test('cart refuses a second shop until cleared', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final cart = container.read(cartProvider.notifier);

    expect(cart.add(first, variant), isTrue);
    expect(cart.add(second, variant), isFalse);
    expect(container.read(cartProvider).vendorId, 'shop1');

    cart.clear();
    expect(cart.add(second, variant), isTrue);
  });

  testWidgets('login opens customer home and switches between Food and Groceries', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const ShedApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Continue with Google'), findsOneWidget);

    container.read(sessionProvider.notifier).signInDemo(Role.user);
    await tester.pumpAndSettle();

    expect(find.text('Food & Items'), findsOneWidget);
    expect(find.text('Groceries'), findsOneWidget);
    expect(find.text('Sherghati Spice Dhaba'), findsOneWidget);

    await tester.tap(find.text('Groceries'));
    await tester.pumpAndSettle();

    expect(find.text('Gupta Kirana Store'), findsOneWidget);
  });
}
