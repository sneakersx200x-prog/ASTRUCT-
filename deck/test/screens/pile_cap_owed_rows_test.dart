// Two things the cap page owed and did not pay.
//
// 1. The page opens on numbers and the sheet is built from the project. Until
//    this test's change, those numbers were the screen's alone: a project saved
//    without the engineer touching a field held no cap at all, and every paper
//    made from it was made from the engine's defaults - equal to the page
//    today, and free to drift the day the engine's default changes. What the
//    engineer sees must be what is saved, from the first frame.
//
// 2. The strut and node stress. cl 6-7-2-4 puts a cap under the strut and tie
//    model and prints no strut or node stress limit, so there is no number for
//    the engineer to enter and nothing to compare. That is the code being
//    silent. It used to print the same word as a missing input, which sends the
//    engineer looking for a field that does not exist; the cap engine has a
//    third outcome for it, `notCovered`, and the row has to be there to carry
//    it.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/foundation/pile_cap_checks.dart';
import 'package:astruct/engine/design/foundation/pile_cap_engine.dart';
import 'package:astruct/engine/input/project/element_fields.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/screens/pile_cap_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Widget _host(Widget child, AppState state) => AppScope(
  state: state,
  child: MaterialApp(
    theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
    debugShowCheckedModeBanner: false,
    home: Scaffold(body: child),
  ),
);

/// The cap's numbers as the page opens them. Anything not in this map opens
/// empty on purpose: the count, the allowable capacity and the service load are
/// this site's decisions and the app does not make them.
const Map<String, double> kShownOnOpen = <String, double>{
  'length': 5200,
  'width': 5200,
  'thickness': 1500,
  'cover': 75,
  'column': 600,
  'pu': 6000,
  'pileDia': 600,
  'bottomBar': 20,
  'fcu': 30,
  'fy': 420,
  'aggregate': 20,
};

void main() {
  setUpAll(() => useLanguageForSession('en'));

  testWidgets('every number the page shows is a number the project holds, '
      'before anything is touched', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 6000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final Project project = Project(
      name: 'test',
      modules: <String, Map<String, dynamic>>{
        'cover': <String, dynamic>{'crackSection': 'second'},
      },
    );
    final AppState state = AppState(webFonts: false);
    addTearDown(state.dispose);
    state.openProject(project);

    await tester.pumpWidget(_host(const PileCapScreen(), state));
    // Two frames: the write is after the first, so the tree settles before the
    // project is read.
    await tester.pump();
    await tester.pump();

    for (final MapEntry<String, double> e in kShownOnOpen.entries) {
      expect(
        project.maybeNumber(kPileCapModule, e.key),
        e.value,
        reason: 'the page shows ${e.value} in the ${e.key} field and the '
            'project holds nothing for it: the sheet would be built from the '
            'engine default instead of from what the engineer sees',
      );
    }
    // The three that open empty stay empty.
    for (final String empty in <String>['pileCount', 'pileCapacity', 'ps']) {
      expect(project.maybeNumber(kPileCapModule, empty), isNull,
          reason: '$empty must stay the engineer\'s to enter');
    }
  });

  test('the third outcome exists, and no row on this cap needs it any more', () {
    // The head computes the strut and the two nodes from 6-11: their limits are
    // printed (f_cd, f_cu) and the rows carry numbers. So "the code is silent"
    // is no longer true of the cap - it was true of the base this branch was
    // cut from. The third outcome is still there for the next element that
    // needs it, and the seam maps it to the word every screen reads.
    expect(CheckVerdict.silent.ar, 'الكود ساكت');
    expect(CheckVerdict.silent.en, 'CODE SILENT');
    expect(checkVerdictOfCap(CapVerdict.notCovered), CheckVerdict.silent);
    expect(CapVerdict.values.contains(CapVerdict.notCovered), isTrue);
  });
}
