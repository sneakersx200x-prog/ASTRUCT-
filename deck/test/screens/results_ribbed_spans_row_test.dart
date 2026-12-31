// The ribbed-span row on the results board.
//
// 6-2-1-1-1 takes the design on the effective span, and `ribbedPanelDesign`
// makes a `RibbedSpanCheck` per direction from the bay and the supports. The
// board said «البلاطات المضلعة: not wired» over it, with the sentence «the
// ribbed-span check is in the engine; its result does not reach the bill yet».
//
// What this measures: the row carries the count of panels whose span the engine
// actually checked and names the one designed on the longest effective span;
// a solid project - where the clause never reaches the building - says that in
// words instead of printing a zero.
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/slab/slab_ribbed_for_model.dart';
import 'package:astruct/engine/input/loads/load_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/screens/results/results_data.dart';
import 'package:astruct/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';

Project _project({num type = 1}) {
  final Project p = Project(name: 'بلاطة مفرغة');
  p.setValue('slab', 'fcu', 30);
  p.setValue('slab', 'fy', 420);
  p.setValue('cover', 'crackSection', 'first');
  p.setValue('cover', 'slab', 25);
  p.setValue('slab', 'barDia', 12);
  p.setValue('slab', 'thickness', 300);
  p.setValue('slab', 'ribSpacingMm', 500);
  p.setValue('slab', 'ribWidthMm', 120);
  p.setValue('slab', 'toppingMm', 60);
  p.setValue('slab', 'ribDepthMm', 300);
  p.setValue('slab', 'toppingBarMm', 10);
  p.setValue('slab', 'type', type);
  // The grid, the floors and the thickness the model is built from: without
  // them `ResultsData.read` never reaches a reading and the row answers with
  // the page's own reason instead of the engine's number.
  p.setValue('model', 'xSpans', <double>[4]);
  p.setValue('model', 'ySpans', <double>[5]);
  p.setValue('model', 'floors', 1);
  p.setValue('model', 'storeyHeightM', 3.0);
  p.setValue('model', 'storeyHeights', <double>[3.0]);
  p.setValue('model', 'slabThicknessM', 0.30);
  p.setValue('model', 'columnSideM', 0.4);
  p.setValue('model', 'beamWidthM', 0.25);
  p.setValue('model', 'columnEndCase', 1);
  p.setValue('model', 'columnBraceX', 2);
  p.setValue('model', 'columnBraceY', 2);
  // The loads the design load is built from: the ribbed design refuses without
  // them, and a refusal is not the row this test is about.
  p.setValue('loads', 'gConc', 25.0);
  p.setValue('loads', 'finishes', 2.0);
  p.setValue('loads', 'plaster', 0.4);
  p.setValue('loads', 'partitions', 1.0);
  p.setValue('loads', 'extra', 0.0);
  p.setValue('loads', 'roofFinishes', 2.0);
  p.setValue('loads', 'live', 4.0);
  p.setValue('loads', 'roofLive', 4.0);
  return p;
}

BuildingModel _model(Project p) => BuildingModel.forTests(
      xSpans: const <double>[4],
      ySpans: const <double>[5],
      floors: 1,
      slabThicknessM: 0.30,
      loads: const LoadModel(
        slabThicknessM: 0.30,
        concreteKnm3: 25,
        sdlKnm2: 7.0,
        liveKnm2: 4.0,
        wallKnm2: 0,
        wallHeightM: 0,
      ),
      inputs: ProjectInputs(project: p),
    );

FamilyRow _row(ResultsData data) =>
    data.families.firstWhere((FamilyRow f) => f.id == 'ribbed_spans');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a ribbed project counts the panels whose span the engine checked', () {
    final Project p = _project();
    final AppState app = AppState(webFonts: false)..openProject(p);
    final ResultsData data = ResultsData.read(app);
    final FamilyRow row = _row(data);

    final RibbedPanels panels = ribbedPanelsForModel(app.model!);
    expect(panels.panels, isNotEmpty, reason: panels.refused.join('\n'));
    final int withSpan = panels.panels
        .where((RibbedPanel r) => r.design.spanCheck != null)
        .length;
    expect(withSpan, greaterThan(0),
        reason: 'the panel has a bay, so 6-2-1-1-1 has a span to check');
    expect(row.value, withSpan.toDouble(),
        reason: 'the row counts the engine\'s rows, it does not make its own');
    expect(row.state, FamilyState.none);
    expect(row.navId, 'slab');
    expect(row.note, contains('m'));
  });

  test('a solid project says the clause does not reach it', () {
    final Project p = _project(type: 0);
    final AppState app = AppState(webFonts: false)..openProject(p);
    final FamilyRow row = _row(ResultsData.read(app));
    expect(row.computed, isFalse);
    expect(row.state, FamilyState.noInput);
    expect(row.missing, isNotNull);
    expect(row.missing!.toLowerCase(), contains('solid'),
        reason: 'no ribbed panel is not a gap: the slabs are solid');
  });

  test('the ribbed row never prints a zero in place of a reason', () {
    final Project p = _project();
    final AppState app = AppState(webFonts: false)..openProject(p);
    final FamilyRow row = _row(ResultsData.read(app));
    expect(row.computed || (row.missing?.isNotEmpty ?? false), isTrue);
  });
}
