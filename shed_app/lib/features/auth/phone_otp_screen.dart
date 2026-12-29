import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/config.dart';
import '../../app/theme.dart';
import '../../core/validators.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import 'session.dart';

class PhoneOtpScreen extends ConsumerStatefulWidget {
  const PhoneOtpScreen({super.key, this.nextRoute});

  final String? nextRoute;

  @override
  ConsumerState<PhoneOtpScreen> createState() => _PhoneOtpScreenState();
}

class _PhoneOtpScreenState extends ConsumerState<PhoneOtpScreen> {
  final _phoneForm = GlobalKey<FormState>();
  final _otpForm = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final _otpController = TextEditingController();

  bool _otpSent = false;
  bool _busy = false;
  String? _error;
  String? _verifiedPhone;
  int _resendSeconds = 0;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    _phoneController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  void _startCooldown(int seconds) {
    _timer?.cancel();
    setState(() => _resendSeconds = seconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendSeconds <= 1) {
        timer.cancel();
        setState(() => _resendSeconds = 0);
      } else {
        setState(() => _resendSeconds -= 1);
      }
    });
  }

  Future<void> _sendOtp() async {
    if (!_otpSent && !_phoneForm.currentState!.validate()) return;
    final phone = Validators.normalizePhone(_phoneController.text);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await ref.read(repositoryProvider).sendPhoneOtp(phone);
      if (!mounted) return;
      setState(() {
        _otpSent = true;
        _verifiedPhone = phone;
        _otpController.clear();
      });
      _startCooldown(result.resendAfterSeconds);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('OTP sent to +91 $phone')),
      );
    } on RepositoryException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Could not send OTP right now. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verifyOtp() async {
    if (!_otpForm.currentState!.validate()) return;
    final phone = _verifiedPhone ?? Validators.normalizePhone(_phoneController.text);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final confirmed = await ref.read(repositoryProvider).verifyPhoneOtp(
            phone,
            _otpController.text.trim(),
          );
      if (!mounted) return;
      ref.read(sessionProvider.notifier).markPhoneVerified(confirmed);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Phone number verified')),
      );
      final next = widget.nextRoute;
      if (next != null && next.startsWith('/') && !next.startsWith('//')) {
        context.go(next);
      } else if (context.canPop()) {
        context.pop(true);
      } else {
        context.go('/');
      }
    } on RepositoryException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Could not verify OTP. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Verify phone number')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (AppConfig.demoMode)
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: ShedTheme.surfaceTint,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.25),
                  ),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.info_outline, size: 18),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Demo mode: enter any 6-digit OTP (e.g. 123456). Enter 000000 to test invalid-OTP handling.',
                        style: TextStyle(fontSize: 12.5),
                      ),
                    ),
                  ],
                ),
              ),
            if (!_otpSent) ...[
              Text(
                'Confirm your mobile number',
                style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                'Riders call this number if needed to find your landmark. We send a 6-digit OTP (valid for 5 minutes).',
                style: textTheme.bodyMedium?.copyWith(color: ShedTheme.mutedText),
              ),
              const SizedBox(height: 20),
              Form(
                key: _phoneForm,
                child: TextFormField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  autofillHints: const [AutofillHints.telephoneNumberNational],
                  maxLength: 13,
                  decoration: const InputDecoration(
                    labelText: 'Mobile number',
                    prefixText: '+91 ',
                    hintText: '9876543210',
                    counterText: '',
                  ),
                  validator: Validators.validatePhone,
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _busy ? null : _sendOtp,
                child: _busy
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Send OTP'),
              ),
            ] else ...[
              Text(
                'Enter the 6-digit code',
                style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Sent to +91 $_verifiedPhone',
                      style: textTheme.bodyMedium?.copyWith(color: ShedTheme.mutedText),
                    ),
                  ),
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () {
                            _timer?.cancel();
                            setState(() {
                              _otpSent = false;
                              _error = null;
                              _resendSeconds = 0;
                            });
                          },
                    child: const Text('Change'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Form(
                key: _otpForm,
                child: TextFormField(
                  controller: _otpController,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  autofocus: true,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 22, letterSpacing: 6, fontWeight: FontWeight.w700),
                  decoration: const InputDecoration(
                    labelText: '6-digit OTP',
                    hintText: '••••••',
                    counterText: '',
                  ),
                  validator: Validators.validateOtp,
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _busy ? null : _verifyOtp,
                child: _busy
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Verify & continue'),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: (_busy || _resendSeconds > 0) ? null : _sendOtp,
                child: Text(
                  _resendSeconds > 0 ? 'Resend OTP in ${_resendSeconds}s' : 'Resend OTP',
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

