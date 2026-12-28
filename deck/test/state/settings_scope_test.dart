// One tap, one frame.
//
// The language and the theme are one decision each, made on a tap, and the
// screen has to show it on that tap. Two things can delay it and only one of
// them is visible in the code that reads the setting: the rebuild arrives, and
// then the colour is still travelling - MaterialApp animates a theme change
// over 200 ms, so the reader taps, sees nothing, and watches the page arrive a
// fifth of a second later. The word changes at once and the page does not.
//
// These tests pump exactly one frame after the tap. No pumpAndSettle: settling
// is the assertion that the change arrived eventually, and eventually is the
// defect.
import 'package:astruct/app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The app at a phone width: the bar carries the language and theme buttons
/// and the page title, which is the word the language test watches.
Future<void> _open(WidgetTester t) async {
  t.view.physicalSize = const Size(420, 800);
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  await t.pumpWidget(const AstructApp(webFonts: false));
  await t.pump(const Duration(seconds: 1));
  // The start screen holds the shell until the way in is pressed.
  await t.tap(find.text('Start'));
  await t.pumpAndSettle();
  expect(find.text('Project dashboard'), findsWidgets,
      reason: 'the shell did not open, so nothing below is being tested');
}

void main() {
  testWidgets('one tap on the language, one frame', (WidgetTester t) async {
    await _open(t);
    // The button offers the language it will switch to: 'ع' on an English page.
    await t.tap(find.text('ع'));
    await t.pump();
    expect(find.text('لوحة المشروع'), findsWidgets,
        reason: 'the Arabic title is not on the next frame: the language '
            'arrived on a rebuild after the tap');
    expect(find.text('Project dashboard'), findsNothing);
  });

  testWidgets('one tap on the theme, one frame', (WidgetTester t) async {
    await _open(t);
    final BuildContext page = t.element(find.text('Project dashboard').first);
    final Brightness before = Theme.of(page).brightness;
    await t.tap(find.byTooltip('Toggle theme'));
    await t.pump();
    final Brightness after = Theme.of(page).brightness;
    expect(after, isNot(before),
        reason: 'the theme is still $before on the next frame: the colours '
            'are travelling through the 200 ms theme animation instead of '
            'changing on the tap');
  });
}
