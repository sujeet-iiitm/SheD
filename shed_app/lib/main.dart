import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/router.dart';
import 'app/theme.dart';
import 'core/widgets/phone_frame.dart';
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
      builder: (context, child) {
        // Development in a browser: preview inside a phone.
        if (kIsWeb && !kReleaseMode) return PhoneFrame(child: child!);
        // Keeps a phone-sized layout when viewed in a desktop browser.
        return ColoredBox(
          color: const Color(0xFFE9ECEF),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: ClipRect(child: child),
            ),
          ),
        );
      },
    );
  }
}
