import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/router.dart';
import 'app/theme.dart';
import 'core/widgets/phone_frame.dart';
import 'data/models.dart';
import 'data/push_service.dart';
import 'features/auth/session.dart';
import 'features/intro/intro_seen.dart';
import 'features/orders/order_providers.dart';
import 'features/rider/rider_providers.dart';
import 'features/vendor/vendor_providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final container = ProviderContainer();
  // Not awaited: the login screen shows progress while this runs.
  container.read(sessionProvider.notifier).restore().then((_) => _listenForPush(container));
  await container.read(introSeenProvider.notifier).load();
  runApp(UncontrolledProviderScope(container: container, child: const ShedApp()));
}

final _messengerKey = GlobalKey<ScaffoldMessengerState>();

/// Runs after restore(), which starts Firebase and signs a returning user in.
void _listenForPush(ProviderContainer container) {
  void refreshOrders() {
    container.invalidate(ordersProvider);
    container.invalidate(orderDetailProvider);
    container.invalidate(vendorOrdersProvider);
    container.invalidate(riderOrdersProvider);
  }

  container.read(pushServiceProvider).listen(
    onForeground: (message) {
      refreshOrders();
      final n = message.notification;
      if (n == null) return;
      _messengerKey.currentState?.showSnackBar(
        SnackBar(content: Text('${n.title}\n${n.body}'), duration: const Duration(seconds: 6)),
      );
    },
    onTap: (message) {
      refreshOrders();
      final orderId = message.data['orderId'];
      // Staff see their orders on their dashboard, which is already open.
      if (orderId is String && container.read(sessionProvider)?.role == Role.user) {
        container.read(routerProvider).push('/orders/$orderId');
      }
    },
  );
}

class ShedApp extends ConsumerWidget {
  const ShedApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'SheD · Sherghati Delivery',
      scaffoldMessengerKey: _messengerKey,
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
