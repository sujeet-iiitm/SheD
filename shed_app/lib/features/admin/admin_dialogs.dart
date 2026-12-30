import 'package:material_ui/material_ui.dart';

import '../../core/money.dart';
import '../../core/validators.dart';
import '../../data/models.dart';
import '../addresses/map_pin_picker.dart';

class AddVendorDialog extends StatefulWidget {
  const AddVendorDialog({super.key, required this.settings, required this.onSubmit});

  final PlatformSettings settings;
  final Future<void> Function({
    required VendorType type,
    required String name,
    required String ownerEmail,
    required String contactPhone,
    required String address,
    required double lat,
    required double lng,
    required int prepTimeMins,
    required int commissionBps,
    String? fssaiNo,
    String? tagline,
  }) onSubmit;

  @override
  State<AddVendorDialog> createState() => _AddVendorDialogState();
}

class _AddVendorDialogState extends State<AddVendorDialog> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _prep = TextEditingController(text: '20');
  final _commission = TextEditingController(text: '12');
  final _fssai = TextEditingController();
  VendorType _type = VendorType.food;
  late double _lat = widget.settings.centerLat;
  late double _lng = widget.settings.centerLng;
  bool _pinSet = false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _address.dispose();
    _prep.dispose();
    _commission.dispose();
    _fssai.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (!_pinSet) {
      setState(() => _error = 'Tap the map to mark where the shop is. Delivery fees depend on it.');
      return;
    }
    final prep = int.tryParse(_prep.text.trim()) ?? 20;
    final commPct = double.tryParse(_commission.text.trim()) ?? -1;
    final commBps = (commPct * 100).round();
    if (commBps < 0 || commBps > 10000) {
      setState(() => _error = 'Commission must be between 0% and 100%.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSubmit(
        type: _type,
        name: _name.text.trim(),
        ownerEmail: _email.text.trim().toLowerCase(),
        contactPhone: _phone.text.trim(),
        address: _address.text.trim(),
        lat: _lat,
        lng: _lng,
        prepTimeMins: prep,
        commissionBps: commBps,
        fssaiNo: _fssai.text.trim(),
      );
      if (mounted) Navigator.pop(context, true);
    } on RepositoryException catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add vendor / restaurant'),
      content: SizedBox(
        width: 400, // the map cannot size itself inside a dialog
        child: SingleChildScrollView(
          child: Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SegmentedButton<VendorType>(
                  segments: const [
                    ButtonSegment(value: VendorType.food, label: Text('Food')),
                    ButtonSegment(value: VendorType.grocery, label: Text('Grocery')),
                  ],
                  selected: {_type},
                  onSelectionChanged: (s) => setState(() => _type = s.first),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _name,
                  decoration: const InputDecoration(labelText: 'Shop name'),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Owner Google email'),
                  validator: (v) => (v == null || !v.contains('@')) ? 'Enter a valid email' : null,
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Contact phone', prefixText: '+91 '),
                  validator: Validators.validatePhone,
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _address,
                  decoration: const InputDecoration(labelText: 'Address'),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
                const SizedBox(height: 8),
                MapPinPicker(
                  settings: widget.settings,
                  pinLat: _lat,
                  pinLng: _lng,
                  height: 180,
                  helpText: 'Tap the map to mark the shop',
                  onChanged: (lat, lng) => setState(() {
                    _lat = lat;
                    _lng = lng;
                    _pinSet = true;
                    _error = null;
                  }),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _prep,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Prep (min)'),
                        validator: (v) {
                          final n = int.tryParse((v ?? '').trim());
                          return (n == null || n <= 0 || n > 180) ? '1-180' : null;
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextFormField(
                        controller: _commission,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Commission %'),
                        validator: (v) {
                          final n = double.tryParse((v ?? '').trim());
                          return (n == null || n < 0 || n > 100) ? '0-100' : null;
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _fssai,
                  decoration: const InputDecoration(labelText: 'FSSAI no (optional)'),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: _saving ? null : _submit, child: const Text('Create')),
      ],
    );
  }
}

class EditCommissionDialog extends StatefulWidget {
  const EditCommissionDialog({
    super.key,
    required this.vendor,
    required this.onSubmit,
  });

  final Vendor vendor;
  final Future<void> Function(int commissionBps) onSubmit;

  @override
  State<EditCommissionDialog> createState() => _EditCommissionDialogState();
}

class _EditCommissionDialogState extends State<EditCommissionDialog> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _controller;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: (widget.vendor.commissionBps / 100).toStringAsFixed(2),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final pct = double.parse(_controller.text.trim());
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSubmit((pct * 100).round());
      if (mounted) Navigator.pop(context, true);
    } on RepositoryException catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Commission for ${widget.vendor.name}'),
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _controller,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Commission %', suffixText: '%'),
              validator: (v) {
                final n = double.tryParse((v ?? '').trim());
                return (n == null || n < 0 || n > 100) ? 'Enter 0 to 100' : null;
              },
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: _saving ? null : _submit, child: const Text('Update')),
      ],
    );
  }
}

