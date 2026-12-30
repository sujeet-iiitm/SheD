import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/config.dart';
import 'api_client.dart';
import 'repository.dart';

/// Connects this device to the signed-in account, so the server can notify it about orders.
/// Notifications are an extra: a failure here is logged and never stops the user.
class PushService {
  PushService(this._api);

  static const _signOutWait = Duration(seconds: 4);

  final ApiClient _api;
  StreamSubscription<String>? _registrations;
  String? _deviceId;

  bool get _supported =>
      FirebaseConfig.isConfigured && (!kIsWeb || FirebaseConfig.webVapidKey != '');

  /// Call after sign-in. With [ask] false, does nothing unless permission was given earlier.
  Future<void> register({required bool ask}) => _quietly('register', () async {
        final messaging = FirebaseMessaging.instance;
        if (!await messaging.isSupported()) return;
        var status = (await messaging.getNotificationSettings()).authorizationStatus;
        if (status != AuthorizationStatus.authorized && ask) {
          status = (await messaging.requestPermission()).authorizationStatus;
        }
        if (status != AuthorizationStatus.authorized) return;
        // Must be listening first: every register() call reports the device ID here.
        _registrations ??= messaging.onRegistered.listen(_save);
        await messaging.register(vapidKey: kIsWeb ? FirebaseConfig.webVapidKey : null);
      });

  Future<void> _save(String deviceId) => _quietly('save', () async {
        _deviceId = deviceId;
        await _api.post('/v1/devices', data: {
          'token': deviceId,
          'platform': kIsWeb ? 'WEB' : 'ANDROID',
        });
      });

  /// Call before signing out, while the server still accepts this user's requests.
  Future<void> unregister() async {
    final deviceId = _deviceId;
    if (deviceId == null) return;
    _deviceId = null;
    await _registrations?.cancel();
    _registrations = null;
    await _quietly('remove', () => _api.post('/v1/devices/remove', data: {'token': deviceId}).timeout(_signOutWait));
    // Also stops alerts for the old account if the server could not be reached.
    await _quietly('unregister', () => FirebaseMessaging.instance.unregister().timeout(_signOutWait));
  }

  /// [onForeground] runs when a message arrives while the app is open (Android only; browsers
  /// always show the notification). [onTap] runs when the user opens the app from one.
  Future<void> listen({
    required void Function(RemoteMessage) onForeground,
    required void Function(RemoteMessage) onTap,
  }) =>
      _quietly('listen', () async {
        FirebaseMessaging.onMessage.listen(onForeground);
        FirebaseMessaging.onMessageOpenedApp.listen(onTap);
        final first = await FirebaseMessaging.instance.getInitialMessage();
        if (first != null) onTap(first);
      });

  Future<void> _quietly(String what, Future<void> Function() action) async {
    if (!_supported) return;
    try {
      await action();
    } catch (e) {
      debugPrint('Push $what failed: $e');
    }
  }
}

final pushServiceProvider = Provider<PushService>((ref) => PushService(ref.watch(apiClientProvider)));
