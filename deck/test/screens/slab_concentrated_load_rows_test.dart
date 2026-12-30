// The concentrated load of cl. 6-2-1-5-2 on the slab card: whether its rows
// appear at all.
//
// The engine's own test proves the numbers. This one is about the switch that
// decides the rows exist: `_concentratedLoad` on the screen, which reads three
// typed fields and returns null unless all three are there and above zero. A
// compile proves it builds; it does not prove it decides correctly. If it
// decides wrongly the card shows point-load rows on a slab with no point load,
// or hides them while one is entered, and neither shows up as an error.
//
// Three cases, one per way the switch can be asked:
//   * all three present and positive  -> the four rows are on the card, with
//                                        a pair of numbers in each.
//   * one of the three missing        -> no row, and no zero standing in.
//   * one of the three zero or below  -> no row, and no invented number.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/screens/slab/slab_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

/// The four rows the concentrated load adds, by the key the screen looks up.
const List<String> _rows = <String>[
  'Concentrated load P_a1 / P_b1',
  'Distribution width, short / long \u00b7 Eq 6-14 / 6-15',
  'Extra moment from the point load, short / long',
  'Total moment the steel is designed on, short / long',
];

/// A project with a building, so the two-way panel has a design load from the
/// project's own loads and the rows exist to be found. The three concentrated
/// load fields are the only thing that changes between the cases.
Project _project({double? p, double? t1, double? t2}) => Project(
      name: 'اختبار',
      modules: <String, Map<String, dynamic>>{
        'slab': <String, dynamic>{
          'fcu': 30.0,
          'fy': 400.0,
          'barDia': 10.0,
          'thickness': 140.0,
          // The spans are typed on this page (the model supplies only the two
          // loads for a solid panel), so a fixture without them has no panel.
          'spanM': 5.0,
          'otherSpanM': 6.0,
          if (p != null) 'concP': p,
          if (t1 != null) 'concT1': t1,
          if (t2 != null) 'concT2': t2,
        },
        'cover': <String, dynamic>{'slab': 20.0},
        'model': <String, dynamic>{
          'xSpans': <double>[5.0, 5.0, 5.0],
          'ySpans': <double>[6.0, 6.0],
          'floors': 5,
          'storeyHeightM': 3.1,
          'storeyHeights': <double>[3.1, 3.1, 3.1, 3.1, 3.1],
          'columnSideM': 0.5,
          'beamWidthM': 0.25,
          'slabThicknessM': 0.14,
        },
        'loads': <String, dynamic>{
          'gConc': 3.75,
          'finishes': 1.5,
          'plaster': 0.5,
          'partitions': 1.0,
          'extra': 0.0,
          'roofFinishes': 1.0,
          'live': 2.0,
          'roofLive': 1.0,
        },
      },
    );

/// The card's text, and whether one string is among it. A list `contains`
/// asks for an equal element; a row's label is printed inside a row, so the
/// question is whether the text is there at all.
bool _has(List<String> printed, String text) =>
    printed.any((String s) => s.contains(text));

List<String> _printed(WidgetTester tester) => tester
    .widgetList<Text>(find.byType(Text))
    .map((Text w) => w.data ?? w.textSpan?.toPlainText() ?? '')
    .toList();

Future<List<String>> _card(WidgetTester tester, Project project) async {
  await tester.binding.setSurfaceSize(const Size(390, 2600));
  final AppState state = AppState(webFonts: false)..isAr = true;
  state.openProject(project);
  await tester.pumpWidget(AppScope(
    state: state,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
      debugShowCheckedModeBanner: false,
      builder: (BuildContext c, Widget? w) =>
          Directionality(textDirection: TextDirection.rtl, child: w!),
      home: Scaffold(body: SlabScreen(project: project)),
    ),
  ));
  await tester.pump();
  return _printed(tester);
}

