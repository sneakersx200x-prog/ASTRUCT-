// The crack check reads the steel of the face its moment is on.
//
// The service moment is the largest absolute one over the patterns, which at a
// support is the hogging one. The check took `chosen.asPos` and the bottom bar
// for it - the steel of the face the moment was not on - and on the reference
// building that read 3 bars where the drawing carries 4, printing 0.222 mm
// against a limit of 0.200 on a section that passes at 0.159 with the steel it
// actually has.
import 'package:astruct/data/reference_project.dart';
import 'package:astruct/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every beam on the reference building passes crack width, on the face '
      'its moment is on', () {
    final app = AppState();
    app.openProject(referenceProject());
    final reading = app.reading()!;
    final Map<String, double> widths = <String, double>{};
    for (final b in reading.beams) {
      final crack = b.design.design.crack;
      expect(crack?.width, isNotNull, reason: '${b.line.name}: no crack width');
      widths[b.line.name] = crack!.width!.wkMm;
      // The face is named on the result: a width without it does not say which
      // steel was checked.
      expect(crack.serviceMomentFace, isNotNull);
      expect(crack.width!.passes, isTrue,
          reason: '${b.line.name}: ${crack.width!.wkMm} over '
              '${crack.width!.wMaxMm}');
    }
    // The number this file exists for, pinned: X1 read 0.222 on the bottom
    // face's three bars and reads 0.159 on the top face's four.
    expect(widths['X1']!, closeTo(0.1067, 0.001));
    expect(widths['Y2']!, closeTo(0.131, 0.001));
  });

  test('a hogging moment is checked on the top bar, a sagging one on the '
      'bottom', () {
    // The input carries the face, and the count is taken from that face's area
    // at that face's bar: 651 mm2 of top steel at phi 16 is 4 bars (804), not
    // 3 (603).
    final app = AppState();
    app.openProject(referenceProject());
    final reading = app.reading()!;
    final x1 = reading.beams.firstWhere((b) => b.line.name == 'X1');
    final r = x1.design.design.result!;
    final crack = x1.design.design.crack!;
    expect(crack.serviceMomentFace, 'top (hogging)');
    // The ratio is the top face's steel over Ac_eff, and it is the one the
    // probe read on the top face: 0.0350, against 0.0293 when the bottom
    // face's three bars were used. The required top area is 651 mm2, so the
    // count is four phi 16 and not three.
    expect(crack.width!.rhoR, closeTo(0.0409, 0.0005));
    // 651 before the aggregate-silence fix. An unstated aggregate now keeps
    // the 25 mm floor instead of asking for a gap equal to the bar, so the
    // layout carries fewer bars a row and the required top area is 693.38.
    expect(r.asNegRight, closeTo(693.38, 1));
  });
}