class AddRiderDialog extends StatefulWidget {
  const AddRiderDialog({super.key, required this.onSubmit});

  final Future<void> Function({
    required String name,
    required String email,
    required String contactPhone,
    required String vehicleNumber,
    required String dlNumber,
    required String aadhaarLast4,
  }) onSubmit;

  @override
  State<AddRiderDialog> createState() => _AddRiderDialogState();
}

class _AddRiderDialogState extends State<AddRiderDialog> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _vehicle = TextEditingController();
  final _dl = TextEditingController();
  final _aadhaarLast4 = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _vehicle.dispose();
    _dl.dispose();
    _aadhaarLast4.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSubmit(
        name: _name.text.trim(),
        email: _email.text.trim().toLowerCase(),
        contactPhone: _phone.text.trim(),
        vehicleNumber: _vehicle.text.trim(),
        dlNumber: _dl.text.trim(),
        aadhaarLast4: _aadhaarLast4.text.trim(),
      );
      if (mounted) Navigator.pop(context, true);
    } on RepositoryException catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add delivery rider'),
      content: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Full name'),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Google email',
                  helperText: 'The rider signs in with this account',
                ),
                validator: (v) => (v == null || !v.contains('@')) ? 'Enter a valid email' : null,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Mobile number', prefixText: '+91 '),
                validator: Validators.validatePhone,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _vehicle,
                decoration: const InputDecoration(labelText: 'Vehicle number', hintText: 'BR02AB1234'),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _dl,
                decoration: const InputDecoration(labelText: 'Driving licence no.'),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _aadhaarLast4,
                keyboardType: TextInputType.number,
                maxLength: 4,
                decoration: const InputDecoration(
                  labelText: 'Aadhaar LAST 4 digits only',
                  hintText: '4321',
                  helperText: 'Never enter full 12-digit Aadhaar',
                ),
                validator: Validators.validateAadhaarLast4,
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: _saving ? null : _submit, child: const Text('Add rider')),
      ],
    );
  }
}

class RecordPayoutDialog extends StatefulWidget {
  const RecordPayoutDialog({
    super.key,
    required this.vendorName,
    required this.suggestedPaise,
    required this.onSubmit,
  });

  final String vendorName;
  final int suggestedPaise;
  final Future<void> Function(int amountPaise, String reference) onSubmit;

  @override
  State<RecordPayoutDialog> createState() => _RecordPayoutDialogState();
}

class _RecordPayoutDialogState extends State<RecordPayoutDialog> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _amount;
  final _reference = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _amount = TextEditingController(
      text: widget.suggestedPaise > 0
          ? (widget.suggestedPaise / 100).toStringAsFixed(widget.suggestedPaise % 100 == 0 ? 0 : 2)
          : '',
    );
  }

  @override
  void dispose() {
    _amount.dispose();
    _reference.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final paise = parseRupeesToPaise(_amount.text);
    if (paise == null) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSubmit(paise, _reference.text.trim());
      if (mounted) Navigator.pop(context, true);
    } on RepositoryException catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Record payout · ${widget.vendorName}'),
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Amount (₹)', prefixText: '₹ '),
              validator: (v) =>
                  parseRupeesToPaise(v ?? '') == null ? 'Enter an amount > ₹0' : null,
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _reference,
              decoration: const InputDecoration(
                labelText: 'UTR / Bank reference',
                hintText: 'UPI-TXN-...',
              ),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: _saving ? null : _submit, child: const Text('Record payout')),
      ],
    );
  }
}

class RecordCashDepositDialog extends StatefulWidget {
  const RecordCashDepositDialog({
    super.key,
    required this.riderName,
    required this.cashInHandPaise,
    required this.onSubmit,
  });

  final String riderName;
  final int cashInHandPaise;
  final Future<void> Function(int amountPaise, String note) onSubmit;

