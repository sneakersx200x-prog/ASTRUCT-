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
// هـ is two code points (ه then the tatweel ـ), so it is written out first in
// the letter group: a single-character class would match the ه and leave the
// tatweel behind as "other Arabic", which is the bug this comment is here to
// stop someone reintroducing.
final RegExp arabic = RegExp(r'[\u0600-\u06FF]');

final RegExp _citationLetter = RegExp(r'\d+(?:-\d+)*-(?:هـ|[أبجدهوو])');

/// True when the only Arabic on this line is a clause item's letter inside a
/// clause number. Any other Arabic letter makes it false.
bool onlyCitationArabic(String line) => !arabic.hasMatch(
  line.replaceAll(_citationLetter, ''),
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
