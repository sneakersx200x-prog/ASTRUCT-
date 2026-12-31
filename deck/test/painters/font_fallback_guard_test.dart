// No TextStyle in the app asks for a face without a face that can draw Arabic.
//
// `fontFamily: 'Inter'` on its own is a label in Arabic printed as a row of
// empty boxes: Inter has no Arabic glyphs, and the text was there all along.
// It happened in the water section, and a sweep of `lib/` found nineteen more
// sites. A rule with exceptions is not a rule, and this is the third time the
// same mistake appeared somewhere new - so it is a guard, not a habit.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The block a `fontFamily:` belongs to: the enclosing `TextStyle(`, or the
/// statement it sits in when it is built some other way.
String _owner(String source, int at) {
  // The innermost call the line sits in - `TextStyle(` or a `copyWith(` that
  // builds one - found by walking back to the nearest unclosed bracket and
  // forward to its partner. The first version looked for the nearest
  // `TextStyle(` above the line, which on the theme's own helper was a
  // `TextStyle` two calls earlier, and the fallback it does set was read as
  // missing.
  int depth = 0;
  int open = -1;
  for (int i = at; i > 0; i--) {
    if (source[i] == ')') depth++;
    if (source[i] == '(') {
      if (depth == 0) {
        open = i;
        break;
      }
      depth--;
    }
  }
  if (open == -1) return '';
  depth = 0;
  for (int i = open; i < source.length; i++) {
    if (source[i] == '(') depth++;
    if (source[i] == ')') {
      depth--;
      if (depth == 0) return source.substring(open, i + 1);
    }
  }
  return source.substring(open);
}

void main() {
  test('every fontFamily in lib asks for an Arabic fallback', () {
    final RegExp family = RegExp(r'fontFamily\s*:');
    final List<String> bad = <String>[];
    for (final FileSystemEntity e in Directory('lib').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      final String s = e.readAsStringSync();
      for (final RegExpMatch m in family.allMatches(s)) {
        final String block = _owner(s, m.start);
        // A painter that takes a `fontFamily` and passes it on is not a face
        // asked for here: the TextStyle inside it is where the fallback has to
        // be, and the guard reads that one where it stands.
        if (!block.startsWith('TextStyle(') &&
            !block.startsWith('copyWith(') &&
            !block.contains('fontFamilyFallback')) {
          continue;
        }
        if (block.contains('fontFamilyFallback')) continue;
        final int line = s.substring(0, m.start).split('\n').length;
        bad.add('${e.path}:$line');
      }
    }
    expect(
      bad,
      isEmpty,
      reason: 'a face with no Arabic fallback prints Arabic as empty boxes:\n'
          '${bad.join('\n')}',
    );
  });

  // The hole the first version left: a painter that takes a style from outside
  // and uses it as it stands. The caller's face is Latin, the label is Arabic,
  // and the boxes are back - inside a file whose own TextStyles all carry a
  // fallback, so the guard above saw nothing. `arabicReady` is the one door.
  test('a painter that takes a style from outside passes it through arabicReady', () {
    final List<String> bad = <String>[];
    // All of `lib`, not the painters: `widgets/bidi_text` draws the shaped
    // text and took its style from the caller as it stood, and two screens
    // took a theme face and drew with it. A guard on the symptom, not on a
    // folder - the first version watched `lib/painters` and the hole was in
    // the widget that draws every Arabic line.
    for (final FileSystemEntity e in Directory('lib').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      final String s = e.readAsStringSync();
      final bool takesStyle = s.contains('final TextStyle? ') || s.contains('final TextStyle ?');
      if (!takesStyle) continue;
      if (s.contains('arabicReady(')) continue;
      bad.add(e.path);
    }
    expect(
      bad,
      isEmpty,
      reason: 'a painter takes a style from its caller and uses it as it '
          'stands; an Arabic label set in a Latin face prints empty boxes. '
          'The fix is one line at the top of paint(): '
          'arabicReady(labelStyle) instead of (labelStyle ?? TextStyle()), '
          'and an import of drawing_words.dart:\n'
          '${bad.join('\n')}',
    );
  });

  // A guard that reads nothing passes. The painters folder is where a new
  // drawing lands, and a drawing is exactly what arrives without its author
  // knowing this rule exists - so the number of files read is checked, and a
  // file that arrives is read by the test above without anyone adding it to a
  // list.
  test('the guard is reading the painters folder, not an empty list', () {
    final List<String> painters = <String>[
      for (final FileSystemEntity e in Directory('lib/painters').listSync())
        if (e is File && e.path.endsWith('.dart')) e.path,
    ];
    expect(painters.length, greaterThanOrEqualTo(40),
        reason: 'lib/painters holds ${painters.length} files: either the folder '
            'moved and this guard reads nothing, or a whole drawing was deleted');
  });
}
