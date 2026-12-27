import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/app_state.dart';
import 'package:astruct/l10n.dart';

/// The isolate characters are protection, and a sweep that deletes them looks
/// exactly like a sweep that cleans text: the tests stay green, the diff is
/// small, and the app quietly stops protecting the order of every number in
/// every Arabic line. It happened once, to 24 files, and no guard noticed.
void main() {
  setUp(() => AppState.instance.setLanguage('ar'));

  test('ltrRefs still writes the isolate, not an empty string', () {
    const sentence = 'الغطاء من جدول 4-13 لكل قسم من 1 لـ4 غطاءين';
    final out = ltrRefs(sentence);
    expect(out.contains('\u2066'), isTrue,
        reason: 'the open isolate is gone: the sweep emptied the string');
    expect(out.contains('\u2069'), isTrue,
        reason: 'the close isolate is gone: the sweep emptied the string');
    expect(ltrIsolate('250').startsWith('\u2066'), isTrue);
    expect(ltrIsolate('250').endsWith('\u2069'), isTrue);
  });

  test('the code still holds the isolate escapes, file by file', () {
    var files = 0;
    var refs = 0;
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final src = f.readAsStringSync();
      final n = RegExp(r'u206[69]').allMatches(src).length;
      if (n == 0) continue;
      files++;
      refs += n;
    }
    // Exact numbers, and they only go down. A floor of "twenty files" would
    // let two big files lose every isolate and still pass: the count is the
    // measurement, so it is written down and lowered in the commit that
    // removes any - the same discipline as the isolate ceiling.
    //
    // measured 2026-12-27 after the restore: 22 files / 141 references
    // (24 files / 68 escape references on 7db64aca, before the sweep)
    const filesNow = 22;
    const refsNow = 141;
    // ignore: avoid_print
    print('isolate escapes: $files files / $refs references '
        '/ ceiling: $filesNow files / $refsNow references');
    expect(files, lessThanOrEqualTo(filesNow),
        reason: 'more files carry the isolates than the recorded $filesNow');
    expect(refs, lessThanOrEqualTo(refsNow),
        reason: 'more isolate references than the recorded $refsNow');
    expect(files, greaterThanOrEqualTo(filesNow),
        reason: 'the isolates are disappearing from the code: $files files '
            'hold them, $filesNow did on the day they were restored');
  });
}
