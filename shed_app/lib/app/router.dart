import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/models.dart';
import '../features/addresses/addresses_screen.dart';
import '../features/admin/admin_dashboard_screen.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/phone_otp_screen.dart';
import '../features/auth/session.dart';
import '../features/cart/cart_screen.dart';
import '../features/checkout/checkout_screen.dart';
import '../features/checkout/order_placed_screen.dart';
import '../features/home/home_screen.dart';
import '../features/intro/intro_screen.dart';
import '../features/intro/intro_seen.dart';
import '../features/menu/menu_screen.dart';
import '../features/orders/order_detail_screen.dart';
import '../features/orders/orders_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/rider/rider_dashboard_screen.dart';
import '../features/vendor/vendor_dashboard_screen.dart';

String homeFor(Role role) => switch (role) {
      Role.user => '/',
      Role.vendor => '/vendor',
      Role.rider => '/rider',
      Role.admin => '/admin',
    };

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<AppUser?>(ref.read(sessionProvider));
  ref.listen(sessionProvider, (_, next) => refresh.value = next);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    refreshListenable: refresh,
    redirect: (context, state) {
      final user = ref.read(sessionProvider);
      final at = state.matchedLocation;
      if (user == null) {
        final start = ref.read(introSeenProvider) ? '/login' : '/welcome';
        return at == start ? null : start;
      }
      if (at == '/login' || at == '/welcome') return homeFor(user.role);
      // Staff stay on their own dashboard.
      if (user.role != Role.user && at != homeFor(user.role)) return homeFor(user.role);
      if (user.role == Role.user && ['/vendor', '/rider', '/admin'].contains(at)) {
        return '/';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/welcome', builder: (_, _) => const IntroScreen()),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(
        path: '/verify-phone',
        builder: (_, state) => PhoneOtpScreen(
          nextRoute: state.uri.queryParameters['next'],
        ),
      ),
      GoRoute(path: '/', builder: (_, _) => const HomeScreen()),
      GoRoute(
        path: '/shop/:id',
        builder: (_, state) => MenuScreen(vendorId: state.pathParameters['id']!),
      ),
      GoRoute(path: '/cart', builder: (_, _) => const CartScreen()),
      GoRoute(path: '/checkout', builder: (_, _) => const CheckoutScreen()),
      GoRoute(path: '/placed', builder: (_, _) => const OrderPlacedScreen()),
      GoRoute(path: '/orders', builder: (_, _) => const OrdersScreen()),
      GoRoute(
        path: '/orders/:id',
        builder: (_, state) => OrderDetailScreen(orderId: state.pathParameters['id']!),
      ),
      GoRoute(path: '/addresses', builder: (_, _) => const AddressesScreen()),
      GoRoute(path: '/profile', builder: (_, _) => const ProfileScreen()),
      GoRoute(path: '/vendor', builder: (_, _) => const VendorDashboardScreen()),
      GoRoute(path: '/rider', builder: (_, _) => const RiderDashboardScreen()),
      GoRoute(path: '/admin', builder: (_, _) => const AdminDashboardScreen()),
    ],
  );
});
