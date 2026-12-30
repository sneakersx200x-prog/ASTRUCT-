import 'package:astruct/app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// What the app does on the way to its first screen, measured.
///
/// "The app hangs on launch" was open for six days with nothing in the build
/// that opened it: every APK sent was a guess, and every "fixed" was said by
/// someone who had not seen the first screen. A build that never opens the app
/// cannot tell a slow start from a dead one, so this opens it, on a phone, and
/// says how long the way in took.
///
/// The number is printed rather than asserted on. This is the test harness -
/// JIT, no engine start-up, no AOT - so its wall clock is faster than the
/// phone's and a threshold on it would be a number about this machine. What it
/// does catch is the thing that made the screen white: a first frame with no
/// way in on it, or a tree that never settles. Those are failures.
void main() {
  testWidgets('the first frame lands on a phone and the way in works',
      (WidgetTester tester) async {
    addTearDown(tester.view.reset);
    // A phone, not the 800x600 default: the layout that hangs or overflows is
    // the phone's, and the default viewport has never been one he holds.
    tester.view.devicePixelRatio = 3.0;
    tester.view.physicalSize = const Size(1080, 2340);

    final Stopwatch first = Stopwatch()..start();
    await tester.pumpWidget(const AstructApp(webFonts: false));
    first.stop();

    // A white screen is a frame too, and it is the one the phone showed. The
    // first frame is only a start if the way in is on it.
    expect(
      find.text('Start'),
      findsOneWidget,
      reason: 'the first frame drew no way into the app: that is the white '
          'screen, and it is a failure, not a slow start',
    );

    final Stopwatch dashboard = Stopwatch()..start();
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    dashboard.stop();

    // Two on a phone: the page title and the nav label. Both mean it arrived.
    expect(find.text('Project dashboard'), findsWidgets);
    expect(tester.takeException(), isNull);

    // ignore: avoid_print
    print('STARTUP first_frame_ms=${first.elapsedMilliseconds} '
        'dashboard_ms=${dashboard.elapsedMilliseconds}');

    // Loose on purpose: it is here to catch a tree that never settles, and a
    // test that fails on a slow machine teaches people to ignore it.
    expect(
      dashboard.elapsed,
      lessThan(const Duration(seconds: 10)),
      reason: 'the app took ${dashboard.elapsedMilliseconds} ms to reach the '
          'dashboard: that is the hang, measured',
    );
  });
}
