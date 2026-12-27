// The torsion box on a beam line: one more place a number is typed, held the
// same way as the rest.
//
// Field: Torsion T (beam line).
//
// The holes editor on the load chain screen is not covered here: its boxes only
// exist once a building and a hole are in the project and the panel tab is
// open, and this file could not reach them. That site is still held by
// number_boundaries_test.dart, which fails if it goes back to a raw parse.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:astruct/app_state.dart';
import 'package:astruct/beam_line_screen.dart';
import 'package:astruct/building_model.dart';
import 'package:astruct/project_store.dart';
import 'package:astruct/torsion_input.dart';

import 'app_frame.dart';
import 'schedule_materials_fixture.dart';

const String twoFifty = '٢٥٠';

void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('astruct-arabic-chain');
    AppState.instance.store.dispose();
    AppState.instance.store = ProjectStore(root: tmp);
    AppState.instance.setLanguage('en');
  });

  tearDown(() async {
    AppState.instance.store.dispose();
    if (await tmp.exists()) await tmp.delete(recursive: true);
    AppState.instance.store = ProjectStore();
    AppState.instance.project = null;
  });

  Finder allLabelled(String label) => find.byWidgetPredicate(
    (w) => w is TextField && w.decoration?.labelText == label,
    description: 'a field labelled "$label"',
  );

  Future<void> reveal(WidgetTester tester, Finder field) async {
    final scrollers = find.byType(Scrollable);
    if (field.evaluate().isNotEmpty || scrollers.evaluate().isEmpty) {
      await tester.ensureVisible(field);
      await tester.pump();
      return;
    }
    await tester.scrollUntilVisible(
      field,
      300,
      scrollable: scrollers.first,
      maxScrolls: 120,
    );
    await tester.pump();
  }

  testWidgets('the beam line stores a torsion typed as ٢٥٠', (tester) async {
    projectWithMaterials();
    AppState.instance.project!.setValue('cover', 'fireHours', 2);
    final m = BuildingModel(xSpans: const [5, 5, 5], ySpans: const [6, 6]);

    tester.view.physicalSize = const Size(1080, 3000);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      appFrame(
        BeamLineScreen(line: m.beamLines.first, model: m),
        brightness: Brightness.light,
      ),
    );
    await tester.pumpAndSettle();

    final field = allLabelled('T, kN.m');
    await reveal(tester, field);
    await tester.enterText(field.first, twoFifty);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final stored = readBeamTorsion(
      AppState.instance.project!,
      m.beamLines.first.name,
    );
    expect(
      stored?.tKNm,
      250,
      reason: 'a torsion typed as ٢٥٠ kN.m must be stored as 250',
    );

    // A torsion is not always whole: ٦٫٥ kN.m.
    await tester.enterText(field.first, '٦٫٥');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      readBeamTorsion(AppState.instance.project!, m.beamLines.first.name)?.tKNm,
      6.5,
      reason: '٦٫٥ kN.m is six and a half',
    );
  });
}
