// The inputs screen shows what the engine returns for the project it was given.
//
// A test that only checks the screen renders a number would pass on the mock
// data and prove nothing. These two check the number against the engine's own
// answer for the same inputs, and check that it moves when the inputs move.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/aggregate/aggregate_engine.dart';
import 'package:astruct/engine/input/covers/cover_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/screens/inputs_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

ProjectInputs _inputs({
  double aggregateMm = 20,
  double beamWidthMm = 250,
  double beamBarMm = 16,
  double clearSpacingMm = 25,
}) {
  final p = Project(name: 'مشروع اختبار');
  p.setValue('cover', 'aggregateSize', aggregateMm);
  p.setValue('cover', 'aggregate', 'carbonate');
  p.setValue('beam', 'beamBottomBarMm', beamBarMm);
  p.setValue('beam', 'clearSpacing', clearSpacingMm);
  return ProjectInputs(
    project: p,
    beamWidthMm: beamWidthMm,
    columnLeastDimensionMm: 300,
  );
}

/// What the engine itself says the beam's largest admissible aggregate is.
String _engineAnswer(ProjectInputs i) {
  final r = computeAggregate(
    AggregateInputs(
      nominalMaxMm: i.number('cover', 'aggregateSize', 20),
      kind: AggregateType.carbonate,
      member: AggregateMember.beam,
      smallestFormworkMm: i.beamWidthMm,
      largestBarMm: beamBottomBarMm(i),
      clearSpacingMm: i.number('beam', 'clearSpacing', 0),
    ),
  );
  final v = r.governingLimitMm;
  if (v == null) return '—';
  return v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
}

Future<void> _pump(WidgetTester tester, ProjectInputs i) async {
  // The screen reads its colours from the app's own theme extension, so it is
  // pumped inside the app's theme rather than a bare MaterialApp: a test on a
  // different theme would be testing a screen nobody ships.
  await tester.pumpWidget(
    AppScope(
      // The screen reads its words from the dictionary now, so the state says
      // which language it is showing: it used to print Arabic whatever the
      // state said, which is the defect the key table fixed.
      state: AppState(isAr: true),
      child: MaterialApp(
        theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
        home: Scaffold(body: InputsScreen(inputs: i)),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('the number on screen is the engine answer for that project',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final ProjectInputs i = _inputs();
    await _pump(tester, i);

    final String expected = _engineAnswer(i);
    expect(expected, isNot('—'), reason: 'the engine has to be able to answer');
    expect(find.text(expected), findsWidgets,
        reason: 'the screen shows $expected for these inputs');
    expect(find.text('المدخلات'), findsOneWidget);
  });

  testWidgets('the number moves when the project inputs move',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // A wide beam admits a bigger aggregate than a narrow one, so the limit
    // computed from the formwork has to differ between the two.
    final ProjectInputs wide = _inputs(beamWidthMm: 400, clearSpacingMm: 60);
    final ProjectInputs narrow = _inputs(beamWidthMm: 250, clearSpacingMm: 25);

    final String a = _engineAnswer(wide);
    final String b = _engineAnswer(narrow);
    expect(a, isNot(b), reason: 'two different projects cannot read the same');

    await _pump(tester, wide);
    expect(find.text(a), findsWidgets, reason: 'the wide beam shows $a');

    await _pump(tester, narrow);
    expect(find.text(b), findsWidgets, reason: 'the narrow beam shows $b');
    expect(find.text(a), findsNothing,
        reason: 'the number followed the project, it did not stay behind');
  });

  testWidgets('an empty input refuses rather than showing a number',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await _pump(tester, const ProjectInputs.empty());
    expect(find.text('مفيش مدخلات'), findsOneWidget);
    final CoverReadiness covers = coverReadiness(const ProjectInputs.empty());
    expect(covers.complete, isFalse);
  });
}
