import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/router.dart';
import 'app/theme.dart';
import 'features/auth/session.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final container = ProviderContainer();
  // Not awaited: the login screen shows progress while this runs.
  container.read(sessionProvider.notifier).restore();
  runApp(UncontrolledProviderScope(container: container, child: const ShedApp()));
}

class ShedApp extends ConsumerWidget {
  const ShedApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'SheD · Sherghati Delivery',
      debugShowCheckedModeBanner: false,
      theme: ShedTheme.light(),
      routerConfig: ref.watch(routerProvider),
      // Keeps a phone-sized layout when viewed in a desktop browser.
      builder: (context, child) => ColoredBox(
        color: const Color(0xFFE9ECEF),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ClipRect(child: child),
          ),
        ),
      ),
    );
  }
}
