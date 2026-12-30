import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shed_app/data/demo_repository.dart';
import 'package:shed_app/data/models.dart';
import 'package:shed_app/features/auth/session.dart';
import 'package:shed_app/main.dart';

void main() {
  test('rider guards enforce ownership, verification, pickup order, and exact OTP', () async {
    final repo = DemoRepository();
    final rider = await repo.riderByUser('demo-rider');
    final unverified = await repo.riderByUser('demo-rider-unverified');

    // Ownership guard blocks cross-rider access
    await expectLater(
      () => repo.riderOrders(rider.id, userId: 'demo-rider-unverified'),
      throwsA(isA<RepositoryException>()),
    );
    await expectLater(
      () => repo.riderPickUpOrder(
        riderId: unverified.id,
        userId: 'demo-rider-unverified',
        orderId: 'ord-1004',
      ),
      throwsA(isA<RepositoryException>()),
    );

    // Unverified rider cannot go online
    await expectLater(
      () => repo.setRiderAvailable(unverified.id, true, userId: 'demo-rider-unverified'),
      throwsA(isA<RepositoryException>()),
    );

    // Cannot deliver before pickup
    await expectLater(
      () => repo.riderDeliverOrder(
        riderId: rider.id,
        userId: 'demo-rider',
        orderId: 'ord-1004',
        otp: '6428',
      ),
      throwsA(isA<RepositoryException>()),
    );

    // Initial COD cash in hand: ₹180 collected - ₹100 deposited = ₹80
    final beforeCash = await repo.riderCashSummary(rider.id, userId: 'demo-rider');
    expect(beforeCash.cashInHandPaise, 8000);

    // Pick up READY -> OUT_FOR_DELIVERY
    final picked = await repo.riderPickUpOrder(
      riderId: rider.id,
      userId: 'demo-rider',
      orderId: 'ord-1004',
    );
    expect(picked.status, OrderStatus.outForDelivery);

    // Wrong OTP blocked
    await expectLater(
      () => repo.riderDeliverOrder(
        riderId: rider.id,
        userId: 'demo-rider',
        orderId: 'ord-1004',
        otp: '0000',
      ),
      throwsA(isA<RepositoryException>()),
    );

    // Valid OTP delivers & records COD collection (+₹270 -> ₹350 cash in hand)
    final delivered = await repo.riderDeliverOrder(
      riderId: rider.id,
      userId: 'demo-rider',
      orderId: 'ord-1004',
      otp: '6428',
    );
    expect(delivered.status, OrderStatus.delivered);
    expect(delivered.paymentStatus, PaymentStatus.paid);
    expect(delivered.cashCollectedAt, isNotNull);

    final afterCash = await repo.riderCashSummary(rider.id, userId: 'demo-rider');
    expect(afterCash.cashInHandPaise, 35000);
  });

  testWidgets('rider can report a failed delivery, and no cash is recorded', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const ShedApp()),
    );
    container.read(sessionProvider.notifier).signInDemo(Role.rider);
    await tester.pumpAndSettle();
    expect(find.text('Could not deliver'), findsNothing);

    await tester.ensureVisible(find.text('Mark picked up'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark picked up'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Could not deliver'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Could not deliver'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Customer could not be reached'));
    await tester.pumpAndSettle();
    expect(find.text('No active deliveries'), findsOneWidget);

    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Delivery failed: customer could not be reached'), findsOneWidget);
    await tester.tap(find.text('Cash'));
    await tester.pumpAndSettle();
    expect(find.text('₹80'), findsOneWidget);
  });

  testWidgets('rider dashboard picks up order, validates OTP, and hides customer OTP', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const ShedApp(),
      ),
    );
    container.read(sessionProvider.notifier).signInDemo(Role.rider);
    await tester.pumpAndSettle();

    expect(find.text('Order #1004'), findsOneWidget);
    // Customer's delivery OTP must NEVER appear on the rider screen.
    expect(find.textContaining('6428'), findsNothing);

    final pickUpBtn = find.text('Mark picked up');
    await tester.ensureVisible(pickUpBtn);
    await tester.pumpAndSettle();
    await tester.tap(pickUpBtn);
    await tester.pumpAndSettle();
    // Let the floating pickup confirmation SnackBar dismiss before tapping below it.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    final deliverBtn = find.text('Complete delivery (OTP)');
    await tester.ensureVisible(deliverBtn);
    await tester.pumpAndSettle();
    await tester.tap(deliverBtn);
    await tester.pumpAndSettle();

    // Enter wrong OTP first
    await tester.enterText(find.byType(TextFormField), '1111');
    await tester.tap(find.text('Confirm delivered'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Incorrect delivery OTP'), findsOneWidget);

    // Enter correct OTP
    await tester.enterText(find.byType(TextFormField), '6428');
    await tester.tap(find.text('Confirm delivered'));
    await tester.pumpAndSettle();

    expect(find.text('No active deliveries'), findsOneWidget);

    // Switch to Cash tab and verify updated cash-in-hand & masked Aadhaar
    await tester.tap(find.text('Cash'));
    await tester.pumpAndSettle();
    expect(find.text('₹350'), findsOneWidget);
    expect(find.text('XXXX-XXXX-4321'), findsOneWidget);
  });
}

