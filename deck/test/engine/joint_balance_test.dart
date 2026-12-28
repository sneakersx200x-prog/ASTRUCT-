// Every joint: what the column path carries against what the beam lines
// deliver at the same node. The count, the worst gap and where it is.
//
// P is ColumnLocation.reactionKN - what the column is designed on. Sigma Q is
// the two beam lines' reactions at that column's own support, at the frame's
// load (his Q), which is the load the columns carry. One number per joint, on
// one load, so a gap is a gap and not two conventions.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/loads/beam_loads.dart';
import 'package:astruct/engine/design/misc/frame3_for_model.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';

BuildingModel _model() {
  final Project project = Project(name: 'joint balance');
  project.setValue('slab', 'fcu', 30);
  project.setValue('slab', 'fy', 400);
  return BuildingModel(
    xSpans: const <double>[5, 5, 5],
    ySpans: const <double>[6, 6],
    floors: 3,
    inputs: ProjectInputs(
      project: project,
      beamWidthMm: 250,
      columnLeastDimensionMm: 500,
    ),
  );
}

const ColumnsConfig _config = ColumnsConfig(
  fcu: 30,
  fy: 400,
  nFloors: 3,
  hGroundM: 3.0,
  hTypicalM: 3.0,
  topEndCase: ColumnEndCase.one,
  bottomEndCase: ColumnEndCase.one,
);

