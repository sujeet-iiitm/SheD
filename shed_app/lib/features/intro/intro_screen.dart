import 'dart:ui' show PointerDeviceKind;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import 'intro_scene.dart';
import 'intro_seen.dart';

const _pages = [
  (
    title: "Sherghati's own delivery app",
    body: 'Order from the dhabas and restaurants you already know, right here in town.',
  ),
  (
    title: 'Groceries too',
    body: 'Atta, milk, vegetables and daily needs from your local kirana shops.',
  ),
  (
    title: 'To your door, pay in cash',
    body: 'See each step of your order. Give the rider your 4-digit code when it arrives.',
  ),
];

/// Shown before login on the first launch. Swiping drives the scooter from the shops to a home.
class IntroScreen extends ConsumerStatefulWidget {
  const IntroScreen({super.key});

  @override
  ConsumerState<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends ConsumerState<IntroScreen> {
  final _controller = PageController();
  int _page = 0;

  bool get _isLast => _page == _pages.length - 1;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _finish() {
    ref.read(introSeenProvider.notifier).finish();
    context.go('/login');
  }

  void _goTo(int page) {
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.jumpToPage(page);
    } else {
      _controller.animateToPage(
        page,
        duration: const Duration(milliseconds: 650),
        curve: Curves.easeInOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _page == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goTo(_page - 1);
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        body: Column(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) {
                  final sceneHeight = box.maxHeight * 0.68;
                  return Stack(
                    children: [
                      SizedBox(
                        height: sceneHeight,
                        width: double.infinity,
                        child: IntroScene(controller: _controller),
                      ),
                      // Covers the scene as well, so a swipe works anywhere.
                      ScrollConfiguration(
                        behavior: ScrollConfiguration.of(context).copyWith(
                          scrollbars: false,
                          dragDevices: PointerDeviceKind.values.toSet(), // a mouse can swipe on web
                        ),
                        child: PageView(
                          controller: _controller,
                          onPageChanged: (page) => setState(() => _page = page),
                          children: [
                            for (final page in _pages)
                              Padding(
                                padding: EdgeInsets.only(top: sceneHeight),
                                child: _PageText(title: page.title, body: page.body),
                              ),
                          ],
                        ),
                      ),
                      Positioned(
                        top: MediaQuery.paddingOf(context).top + 6,
                        left: 20,
                        right: 8,
                        child: Row(
                          children: [
                            const Text(
                              'SheD',
                              style: TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.5,
                                color: ShedTheme.orange,
                              ),
                            ),
                            const Spacer(),
                            if (!_isLast)
                              TextButton(
                                style: TextButton.styleFrom(foregroundColor: ShedTheme.ink),
                                onPressed: _finish,
                                child: const Text('Skip'),
                              )
                            else
                              const SizedBox(height: 48),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
                child: Row(
                  children: [
                    Semantics(
                      label: 'Page ${_page + 1} of ${_pages.length}',
                      child: Row(
                        children: [
                          for (var i = 0; i < _pages.length; i++)
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 250),
                              margin: const EdgeInsets.only(right: 6),
                              width: i == _page ? 24 : 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: i == _page ? ShedTheme.orange : const Color(0xFFE8D8CC),
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
                        onPressed: _isLast ? _finish : () => _goTo(_page + 1),
                        child: Text(_isLast ? 'Get started' : 'Next'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PageText extends StatelessWidget {
  const _PageText({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    // Scrolls only when large system text does not fit.
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 26, 24, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 26,
              height: 1.15,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
              color: ShedTheme.ink,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            body,
            style: const TextStyle(fontSize: 15.5, height: 1.45, color: ShedTheme.mutedText),
          ),
        ],
      ),
    );
  }
}
