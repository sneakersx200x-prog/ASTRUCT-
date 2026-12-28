// The seismic page saves what the engineer enters, and the report reads it.
//
// The page had a `_changed` that wrote the project and a chip row that called
// it, so the write path looked complete; what was missing was on the other end:
// `seismicReportOf` had no caller in lib, so a project whose seismic page was
// filled printed a report with no seismic sheet at all. These tests hold both
// halves: the number he types reaches `seismic/input`, and the run the report
// asks for is the engine's own run on that stored input.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/seismic/seismic_engine.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/input/project/seismic_project.dart';
import 'package:astruct/engine/results/seismic_base_shear.dart';
import 'package:astruct/report/report_set.dart';
import 'package:astruct/screens/seismic/seismic_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Project _project() =>
    Project(name: 'b501q', modules: <String, Map<String, dynamic>>{});

Widget _page(AppState state, Widget child) => AppScope(
  state: state,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
    home: Scaffold(body: child),
  ),
);

void main() {
  testWidgets('the seismic page writes what he enters, and the report reads it '
      'back', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(460, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final AppState state = AppState(isAr: false, webFonts: false);
    final Project project = _project();
    state.openProject(project);
    addTearDown(state.dispose);

    await tester.pumpWidget(_page(state, const SeismicScreen()));
    await tester.pumpAndSettle();

    // The first text field on the page is the place, the second is a_g.
    await tester.enterText(find.byType(TextField).at(1), '0.15');
    await tester.pumpAndSettle();

    // The first chip row is the spectrum type: picking one is a save too.
    final Finder chips = find.byType(ChoiceChip);
    expect(chips, findsWidgets, reason: 'the page has no choices to pick');
    await tester.tap(chips.first);
    await tester.pumpAndSettle();

    final Object? raw = project.modules[kSeismicModule]?[kSeismicInputKey];
    expect(raw, isA<String>(),
        reason: 'the seismic page wrote nothing to seismic/input');
    final SeismicInput? stored = decodeSeismicInput(raw as String?);
    expect(stored, isNotNull);
    expect(stored?.agG, 0.15, reason: 'a_g never reached the project');
    expect(stored?.spectralType, SpectralType.type1,
        reason: 'the spectrum type he picked never reached the project');

    // The report's own read path, on the file the page wrote.
    final SeismicReport? fromProject = seismicReportOf(project);
    expect(fromProject, isNotNull,
        reason: 'the report finds no seismic input on a project that has one');
    if (stored == null) fail('the stored blob does not decode');
    final SeismicReport direct = SeismicActions.run(stored);
    expect(fromProject?.values?.designBaseShearKN, direct.values?.designBaseShearKN);
    expect(fromProject?.values?.periodS, direct.values?.periodS);
  });

  test('a project that was never on the seismic page has no run, and says so',
      () {
    final Project p = _project();
    expect(seismicReportOf(p), isNull);

    // The report names the member instead of leaving it out: a set that says
    // nothing about the seismic action reads as a set that found none.
    final ({SeismicReport? report, String reason}) inReport =
        ReportSet.seismicFor(p);
    expect(inReport.report, isNull);
    expect(inReport.reason, isNotEmpty);
  });

  test('a project with a seismic input puts the sheet in the report', () {
    final Project p = _project()
      ..setValue(
        kSeismicModule,
        kSeismicInputKey,
        encodeSeismicInput(
          const SeismicInput(agG: 0.15, spectralType: SpectralType.type1),
        ),
      );
    final ({SeismicReport? report, String reason}) inReport =
        ReportSet.seismicFor(p);
    expect(inReport.report, isNotNull);
    expect(inReport.reason, isEmpty);
  });
}
