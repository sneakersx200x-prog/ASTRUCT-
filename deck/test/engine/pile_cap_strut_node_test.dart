import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/foundation/pile_cap_engine.dart';
import 'package:astruct/engine/design/foundation/pile_cap_from_model.dart';
import 'package:astruct/engine/design/geotech/geotech_engine.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/geotech_project.dart';
import 'package:astruct/engine/input/project/crack_section.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

/// The strut row and the two node rows of the pile cap.
///
/// The numbers are rebuilt here from the page's own factors rather than read
/// off the row: f_cd = 0.67 beta_s f_cu / gamma_c from Eq [6-71] on p.6-107,
/// with gamma_c the 1.6 the strut engine carries, and the areas from the pile
/// diameter, the cap width and the column's own section. A row that printed a
/// capacity with the wrong beta or the wrong area would still be a number, and
/// this is the check that it is the number the clause gives.
Project _grounded() {
  final p = Project(name: 'grounded');
  p.setValue(kGeotechModule, 'foundingDepth', 2.0);
  p.setValue(kGeotechModule, 'gwt', 6.0);
  p.setValue(kGeotechModule, 'soilKind', SoilKind.clay.index);
  p.setValue(kGeotechModule, 'layers', <Map<String, dynamic>>[
    geotechLayerRow(fromM: 0, toM: 2, kind: SoilKind.fill, sptN: 4, gammaKnm3: 17),
    geotechLayerRow(fromM: 2, toM: 9, kind: SoilKind.clay, cuKpa: 60, gammaKnm3: 18, qAllKpa: 120),
    geotechLayerRow(fromM: 9, toM: 20, kind: SoilKind.sand, sptN: 25, phiDeg: 32, gammaKnm3: 19, qAllKpa: 200),
  ]);
  p.put(StorageKey.slabFcu, 30.0);
  p.put(StorageKey.slabFy, 400.0);
  p.put(StorageKey.footingsServiceRatio, 1.45);
  p.put(StorageKey.footingsCover, 75.0);
  p.put(StorageKey.pileCapAggregate, 20.0);
  // The exposure section of table 4-11, which the crack width limit is read
  // from. Without it the design stops before a cap exists and the three tests
  // below failed on an empty list: `missing` named this field, and the fixture
  // had never entered it.
  p.setValue('cover', kCrackSectionKey, 'second');
  return p;
}

const double _gammaC = 1.6;

/// Eq [6-71] on printed p.6-107: f_cd = 0.67 beta f_cu / gamma_c, in N/mm2.
double _fcd(double beta, double fcu) => 0.67 * beta * fcu / _gammaC;

CapCheck _row(PileCapResult r, String name) =>
    r.checks.firstWhere((CapCheck c) => c.name == name);

void main() {
  const config = ColumnsConfig(
    brace: BraceState.unbraced,
    fcu: 30,
    fy: 400,
    coverMm: 75,
    topEndCase: ColumnEndCase.two,
    bottomEndCase: ColumnEndCase.two,
  );

  late PileCapsFromModel out;
  setUpAll(() {
    // The project, not only the grid: a model with no `inputs` has no grades
    // and no loads, so every column refuses and `pileCapsFromColumns` returns
    // an empty list - the three tests below then failed on `firstWhere` finding
    // nothing, which reads as "the column is missing" and is not that.
    final Project grounded = _grounded();
    final BuildingModel model = BuildingModel.forTests(
      xSpans: const <double>[5, 5, 5],
      ySpans: const <double>[6, 6],
      floors: 5,
      inputs: ProjectInputs(project: grounded),
    );
    out = pileCapsFromColumns(
      workbookReferenceDesign(config),
      config: pileDesignConfigOf(_grounded()),
      model: model,
    );
  });

  PileCapAtColumn at(String column) =>
      out.caps.firstWhere((PileCapAtColumn c) => c.column == column);

  test('the strut capacity is f_cd at beta_s 0.60 over the pile face', () {
    final CapCheck strut = _row(at('C2').result!, 'STRUT');
    // beta_s = 0.60: a bottle-shaped strut at an angle to the cracks, which is
    // the shape the clause's own figure on p.6-107 draws.
    final double fcd = _fcd(0.60, 30);
    expect(fcd, closeTo(7.5375, 1e-4));
    // A_c = the pile diameter by the cap width: 600 by 790.
    final double area = strut.capacity! * 1000 / fcd;
    expect(area, closeTo(600 * 790, 1));
    expect(strut.capacity!, closeTo(3573, 2));
    // The demand is the load the strut carries down from the column: the most
    // loaded pile of the group, over the cosine of its own run.
    expect(strut.demand, isNotNull);
    // The strut carries the pile load down an incline, so the force in it is
    // larger than the vertical load it delivers: 1280 against 940.
    expect(strut.demand!, greaterThan(at('C2').result!.pileLoadMaxKn));
    expect(strut.verdict, CapVerdict.withinLimit);
  });

  test('the node at the column is C-C-T over the column area, and it governs',
      () {
    final PileCapResult r = at('C9').result!;
    final CapCheck node = _row(r, 'NODE AT COLUMN');
    final double fcd = _fcd(0.80, 30);
    expect(fcd, closeTo(10.05, 1e-4));
    // The 500 mm column of C9 and C16: 500 by 500 is the node's area.
    expect(node.capacity!, closeTo(10.05 * 500 * 500 / 1000, 2));
    // Its demand is the column's own factored load, and on these two columns
    // that load is over what the node carries: 2634 against 2513.
    expect(node.demand!, closeTo(at('C9').input.puKn, 0.5));
    expect(node.demand!, greaterThan(node.capacity!));
    expect(node.verdict, CapVerdict.overLimit);
    // The strut on the same cap is inside its capacity: the node is what fails,
    // and a reader told only that the cap is over would look at the wrong part.
    expect(_row(r, 'STRUT').verdict, CapVerdict.withinLimit);
  });

  test('the node at the pile is the same clause over the pile area', () {
    final PileCapResult r = at('C2').result!;
    final CapCheck node = _row(r, 'NODE AT PILE');
    const double pileArea = 3.141592653589793 * 600 * 600 / 4;
    expect(node.capacity!, closeTo(10.05 * pileArea / 1000, 2));
    expect(node.capacity!, closeTo(2842, 2));
    expect(node.demand!, closeTo(r.pileLoadMaxKn, 0.5));
    expect(node.verdict, CapVerdict.withinLimit);
  });

  test('a cap whose pile stands under the column has no strut to check', () {
    for (final PileCapAtColumn c in out.caps) {
      if (c.count != 1) continue;
      final CapCheck strut = _row(c.result!, 'STRUT');
      expect(strut.verdict, CapVerdict.notApplicable,
          reason: '${c.column} carries one pile and reported a strut');
      // No number at all: a zero would read as a force that is checked and
      // passes, and the row says there is nothing to check.
      expect(strut.demand, isNull);
      expect(strut.capacity, isNull);
    }
  });

  test('every cap still reports the strut and both nodes', () {
    for (final PileCapAtColumn c in out.caps) {
      final List<String> names =
          c.result!.checks.map((CapCheck k) => k.name).toList();
      expect(names, contains('STRUT'), reason: c.column);
      expect(names, contains('NODE AT COLUMN'), reason: c.column);
      expect(names, contains('NODE AT PILE'), reason: c.column);
    }
  });
}
