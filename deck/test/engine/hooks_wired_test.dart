// The guard on the engine's translation hooks.
//
// `test/engine/flutter_test_config.dart` wires `translateKey` and `arabicOf` to
// the dictionary before any test in this directory runs. If that file is
// deleted, renamed, moved, or its wiring removed, every engine test still
// compiles and almost all of them still pass - they just print English where
// they should print the reader's language, and nothing complains. This test is
// the complaint.
//
// It fails when either hook is back to identity, which is the state an engine
// test starts in when nobody wires it.
import 'package:astruct/engine/input/text/language.dart';
import 'package:flutter_test/flutter_test.dart';

/// A sentence the dictionary carries in both languages. Its English and its
/// Arabic share no word, so a hook that returns its input cannot pass by luck.
const String _officeNote =
    'the code is silent on a plain-concrete layer: chapters 1-9 were mapped '
    'and none is about plain concrete. Sized as site practice, not as a code '
    'check';

void main() {
  tearDown(() => currentLanguage = 'en');

  test('translateKey is wired to the dictionary, not left as identity', () {
    currentLanguage = 'ar';
    expect(
      translateKey(_officeNote),
      contains('الخرسانة العادية'),
      reason: 'translateKey returned its input: the engine test hooks are not '
          'wired, so every translated sentence in these tests prints English',
    );
    currentLanguage = 'en';
    expect(translateKey(_officeNote), contains('plain concrete'));
  });

  test('arabicOf is wired to the dictionary, not left as identity', () {
    // arabicOf is a plain lookup and does not read currentLanguage: it is the
    // hook `SourceRef` uses to translate an office note inside an Arabic line.
    expect(
      arabicOf(_officeNote),
      contains('الخرسانة العادية'),
      reason: 'arabicOf returned its input: an office note inside an Arabic '
          'line would print English inside an Arabic sentence',
    );
    expect(arabicOf('a sentence the dictionary does not carry'),
        'a sentence the dictionary does not carry',
        reason: 'arabicOf must return what it was given when it has no entry, '
            'not an empty string');
  });
}
