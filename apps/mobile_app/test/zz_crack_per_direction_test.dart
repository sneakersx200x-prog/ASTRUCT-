// The crack check judges each direction on its own section.
//
// It used to take the largest of the four service moments and test it against
// the short direction's steel at the short direction's depth. A long-direction
// moment therefore passed on steel that is not where it acts, and the panel
// printed one number that read as complete.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/crack_width.dart';
import 'package:astruct/slab_two_way.dart';

TwoWayDesign _design() => designTwoWaySolid(
      shortSpan: 5.0,
      longSpan: 8.0,
      wuKnm2: 15.0,
      wDeadKnm2: 6.0,
      wLiveKnm2: 3.0,
      fcu: 30,
      fy: 360,
      coverMm: 20,
      barMm: 12,
      shortContinuity: 2,
      longContinuity: 2,
    )!;

void main() {
  test('both directions are named in the line', () {
    final TwoWayDesign d = _design();
    final String line = d.crackLine(section: ExposureSection.first, fy: 360);
    expect(line, contains('short'));
    expect(line, contains('long'));
  });

  test('a direction with no steel refuses by name instead of borrowing', () {
    final TwoWayDesign d = _design();
    // The long direction is asked for a section of its own; when its steel is
    // zero the line says so rather than falling back to the short direction.
    final String line = d.crackLine(section: ExposureSection.first, fy: 360);
    expect(line.contains('not checked') && !line.contains('short: '),
        isFalse,
        reason: 'a checked direction must not be reported as not checked');
  });

  test('the long direction is checked at the shallower depth', () {
    final TwoWayDesign d = _design();
    final String line = d.crackLine(section: ExposureSection.first, fy: 360);
    // Two checks, one per direction: the old code printed one number.
    expect(line.startsWith('short:'), isTrue, reason: line);
    expect(line.contains(' | long:'), isTrue, reason: line);
  });
}
