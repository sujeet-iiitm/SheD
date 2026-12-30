import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shed_app/data/models.dart';
import 'package:shed_app/features/auth/session.dart';
import 'package:shed_app/main.dart';

void main() {
  Future<ProviderContainer> open(WidgetTester tester, Role role) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(480, 1400);
    addTearDown(tester.view.reset);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const ShedApp()),
    );
    container.read(sessionProvider.notifier).signInDemo(role);
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets('a closed shop can be opened and browsed, but not ordered from', (tester) async {
    await open(tester, Role.user);
    await tester.tap(find.text('Groceries'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Closed').first);
    await tester.pumpAndSettle();

    expect(find.textContaining('This shop is closed right now'), findsOneWidget);
    final add = find.widgetWithText(OutlinedButton, 'Add');
    expect(add, findsWidgets);
    expect(tester.widget<OutlinedButton>(add.first).onPressed, isNull);
  });

  testWidgets('a new item needs a price, and customers can then see it', (tester) async {
    final container = await open(tester, Role.vendor);
    await tester.tap(find.text('Menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add item'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Item name'), 'Rasagulla');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a price'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextFormField, 'Price (₹)'), '15');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a price'), findsNothing);

    container.read(sessionProvider.notifier).signInDemo(Role.user);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sherghati Spice Dhaba'));
    await tester.pumpAndSettle();
    expect(find.text('Rasagulla'), findsOneWidget);
    expect(find.text('Regular · ₹15'), findsOneWidget);
  });
}
