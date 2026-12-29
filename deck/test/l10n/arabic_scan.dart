// The one Arabic a source line may carry: a clause item's letter.
//
// The l10n guards exist so no engine holds a sentence in one language: a word
// typed into code is a word the key table never sees. A clause reference is not
// that word. The 2025 code numbers its items with Arabic letters, and the print
// is «6-11-3-2-2-هـ» and «4-2-5-1-ج» - the letter is part of the number, the
// same way the hyphen is.
//
// So the exception is the pattern and not a list: a letter from أ ب ج د هـ و
// stuck to the end of a hyphenated clause number passes, and every other Arabic
// letter on the line still fails. An allow-list of files would grow in silence
// and would hide the first real violation that lands beside a citation; this
// cannot, because it reads the shape of the text rather than its address.
//
// The letter is any one Arabic letter, not a list of the ones seen so far: the
// clause items run past هـ (4-2-2-7-1-ك is one), and a list would fail on the
// next item somebody cites. The pattern still needs the digits and the hyphen in
// front of it, so a sentence cannot match it by accident.
//
// هـ is two code points (ه then the tatweel ـ). The class matches the ه and
// leaves the tatweel, which is also in the Arabic block and is therefore caught
// as "other Arabic" - so the tatweel is stripped too, right after.
//
// The baseline is written by tool/arabic_baseline.py, and it applies this same
// rule before it records a line: a baseline that counted what this guard skips
// would drift from the guard it exists to serve.
final RegExp arabic = RegExp(r'[\u0600-\u06FF]');

// A clause's item letter belongs to the clause number, whether it is written
// `6-8-3-3-2-أ` or `6-8-3-3-2 (أ)`. The second spelling is how the printed page
// writes it and how a SourceRef quotes it, so it is a citation and not Arabic
// prose: translating it would break the reference, and the register's own gate
// is the guard for references.
final RegExp _citationLetter = RegExp(
  r'\d+(?:-\d+)*(?:-[\u0621-\u064A]|\s*\(\s*[\u0621-\u064A]\s*\))',
);

/// True when the only Arabic on this line is a clause item's letter inside a
/// clause number. Any other Arabic letter makes it false.
/// An item named in words rather than in a number: 'item هـ' and '(ج)' beside a
/// clause. Both are the clause's own letters, and the register's gate is what
/// guards them.
final RegExp _itemLetter = RegExp(r'\bitem\s*[\u0621-\u064A]');
final RegExp _bareItemLetter = RegExp(r'\(\s*[\u0621-\u064A]\s*\)');

bool onlyCitationArabic(String line) => !arabic.hasMatch(
  // The tatweel comes off first: هـ is two code points, and a citation
  // pattern that sees the ه still glued to the tatweel does not match it, so
  // `(هـ)` failed the guard as prose and `(ه)` - what is left after the
  // tatweel is stripped at the end - was never re-read. The order is the rule.
  line
      .replaceAll('\u0640', '')
      .replaceAll(_citationLetter, '')
      .replaceAll(_itemLetter, '')
      .replaceAll(_bareItemLetter, ''),
);

/// The lines of one file that carry Arabic this rule does not allow, as
/// `path:line` - the form the guards print.
///
/// A comment is skipped: the guards have always let a comment say what it likes
/// in either language, and the engines' own pages are explained in Arabic in
/// comments that never reach a screen.
List<String> arabicViolations(String path, List<String> lines) {
  final out = <String>[];
  for (int i = 0; i < lines.length; i++) {
    final line = lines[i];
    if (line.trimLeft().startsWith('//')) continue;
    if (!arabic.hasMatch(line)) continue;
    if (onlyCitationArabic(line)) continue;
    out.add('$path:${i + 1}');
  }
  return out;
}
