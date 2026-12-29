import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shed_app/data/models.dart';
import 'package:shed_app/features/cart/cart_controller.dart';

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
}
