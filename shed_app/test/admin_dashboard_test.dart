import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shed_app/data/demo_repository.dart';
import 'package:shed_app/data/models.dart';
import 'package:shed_app/features/auth/session.dart';
import 'package:shed_app/main.dart';

void main() {
  test('admin guards block non-admin roles and invalid inputs', () async {
    final repo = DemoRepository();

    for (final role in [Role.user, Role.vendor, Role.rider]) {
      await expectLater(
        () => repo.adminOverview(callerRole: role),
        throwsA(isA<RepositoryException>()),
      );
      await expectLater(
        () => repo.adminOrders(callerRole: role),
        throwsA(isA<RepositoryException>()),
      );
    }

    // Full 12-digit Aadhaar rejected
    await expectLater(
      () => repo.adminCreateRider(
        callerRole: Role.admin,
        actorId: 'demo-admin',
        name: 'Test Rider',
        email: 'rider@test.invalid',
        contactPhone: '9876543211',
        vehicleNumber: 'BR02XY9999',
        dlNumber: 'BR02-2024-0001',
        aadhaarLast4: '123456789012',
      ),
      throwsA(isA<RepositoryException>()),
    );

    // Commission > 100% rejected
    await expectLater(
      () => repo.adminCreateVendor(
        callerRole: Role.admin,
        actorId: 'demo-admin',
        type: VendorType.food,
        name: 'Bad Shop',
        ownerEmail: 'bad@shop.test',
        contactPhone: '9876543212',
        address: 'Main Road',
        prepTimeMins: 15,
        commissionBps: 15000,
      ),
      throwsA(isA<RepositoryException>()),
    );

    // Unverified rider cannot be assigned
    await expectLater(
      () => repo.adminAssignRider(
        callerRole: Role.admin,
        actorId: 'demo-admin',
        orderId: 'ord-1003',
        riderId: 'r2',
      ),
      throwsA(isA<RepositoryException>()),
    );
  });

  test('admin overview computes profit, payouts, refunds, and audit logs accurately', () async {
    final repo = DemoRepository();
    final overview = await repo.adminOverview(callerRole: Role.admin);

    // Delivered orders in seed:
    // ord-1001 (f1, 12%): items 18000 -> comm 2160, del 1500, cod 0, total 19500
    // ord-1005 (g1, 8%):  items 16000 -> comm 1280, del 1500, cod 500, total 18000
    // ord-1006 (f2, 12.5%): items 31000 -> comm 3875, del 1500, cod 0, total 32500
    expect(overview.deliveredOrders, 3);
    expect(overview.itemGmvPaise, 65000);
    expect(overview.commissionProfitPaise, 7315);
    expect(overview.deliveryFeesPaise, 4500);
    expect(overview.codFeesPaise, 500);
    expect(overview.totalPlatformRevenuePaise, 12315);
    expect(overview.customerCancelledOrders, 1);
    expect(overview.pendingRefundOrders, 1);

    // Vendor-filtered order history
    final f2Orders = await repo.adminOrders(callerRole: Role.admin, vendorId: 'f2');
    expect(f2Orders.every((o) => o.vendorId == 'f2'), isTrue);
    expect(f2Orders.length, 3); // ord-1004, ord-1006, ord-1007

    // Mark refund processed
    final refunded = await repo.adminMarkRefunded(
      callerRole: Role.admin,
      actorId: 'demo-admin',
      orderId: 'ord-1007',
    );
    expect(refunded.paymentStatus, PaymentStatus.refunded);

    // Verify pending rider then assign to pending order
    await repo.adminVerifyRider(
      callerRole: Role.admin,
      actorId: 'demo-admin',
      riderId: 'r2',
    );
    final assigned = await repo.adminAssignRider(
      callerRole: Role.admin,
      actorId: 'demo-admin',
      orderId: 'ord-1003',
      riderId: 'r2',
    );
    expect(assigned.riderId, 'r2');

    // Audit log recorded all admin actions
    final logs = await repo.adminAuditLogs(callerRole: Role.admin);
    expect(logs.first.action, 'ASSIGN_RIDER');
    expect(logs.any((l) => l.action == 'MARK_REFUNDED'), isTrue);
    expect(logs.any((l) => l.action == 'VERIFY_RIDER'), isTrue);
  });

  testWidgets('admin can block COD for a customer and block a rider', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const ShedApp()),
    );
    container.read(sessionProvider.notifier).signInDemo(Role.admin);
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Customers'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Block COD'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(find.text('No COD'), findsOneWidget);
    expect(find.text('Allow COD'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Riders'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Block').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(find.text('Blocked'), findsOneWidget);
    expect(find.text('Unblock'), findsOneWidget);
  });

  testWidgets('admin dashboard displays profit metrics and navigates across all 5 tabs', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const ShedApp(),
      ),
    );
    container.read(sessionProvider.notifier).signInDemo(Role.admin);
    await tester.pumpAndSettle();

    expect(find.text('SheD Admin'), findsOneWidget);
    expect(find.text('Platform Profit'), findsOneWidget);
    expect(find.text('₹73.15'), findsOneWidget);

    await tester.tap(find.text('Orders'));
    await tester.pumpAndSettle();
    expect(find.text('Filter by shop / restaurant'), findsOneWidget);

    await tester.tap(find.text('Shops'));
    await tester.pumpAndSettle();
    expect(find.text('Add shop'), findsOneWidget);
    expect(find.text('Order history'), findsWidgets);

    await tester.tap(find.text('Riders'));
    await tester.pumpAndSettle();
    expect(find.text('Add rider'), findsOneWidget);
    expect(find.text('Verify rider'), findsOneWidget);

    await tester.tap(find.text('Finance'));
    await tester.pumpAndSettle();
    expect(find.text('Platform Settings'), findsOneWidget);
    expect(find.text('Vendor Payout History'), findsOneWidget);
    expect(find.text('Recent Audit Log'), findsOneWidget);
  });

  testWidgets('adding a shop requires its location on the map', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const ShedApp()),
    );
    container.read(sessionProvider.notifier).signInDemo(Role.admin);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Shops'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add shop'));
    await tester.pumpAndSettle();

    Future<void> fill(String label, String value) =>
        tester.enterText(find.widgetWithText(TextFormField, label), value);
    await fill('Shop name', 'New Dhaba');
    await fill('Owner Google email', 'owner@test.invalid');
    await fill('Contact phone', '9876543210');
    await fill('Address', 'Station Road');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    expect(find.textContaining('mark where the shop is'), findsOneWidget);

    await tester.ensureVisible(find.byType(FlutterMap));
    await tester.tap(find.byType(FlutterMap));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    expect(find.text('Add vendor / restaurant'), findsNothing);
  });
}