void main() {
  setUpAll(() => useLanguageForSession('ar'));

  testWidgets('all three entered and positive: the rows are on the card, '
      'with a pair of numbers in each', (WidgetTester tester) async {
    final List<String> printed =
        await _card(tester, _project(p: 30, t1: 300, t2: 200));
    // The two-way panel itself has to be there, or the absence of the rows
    // below would prove nothing: a screen that printed no moment at all would
    // pass a test that only looks for what is missing.
    expect(
        _has(
            printed,
            tr('Moment coefficients \u03b1, \u03b2 \u00b7 table {0}')
                .split('{0}')
                .first),
        isTrue,
        reason: 'the two-way panel is on the card, so its rows exist');
    for (final String row in _rows) {
      expect(_has(printed, tr(row)), isTrue,
          reason: 'with P, t1 and t2 entered, the row "$row" is on the card');
    }
    // A pair of numbers, not a zero standing in for a number that was not
    // computed. The cell carries the unit and the bidi marks around it, so the
    // pattern is not anchored to the whole string.
    final RegExp pair = RegExp(r'(\d+\.\d\d) / (\d+\.\d\d)');
    final List<String> pairs = printed.where(pair.hasMatch).toList();
    // Three of the four cells are a decimal pair; the distribution width is a
    // whole number of millimetres, checked on its own line below.
    expect(pairs.length, greaterThanOrEqualTo(3),
        reason: 'the rows carry their numbers, printed: $pairs');
    expect(
        printed.any((String s) =>
            RegExp(r'\d{3,} / \d{3,} mm').hasMatch(s)),
        isTrue,
        reason: 'the distribution widths are printed in mm: $printed');
    expect(pairs.where((String s) => !s.contains('0.00 / 0.00')), isNotEmpty,
        reason: 'a 30 kN load does not give zero moments: $pairs');
    // Eq 6-13a and 6-13b split one load between the two directions: the two
    // shares have to add back up to it. This is the one number in the rows
    // that can be checked from the card alone, and it is checked here.
    final String shareLine = printed.firstWhere(
      (String s) => pair.hasMatch(s) && s.contains('kN') && !s.contains('kN.m'),
      orElse: () => '',
    );
    expect(shareLine, isNotEmpty,
        reason: 'the share row is on the card with a pair of kN values');
    final RegExpMatch? m = pair.firstMatch(shareLine);
    final double sum = double.parse(m!.group(1)!) + double.parse(m.group(2)!);
    expect(sum, closeTo(30.0, 0.02),
        reason: 'Eq 6-13a and 6-13b split the 30 kN load and the two shares add '
            'back to it: $shareLine');
  });

  testWidgets('one of the three missing: no row, and no zero in its place',
      (WidgetTester tester) async {
    final List<String> printed =
        await _card(tester, _project(p: 30, t1: 300));
    expect(
        _has(
            printed,
            tr('Moment coefficients \u03b1, \u03b2 \u00b7 table {0}')
                .split('{0}')
                .first),
        isTrue,
        reason: 'the panel is still designed; only the point load is absent');
    for (final String row in _rows) {
      expect(_has(printed, tr(row)), isFalse,
          reason: 't2 is missing, so the row "$row" is not on the card');
    }
    // Nothing filled the gap: a card that printed 0.00 in the share row would
    // be claiming a point load of zero was designed.
    expect(printed.where((String s) => s.startsWith('0.00 / ')), isEmpty,
        reason: 'no zero was invented for the missing contact length');
  });

  testWidgets('zero or negative: no row, and no number invented for it',
      (WidgetTester tester) async {
    for (final ({double p, double t1, double t2}) bad
        in <({double p, double t1, double t2})>[
      (p: 0, t1: 300, t2: 200),
      (p: 30, t1: 0, t2: 200),
      (p: 30, t1: 300, t2: -50),
    ]) {
      final List<String> printed =
          await _card(tester, _project(p: bad.p, t1: bad.t1, t2: bad.t2));
      expect(
          _has(
              printed,
              tr('Moment coefficients \u03b1, \u03b2 \u00b7 table {0}')
                  .split('{0}')
                  .first),
          isTrue,
          reason: 'P ${bad.p}, t1 ${bad.t1}, t2 ${bad.t2}: the panel is still '
              'designed');
      for (final String row in _rows) {
        expect(_has(printed, tr(row)), isFalse,
            reason: 'P ${bad.p}, t1 ${bad.t1}, t2 ${bad.t2}: the row "$row" is '
                'not on the card, because a zero or negative dimension is not '
                'a contact area');
      }
    }
  });
}
