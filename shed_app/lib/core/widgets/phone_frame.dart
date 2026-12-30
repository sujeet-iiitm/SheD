import 'package:material_ui/material_ui.dart';

/// Shows [child] inside a phone mock-up, for previewing the app in a desktop browser.
///
/// The app sees a real phone's screen size and safe areas. The phone shrinks to
/// fit short windows. On narrow windows (a real phone) [child] fills the screen.
class PhoneFrame extends StatelessWidget {
  const PhoneFrame({super.key, required this.child});

  final Widget child;

  static const Size screen = Size(390, 844);
  static const EdgeInsets safeArea = EdgeInsets.only(top: 47, bottom: 24);
  static const double _bezel = 12;
  static const double _breakpoint = 600;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    if (media.size.width < _breakpoint) return child;

    return ColoredBox(
      color: const Color(0xFFE9ECEF),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Container(
              padding: const EdgeInsets.all(_bezel),
              decoration: BoxDecoration(
                color: const Color(0xFF15171A),
                borderRadius: BorderRadius.circular(56),
                boxShadow: const [
                  BoxShadow(color: Color(0x40000000), blurRadius: 40, offset: Offset(0, 16)),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(56 - _bezel),
                child: SizedBox.fromSize(
                  size: screen,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      MediaQuery(
                        data: media.copyWith(
                          size: screen,
                          padding: safeArea,
                          viewPadding: safeArea,
                        ),
                        child: child,
                      ),
                      const IgnorePointer(child: ExcludeSemantics(child: _SystemBars())),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The camera cut-out and the home indicator.
class _SystemBars extends StatelessWidget {
  const _SystemBars();

  @override
  Widget build(BuildContext context) {
    Widget pill(double width, double height) => Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: const Color(0xFF15171A),
            borderRadius: BorderRadius.circular(height / 2),
          ),
        );
    return Padding(
      padding: const EdgeInsets.only(top: 11, bottom: 8),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [pill(110, 28), pill(130, 5)],
      ),
    );
  }
}
