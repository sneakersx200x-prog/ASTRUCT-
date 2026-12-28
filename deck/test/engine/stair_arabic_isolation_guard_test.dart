// A red guard, kept red on purpose until the directional helper lands.
//
// An Arabic row in this app is drawn in a right-to-left paragraph, and that
// alone is not enough: the number and its unit detach, and "14.1 mm" prints as
// "mm 14.1". The fix is to hold every Latin or numeric run in its own isolate
// (U+2066 ... U+2069) where the sentence is drawn. That helper is ltrRefs, and
// on this branch it is still `String ltrRefs(String s) => s;` - it returns the
// sentence untouched, so nothing is isolated and the row reads wrong.
//
// This test says so out loud instead of leaving the defect to be found on a
// screen. It goes green the day ltrRefs isolates. It must NOT be made to pass by
// editing this test, and it must not be deleted: it is the only thing here that
// records that the Arabic rows are not finished.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';

void main() {
  // ltrRefs is the Arabic page's helper and answers only on an Arabic page, so
  // the language is set here rather than left to whatever the last test left
  // behind. Without it the helper returns the sentence untouched and this guard
  // would fail for the wrong reason.
  setUp(() => useLanguageForSession('ar'));

  test(
    'ltrRefs isolates a Latin run, so a unit stays with its number',
    () {
    final isolated = ltrRefs('الترخيم 14.1 mm مقابل 10.0 mm');
    expect(
      isolated,
      contains('\u2066'),
      reason:
          'ltrRefs returns the sentence untouched on this branch. The Arabic '
          'rows are not finished until it isolates each Latin and numeric run. '
          'This failure is the state of the work, not a broken test.',
    );
    // And the isolation is around the run, not the sentence: the Arabic outside
    // it is untouched.
    expect(isolated, contains('الترخيم'));
    },
  );
}
