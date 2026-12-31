// A note that says a field is empty, behind a test that only proved it was not
// a positive number.
//
// The shape is old and it keeps coming back: `if (x <= 0)` with a sentence that
// says the field was not entered. A zero that someone typed is not an absent
// field, and the reader is sent to fill something that already holds a number.
// It was fixed five times in this tree, each time in one place, because a
// search by wording finds one wording at a time.
//
// The scan is narrow on purpose. A guard that fails on every sentence with a
// "not" in it fails on the engineering guides too, and a guard that fails on
// everything is the same as a guard that fails on nothing. So it looks for the
// three things together: a comparison against zero, a message about a field
// being absent, and no sign that the number that was tested is printed.
import 'dart:io';

/// One place where a note names a cause its guard did not test.
class EnteredZeroHit {
  EnteredZeroHit(this.file, this.line, this.message);

  final String file;
  final int line;
  final String message;

  String get key => '$file\t$message';

  @override
  String toString() => '$file:$line  $message';
}

/// The sentences that claim a field is absent.
final RegExp _absent = RegExp(
  r'not entered|not set\b|not stated|is missing|مش مدخل|غير مدخل|مش محدد|مش متحدد|ناقص مدخل',
  caseSensitive: false,
);

/// The guards that test a number rather than a presence.
final RegExp _comparison = RegExp(r'<=\s*0|<\s*0\b|isNaN');

/// Evidence that the number under test is printed with the sentence.
final RegExp _printsTheNumber = RegExp(r'\{0\}|\$\{|toStringAsFixed');

final RegExp _literal = RegExp(r"'[^']*'|\x22[^\x22]*\x22");

/// Every hit under [root], which is the `lib` directory of the app.
List<EnteredZeroHit> scanEnteredZero(String root, {bool strict = true}) {
  final List<EnteredZeroHit> hits = <EnteredZeroHit>[];
  final Directory dir = Directory(root);
  if (!dir.existsSync()) return hits;
  for (final FileSystemEntity e in dir.listSync(recursive: true)) {
    if (e is! File || !e.path.endsWith('.dart')) continue;
    hits.addAll(scanSource(e.path, e.readAsStringSync(), strict: strict));
  }
  hits.sort((EnteredZeroHit a, EnteredZeroHit b) => a.key.compareTo(b.key));
  return hits;
}

/// The hits in one file's text. Separate so a test can plant a case.
///
/// [strict] is the real shape: a note about an absent field. The loose pass
/// drops that filter and keeps every note behind a comparison, which is how the
/// sentences this guard deliberately does not read stay counted: a note about a
/// result ("not computed", "no area yet") is not the defect today, and it would
/// be if someone wrote it about an input. The loose list is frozen and only
/// shrinks, so one of them cannot quietly become the defect.
List<EnteredZeroHit> scanSource(String path, String source,
    {bool strict = true}) {
  final List<EnteredZeroHit> hits = <EnteredZeroHit>[];
  final List<String> lines = source.split('\n');
  for (int i = 0; i < lines.length; i++) {
    final String line = lines[i];
    if (line.trimLeft().startsWith('//')) continue;
    // A comparison inside a sentence is prose, not a guard: the dictionary's
    // own "0.20 < theta <= 0.30" is a clause, and flagging it would teach the
    // reader to ignore this list.
    if (line.trimLeft().startsWith("'") || line.trimLeft().startsWith('"')) {
      continue;
    }
    if (!_comparison.hasMatch(line)) continue;
    if (!line.contains('if (') && !line.contains('? ') && !line.contains(': ')) {
      continue;
    }
    // The sentence that belongs to this guard: one of the next few lines.
    final List<String> window =
        lines.sublist(i, i + 6 > lines.length ? lines.length : i + 6);
    for (int j = 0; j < window.length; j++) {
      if (window[j].trimLeft().startsWith('//')) continue;
      final Match? m = _literal.firstMatch(window[j]);
      if (m == null) continue;
      final String text = m.group(0)!;
      // A sentence that names the test it came from is the fix, not the defect
      // - but only if it names the same test. "Not above zero" is `<= 0`;
      // beside `< 0` it is a different claim about a different number.
      if (text.contains('not above zero')) {
        if (_comparison.firstMatch(line)?.group(0)?.replaceAll(' ', '') ==
            '<=0') {
          continue;
        }
        hits.add(EnteredZeroHit(path, i + 1, text.substring(1, text.length - 1)));
        break;
      }
      if (strict && !_absent.hasMatch(text)) continue;
      final String upTo = window.sublist(0, j + 1).join(' ');
      if (_printsTheNumber.hasMatch(text) || _printsTheNumber.hasMatch(upTo)) {
        continue;
      }
      hits.add(EnteredZeroHit(path, i + 1, text.substring(1, text.length - 1)));
      break;
    }
  }
  return hits;
}
