import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/api_mappers.dart';
import '../../data/auth_service.dart';
import '../../data/models.dart';
import '../../data/push_service.dart';
import '../../data/repository.dart';

/// Holds the signed-in user profile and role.
/// In production this comes strictly from the backend after verifying the Firebase ID token.
class Session extends Notifier<AppUser?> {
  @override
  AppUser? build() => null;

  void signInDemo(Role role, {bool phoneVerified = false}) {
    state = switch (role) {
      Role.user => AppUser(
          id: 'demo-user',
          name: 'Sherghati Customer',
          email: 'customer@shed.demo',
          phone: phoneVerified ? '9876543210' : null,
          role: Role.user,
        ),
      Role.vendor => const AppUser(
          id: 'demo-vendor',
          name: 'Sherghati Spice Dhaba',
          email: 'vendor@shed.demo',
          phone: '9876500001',
          role: Role.vendor,
        ),
      Role.rider => const AppUser(
          id: 'demo-rider',
          name: 'Demo Rider',
          email: 'rider@shed.demo',
          phone: '9876500002',
          role: Role.rider,
        ),
      Role.admin => const AppUser(
          id: 'demo-admin',
          name: 'SheD Admin',
          email: 'admin@shed.demo',
          phone: '9876500003',
          role: Role.admin,
        ),
    };
  }

  /// Opens the Google account picker, then loads the SheD profile and role.
  Future<void> signInWithGoogle() => _run(() async {
        if (await ref.read(authServiceProvider).signInWithGoogle()) await _loadProfile();
      });

  /// Called once at startup so a returning user does not have to sign in again.
  Future<void> restore() => _run(() async {
        if (await ref.read(authServiceProvider).init()) await _loadProfile();
      });

  Future<void> _loadProfile() async {
    try {
      final data = await ref.read(apiClientProvider).post('/v1/auth/session');
      final user = ApiMappers.userFromJson(data as Map<String, dynamic>);
      state = user;
      // Staff need alerts to work, so ask at once. Customers are asked after their first order.
      unawaited(ref.read(pushServiceProvider).register(ask: user.role != Role.user));
    } on RepositoryException catch (e) {
      // Keep the Google session when only the network is down, so the next launch can restore it.
      if (e.code != 'NETWORK' && e.code != 'TIMEOUT') await ref.read(authServiceProvider).signOut();
      rethrow;
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    final status = ref.read(authStatusProvider.notifier);
    status.set(const AuthStatus(busy: true));
    try {
      await action();
      status.set(const AuthStatus());
    } on RepositoryException catch (e) {
      status.set(AuthStatus(error: e.message));
    } catch (e) {
      debugPrint('Sign-in error: $e');
      status.set(const AuthStatus(error: 'Could not sign you in. Please try again.'));
    }
  }

  void markPhoneVerified(String verifiedPhone) {
    final current = state;
    if (current == null) return;
    state = current.copyWith(phone: verifiedPhone);
  }

  Future<void> signOut() async {
    state = null;
    try {
      await ref.read(pushServiceProvider).unregister();
      await ref.read(authServiceProvider).signOut();
    } catch (e) {
      debugPrint('Sign-out error: $e');
    }
  }
}

class AuthStatus {
  const AuthStatus({this.busy = false, this.error});

  final bool busy;
  final String? error;
}

class AuthStatusController extends Notifier<AuthStatus> {
  @override
  AuthStatus build() => const AuthStatus();

  void set(AuthStatus status) => state = status;
}

final authStatusProvider =
    NotifierProvider<AuthStatusController, AuthStatus>(AuthStatusController.new);

/// Watch this in any provider that holds one user's data, so it resets on sign-in and sign-out.
final currentUserIdProvider = Provider<String?>((ref) => ref.watch(sessionProvider)?.id);

final sessionProvider = NotifierProvider<Session, AppUser?>(Session.new);
