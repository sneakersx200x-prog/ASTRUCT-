// A citation's page tag is a comment, never a word.
//
// The tag says where a clause's page came from: read at 800 dpi tonight
// (`page-verified`), taken from the register (`page-from-register`), or not
// known at all (`no-page`). It is ASCII and it is for the reader of the code.
//
// In a string literal it becomes something else: the value is rendered, so
// `[[tag:no-page:]]` prints on the engineer's page. A tag that prints is worse
// than no tag - it looks like part of the sentence and it is not a page number.
//
// So this file holds the one rule the format needs: a tag lives in a comment.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const String _tag = '[[tag:';

/// True when the tag on this line sits inside a quoted string literal: an odd
/// number of quotes before it means the line opened a string and has not closed
/// it yet.
bool insideString(String line) {
  // A comment line opens no string: its apostrophes are the prose's, not a
  // quote's. Counting them here reported nine comment lines as printed tags -
  // `mu'`, `slab's`, `4-81]'s` - and a guard that cries wolf on a correct line
  // is a guard people learn to skip.
  if (line.trimLeft().startsWith('//')) return false;
  final int at = line.indexOf(_tag);
  if (at < 0) return false;
  var quotes = 0;
  for (var i = 0; i < at; i++) {
    if (line[i] == "'" && (i == 0 || line[i - 1] != r'\')) quotes++;
  }
  return quotes.isOdd;
}

void main() {
  test('a page tag is written in a comment, never in a string', () {
    final List<String> printed = <String>[];
    var tags = 0;
    for (final FileSystemEntity e
        in Directory('lib').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      final List<String> lines = e.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (!lines[i].contains(_tag)) continue;
        tags++;
        if (insideString(lines[i])) printed.add('${e.path}:${i + 1}');
      }
    }
    expect(
      printed,
      isEmpty,
      reason: 'a tag inside a string literal prints on the page:\n'
          '${printed.join('\n')}',
    );
    // ignore: avoid_print
    print('citation tags: $tags in comments, ${printed.length} in strings');
  });

  test('the scan tells a comment tag from a printed one', () {
    expect(insideString("// see [[tag:no-page:]] here"), isFalse);
    expect(insideString("const s = 'x [[tag:no-page:]] y';"), isTrue);
    expect(insideString("// [[tag:page-verified:4-63]]"), isFalse);
    // The prose's apostrophe is not a quote: a comment cannot open a string.
    expect(insideString("// the code's ratio [[tag:no-page:]]"), isFalse);
    expect(insideString("/// Eq [4-81]'s factor [[tag:page-from-register:4-62]]"), isFalse);
  });
}
