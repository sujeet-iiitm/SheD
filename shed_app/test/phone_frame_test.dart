import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shed_app/core/widgets/phone_frame.dart';

void main() {
  Future<(Size, EdgeInsets)> pump(WidgetTester tester, Size window) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = window;
    addTearDown(tester.view.reset);
    late MediaQueryData seen;
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => PhoneFrame(child: child!),
      home: Builder(builder: (context) {
        seen = MediaQuery.of(context);
        return const SizedBox();
      }),
    ));
    expect(tester.takeException(), isNull);
    return (seen.size, seen.padding);
  }

  testWidgets('desktop window shows a phone-sized app, even when short', (tester) async {
    expect(await pump(tester, const Size(1366, 650)), (PhoneFrame.screen, PhoneFrame.safeArea));
  });

  testWidgets('phone-sized window has no frame', (tester) async {
    expect(await pump(tester, const Size(400, 800)), (const Size(400, 800), EdgeInsets.zero));
  });
}
