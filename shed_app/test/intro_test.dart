import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:shed_app/data/models.dart';
import 'package:shed_app/features/auth/session.dart';
import 'package:shed_app/features/intro/intro_seen.dart';
import 'package:shed_app/main.dart';

void main() {
  setUp(() => SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty());

  Future<ProviderContainer> launch(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await container.read(introSeenProvider.notifier).load();
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const ShedApp()),
    );
    await tester.pumpAndSettle();
    return container;
  }

  final login = find.text('Continue with Google');

  testWidgets('Next leads through three pages to login, on the first launch only', (tester) async {
    await launch(tester);
    expect(login, findsNothing);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
    expect(login, findsOneWidget);

    await launch(tester);
    expect(login, findsOneWidget);
  });

  testWidgets('pages can be swiped, and Android back returns to the previous one', (tester) async {
    await launch(tester);
    for (var i = 0; i < 2; i++) {
      await tester.fling(find.byType(PageView), const Offset(-400, 0), 1500);
      await tester.pumpAndSettle();
    }
    expect(find.text('Get started'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Next'), findsOneWidget);
    expect(login, findsNothing);
  });

  testWidgets('Skip goes straight to login', (tester) async {
    await launch(tester);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(login, findsOneWidget);
  });

  testWidgets('a returning signed-in user never sees it again', (tester) async {
    final container = await launch(tester);
    container.read(sessionProvider.notifier).signInDemo(Role.user);
    await tester.pumpAndSettle();
    expect(find.text('Food & Items'), findsOneWidget);
    await launch(tester);
    expect(login, findsOneWidget);
  });

  testWidgets('fits a small phone with large text', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await launch(tester);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
