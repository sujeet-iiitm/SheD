import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/config.dart';
import '../../app/theme.dart';
import '../../core/widgets/brand_widgets.dart';
import '../../data/auth_service.dart';
import '../../data/models.dart';
import 'session.dart';

class LoginScreen extends ConsumerWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final status = ref.watch(authStatusProvider);

    return Scaffold(
      backgroundColor: Colors.white,
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _BrandHeader(),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 26, 24, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _HighlightRow(
                    icon: Icons.location_on_outlined,
                    color: ShedTheme.orange,
                    text: 'Delivering across Sherghati within 6 km',
                  ),
                  const SizedBox(height: 14),
                  const _HighlightRow(
                    icon: Icons.verified_user_outlined,
                    color: ShedTheme.green,
                    text: 'Verified phone OTP & 4-digit delivery code',
                  ),
                  const SizedBox(height: 14),
                  const _HighlightRow(
                    icon: Icons.payments_outlined,
                    color: ShedTheme.blue,
                    text: 'Pay via PhonePe UPI (no fee) or Cash on Delivery',
                  ),
                  const SizedBox(height: 28),
                  if (status.error != null) ...[
                    Text(
                      status.error!,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Theme.of(context).colorScheme.error),
                    ),
                    const SizedBox(height: 12),
                  ],
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 52),
                      backgroundColor: Colors.white,
                      foregroundColor: ShedTheme.ink,
                      side: const BorderSide(color: Color(0xFFBDB3AC), width: 1.2),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                    onPressed: status.busy ? null : () => _continueWithGoogle(context, ref),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox.square(
                          dimension: 22,
                          child: status.busy
                              ? const CircularProgressIndicator(strokeWidth: 2.4)
                              : const CustomPaint(painter: _GoogleLogoPainter()),
                        ),
                        const SizedBox(width: 12),
                        Text(status.busy ? 'Signing you in...' : 'Continue with Google'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'You will verify your mobile number once by OTP before your first order.',
                    textAlign: TextAlign.center,
                    style: textTheme.bodySmall?.copyWith(color: ShedTheme.mutedText),
                  ),
                  if (AppConfig.demoMode) ...[
                    const SizedBox(height: 32),
                    Row(
                      children: [
                        const Expanded(child: Divider()),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Text(
                            'DEMO MODE ONLY',
                            style: textTheme.labelSmall?.copyWith(
                              color: ShedTheme.mutedText,
                              letterSpacing: 0.8,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const Expanded(child: Divider()),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        for (final (role, label, icon) in const [
                          (Role.user, 'Customer', Icons.shopping_bag_outlined),
                          (Role.vendor, 'Vendor', Icons.storefront_outlined),
                          (Role.rider, 'Rider', Icons.two_wheeler_outlined),
                          (Role.admin, 'Admin', Icons.admin_panel_settings_outlined),
                        ])
                          OutlinedButton.icon(
                            onPressed: () => ref.read(sessionProvider.notifier).signInDemo(role),
                            icon: Icon(icon, size: 18),
                            label: Text(label),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Preview UI without backend. Pass --dart-define=DEMO_MODE=false for release builds.',
                      textAlign: TextAlign.center,
                      style: textTheme.bodySmall?.copyWith(color: ShedTheme.mutedText),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _continueWithGoogle(BuildContext context, WidgetRef ref) {
    final session = ref.read(sessionProvider.notifier);
    if (ref.read(authServiceProvider).isConfigured) {
      session.signInWithGoogle();
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          AppConfig.demoMode
              ? 'Google sign-in is not set up yet. Using the demo customer.'
              : 'Google sign-in is not set up in this build.',
        ),
      ),
    );
    if (AppConfig.demoMode) session.signInDemo(Role.user);
  }
}

class _BrandHeader extends StatelessWidget {
  const _BrandHeader();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(24, MediaQuery.paddingOf(context).top + 48, 24, 36),
      decoration: const BoxDecoration(
        gradient: ShedTheme.foodGradient,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(36)),
      ),
      child: Column(
        children: [
          Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24)),
            child: const Icon(Icons.delivery_dining_rounded, size: 50, color: ShedTheme.orange),
          ),
          const SizedBox(height: 16),
          const Text(
            'SheD',
            style: TextStyle(
              fontSize: 40,
              height: 1.1,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.5,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Sherghati Delivery · Food & Groceries',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, color: Colors.white),
          ),
        ],
      ),
    );
  }
}

/// The four-colour Google "G".
class _GoogleLogoPainter extends CustomPainter {
  const _GoogleLogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.2;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    double rad(double degrees) => degrees * math.pi / 180;
    for (final (color, start, sweep) in const [
      (Color(0xFFEA4335), 195.0, 120.0),
      (Color(0xFFFBBC05), 150.0, 45.0),
      (Color(0xFF34A853), 45.0, 105.0),
      (Color(0xFF4285F4), 0.0, 45.0),
    ]) {
      canvas.drawArc(
        rect,
        rad(start),
        rad(sweep),
        false,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke,
      );
    }
    canvas.drawRect(
      Rect.fromLTRB(size.width * 0.5, size.height * 0.4, size.width, size.height * 0.6),
      Paint()..color = const Color(0xFF4285F4),
    );
  }

  @override
  bool shouldRepaint(_GoogleLogoPainter oldDelegate) => false;
}

class _HighlightRow extends StatelessWidget {
  const _HighlightRow({required this.icon, required this.color, required this.text});

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        TintedIcon(icon, color: color),
        const SizedBox(width: 12),
        Expanded(
          child: Text(text, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500)),
        ),
      ],
    );
  }
}
