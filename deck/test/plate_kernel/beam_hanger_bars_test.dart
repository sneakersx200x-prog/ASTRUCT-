// Every beam carries a top bar in the span, and the sheet says what it is.
//
// The schedule printed TOP AT SPAN NONE on all eleven beams. The design is not
// wrong - a simply supported span carries sagging moment and needs no top steel
// for it - but the DETAIL is: a stirrup has nothing to close over without a top
// bar, and a bender cannot build the row the sheet prints.
//
// ECP 203-2025 prints no minimum continuous top steel between supports. What it
// prints is the minimum steel of a section in bending (cl 4-2-1-2-4-ج, p.4-10),
// which governs the faces that carry a moment. So the two bars are the trade's
// hangers, at the beam's own top diameter, and the schedule says so in its own
// corner rather than letting a reader assume they were designed.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/plate_kernel/bridge/model_rows.dart';
import 'package:astruct/plate_kernel/bridge/plate_bridge.dart';
import 'package:astruct/plate_kernel/plate_kernel.dart';

const BeamSection _section = BeamSection(
  widthMm: 250,
  depthMm: 600,
  coverMm: 30,
  bottomBarMm: 16,
  bottomCount: 4,
  topBarMm: 12,
  topCount: 3,
  stirrupMm: 8,
  stirrupSpacingMm: 150,
  stirrupLegs: 2,
);

BuildingModel _model() => BuildingModel.forTests(
      xSpans: const <double>[5.0, 5.0],
      ySpans: const <double>[6.0],
      floors: 1,
      storeyHeightM: 3.2,
    );

void main() {
  test('every beam row carries two top bars in the span, not none', () {
    final List<BeamRow> rows =
        beamRowsFromModel(_model(), section: (BeamLine l) => _section);
    expect(rows, isNotEmpty);
    for (final BeamRow r in rows) {
      expect(r.topBarsMidspan, isNotEmpty,
          reason: '${r.mark}: a beam with no top bar in the span cannot hold '
              'its stirrups');
      expect(r.topBarsMidspan.first.count, greaterThanOrEqualTo(2),
          reason: r.mark);
      // The diameter is the beam's own top bar: the hanger adds a bar, not a
      // number the design did not choose.
      expect(r.topBarsMidspan.first.diameterMm,
          r.topBarsSupport.first.diameterMm,
          reason: r.mark);
    }
  });

  test('the schedule has a span column for it', () {
    expect(beamScheduleColumns.any((ScheduleColumn c) => c.heading == 'TOP AT SPAN'),
        isTrue);
  });
}
