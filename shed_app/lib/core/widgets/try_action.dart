import 'package:material_ui/material_ui.dart';

import '../../data/models.dart';

/// Runs a one-tap action, such as a switch, and tells the user if the server refuses it.
Future<void> tryAction(BuildContext context, Future<void> Function() action) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await action();
  } on RepositoryException catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(e.message)));
  }
}
