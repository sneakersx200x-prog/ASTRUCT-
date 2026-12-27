// Where the launch time goes, in numbers.
//
// The old app froze two seconds after opening because the whole building was
// designed in one call on the main isolate. This measures the deck's own
// launch before anything is moved: if no single block is over a frame, there is
// nothing to step, and the report says so instead of adding a warm-up nobody
// asked for.
import 'package:astruct/app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('measure the launch', (WidgetTester tester) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1200, 2000);

    final Stopwatch total = Stopwatch()..start();
    await tester.pumpWidget(const AstructApp(webFonts: false));
    total.stop();
    // ignore: avoid_print
    print('PERF launch: first frame ${total.elapsedMilliseconds} ms');

    // The splash holds, then hands over to the shell.
    for (var i = 0; i < 40; i++) {
      final Stopwatch s = Stopwatch()..start();
      await tester.pump(const Duration(milliseconds: 100));
      s.stop();
      if (s.elapsedMilliseconds >= 8) {
        // ignore: avoid_print
        print('PERF launch: pump $i took ${s.elapsedMilliseconds} ms');
      }
    }
  });
}
