import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models.dart';
import '../../data/repository.dart';
import '../auth/session.dart';

final settingsProvider = FutureProvider<PlatformSettings>((ref) {
  return ref.watch(repositoryProvider).settings();
});

class AddressesController extends AsyncNotifier<List<Address>> {
  @override
  Future<List<Address>> build() {
    ref.watch(currentUserIdProvider);
    return ref.watch(repositoryProvider).addresses();
  }

  Future<Address> add({
    required String label,
    required double lat,
    required double lng,
    required String landmark,
  }) async {
    final created = await ref.read(repositoryProvider).addAddress(
          label: label,
          lat: lat,
          lng: lng,
          landmark: landmark,
        );
    final updated = await ref.read(repositoryProvider).addresses();
    state = AsyncData(updated);
    ref.read(selectedAddressProvider.notifier).select(created);
    return created;
  }

  Future<void> delete(String id) async {
    await ref.read(repositoryProvider).deleteAddress(id);
    final updated = await ref.read(repositoryProvider).addresses();
    state = AsyncData(updated);
    final selected = ref.read(selectedAddressProvider);
    if (selected?.id == id) {
      ref.read(selectedAddressProvider.notifier).select(updated.firstOrNull);
    }
  }
}

final addressesProvider = AsyncNotifierProvider<AddressesController, List<Address>>(
  AddressesController.new,
);

class SelectedAddress extends Notifier<Address?> {
  @override
  Address? build() {
    ref.watch(currentUserIdProvider);
    return null;
  }

  void select(Address? address) => state = address;
}

final selectedAddressProvider = NotifierProvider<SelectedAddress, Address?>(
  SelectedAddress.new,
);

/// Returns the explicitly selected address, or falls back to the first saved address.
final activeAddressProvider = Provider<Address?>((ref) {
  final selected = ref.watch(selectedAddressProvider);
  if (selected != null) return selected;
  return ref.watch(addressesProvider).value?.firstOrNull;
});

