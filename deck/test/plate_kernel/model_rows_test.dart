// The rows come from the model, not from a fixture.
//
// The plate generators take rows; this is the step that builds them from the
// open project's own geometry. The test is on the numbers the model holds: a
// two-span line is two rows with the model's own lengths, and a line the design
// could not size is named instead of quietly missing from the sheet.
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/plate_kernel/bridge/model_rows.dart';
import 'package:astruct/plate_kernel/plate_kernel.dart';
import 'package:test/test.dart';

const BeamSection section = BeamSection(
  widthMm: 300,
  depthMm: 600,
  coverMm: 40,
  bottomBarMm: 16,
  bottomCount: 4,
  topBarMm: 16,
  topCount: 3,
  stirrupMm: 8,
  stirrupSpacingMm: 150,
  stirrupLegs: 2,
);

/// Two bays in X, one in Y: X1 and X2 carry two spans, the Y lines one each.
BuildingModel model() => BuildingModel(
      xSpans: <double>[6.0, 4.0],
      ySpans: <double>[5.0],
      floors: 1,
      storeyHeightM: 3.2,
    );

void main() {
  test('one row per span, with the model\'s own lengths', () {
    final BuildingModel m = model();
    final List<String> refusals = <String>[];
    final List<BeamRow> rows = beamRowsFromModel(
      m,
      section: (BeamLine l) => section,
      refusals: refusals,
    );
    expect(refusals, isEmpty);
    final Map<String, double> byMark = <String, double>{
      for (final BeamRow r in rows) r.mark: r.spanMm,
    };
    // X1 and X2 each have a 6 m and a 4 m span; Y1..Y3 have one 5 m span each.
    expect(byMark['X1-1'], 6000);
    expect(byMark['X1-2'], 4000);
    expect(byMark['X2-1'], 6000);
    expect(byMark['X2-2'], 4000);
    expect(byMark['Y1'], 5000);
    expect(byMark['Y2'], 5000);
    expect(byMark['Y3'], 5000);
    expect(rows.length, 7);
  });

  test('the section and the bars are the design\'s, not the model\'s guesses',
      () {
    final List<BeamRow> rows = beamRowsFromModel(
      model(),
      section: (BeamLine l) => section,
    );
    final BeamRow row = rows.firstWhere((BeamRow r) => r.mark == 'X1-1');
    expect(row.widthMm, 300);
    expect(row.depthMm, 600);
    expect(row.bottomBars.single.count, 4);
    expect(row.bottomBars.single.diameterMm, 16);
    expect(row.topBarsSupport.single.count, 3);
    // The top bar over a support runs 0.30 of its own span, not of the line.
    expect(row.topBarsSupport.single.lengthMm, 6000 * 0.30);
  });

  test('a line with no section is named, not left off the sheet', () {
    final List<String> refusals = <String>[];
    final List<BeamRow> rows = beamRowsFromModel(
      model(),
      section: (BeamLine l) => l.name.startsWith('X') ? section : null,
      refusals: refusals,
    );
    expect(rows.length, 4);
    expect(refusals, <String>[
      'Y1: the design gave no section',
      'Y2: the design gave no section',
      'Y3: the design gave no section',
    ]);
  });

  test('a design with no depth is refused by name', () {
    const BeamSection shallow = BeamSection(
      widthMm: 300,
      depthMm: 0,
      coverMm: 40,
      bottomBarMm: 16,
      bottomCount: 4,
      topBarMm: 16,
      topCount: 3,
      stirrupMm: 8,
      stirrupSpacingMm: 150,
      stirrupLegs: 2,
    );
    final List<String> refusals = <String>[];
    final List<BeamRow> rows = beamRowsFromModel(
      model(),
      section: (BeamLine l) => shallow,
      refusals: refusals,
    );
    expect(rows, isEmpty);
    expect(refusals.first, 'X1: no depth in the design');
  });

  generalPlanTests();

  test('the rows feed the bridge and come out as a sheet', () {
    final List<BeamRow> rows = beamRowsFromModel(
      model(),
      section: (BeamLine l) => section,
    );
    final BridgeResult built =
        const PlateBridge().beamSheet(rows: rows, sheetNo: 'S-03');
    expect(built.ok, isTrue, reason: built.message);
    final ExportResult out = const PlateExporter().write(built.plates);
    expect(out.ok, isTrue, reason: out.refusals.join('\n'));
    expect(out.pdfs.single.length, greaterThan(2000));
  });
}

