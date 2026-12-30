import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';

/// A street three screens long: dhaba, kirana shop, home. It slides past the scooter on each swipe.
class IntroScene extends StatelessWidget {
  const IntroScene({super.key, required this.controller});

  final PageController controller;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return ExcludeSemantics(
      child: LayoutBuilder(
        builder: (context, box) {
          final scooter = box.maxHeight * 0.27;
          return AnimatedBuilder(
            animation: controller,
            builder: (context, _) {
              final page = controller.hasClients && controller.position.haveDimensions
                  ? controller.page ?? 0
                  : 0.0;
              return Stack(
                clipBehavior: Clip.hardEdge,
                children: [
                  Positioned.fill(child: CustomPaint(painter: _StreetPainter(page))),
                  TweenAnimationBuilder<double>(
                    // On launch the scooter rides in from the left.
                    tween: Tween(begin: still ? 1 : 0, end: 1),
                    duration: const Duration(milliseconds: 1100),
                    curve: Curves.easeOutCubic,
                    builder: (_, arrived, child) => Positioned(
                      left: -scooter + (box.maxWidth * 0.5 + scooter * 0.5) * arrived,
                      // A small bump while moving; level when stopped on a page.
                      top: box.maxHeight * 0.95 -
                          scooter -
                          (still ? 0 : math.sin(page * math.pi * 6).abs() * 4),
                      child: child!,
                    ),
                    child: Icon(Icons.delivery_dining_rounded, size: scooter, color: ShedTheme.orange),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _StreetPainter extends CustomPainter {
  const _StreetPainter(this.page);

  final double page;

  static const _skies = [Color(0xFFFFE3D1), Color(0xFFDDF1DF), Color(0xFFD9E8F6)];
  static const _hills = [Color(0xFFFFD0B3), Color(0xFFBFE3C5), Color(0xFFB9D3EA)];

  Color _blend(List<Color> colors) {
    final p = page.clamp(0.0, colors.length - 1.0);
    final i = math.min(p.floor(), colors.length - 2);
    return Color.lerp(colors[i], colors[i + 1], p - i)!;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final ground = h * 0.80;
    canvas.clipRect(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, Paint()..color = _blend(_skies));

    canvas.drawCircle(Offset(w * 0.78, h * 0.27), h * 0.07, Paint()..color = ShedTheme.yellow);

    // Far hills move slower than the street.
    final hill = Paint()..color = _blend(_hills);
    for (var i = -1; i < 6; i++) {
      final x = i * w * 0.55 - page * w * 0.35;
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x, ground), width: w * 0.85, height: h * (i.isEven ? 0.42 : 0.3)),
        hill,
      );
    }

    canvas.drawRect(Rect.fromLTRB(0, ground, w, h), Paint()..color = const Color(0xFF4A4340));
    canvas.drawRect(
      Rect.fromLTWH(0, ground, w, h * 0.025),
      Paint()..color = const Color(0xFFCDBFB4),
    );

    canvas.save();
    canvas.translate(-page * w, 0);
    final dash = Paint()..color = const Color(0xFFF1E4DA);
    for (var x = -w; x < w * 4; x += w / 6) {
      canvas.drawRect(Rect.fromLTWH(x, h * 0.965, w / 12, h * 0.01), dash);
    }
    for (final x in [0.02, 0.97, 1.06, 1.96, 2.05, 2.94]) {
      _tree(canvas, Offset(w * x, ground), h * 0.2);
    }
    final width = math.min(w * 0.7, h * 0.86);
    Rect plot(int i) => Rect.fromLTWH(w * (i + 0.5) - width / 2, ground - h * 0.4, width, h * 0.4);
    _shop(canvas, plot(0), 'DHABA', ShedTheme.orange, const Color(0xFFFFF7F0), jars: false);
    _shop(canvas, plot(1), 'KIRANA', ShedTheme.green, const Color(0xFFFBFDF6), jars: true);
    _home(canvas, plot(2).deflate(width * 0.06).translate(0, width * 0.06));
    canvas.restore();
  }

  void _tree(Canvas canvas, Offset base, double height) {
    canvas.drawRect(
      Rect.fromLTWH(base.dx - height * 0.04, base.dy - height * 0.5, height * 0.08, height * 0.5),
      Paint()..color = const Color(0xFF8A6A55),
    );
    final leaves = Paint()..color = const Color(0xFF5BA56C);
    canvas.drawCircle(base.translate(0, -height * 0.75), height * 0.28, leaves);
    canvas.drawCircle(base.translate(-height * 0.18, -height * 0.55), height * 0.2, leaves);
    canvas.drawCircle(base.translate(height * 0.18, -height * 0.55), height * 0.2, leaves);
  }

  void _shop(Canvas canvas, Rect r, String name, Color color, Color wall, {required bool jars}) {
    final w = r.width, h = r.height;
    canvas.drawRect(r, Paint()..color = wall);

    final sign = Rect.fromLTWH(r.left + w * 0.06, r.top - h * 0.12, w * 0.88, h * 0.26);
    canvas.drawRRect(
      RRect.fromRectAndRadius(sign, Radius.circular(h * 0.05)),
      Paint()..color = color,
    );
    final text = TextPainter(
      text: TextSpan(
        text: name,
        style: TextStyle(
          fontSize: h * 0.15,
          fontWeight: FontWeight.w900,
          letterSpacing: h * 0.025,
          color: Colors.white,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    text.paint(canvas, sign.center - Offset(text.width / 2, text.height / 2));
    text.dispose();

    // Open shopfront, with a counter.
    final front = Rect.fromLTRB(r.left + w * 0.08, r.top + h * 0.36, r.right - w * 0.08, r.bottom);
    canvas.drawRect(front, Paint()..color = const Color(0xFF6B4A3A));
    canvas.drawRect(
      Rect.fromLTRB(front.left, r.top + h * 0.74, front.right, r.bottom),
      Paint()..color = Color.lerp(color, Colors.white, 0.78)!,
    );
    final counter = r.top + h * 0.74;
    const goods = [ShedTheme.yellow, Color(0xFFF08C5A), Color(0xFFEFE3D6), Color(0xFF8CC79A)];
    for (var i = 0; i < 6; i++) {
      final x = front.left + front.width * (i + 0.5) / 6;
      final paint = Paint()..color = goods[i % goods.length];
      if (jars) {
        final jar = Rect.fromLTWH(x - w * 0.04, counter - h * 0.15, w * 0.08, h * 0.15);
        canvas.drawRRect(RRect.fromRectAndRadius(jar, Radius.circular(w * 0.015)), paint);
      } else if (i.isEven) {
        // Cooking pots
        final pot = Rect.fromLTWH(x - w * 0.02, counter - h * 0.12, w * 0.17, h * 0.12);
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            pot,
            bottomLeft: Radius.circular(h * 0.06),
            bottomRight: Radius.circular(h * 0.06),
          ),
          paint,
        );
      }
    }

    // Striped awning
    const stripes = 8;
    final step = w * 1.08 / stripes;
    for (var i = 0; i < stripes; i++) {
      final stripe = Rect.fromLTWH(r.left - w * 0.04 + i * step, r.top + h * 0.2, step, h * 0.2);
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          stripe,
          bottomLeft: Radius.circular(step / 2),
          bottomRight: Radius.circular(step / 2),
        ),
        Paint()..color = i.isEven ? color : Colors.white,
      );
    }
  }

  void _home(Canvas canvas, Rect r) {
    final w = r.width, h = r.height;
    canvas.drawRect(r, Paint()..color = const Color(0xFFFFF7F0));
    canvas.drawPath(
      Path()
        ..moveTo(r.left - w * 0.07, r.top)
        ..lineTo(r.center.dx, r.top - h * 0.5)
        ..lineTo(r.right + w * 0.07, r.top)
        ..close(),
      Paint()..color = ShedTheme.blue,
    );
    canvas.drawRect(
      Rect.fromLTWH(r.left + w * 0.62, r.top + h * 0.3, w * 0.22, h * 0.7),
      Paint()..color = const Color(0xFF8A5A3C),
    );
    canvas.drawCircle(
      Offset(r.left + w * 0.80, r.top + h * 0.66),
      w * 0.012,
      Paint()..color = ShedTheme.yellow,
    );
    final window = Rect.fromLTWH(r.left + w * 0.14, r.top + h * 0.2, w * 0.3, h * 0.32);
    canvas.drawRect(window, Paint()..color = const Color(0xFFFFE08A));
    final frame = Paint()
      ..color = ShedTheme.blue
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.014;
    canvas.drawRect(window, frame);
    canvas.drawLine(window.topCenter, window.bottomCenter, frame);
    canvas.drawLine(window.centerLeft, window.centerRight, frame);
  }

  @override
  bool shouldRepaint(_StreetPainter old) => old.page != page;
}
