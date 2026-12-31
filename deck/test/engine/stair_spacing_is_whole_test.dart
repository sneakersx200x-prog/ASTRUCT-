// Every stair spacing the drawing prints is a whole millimetre.
//
// `stair_drawings.dart:2255` prints the distribution bar as
// `@ ${distSpacing.round()}`, and a `.round()` rounds to the nearest, so a
// fractional spacing would go UP half the time - and a spacing wider than the
// one the area asked for prints less steel than the design needs. The rounding
// that matters is the one at the source: the stair's own `_spacingFor` floors to
// the 25 mm grid, then caps at 200 and floors at 50, and every one of those
// keeps a whole number. This test holds the printed value to that: if a mark
// ever carries a fractional spacing, the printer's `.round()` has become a
// decision instead of a formality, and this fails.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/data/reference_project.dart' show referenceProject;
import 'package:astruct/engine/design/stair/stair_detailing.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/state/app_state.dart';

void main() {
  test('no stair mark carries a fractional spacing for the printer to round',
      () {
    final Project p = referenceProject();
    p.setValue('cover', 'slab', 25.0);
    final AppState app = AppState(webFonts: false)..openProject(p);
    final StairDetail? detail = app.reading()?.stairDetail;
    expect(detail, isNotNull, reason: 'the app marks the bay, so there is a stair');
    expect(detail!.marks, isNotEmpty);

    // The nosing bar is the one mark whose "spacing" is not a centre-to-centre
    // pitch: it is one bar per step, so its spacing is the going itself and a
    // fractional going is the geometry, not a number to round. It is excluded
    // by name, with the reason, rather than quietly left out.
    final List<StairBarMark> pitched = <StairBarMark>[
      for (final StairBarMark m in detail.marks)
        if (m.shape != 'nosing') m,
    ];
    final List<String> fractional = <String>[
      for (final StairBarMark m in pitched)
        if (m.spacingMm != m.spacingMm.roundToDouble())
          '${m.mark}: ${m.spacingMm}',
    ];
    expect(fractional, isEmpty,
        reason: 'a fractional spacing is a number the drawing rounds to the '
            'nearest, which widens it half the time:\n${fractional.join('\n')}');
    // The grid the source floors to, spelled here so a change to it is a test
    // that fails rather than a spacing nobody notices.
    for (final StairBarMark m in pitched) {
      expect(m.spacingMm % 5, 0,
          reason: '${m.mark} sits off the 5 mm grid the stair floors to');
    }
    // And the distribution bar the section prints - the one at
    // stair_drawings.dart:2255 - is the whole number that line rounds.
    final StairBarMark dist = detail.marks.firstWhere(
      (StairBarMark m) => m.shape == 'distribution' || m.mark == 'S3',
      orElse: () => throw StateError('no distribution bar on the stair'),
    );
    expect(dist.spacingMm, dist.spacingMm.roundToDouble());
  });
}
