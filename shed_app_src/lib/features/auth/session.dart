import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models.dart';

/// Demo sign-in. Later the role comes from the backend, never from the app.
class Session extends Notifier<Role?> {
  @override
  Role? build() => null;
  void signIn(Role role) => state = role;
  void signOut() => state = null;
}

final sessionProvider = NotifierProvider<Session, Role?>(Session.new);
