// No raw double reaches a field.
//
// A ratio the engine divided prints as 1.44496908375492 if the field takes the
// double as it is: digits nobody entered, running out of the box. The number is
// rounded to what it means, never cut.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/foundation/footings_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/theme/field_text.dart';

void main() {
  setUp(() => currentLanguage = 'ar');

  test('a field shows the number rounded to what it means', () {
    // A whole number prints whole.
    expect(fieldText(250), '250');
    // A ratio prints to three places.
    expect(ratioText(1.44496908375492), '1.445');
    // Trailing zeros carry no information.
    expect(fieldText(2.5), '2.5');
    expect(fieldText(2.5000000001), '2.5');
    // Rounded, not cut: 1.9999 is 2, and a cut would read 1.999.
    expect(fieldText(1.9999), '2');
    // A divided number does not print its binary tail.
    expect(fieldText(682.9899999999999), '682.99');
    // A reading off a page takes two places.
    expect(readingText(12.3456), '12.35');
    // Nothing to show is nothing, not NaN.
    expect(fieldText(null), '');
    expect(fieldText(double.nan), '');
    expect(fieldText(double.infinity), '');
  });

  testWidgets('the footings page prints its ratio to three places',
      (WidgetTester t) async {
    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(Project(
      name: 'F',
      modules: <String, Map<String, dynamic>>{
        'model': <String, dynamic>{
          'xSpans': <double>[5, 5],
          'ySpans': <double>[6, 6],
          'floors': 2,
          'storeyHeights': <double>[3.0, 3.0],
          'columnSideM': 0.5,
          'beamWidthM': 0.25,
          'slabThicknessM': 0.14,
        },
        'footings': <String, dynamic>{
          'qAllow': 250.0,
          'foundingDepth': 1.5,
          'cover': 50.0,
          'serviceRatio': 1.44496908375492,
        },
      },
    ));
    await t.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
          home: const Scaffold(body: FootingsScreen()),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 300));

    final TextField field =
        t.widget<TextField>(find.byKey(const ValueKey<String>('serviceRatio')));
    expect(field.controller!.text, '1.445');
    expect(field.controller!.text.length, lessThan(8));
  });
}
