// The width row has two sentences, and the branch that picks between them is
// the place a row can take the passing one for ever.
//
// A row that printed the passing sentence on a failing frame would be green,
// would pass "the row has a note", and would be a lie on a page that goes to
// site. So the three assertions are: the passing row does not carry the failing
// clause's sentence, the failing row does, and the two sentences are not the
// same string. The third is the one that matters: if both branches returned the
// same text, the first two would pass and one of the two keys would be dead code.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/frame/frame_joint_checks.dart';
import 'package:astruct/engine/design/frame/seismic_frame_geometry.dart';
import 'package:astruct/engine/design/seismic/seismic_engine.dart' show DuctilityLevel;
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';

/// The sentence the failing width row carries and the passing one does not.
const String _outside = 'outside 6-8-2';
const String _outsideAr = 'بره';

void main() {
  setUp(() => useLanguageForSession('ar'));

  test('a width that fits prints the passing sentence and not the failing one',
      () {
    // 250 against the lesser of (300 + 600) and 600: it fits.
    final FrameGeometry fits = seismicFrameWidth(
      beamWidthMm: 250,
      beamDepthMm: 600,
      columnWidthMm: 300,
      alongX: true,
    );
    expect(fits.ok, isTrue);
    final String ar = fits.note;
    final String filled = trf(ar, fits.noteArgs);
    expect(filled, isNot(contains(_outside)),
        reason: 'a passing row carried the sentence that says the frame is '
            'outside 6-8-2: $filled');
    expect(filled, contains('250'),
        reason: 'the row did not fill its own numbers into the sentence: '
            '$filled');
  });

  test('a width that does not fit prints the failing sentence', () {
    // 700 against the lesser of (300 + 600) and 600: over it.
    final FrameGeometry over = seismicFrameWidth(
      beamWidthMm: 700,
      beamDepthMm: 600,
      columnWidthMm: 300,
      alongX: true,
    );
    expect(over.ok, isFalse);
    final String filled = trf(over.note, over.noteArgs);
    expect(filled, contains(_outsideAr),
        reason: 'a failing row printed the passing sentence: $filled');
  });

  test('the two sentences are not the same string', () {
    // The assertion the other two stand on: a branch whose halves are one
    // string is a branch with a dead key, and both rows would read the same.
    final FrameGeometry fits = seismicFrameWidth(
      beamWidthMm: 250,
      beamDepthMm: 600,
      columnWidthMm: 300,
      alongX: true,
    );
    final FrameGeometry over = seismicFrameWidth(
      beamWidthMm: 700,
      beamDepthMm: 600,
      columnWidthMm: 300,
      alongX: true,
    );
    expect(fits.note, isNot(over.note),
        reason: 'the passing and failing width rows carry one sentence, so one '
            'of the two dictionary keys is dead');
  });

  test('the row the frame screen prints carries both, in both languages', () {
    final List<FrameJointCheck> rows = frameElementChecks(
      grade: DuctilityLevel.adequate,
      beamWidthMm: 700,
      beamDepthMm: 600,
      columnWidthMm: 300,
      beamAxisOffsetMm: 0,
    );
    final FrameJointCheck width = rows.firstWhere((FrameJointCheck c) => c.key == 'g2');
    expect(width.state, FrameJointCheckState.failed);
    final String ar = width.noteIn(arabic: true);
    final String en = width.noteIn(arabic: false);
    expect(ar, isNot(en), reason: 'the two languages print one string');
    expect(ar, contains('6-8-2'),
        reason: 'the Arabic row lost its clause when the sentence moved to the '
            'dictionary: $ar');
    expect(ar, isNot(contains('outside 6-8-2')),
        reason: 'the Arabic row is printing the English sentence: $ar');
  });
}