void main() {
  test('how many joints are unbalanced, and where', () {
    final BuildingModel m = _model();
    final ColumnsDesign d = modelColumnDesign(m, _config);
    // ignore: avoid_print
    print('locations ${d.locations.length} groups ${d.groups.length} '
        'refusal ${d.refusal}');
    // The frame's own axial, which the column design does not read today.
    final Frame3Envelope e = frame3Envelope(m, fcuMpa: 30);
    // ignore: avoid_print
    print('frame axials: ${e.columnAxialsKN.length} columns, '
        'sample ${e.columnAxialsKN.entries.take(3).map((x) => "${x.key}=${x.value.toStringAsFixed(1)}").join(", ")}');
    var frameOff = 0;
    var frameWorst = 0.0;
    String frameWhere = '';
    var joints = 0;
    var off = 0;
    var worst = 0.0;
    String worstWhere = '';
    var worstP = 0.0;
    var worstQ = 0.0;
    // The design walks the model's columns in order, so the pair is by
    // position: ColumnLocation.id is the design's own numbering, not the
    // model's column id.
    for (var li = 0; li < d.locations.length && li < m.columns.length; li++) {
      final ColumnLocation loc = d.locations[li];
      final ColumnNode c = m.columns[li];
      final BeamLine? xLine = m.beamLines
          .cast<BeamLine?>()
          .firstWhere((l) => l != null && l.name == 'X${c.j + 1}', orElse: () => null);
      final BeamLine? yLine = m.beamLines
          .cast<BeamLine?>()
          .firstWhere((l) => l != null && l.name == 'Y${c.i + 1}', orElse: () => null);
      if (xLine == null || yLine == null) continue;
      final BeamLineDesign? xd = designBeamLineWithLoads(m, xLine, fcu: 30, fy: 400);
      final BeamLineDesign? yd = designBeamLineWithLoads(m, yLine, fcu: 30, fy: 400);
      if (xd == null || yd == null) continue;
      final int? xi = xLine.supportIndexOf(c);
      final int? yi = yLine.supportIndexOf(c);
      if (xi == null || yi == null) continue;
      final List<double> ex = reactionEnvelope(xLine, xd.frameLoadKNm);
      final List<double> ey = reactionEnvelope(yLine, yd.frameLoadKNm);
      if (xi >= ex.length || yi >= ey.length) continue;
      joints++;
      final double p = loc.reactionKN;
      final double q = ex[xi] + ey[yi];
      final double? axial = e.columnAxialsKN['${c.id}@0'];
      if (axial != null) {
        final double pf = axial / m.floors;
        final double g = pf - q;
        if (g.abs() > 1.0) frameOff++;
        // ignore: avoid_print
        print('  ${c.id}: frame ${pf.toStringAsFixed(1)} vs Q '
            '${q.toStringAsFixed(1)} gap ${g.toStringAsFixed(1)} '
            '(${(g / q * 100).toStringAsFixed(1)}%)');
        if (g.abs() > frameWorst.abs()) {
          frameWorst = g;
          frameWhere = 'C${c.id} frame ${pf.toStringAsFixed(1)} vs Q '
              '${q.toStringAsFixed(1)}';
        }
      }
      final double gap = p - q;
      if (gap.abs() > 1.0) off++;
      if (gap.abs() > worst.abs()) {
        worst = gap;
        worstWhere = 'C${loc.id} (${c.id})';
        worstP = p;
        worstQ = q;
      }
    }
    // The three totals, side by side: what the columns carry, what the beam
    // lines deliver, and what was put on the beams. If the first and the third
    // do not agree the frame is losing or inventing load; if the second and the
    // third do not agree, the two-line method is not the frame.
    var sumAxial = 0.0;
    for (final ColumnNode c in m.columns) {
      final double? a = e.columnAxialsKN['${c.id}@0'];
      if (a != null) sumAxial += a;
    }
    var sumApplied = 0.0;
    for (final BeamLine line in m.beamLines) {
      final BeamLineDesign? d2 =
          designBeamLineWithLoads(m, line, fcu: 30, fy: 400);
      if (d2 == null) continue;
      for (final b in line.beams) {
        sumApplied += d2.frameLoadKNm * b.spanM * m.floors;
      }
    }
    var sumLines = 0.0;
    for (var li = 0; li < d.locations.length && li < m.columns.length; li++) {
      final ColumnNode c = m.columns[li];
      final BeamLine? xl = m.beamLines
          .cast<BeamLine?>()
          .firstWhere((l) => l != null && l.name == 'X${c.j + 1}', orElse: () => null);
      final BeamLine? yl = m.beamLines
          .cast<BeamLine?>()
          .firstWhere((l) => l != null && l.name == 'Y${c.i + 1}', orElse: () => null);
      if (xl == null || yl == null) continue;
      final BeamLineDesign? xd2 = designBeamLineWithLoads(m, xl, fcu: 30, fy: 400);
      final BeamLineDesign? yd2 = designBeamLineWithLoads(m, yl, fcu: 30, fy: 400);
      if (xd2 == null || yd2 == null) continue;
      final int? xi2 = xl.supportIndexOf(c);
      final int? yi2 = yl.supportIndexOf(c);
      if (xi2 == null || yi2 == null) continue;
      final List<double> ex2 = reactionEnvelope(xl, xd2.frameLoadKNm);
      final List<double> ey2 = reactionEnvelope(yl, yd2.frameLoadKNm);
      if (xi2 >= ex2.length || yi2 >= ey2.length) continue;
      sumLines += ex2[xi2] + ey2[yi2];
    }
    // ignore: avoid_print
    print('TOTALS: columns ${sumAxial.toStringAsFixed(1)} kN | '
        'beam lines per floor ${sumLines.toStringAsFixed(1)} kN '
        '(x${m.floors} = ${(sumLines * m.floors).toStringAsFixed(1)}) | '
        'applied ${sumApplied.toStringAsFixed(1)} kN | '
        'columns-applied ${(sumAxial - sumApplied).toStringAsFixed(1)} | '
        'lines-applied ${(sumLines * m.floors - sumApplied).toStringAsFixed(1)} '
        '(${((sumLines * m.floors - sumApplied) / sumApplied * 100).toStringAsFixed(1)}%)');
    // ignore: avoid_print
    print('FRAME P vs Q: joints off by more than 1 kN: $frameOff of $joints, '
        'worst $frameWhere (${frameWorst.toStringAsFixed(1)} kN)');
    print('joints $joints, off by more than 1 kN: $off, worst $worstWhere '
        'P ${worstP.toStringAsFixed(1)} vs Q ${worstQ.toStringAsFixed(1)} '
        'gap ${worst.toStringAsFixed(1)} kN '
        '(${worstQ <= 0 ? "-" : (worst / worstQ * 100).toStringAsFixed(1)}%)');
  });
}
