import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models.dart';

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

  void setUser(AppUser user) => state = user;

  void markPhoneVerified(String verifiedPhone) {
    final current = state;
    if (current == null) return;
    state = current.copyWith(phone: verifiedPhone);
  }

  void signOut() => state = null;
}

final sessionProvider = NotifierProvider<Session, AppUser?>(Session.new);
