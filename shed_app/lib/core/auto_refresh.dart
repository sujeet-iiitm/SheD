import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/config.dart';

/// Shops, menus and dashboards change less often than orders.
const shopRefresh = Duration(seconds: 30);

/// Reloads the calling provider every few seconds while a screen is showing it,
/// so new orders and status changes appear without pulling to refresh.
/// Call it before the first `await`, so it keeps trying after an error.
void autoRefresh(Ref ref, {Duration every = const Duration(seconds: 15)}) {
  if (AppConfig.demoMode) return;
  final timer = Timer(every, ref.invalidateSelf);
  ref.onDispose(timer.cancel);
}
