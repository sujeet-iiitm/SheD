import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../auth/session.dart';

/// Whether the introduction has been shown on this device. It appears only until then.
class IntroSeen extends Notifier<bool> {
  static const _key = 'intro_seen';

  @override
  bool build() {
    // Someone who is already signed in knows the app.
    ref.listen(sessionProvider, (_, user) {
      if (user != null) finish();
    });
    return true; // until load() has looked
  }

  /// Called once, before the first screen is drawn.
  Future<void> load() async {
    try {
      state = await SharedPreferencesAsync().getBool(_key) ?? false;
    } catch (e) {
      debugPrint('Intro state could not be read: $e'); // skip the intro rather than block the app
    }
  }

  Future<void> finish() async {
    if (state) return;
    state = true;
    try {
      await SharedPreferencesAsync().setBool(_key, true);
    } catch (e) {
      debugPrint('Intro state could not be saved: $e');
    }
  }
}

final introSeenProvider = NotifierProvider<IntroSeen, bool>(IntroSeen.new);