  @override
  State<RecordCashDepositDialog> createState() => _RecordCashDepositDialogState();
}

class _RecordCashDepositDialogState extends State<RecordCashDepositDialog> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _amount;
  final _note = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _amount = TextEditingController(
      text: widget.cashInHandPaise > 0
          ? (widget.cashInHandPaise / 100)
              .toStringAsFixed(widget.cashInHandPaise % 100 == 0 ? 0 : 2)
          : '',
    );
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final paise = parseRupeesToPaise(_amount.text);
    if (paise == null) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSubmit(paise, _note.text.trim());
      if (mounted) Navigator.pop(context, true);
    } on RepositoryException catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Cash deposit · ${widget.riderName}'),
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Deposit amount (₹)', prefixText: '₹ '),
              validator: (v) =>
                  parseRupeesToPaise(v ?? '') == null ? 'Enter an amount > ₹0' : null,
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _note,
              decoration: const InputDecoration(labelText: 'Note (optional)', hintText: 'Evening handover'),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: _saving ? null : _submit, child: const Text('Save deposit')),
      ],
    );
  }
}

class EditSettingsDialog extends StatefulWidget {
  const EditSettingsDialog({
    super.key,
    required this.current,
    required this.onSubmit,
  });

  final PlatformSettings current;
  final Future<void> Function(PlatformSettings next) onSubmit;

  @override
  State<EditSettingsDialog> createState() => _EditSettingsDialogState();
}

class _EditSettingsDialogState extends State<EditSettingsDialog> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _radius;
  late final TextEditingController _roadFactor;
  late final TextEditingController _codBase;
  late final TextEditingController _codPerKm;
  late final TextEditingController _codMax;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final c = widget.current;
    _radius = TextEditingController(text: c.radiusKm.toString());
    _roadFactor = TextEditingController(text: c.roadFactor.toString());
    _codBase = TextEditingController(text: (c.codBasePaise / 100).toStringAsFixed(0));
    _codPerKm = TextEditingController(text: (c.codPerKmPaise / 100).toStringAsFixed(2));
    _codMax = TextEditingController(text: (c.codMaxPaise / 100).toStringAsFixed(0));
  }

  @override
  void dispose() {
    _radius.dispose();
    _roadFactor.dispose();
    _codBase.dispose();
    _codPerKm.dispose();
    _codMax.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final codBasePaise = parseRupeesToPaise(_codBase.text) ?? widget.current.codBasePaise;
    final codPerKmPaise = parseRupeesToPaise(_codPerKm.text) ?? widget.current.codPerKmPaise;
    final codMaxPaise = parseRupeesToPaise(_codMax.text) ?? widget.current.codMaxPaise;
    final next = PlatformSettings(
      centerLat: widget.current.centerLat,
      centerLng: widget.current.centerLng,
      radiusKm: double.parse(_radius.text.trim()),
      roadFactor: double.parse(_roadFactor.text.trim()),
      codBasePaise: codBasePaise,
      codBaseKm: widget.current.codBaseKm,
      codPerKmPaise: codPerKmPaise,
      codMaxPaise: codMaxPaise,
      feeTiers: widget.current.feeTiers,
    );
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSubmit(next);
      if (mounted) Navigator.pop(context, true);
    } on RepositoryException catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit platform settings'),
      content: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _radius,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Delivery radius (km)'),
                validator: (v) {
                  final n = double.tryParse((v ?? '').trim());
                  return (n == null || n <= 0 || n > 30) ? '0.5 to 30 km' : null;
                },
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _roadFactor,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Road factor (default 1.3)'),
                validator: (v) {
                  final n = double.tryParse((v ?? '').trim());
                  return (n == null || n < 1.0 || n > 3.0) ? '1.0 to 3.0' : null;
                },
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _codBase,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'COD base fee (₹)', prefixText: '₹ '),
                validator: (v) => parseRupeesToPaise(v ?? '') == null ? 'Invalid' : null,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _codPerKm,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'COD extra per km (₹)', prefixText: '₹ '),
                validator: (v) => parseRupeesToPaise(v ?? '') == null ? 'Invalid' : null,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _codMax,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Max COD order limit (₹)', prefixText: '₹ '),
                validator: (v) => parseRupeesToPaise(v ?? '') == null ? 'Invalid' : null,
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: _saving ? null : _submit, child: const Text('Save')),
      ],
    );
  }
}

