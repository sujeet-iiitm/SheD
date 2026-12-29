import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/config.dart';
import '../../app/theme.dart';
import '../../core/validators.dart';
import '../../core/widgets/status_badge.dart';
import '../../data/models.dart';
import 'address_providers.dart';
import 'map_pin_picker.dart';

class AddressesScreen extends ConsumerWidget {
  const AddressesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final addressesAsync = ref.watch(addressesProvider);
    final active = ref.watch(activeAddressProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Saved addresses')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openAddAddressSheet(context, ref),
        icon: const Icon(Icons.add_location_alt_outlined),
        label: const Text('Add address'),
      ),
      body: addressesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => EmptyStateView(
          icon: Icons.error_outline,
          title: 'Could not load addresses',
          subtitle: '$e',
          actionLabel: 'Retry',
          onAction: () => ref.invalidate(addressesProvider),
        ),
        data: (list) {
          if (list.isEmpty) {
            return EmptyStateView(
              icon: Icons.location_off_outlined,
              title: 'No saved addresses yet',
              subtitle: 'Pin your delivery spot in Sherghati once for faster checkout.',
              actionLabel: 'Add address',
              onAction: () => _openAddAddressSheet(context, ref),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            itemCount: list.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final address = list[index];
              final isSelected = active?.id == address.id;
              return Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  leading: CircleAvatar(
                    backgroundColor: isSelected
                        ? Theme.of(context).colorScheme.primaryContainer
                        : const Color(0xFFF1F3F5),
                    child: Icon(
                      address.label.toLowerCase() == 'home'
                          ? Icons.home_outlined
                          : Icons.location_on_outlined,
                      color: isSelected
                          ? Theme.of(context).colorScheme.primary
                          : ShedTheme.mutedText,
                    ),
                  ),
                  title: Row(
                    children: [
                      Text(address.label, style: const TextStyle(fontWeight: FontWeight.w700)),
                      if (isSelected) ...[
                        const SizedBox(width: 8),
                        const StatusBadge(
                          label: 'Selected',
                          color: ShedTheme.vegGreen,
                        ),
                      ],
                    ],
                  ),
                  subtitle: Text(address.landmark),
                  onTap: () {
                    ref.read(selectedAddressProvider.notifier).select(address);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Delivering to ${address.label}')),
                    );
                  },
                  trailing: IconButton(
                    tooltip: 'Delete address',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () async {
                      final confirm = await showDialog<bool>(
                        context: context,
                        builder: (dialog) => AlertDialog(
                          title: const Text('Remove address?'),
                          content: Text('Delete "${address.label}" from saved addresses?'),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(dialog, false),
                              child: const Text('Cancel'),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.pop(dialog, true),
                              child: const Text('Delete'),
                            ),
                          ],
                        ),
                      );
                      if (confirm == true) {
                        await ref.read(addressesProvider.notifier).delete(address.id);
                      }
                    },
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _openAddAddressSheet(BuildContext context, WidgetRef ref) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const _AddAddressSheet(),
    );
  }
}

class _AddAddressSheet extends ConsumerStatefulWidget {
  const _AddAddressSheet();

  @override
  ConsumerState<_AddAddressSheet> createState() => _AddAddressSheetState();
}

class _AddAddressSheetState extends ConsumerState<_AddAddressSheet> {
  final _form = GlobalKey<FormState>();
  final _labelController = TextEditingController(text: 'Home');
  final _landmarkController = TextEditingController();
  double _lat = AppConfig.defaultCenterLat;
  double _lng = AppConfig.defaultCenterLng;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _labelController.dispose();
    _landmarkController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(addressesProvider.notifier).add(
            label: _labelController.text.trim(),
            lat: _lat,
            lng: _lng,
            landmark: _landmarkController.text.trim(),
          );
      if (mounted) Navigator.pop(context);
    } on RepositoryException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not save address. Please try again.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settingsAsync = ref.watch(settingsProvider);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        16 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Add delivery address',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              settingsAsync.when(
                loading: () => const SizedBox(height: 220, child: Center(child: CircularProgressIndicator())),
                error: (e, _) => Text('Could not load map settings: $e'),
                data: (settings) => MapPinPicker(
                  settings: settings,
                  pinLat: _lat,
                  pinLng: _lng,
                  height: 210,
                  onChanged: (lat, lng) => setState(() {
                    _lat = lat;
                    _lng = lng;
                    _error = null;
                  }),
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _labelController,
                maxLength: 40,
                decoration: const InputDecoration(
                  labelText: 'Label',
                  hintText: 'Home, Work, Shop...',
                  counterText: '',
                ),
                validator: Validators.validateAddressLabel,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _landmarkController,
                maxLength: 120,
                decoration: const InputDecoration(
                  labelText: 'Landmark (required)',
                  hintText: 'Near Govt. Hospital, NH19 Chowk',
                ),
                validator: Validators.validateLandmark,
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Save address'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

