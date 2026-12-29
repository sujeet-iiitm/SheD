import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/models.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/session.dart';
import '../features/cart/cart_screen.dart';
import '../features/checkout/checkout_screen.dart';
import '../features/checkout/order_placed_screen.dart';
import '../features/home/home_screen.dart';
import '../features/menu/menu_screen.dart';
import '../features/staff/staff_screen.dart';

String homeFor(Role role) => switch (role) {
      Role.user => '/',
      Role.vendor => '/vendor',
      Role.rider => '/rider',
      Role.admin => '/admin',
    };

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<Role?>(ref.read(sessionProvider));
  ref.listen(sessionProvider, (_, next) => refresh.value = next);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    refreshListenable: refresh,
    redirect: (context, state) {
      final role = ref.read(sessionProvider);
      final at = state.matchedLocation;
      if (role == null) return at == '/login' ? null : '/login';
      if (at == '/login') return homeFor(role);
      // staff stay on their own dashboard
      if (role != Role.user && at != homeFor(role)) return homeFor(role);
      if (role == Role.user && ['/vendor', '/rider', '/admin'].contains(at)) {
        return '/';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/', builder: (_, _) => const HomeScreen()),
      GoRoute(
        path: '/shop/:id',
        builder: (_, state) => MenuScreen(vendorId: state.pathParameters['id']!),
      ),
      GoRoute(path: '/cart', builder: (_, _) => const CartScreen()),
      GoRoute(path: '/checkout', builder: (_, _) => const CheckoutScreen()),
      GoRoute(path: '/placed', builder: (_, _) => const OrderPlacedScreen()),
      GoRoute(path: '/vendor', builder: (_, _) => const StaffScreen(Role.vendor)),
      GoRoute(path: '/rider', builder: (_, _) => const StaffScreen(Role.rider)),
      GoRoute(path: '/admin', builder: (_, _) => const StaffScreen(Role.admin)),
    ],
  );
});