// The general arrangement comes from the model too: every column is one the
// model holds, every beam a span between two of them.
void generalPlanTests() {
  test('the plan is the model\'s own grid and members', () {
    // The sections and the line widths key off the ids the model itself makes,
    // so the model is built twice: once to read its ids, once with them sized.
    final BuildingModel bare = model();
    final BuildingModel m = BuildingModel(
      xSpans: <double>[6.0, 4.0],
      ySpans: <double>[5.0],
      floors: 1,
      storeyHeightM: 3.2,
      columnSectionsMm: <String, (double, double)>{
        for (final ColumnNode c in bare.columns) c.id: (400, 600),
      },
      beamWidthMmPerLine: <String, double>{
        for (final BeamLine l in bare.beamLines) l.name: 300,
      },
    );
    final List<String> refusals = <String>[];
    final GeneralPlanInput? plan =
        generalPlanFromModel(m, title: 'GENERAL ARRANGEMENT', refusals: refusals);
    expect(plan, isNotNull, reason: refusals.join('\n'));
    expect(plan!.xLines.length, 3);
    expect(plan.yLines.length, 2);
    expect(plan.columns.length, m.columns.length);
    // Every beam on the plan is a span the model holds, with its own length.
    final Set<double> lengths = <double>{
      for (final PlanBeam b in plan.beams)
        (b.x1Mm - b.x0Mm) + (b.y1Mm - b.y0Mm),
    };
    expect(lengths.contains(6000), isTrue);
    expect(lengths.contains(4000), isTrue);
    expect(lengths.contains(5000), isTrue);
  });

  test('a column is centred on its intersection, not off it', () {
    final BuildingModel bare = model();
    final BuildingModel m = BuildingModel(
      xSpans: <double>[6.0, 4.0],
      ySpans: <double>[5.0],
      floors: 1,
      columnSectionsMm: <String, (double, double)>{
        for (final ColumnNode c in bare.columns) c.id: (400, 600),
      },
      beamWidthMmPerLine: <String, double>{
        for (final BeamLine l in bare.beamLines) l.name: 300,
      },
    );
    final GeneralPlanInput plan =
        generalPlanFromModel(m, title: 'GA', refusals: <String>[])!!;
    final Set<double> xAxes = <double>{for (final GridLine l in plan.xLines) l.atMm};
    final Set<double> yAxes = <double>{for (final GridLine l in plan.yLines) l.atMm};
    for (final PlanColumn c in plan.columns) {
      // The model gives the axis, not the corner: the column's centre is on it.
      expect(xAxes.contains(c.xMm + c.wMm / 2), isTrue,
          reason: '${c.mark} is not centred on an X axis');
      expect(yAxes.contains(c.yMm + c.hMm / 2), isTrue,
          reason: '${c.mark} is not centred on a Y axis');
    }
    // The panels run axis to axis, which is the same line the columns are
    // centred on: the two agree, and a reader can measure either.
    for (final PlanPanel p in plan.panels) {
      expect(xAxes.contains(p.x0Mm), isTrue);
      expect(yAxes.contains(p.y0Mm), isTrue);
    }
  });

  test('a column with no size in the model is named, not drawn at a guess', () {
    final BuildingModel m = model();
    final List<String> refusals = <String>[];
    final GeneralPlanInput? plan =
        generalPlanFromModel(m, title: 'GENERAL ARRANGEMENT', refusals: refusals);
    expect(plan, isNull);
    expect(refusals.first, contains('have no size in the model'));
    expect(refusals.last, contains('no column with a size'));
  });
}
