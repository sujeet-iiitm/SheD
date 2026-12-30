import 'package:flutter_test/flutter_test.dart';
import 'package:shed_app/data/demo_repository.dart';
import 'package:shed_app/data/models.dart';

void main() {
  test('OTP enforces cooldown and locks after 5 invalid attempts', () async {
    final repo = DemoRepository();
    await repo.sendPhoneOtp('9876543210');

    expect(
      () => repo.sendPhoneOtp('9876543210'),
      throwsA(isA<RepositoryException>()),
    );

    for (var i = 0; i < 5; i++) {
      await expectLater(
        () => repo.verifyPhoneOtp('9876543210', '000000'),
        throwsA(isA<RepositoryException>()),
      );
    }

    await expectLater(
      () => repo.verifyPhoneOtp('9876543210', '123456'),
      throwsA(isA<RepositoryException>()),
    );
  });

  test('quote rejects drop pins outside the 6 km town radius', () async {
    final repo = DemoRepository();
    await expectLater(
      () => repo.quote(
        'f1',
        const {'v2': 1},
        PaymentMethod.upi,
        dropLat: 24.80,
        dropLng: 84.99,
      ),
      throwsA(isA<RepositoryException>()),
    );
  });

  test('placeOrder is idempotent and cancelOrder updates status', () async {
    final repo = DemoRepository();
    final first = await repo.placeOrder(
      vendorId: 'f1',
      qtyByVariant: const {'v2': 1},
      paymentMethod: PaymentMethod.upi,
      dropLat: 24.5608,
      dropLng: 84.7968,
      landmark: 'Near NH19 Chowk',
      customerPhone: '9876543210',
      idempotencyKey: 'idem-key-123',
    );
    final duplicate = await repo.placeOrder(
      vendorId: 'f1',
      qtyByVariant: const {'v2': 1},
      paymentMethod: PaymentMethod.upi,
      dropLat: 24.5608,
      dropLng: 84.7968,
      landmark: 'Near NH19 Chowk',
      customerPhone: '9876543210',
      idempotencyKey: 'idem-key-123',
    );

    expect(duplicate.id, first.id);
    // Placing an order must not reset the sample data or list any order twice.
    final ids = (await repo.orders()).map((o) => o.id).toList();
    expect(ids.toSet().length, ids.length);
    expect(first.paymentStatus, PaymentStatus.paid);
    expect(first.deliveryOtp.length, 4);

    final cancelled = await repo.cancelOrder(first.id, reason: 'Ordered wrong item');
    expect(cancelled.status, OrderStatus.cancelled);
    expect(cancelled.paymentStatus, PaymentStatus.refundPending);
  });

  test('addresses reject out-of-zone pins', () async {
    final repo = DemoRepository();
    await expectLater(
      () => repo.addAddress(
        label: 'Far',
        lat: 24.90,
        lng: 85.10,
        landmark: 'Outside Sherghati town',
      ),
      throwsA(isA<RepositoryException>()),
    );
  });
}

