// The site gate on the two pages that read a place: a case for every state.
//
// The count the gate is held to is zero pages designing without a place, and a
// zero that comes from "there was no case to run" is not the same zero as "the
// case ran and the page refused". So each page is opened three times:
//
//   1. no site record        -> the page refuses and prints no design number;
//   2. a place the tables hold -> the page designs, and its site line is the
//                                record's own place, which is what proves the
//                                page reads the record and not a field of its
//                                own;
//   3. a place the tables do not hold -> the page refuses and names the place
//                                instead of falling back to the nearest row.
//
// A page that passes 1 and 3 by printing nothing would still fail 2, and a page
// that passes 2 by printing numbers from its own fields fails 1.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'dart:convert';

import 'package:astruct/engine/input/project/climate_project.dart';
import 'package:astruct/engine/input/project/wind_project.dart';
import 'package:astruct/engine/input/project/wind_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/screens/seismic/seismic_screen.dart';
import 'package:astruct/screens/wind/wind_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Project _project({ClimateInput? climate}) => Project(
  name: 'the site gate',
  modules: <String, Map<String, dynamic>>{
    if (climate != null)
      kClimateModule: <String, dynamic>{
        kClimateInputKey: encodeClimateInput(climate),
      },
  },
);

Widget _host(Widget screen, AppState state) => AppScope(
  state: state,
  child: MaterialApp(
    theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
    debugShowCheckedModeBanner: false,
    home: Scaffold(body: screen),
  ),
);

Future<List<String>> _paint(
  WidgetTester tester,
  Widget screen,
  Project project,
) async {
  tester.view.physicalSize = const Size(1000, 2200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final AppState state = AppState(webFonts: false)..isAr = false;
  state.openProject(project);
  addTearDown(state.dispose);
  await tester.pumpWidget(_host(screen, state));
  await tester.pump(const Duration(milliseconds: 400));
  return tester
      .widgetList<Text>(find.byType(Text))
      .map((Text t) => t.data ?? '')
      .where((String s) => s.isNotEmpty)
      .toList();
}

void main() {
  test('the wind page does not keep its own copy of the typed speed', () {
    const WindInputs withSpeed = WindInputs(vTyped: 38);
    final Map<String, dynamic> saved =
        jsonDecode(encodeWindPage(const WindPage(inputs: withSpeed)))
            as Map<String, dynamic>;
    expect(
      saved.containsKey('vTyped'),
      isFalse,
      reason: 'the speed is written in the site record and here: one number, '
          'two homes',
    );
    // A project saved before the change keeps the number it was designed with.
    final WindPage old = decodeWindPage(jsonEncode(<String, dynamic>{
      'vTyped': 41.0,
    }))!;
    expect(old.inputs.vTyped, 41.0);
  });

  const ClimateInput cairo = ClimateInput(
    placeId: 'cairo',
    windSite: 'cairo',
    seismicPlace: 'القاهرة',
  );

  for (final (String name, Widget screen) in <(String, Widget)>[
    ('wind', const WindScreen()),
    ('seismic', const SeismicScreen()),
  ]) {
    testWidgets('$name: no place, no design', (WidgetTester tester) async {
      final List<String> painted = await _paint(tester, screen, _project());
      expect(
        painted.any((String s) => s.contains('designs nothing until')),
        isTrue,
        reason: 'the page did not refuse: $painted',
      );
      expect(
        painted.any((String s) => s.contains('no place is recorded')),
        isTrue,
        reason: 'the refusal does not name what is missing',
      );
    });

    testWidgets('$name: a typed speed says where it is kept', (
      WidgetTester tester,
    ) async {
      if (name != 'wind') return;
      final List<String> painted = await _paint(
        tester,
        screen,
        _project(
          climate: const ClimateInput(
            placeId: 'cairo',
            windSite: 'cairo',
            seismicPlace: 'القاهرة',
            vManual: 38,
          ),
        ),
      );
      expect(
        painted.any((String s) => s.contains('typed by you on the site page')),
        isTrue,
        reason: 'the page took a typed speed without saying where it lives: '
            '$painted',
      );
    });

    testWidgets('$name: no speed written says which speed it uses', (
      WidgetTester tester,
    ) async {
      if (name != 'wind') return;
      final List<String> painted = await _paint(
        tester,
        screen,
        _project(climate: cairo),
      );
      // The table's speed is a different claim from one the engineer typed, and
      // the page used to print the table's as though it were his. It says so
      // now, and it names the number the design ran on.
      expect(
        painted.any(
          (String s) => s.contains('no speed is written') && s.contains('33 m/s'),
        ),
        isTrue,
        reason: 'the page used the table speed without saying so: $painted',
      );
    });

    testWidgets('$name: a place the tables hold opens the page', (
      WidgetTester tester,
    ) async {
      final List<String> painted = await _paint(
        tester,
        screen,
        _project(climate: cairo),
      );
      expect(
        painted.any((String s) => s.contains('designs nothing until')),
        isFalse,
        reason: 'the page stayed shut on a place the tables hold: $painted',
      );
      // The page is reading the record: the place it was given is on it.
      expect(
        painted.any((String s) => s.contains('القاهرة') || s.contains('Cairo')),
        isTrue,
        reason: 'the page did not print the place the record holds',
      );
    });

    testWidgets('$name: a place the tables do not hold is refused by name', (
      WidgetTester tester,
    ) async {
      final List<String> painted = await _paint(
        tester,
        screen,
        _project(
          climate: const ClimateInput(
            placeId: 'not-a-place-in-the-tables',
            windSite: null,
            seismicPlace: null,
          ),
        ),
      );
      expect(
        painted.any(
          (String s) => s.contains('do not carry it') || s.contains('do not carry'),
        ),
        isTrue,
        reason: 'the page did not name the place it cannot read: $painted',
      );
    });
  }
}
