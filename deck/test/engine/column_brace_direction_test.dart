// The bracing question is asked per direction, and the row says which answer
// it used and which one it is still waiting for.
//
// A building is braced by the walls that carry the horizontal force in that
// direction, and it can have them in X and not in Y. One H0 is used about both
// axes today, so the pair is reduced to the longer one - and the row says so,
// because an engineer who knows his building has walls in X reads "unbraced"
// as the app being wrong unless the row tells him which direction it means.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';

ColumnsConfig _config({
  BraceState x = BraceState.unknown,
  BraceState y = BraceState.unknown,
  bool conditions = false,
}) => ColumnsConfig(
  fcu: 30,
  fy: 420,
  braceX: x,
  braceY: y,
  braceWallsConcrete: conditions,
  braceSymmetric: conditions,
  braceNoLargeOpenings: conditions,
  braceNoSuddenStiffness: conditions,
  braceUniformLoads: conditions,
);

void main() {
  test('braced in X and unbraced in Y is designed on the unbraced state, and '
      'the row says why', () {
    final ColumnsConfig c = _config(
      x: BraceState.braced,
      y: BraceState.unbraced,
      conditions: true,
    );
    expect(c.braceResolved, BraceState.unbraced);
    expect(c.isBraced, isFalse);
    final String note = c.braceNote ?? '';
    expect(note, contains('X'));
    expect(note, contains('Y'));
    expect(note, contains('designed on the unbraced'));
  });

  test('a direction nobody answered keeps the design unknown, and the note '
      'names the direction and what to answer', () {
    final ColumnsConfig c =
        _config(x: BraceState.unknown, y: BraceState.unbraced);
    expect(c.braceResolved, BraceState.unknown);
    final String note = c.braceNote ?? '';
    expect(note, contains('not stated in direction X'));
    expect(note, contains('say whether the building is braced'));
  });

  test('braced in both directions, with the conditions confirmed, is braced '
      'and carries no note', () {
    final ColumnsConfig c = _config(
      x: BraceState.braced,
      y: BraceState.braced,
      conditions: true,
    );
    expect(c.braceResolved, BraceState.braced);
    expect(c.braceNote, isNull);
    expect(c.lambdaLimit, 15);
  });

  test('a braced claim without the five conditions is still unknown', () {
    final ColumnsConfig c = _config(x: BraceState.braced, y: BraceState.braced);
    expect(c.braceResolved, BraceState.unknown);
    expect(c.isBraced, isFalse);
    expect(c.lambdaLimit, 10);
  });

  test('every sentence the screen shows is one language, not two', () {
    // A sentence that names an Arabic table inside an English clause came back
    // from the merge as a run of text with two scripts in it, and the bidi
    // reordering broke it on a phone. The engineer reads one language, so a
    // string carries Arabic letters or Latin ones and never both. Table and
    // clause numbers stay Latin inside either.
    final List<String> shown = <String>[
      kEffectiveLengthUnstated,
      kEffectiveLengthDash,
      kEffectiveLengthTopNotInTable,
      kEffectiveLengthBottomNotInTable,
      kEffectiveLengthManualInvalid,
      kEffectiveLengthBelowTable,
      kEffectiveLengthTableBraced,
      kEffectiveLengthTableUnbraced,
      kEffectiveLengthManual,
      _config(x: BraceState.unknown, y: BraceState.unbraced).braceNote!,
      _config(x: BraceState.braced, y: BraceState.unbraced, conditions: true)
          .braceNote!,
    ];
    final RegExp arabic = RegExp(r'[\u0600-\u06FF]');
    final RegExp latin = RegExp(r'[A-Za-z]');
    for (final String text in shown) {
      expect(
        arabic.hasMatch(text) && latin.hasMatch(text),
        isFalse,
        reason: 'two scripts in one sentence: $text',
      );
    }
  });

  test('the bracing note names the direction it is waiting for', () {
    final String note =
        _config(x: BraceState.unknown, y: BraceState.unbraced).braceNote!;
    expect(note, contains('direction X'));
    expect(note, isNot(contains('direction Y')));
  });
}
