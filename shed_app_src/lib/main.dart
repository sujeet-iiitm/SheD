import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/router.dart';

void main() => runApp(const ProviderScope(child: ShedApp()));

class ShedApp extends ConsumerWidget {
  const ShedApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'SheD',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: const Color(0xFFE8590C)),
      routerConfig: ref.watch(routerProvider),
      // keeps a phone-sized layout when viewed in a desktop browser
      builder: (context, child) => ColoredBox(
        color: Colors.black12,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: child,
          ),
        ),
      ),
    );
  }
}
