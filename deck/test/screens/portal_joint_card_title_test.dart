// The heading over the joint rows is read off the rows.
//
// It used to be the fixed words '6-8-2-3-2 · THE COLUMN AT THE JOINT'. A frame
// declared with limited ductility puts rows of 6-8-2-1 under that heading - the
// two geometry conditions of p.6-81 - so the card claimed a clause its own rows
// never read. A citation that is one heading away from the rows is the same
// defect as a citation that is one page away from the number.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/frame/portal_frame_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

import 'package:astruct/engine/design/frame/frame_joint_checks.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/design/frame/portal_frame_engine.dart';
import 'package:astruct/screens/frame/portal_frame_screen.dart';

void main() {
  String titleFor(DuctilityLevel grade) {
    final List<FrameJointCheck> rows = allJointChecks(PortalFrameInput(
      fcu: 30,
      fy: 400,
      columnFaceBars: 3,
      ductility: grade,
    ));
    return frameChecksCardTitle(rows);
  }

  test('every clause under the heading is named in it, and none is invented', () {
    for (final DuctilityLevel grade in <DuctilityLevel>[
      DuctilityLevel.limited,
      DuctilityLevel.adequate,
    ]) {
      final List<FrameJointCheck> rows = allJointChecks(PortalFrameInput(
        fcu: 30,
        fy: 400,
        columnFaceBars: 3,
        ductility: grade,
      ));
      final String title = frameChecksCardTitle(rows);
      final Set<String> inRows =
          rows.map((FrameJointCheck c) => c.clause).toSet();
      for (final String clause in inRows) {
        expect(title, contains(clause),
            reason: '$grade: the heading must name $clause, which it holds');
      }
      // And the other way: a clause in the heading with no row under it is a
      // claim the list does not support.
      for (final String part in title.split(' + ')) {
        expect(inRows, contains(part),
            reason: '$grade: the heading names $part with no row under it');
      }
    }
  });

  test('a limited frame is not titled with the adequate frame\'s clause', () {
    final String limited = titleFor(DuctilityLevel.limited);
    final String adequate = titleFor(DuctilityLevel.adequate);
    expect(limited, contains('6-8-2-1'));
    expect(adequate, contains('6-8-2-3-2'));
  });

  test('an empty list names no clause', () {
    expect(frameChecksCardTitle(const <FrameJointCheck>[]), isEmpty);
  });

  // The heading on the page, not the helper: a test that only calls the helper
  // passes while the screen prints a fixed string, which is the defect.
  testWidgets('the page prints the heading its rows carry', (
    WidgetTester tester,
  ) async {
    useLanguageForSession('ar');
    await tester.binding.setSurfaceSize(const Size(360, 12000));
    const PortalFrameInput limited = PortalFrameInput(
      fcu: 30,
      fy: 420,
      ductility: DuctilityLevel.limited,
      columnFaceBars: 3,
    );
    // The list the page draws: every clause the frame asks, not only the
    // governing one the verdict reads.
    final List<FrameJointCheck> pageRows = allJointChecks(limited);
    // Built here from the engine's own rows, not from the screen's helper.
    final List<String> clauses = <String>[];
    for (final FrameJointCheck c in pageRows) {
      if (!clauses.contains(c.clause)) clauses.add(c.clause);
    }
    final String expected = clauses.join(' + ');

    final AppState state = AppState(webFonts: false)..isAr = true;
    await tester.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        builder: (BuildContext c, Widget? w) =>
            Directionality(textDirection: TextDirection.rtl, child: w!),
        home: const Scaffold(body: PortalFrameScreen(initial: limited)),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text(expected), findsOneWidget,
        reason: 'the page must head its rows with the clauses they carry: '
            'expected "$expected"');
  });
}
