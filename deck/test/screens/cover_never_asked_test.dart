// A project made before the exposure section was a question.
//
// His phone holds projects created before the cover card asked which exposure
// section the building is in. Those projects hold no `cover/<member>` and can
// hold none: the table has no entry without the section. The app does not write
// one on open - a cover it chose is a cover nobody entered - so the card says
// so, hands him the door to the section, and the design refuses until he
// answers. This holds all three: the notice, the refusal, and the design that
// is there once the section is chosen.
//
// The fixture is the app's reference building and the old state is made by
// clearing: a new fixture that writes storage keys by hand is what
// `dead_storage_key_test` forbids.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/columns_config_of.dart';
import 'package:astruct/engine/design/misc/frame3_for_model.dart'
    show LateralCase;
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/crack_section.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/screens/inputs_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';

/// The project an old file holds: everything the app used to ask for, and no
/// exposure section, because nobody asked for one when it was made.
Project _oldProject() {
  final Project p = referenceProject(name: 'قديم');
  p.clear('cover', kCrackSectionKey);
  for (final String m in <String>['slab', 'beam', 'column', 'footing']) {
    p.clear('cover', m);
  }
  return p;
}

AppState _state(Project p) {
  final Directory dir = Directory.systemTemp.createTempSync('cover-old-');
  final AppState s = AppState(
    isAr: true,
    themeMode: ThemeMode.light,
    webFonts: false,
    store: ProjectStore(files: IoProjectFiles(dir)),
  );
  s.openProject(p);
  return s;
}

void main() {
  testWidgets('the card says the section was never asked, and offers the door',
      (WidgetTester tester) async {
    final Project p = _oldProject();
    final AppState state = _state(p);
    addTearDown(state.dispose);
    bool asked = false;

    await tester.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
        builder: (BuildContext c, Widget? child) => Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        ),
        home: Scaffold(
          body: SingleChildScrollView(
            child: CoverMemberFields(onChooseSection: () => asked = true),
          ),
        ),
      ),
    ));
    await tester.pump();

    // The notice, in the page's language, and the door.
    final Finder notice = find.byWidgetPredicate((Widget w) {
      final String d = w is Text ? (w.data ?? '') : '';
      return d.contains('Table 4-13') || d.contains('جدول (٤-١٣)');
    });
    expect(notice, findsOneWidget,
        reason: 'a project with no section has to say so on the card');
    expect(find.byKey(const ValueKey<String>('cover-choose-section')),
        findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('cover-choose-section')));
    await tester.pump();
    expect(asked, isTrue, reason: 'the button does not open the section');
    // Nothing was written by opening it.
    for (final String m in <String>['slab', 'beam', 'column', 'footing']) {
      expect(p.value<num>('cover', m), isNull,
          reason: '$m: the card invented a cover');
    }
  });

  test('the design refuses until the section is chosen, then designs', () {
    final Project old = _oldProject();
    final BuildingModel m = BuildingModel.forTests(
      xSpans: const <double>[5, 5, 5],
      ySpans: const <double>[6, 6],
      floors: 5,
      inputs: ProjectInputs(
        project: old,
        beamWidthMm: 250,
        columnLeastDimensionMm: 500,
      ),
    );
    ColumnsConfig configOf(Project p) =>
        columnsConfigOf(model: m, project: p, fcu: 30, fy: 400);

    expect(configOf(old).coverMm, 0);
    expect(modelColumnDesign(m, const <LateralCase>[], configOf(old)).groups,
        isEmpty);
    expect(configOf(old).missing.join(' · '), contains('concrete cover'));

    // What the dropdown does when he answers: the section is written, and the
    // one place the app writes covers fills the four from the table.
    final Project chosen = referenceProject(name: 'بعد الاختيار');
    ensureProjectCover(chosen);
    expect(configOf(chosen).coverMm, greaterThan(0));
    expect(
        modelColumnDesign(m, const <LateralCase>[], configOf(chosen)).groups,
        isNotEmpty,
        reason: 'choosing the section did not bring the columns back');
  });
}
