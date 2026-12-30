import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shed_app/core/money.dart';
import 'package:shed_app/data/demo_repository.dart';
import 'package:shed_app/data/models.dart';
import 'package:shed_app/data/repository.dart';
import 'package:shed_app/features/auth/session.dart';
import 'package:shed_app/main.dart';

void main() {
  test('parseRupeesToPaise parses exact paise and rejects invalid inputs', () {
    expect(parseRupeesToPaise('120'), 12000);
    expect(parseRupeesToPaise('19.99'), 1999);
    expect(parseRupeesToPaise('45.5'), 4550);
    expect(parseRupeesToPaise('0'), isNull);
    expect(parseRupeesToPaise('-10'), isNull);
    expect(parseRupeesToPaise('12.345'), isNull);
    expect(parseRupeesToPaise('abc'), isNull);
  });

  test('vendor operations enforce ownership, positive price, and state transitions', () async {
    final repo = DemoRepository();
    final shop = await repo.vendorByOwner('demo-vendor');

    // Ownership guard blocks other vendors
    await expectLater(
      () => repo.setVendorOpen(shop.id, false, ownerId: 'demo-vendor-2'),
      throwsA(isA<RepositoryException>()),
    );
    await expectLater(
      () => repo.vendorOrders(shop.id, ownerId: 'demo-vendor-2'),
      throwsA(isA<RepositoryException>()),
    );

    // Price guard blocks zero/negative paise
    await expectLater(
      () => repo.saveVariant(
        vendorId: shop.id,
        ownerId: 'demo-vendor',
        itemId: 'p1',
        label: 'Mini',
        pricePaise: 0,
        inStock: true,
      ),
      throwsA(isA<RepositoryException>()),
    );

    // Grocery vendor forces isVeg = null
    final grocery = await repo.vendorByOwner('demo-vendor-4');
    final savedGrocery = await repo.saveMenuItem(
      vendorId: grocery.id,
      ownerId: 'demo-vendor-4',
      categoryId: 'c7',
      name: 'Poha',
      description: 'Flattened rice',
      isVeg: true,
      inStock: true,
    );
    expect(savedGrocery.isVeg, isNull);

    // Order transition guard: cannot jump PENDING -> READY
    await expectLater(
      () => repo.vendorTransitionOrder(
        vendorId: shop.id,
        ownerId: 'demo-vendor',
        orderId: 'ord-1003',
        nextStatus: OrderStatus.ready,
      ),
      throwsA(isA<RepositoryException>()),
    );

    // Valid transition chain: PENDING -> ACCEPTED -> PREPARING -> READY
    final accepted = await repo.vendorTransitionOrder(
      vendorId: shop.id,
      ownerId: 'demo-vendor',
      orderId: 'ord-1003',
      nextStatus: OrderStatus.accepted,
    );
    expect(accepted.status, OrderStatus.accepted);
    final preparing = await repo.vendorTransitionOrder(
      vendorId: shop.id,
      ownerId: 'demo-vendor',
      orderId: 'ord-1003',
      nextStatus: OrderStatus.preparing,
    );
    expect(preparing.status, OrderStatus.preparing);
    final ready = await repo.vendorTransitionOrder(
      vendorId: shop.id,
      ownerId: 'demo-vendor',
      orderId: 'ord-1003',
      nextStatus: OrderStatus.ready,
    );
    expect(ready.status, OrderStatus.ready);
  });

  testWidgets('vendor dashboard accepts order and switches between tabs', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const ShedApp(),
      ),
    );
    container.read(sessionProvider.notifier).signInDemo(Role.vendor);
    await tester.pumpAndSettle();

    expect(find.text('Sherghati Spice Dhaba'), findsOneWidget);
    expect(find.text('Order #1003'), findsOneWidget);

    await tester.tap(find.text('Accept'));
    await tester.pumpAndSettle();
    expect(find.text('Start preparing'), findsOneWidget);

    await tester.tap(find.text('Menu'));
    await tester.pumpAndSettle();
    expect(find.text('Paneer Butter Masala'), findsOneWidget);

    await tester.tap(find.text('Shop'));
    await tester.pumpAndSettle();
    expect(find.text('Shop is OPEN'), findsOneWidget);
    expect(find.text('12.00%'), findsOneWidget);
  });

  testWidgets('vendor must give a reason to cancel an accepted order', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const ShedApp()),
    );
    container.read(sessionProvider.notifier).signInDemo(Role.vendor);
    await tester.pumpAndSettle();
    if (find.text('Cannot fulfil this order').evaluate().isEmpty) {
      await tester.tap(find.text('Accept').first);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    }
    await tester.ensureVisible(find.text('Cannot fulfil this order').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cannot fulfil this order').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel order'));
    await tester.pumpAndSettle();
    expect(find.text('Reason (required)'), findsOneWidget); // still open
    await tester.enterText(find.byType(TextField), 'Paneer ran out');
    await tester.tap(find.text('Cancel order'));
    await tester.pumpAndSettle();
    expect(find.text('Reason (required)'), findsNothing);
    final orders = await container
        .read(repositoryProvider)
        .vendorOrders('f1', ownerId: 'demo-vendor');
    final cancelled = orders.where((o) => o.cancelReason == 'Paneer ran out');
    expect(cancelled.single.status, OrderStatus.cancelled);
  });
}
