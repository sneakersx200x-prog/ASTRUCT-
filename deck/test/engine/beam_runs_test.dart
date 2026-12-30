import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';

// A line the project takes a span out of is two runs, not one member with a
// hole in it. The difference is the number: a member that spans across the hole
// carries a bay that is not under it, and its steel is cut for a length nobody
// built.
void main() {
  BuildingModel model({List<(bool, int, int)>? gaps}) => BuildingModel(
    xSpans: const <double>[5, 5, 5],
    ySpans: const <double>[6, 6],
    floors: 2,
    beamGaps: gaps,
  );

  test('a line with every span is one member, as it was', () {
    final BuildingModel m = model();
    final List<BeamLine> line = m.beamLinesNamed('X1');
    expect(line, hasLength(1));
    expect(line.single.beams, hasLength(3), reason: 'four columns, three spans');
    expect(
      line.single.beams.fold<double>(0, (double s, BeamNode b) => s + b.spanM),
      closeTo(15, 1e-9),
    );
  });

  test('taking a span out makes two runs, and their lengths are the line less '
      'the span that went', () {
    // The middle span of X1: supports 0-1-2-3, the span between 1 and 2.
    final BuildingModel m = model(gaps: <(bool, int, int)>[(true, 0, 1)]);
    final List<BeamLine> line = m.beamLinesNamed('X1');
    expect(line, hasLength(2), reason: 'the line is still one member');
    expect(line[0].name, 'X1a');
    expect(line[1].name, 'X1b');

    final double total = line.fold<double>(
      0,
      (double s, BeamLine l) =>
          s + l.beams.fold<double>(0, (double t, BeamNode b) => t + b.spanM),
    );
    expect(total, closeTo(10, 1e-9), reason: '15 m of line less the 5 m span');

    // No run carries the span that was taken out: each run's spans are its own
    // supports, end to end.
    for (final BeamLine l in line) {
      expect(l.beams, isNotEmpty);
      for (final BeamNode b in l.beams) {
        expect(b.spanM, closeTo(5, 1e-9));
      }
    }
    expect(line[0].supports, hasLength(2));
    expect(line[1].supports, hasLength(2));
  });

  test('the run keeps the line\'s own name for everything that asks the grid', () {
    final BuildingModel m = model(gaps: <(bool, int, int)>[(true, 0, 1)]);
    for (final BeamLine l in m.beamLinesNamed('X1')) {
      expect(l.plainName, 'X1', reason: 'the run lost the line it stands on');
    }
  });

  test('a gap on another line leaves this one whole', () {
    final BuildingModel m = model(gaps: <(bool, int, int)>[(false, 0, 1)]);
    // X1 is not the line the gap is on: it keeps its three spans.
    expect(m.beamLinesNamed('X1'), hasLength(1));
    expect(m.beamLinesNamed('X1').single.beams, hasLength(3));
    // The gap is the last span of Y1, so that line is shorter, not split.
    expect(m.beamLinesNamed('Y1'), hasLength(1));
    expect(m.beamLinesNamed('Y1').single.beams, hasLength(1));
  });
}
