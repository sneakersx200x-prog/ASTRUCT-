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
    // Measured on 7db64aca: 24 files, 68 references. A sweep took it to zero
    // and every test still passed, which is why this one exists. The number
    // may go up; it may not fall to nothing.
    // ignore: avoid_print
    print('isolate escapes: $files files / $refs references');
    expect(files, greaterThanOrEqualTo(20),
        reason: 'the isolate escapes are disappearing from the code: '
            '$files files hold them, 24 did on 7db64aca');
  });
}
