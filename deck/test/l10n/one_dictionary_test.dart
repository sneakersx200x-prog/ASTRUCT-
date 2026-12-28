import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The app has one dictionary: `lib/l10n/l10n.dart`.
///
/// It used to have two. A copy lived at `lib/engine/input/text/l10n.dart`, and
/// it defined `ltrRefs` with a regex whose character class had no underscore:
/// `Q_uCol` was split into `Q` and `uCol`, the underscore fell between two
/// isolates and took the paragraph direction, and the identifier printed
/// reversed on an Arabic screen. Every symbol in the app carries an underscore -
/// `f_cu`, `f_y`, `b_j`, `A_s`, `d_e` - so every number the engineer read was
/// reversed.
///
/// The copy was deleted and `ltrRefs` was fixed in the one dictionary. Forty-two
/// branches still carry the old file, and a merge from any of them brings it
/// back: the code that imports it gets the old regex, and nothing fails.
///
/// This is the one guard here that asks what came back rather than what is
/// missing. Every other guard counts something that is not there; a deleted file
/// returning is invisible to all of them, because a file that exists is never
/// reported as absent.
void main() {
  test('the engine has no dictionary of its own', () {
    const copy = 'lib/engine/input/text/l10n.dart';
    expect(
      File(copy).existsSync(),
      isFalse,
      reason: 'the one dictionary is lib/l10n/l10n.dart. $copy was deleted on '
          'purpose: it re-defines ltrRefs with a regex that has no underscore '
          'in its class, so every identifier like f_cu or Q_uCol prints '
          'reversed on an Arabic screen. A branch that still carries it must '
          'not bring it back - delete the file and keep the fix.',
    );
  });

  test('the engine text layer keeps its own name', () {
    // What replaced the copy: language.dart, which holds the enum and the
    // language switch and no dictionary.
    expect(
      File('lib/engine/input/text/language.dart').existsSync(),
      isTrue,
      reason: 'lib/engine/input/text/language.dart is the file that replaced '
          'the dictionary copy. If it is gone too, something removed the whole '
          'text layer rather than just the duplicate.',
    );
  });
}
