// The two paths to a footing set, measured against each other.
//
// `footingsForModel` takes the project's seismic run and the columns' end case.
// The footings screen and the quantities board pass both; the 3D model used to
// pass neither, so a pad drawn on the picture carried no seismic axial while the
// sheet beside it took 0.90 D - Ev. Two paths, and the same building described
// twice.
//
// This test is the record of how far apart they were, in the engine's own
// numbers: the same model, the same config, once with the run and once without.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/results/footing_seismic.dart';
import 'package:astruct/engine/design/misc/frame3_for_model.dart'
    show LateralCase;
import 'package:astruct/engine/design/column/columns_config_of.dart';
import '../support/footing_refusal.dart';

const FootingsConfig _config = FootingsConfig(
qAllow: 250,
  foundingDepth: 1.5,
  fcu: 30,
  fy: 400,
  serviceRatio: 1.4,
      soilDensity: 18,
      concreteDensity: 25,
    );

BuildingModel _model() {
  final Project p = Project(name: 'two paths');
  p.setValue('slab', 'fcu', 30);
  p.setValue('slab', 'fy', 400);
  // The bracing, which the column design refuses without: unknown is not a
  // licence to design, and a footing on a column that was never designed is
  // a footing with no load. Unbraced is the answer that claims nothing.
  p.setValue('model', 'columnBraceX', 2);
  p.setValue('model', 'columnBraceY', 2);
  // The cover, which the column design refuses without: `columnsConfigOf` builds
  // `coverMm = 0` when the project has not written `cover/column`, and the
  // refusal comes before the loads. With nobody stating it, every column was
  // refused, the footing set came back empty, and both paths compared an empty
  // list to an empty list.
  p.setValue('cover', 'column', 25);
  p.setValue('cover', 'beam', 25);
  p.setValue('cover', 'crackSection', 'second');
  return BuildingModel.forTests(
    xSpans: const <double>[5, 5, 5],
    ySpans: const <double>[6, 6],
    floors: 5,
    inputs: ProjectInputs(
      project: p,
      beamWidthMm: 250,
      columnLeastDimensionMm: 500,
    ),
  );
}

FootingsDesign _design(BuildingModel model, {FootingSeismic? seismic}) =>
    footingsForModel(
      model,
      lateralCases: const [],
      seismic: seismic,
      config: _config,
      columnsConfig: columnsConfigOf(
      model: model,
      project: model.inputs?.project,
      fcu: _config.fcu,
      fy: _config.fy,
      lateralCases: const <LateralCase>[],
      seismicProject: false,
      topEndCase: ColumnEndCase.one,
      bottomEndCase: ColumnEndCase.one,
    ),
    );

void main() {
  final BuildingModel model = _model();
  // Ev at the value the project's own run produces for this building, so the
  // measurement is on the number the page prints and not on a convenient one.
  final FootingsDesign withRun = _design(
    model,
    seismic: const FootingSeismic(evKN: 542.5, use: BuildingUse.residential),
  );
  final FootingsDesign gravityOnly = _design(model);

  test('both paths design a footing set', () {
    expect(withRun.inputs, isNotEmpty, reason: whyNoFootings(withRun));
    expect(gravityOnly.inputs, isNotEmpty, reason: whyNoFootings(gravityOnly));
  });

  test('what the seismic run changes, measured on the same column', () {
    // The pad is set by the largest axial, and 0.90 D - Ev is always below D:
    // the vertical combination cannot make a pad bigger, so both paths size
    // every pad the same. Counted, not assumed.
    var padsDiffer = 0;
    for (var k = 0; k < withRun.inputs.length; k++) {
      final FootingResult ra = withRun.results[k];
      final FootingResult rb = gravityOnly.results[k];
      if (ra.sizeBM != rb.sizeBM ||
          ra.utilisation != rb.utilisation ||
          ra.maxGrossPressure != rb.maxGrossPressure) {
        padsDiffer++;
      }
    }
    final int k = withRun.inputs.indexWhere(
      (FootingInput i) => i.type == FootingType.interior,
    );
    expect(k, isNot(-1), reason: 'the model has an interior column');
    final FootingInput a = withRun.inputs[k];
    final FootingInput b = gravityOnly.inputs[k];
    // ignore: avoid_print
    print(
      'PATH DIFF pads_differ=$padsDiffer/${withRun.inputs.length} · '
      '${a.code}: seismic axial ${a.seismicAxialKN?.toStringAsFixed(1)} kN with '
      'the run, ${b.seismicAxialKN} without · dead '
      '${a.deadKN?.toStringAsFixed(1)} kN · pad ${withRun.results[k].sizeBM} m '
      'on both paths, Uti ${withRun.results[k].utilisation?.toStringAsFixed(3)} '
      'on both paths',
    );

    // The difference is in the check, not the pad: without the run the footing
    // has no seismic axial and its equilibrium row is not computed, so the 3D
    // picture showed a pad whose sliding and overturning were never asked while
    // the sheet beside it carried the numbers.
    expect(a.seismicAxialKN, isNotNull);
    expect(b.seismicAxialKN, isNull);
    expect(
      padsDiffer,
      0,
      reason: '0.90 D - Ev is below D, so the pad size is the same on both '
          'paths; if this changes, the combination has started to size pads '
          'and the note above is out of date',
    );
  });
}
