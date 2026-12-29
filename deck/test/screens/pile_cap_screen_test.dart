// The pile cap screen, held to the engine: the page was written and imported
// `designPileCap`, and nothing routed to it for weeks - its nav id did not exist,
// so the shell fell through to the placeholder. Opening it is half the job. This
// test is the other half: the numbers on the page are the engine's numbers, and
// a field that changes changes them.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/tools/crack_width.dart';

import 'package:astruct/engine/design/foundation/pile_cap_engine.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/pile_cap_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Widget _host(Widget child) {
  final AppState s = AppState(webFonts: false);
  // The cap's crack limit is the project's exposure section of table 4-11 and
  // the page carries none of its own: without a project the page has no limit
  // to design to and says so, which is the point of the change this test sits
  // under. Section 2 is the 0.20 mm the input below is written to.
  s.openProject(Project(
    name: 'test',
    modules: <String, Map<String, dynamic>>{
      'cover': <String, dynamic>{'crackSection': 'second'},
    },
  ));
  return AppScope(
    state: s,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
      debugShowCheckedModeBanner: false,
      home: Scaffold(body: child),
    ),
  );
}

/// The input the screen builds when nobody has typed anything: the same fields
/// its own controllers open on, and the engine's own exposure limit, which the
/// screen reads off the engine rather than inventing.
PileCapInput _input({double puKn = 6000}) => PileCapInput(
  lengthMm: 5200,
  widthMm: 5200,
  thicknessMm: 1500,
  coverMm: 75,
  columnXMm: 600,
  columnYMm: 600,
  puKn: puKn,
  pileDiameterMm: 600,
  pileCount: 9,
  pileCapacityKn: 1500,
  bottomBarMm: 20,
  fcu: 30,
  fy: 420,
  maxAggregateMm: 20,
  exposureWmaxMm: 0.20, // section 2 of table 4-11
);

/// The count and the allowable capacity used to open on 9 and 1500 kN: a
/// number the app chose standing where this site's own pile capacity belongs,
/// and a cap designed on it looked computed. Both fields are empty now, so a
/// test that wants a designed page types them, the way the engineer does.
Future<void> _fillPileNumbers(WidgetTester tester) async {
  await tester.enterText(
    find.byKey(const ValueKey<String>('pileCap-pileCount')),
    '9',
  );
  await tester.pump();
  await tester.enterText(
    find.byKey(const ValueKey<String>('pileCap-pileCapacity')),
    '1500',
  );
  await tester.pump();
}

void main() {
  setUpAll(() => useLanguageForSession('en'));

  // The page and the reader are two ends of one key list: a field the page
  // saves under a key the engine does not read is a number the engineer typed
  // into the project and never saw on a sheet.
  testWidgets('every key the reader reads has a field on the page', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(420, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_host(const PileCapScreen()));
    for (final String k in kPileCapKeys) {
      expect(
        find.byKey(ValueKey<String>('pileCap-$k')),
        findsOneWidget,
        reason: 'the reader reads $k and the page has no field for it',
      );
    }
  });

  testWidgets('the page prints the engine own numbers', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_host(const PileCapScreen()));
    await tester.pump();
    await _fillPileNumbers(tester);

    final PileCapResult? result = designPileCap(_input());
    expect(result, isNotNull, reason: 'the engine must design the page\'s own defaults');
    final List<CapCheck> computed = result!.checks
        .where((CapCheck c) => c.demand != null)
        .toList();
    expect(computed, isNotEmpty, reason: 'a page with no computed check proves nothing');

    for (final CapCheck c in computed) {
      expect(
        find.textContaining(c.demand!.toStringAsFixed(1)),
        findsWidgets,
        reason: 'the check "${c.name}" prints ${c.demand!.toStringAsFixed(1)} '
            'in the engine and the page does not show it',
      );
    }
  });

  testWidgets('the axial load the engineer types changes a number on the page',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_host(const PileCapScreen()));
    await tester.pump();
    await _fillPileNumbers(tester);

    final PileCapResult before = designPileCap(_input(puKn: 6000))!;
    final PileCapResult after = designPileCap(_input(puKn: 9000))!;
    final double? demandBefore = _firstDemandThatMoves(before, after);
    expect(
      demandBefore,
      isNotNull,
      reason: 'the engine itself must answer differently at 6000 and 9000 kN',
    );
    expect(find.textContaining(demandBefore!.toStringAsFixed(1)), findsWidgets);

    await tester.enterText(find.text('6000'), '9000');
    await tester.pump();

    final double demandAfter = _sameCheck(after, before, demandBefore)!;
    expect(
      find.textContaining(demandAfter.toStringAsFixed(1)),
      findsWidgets,
      reason: 'the page still prints the old demand after the load changed',
    );
  });
}

/// The demand of the first check whose number differs between two designs.
double? _firstDemandThatMoves(PileCapResult a, PileCapResult b) {
  for (int i = 0; i < a.checks.length && i < b.checks.length; i++) {
    final double? x = a.checks[i].demand;
    final double? y = b.checks[i].demand;
    if (x != null && y != null && x != y) return x;
  }
  return null;
}

/// The same check's demand in [b], by the name and position it had in [a].
double? _sameCheck(PileCapResult b, PileCapResult a, double demandInA) {
  for (int i = 0; i < a.checks.length && i < b.checks.length; i++) {
    if (a.checks[i].demand == demandInA) return b.checks[i].demand;
  }
  return null;
}
