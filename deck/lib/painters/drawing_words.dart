// The words a drawing prints, in the reader's language.
//
// A painter has no widget tree and no context, so the dictionary is out of its
// reach: it used to draw its own English - PLAN, SIDE VIEW, STEP 6, GOING 297,
// and the five steel notes the workshop works from - inside an Arabic screen.
// The reader then translated in his head while checking a bar call, which is
// exactly where a misread number is expensive.
//
// So the drawing's words live here, and a painter asks this file for them. The
// bar marks stay as they are: S1, S2, Ld, T, R, mm and the numbers are marks,
// not words, and a mark translated is a mark the workshop cannot find.
import 'package:flutter/material.dart';

import 'package:astruct/l10n/l10n.dart';

/// The whole phrases first: a phrase translated word by word comes out in the
/// wrong order often enough to be worth writing down once.
const Map<String, String> _phrases = <String, String>{
  'tension face': 'وش الشد',
  'f_ct of Eq [4-88]': 'f_ct من [4-88]',
  'PLAN': 'مسقط',
  'SIDE VIEW': 'مقطع جانبي',
  'SECTION': 'مقطع',
  'ELEVATION': 'واجهة',
  'DETAIL': 'تفصيلة',
  'UP': 'طلوع',
  'RISE': 'ارتفاع',
  'CRANK': 'كسر',
  'STEP': 'درجة',
  'GOING': 'قائمة',
  'RISER': 'قائم',
  'SLOPE': 'الميل',
  'deg': '°',
  'WAIST': 'وسط',
  'COVER': 'غطا',
  'LANDING': 'بسطة',
  'RUN': 'الطول',
  'HORIZONTAL': 'أفقي',
  'VERTICAL': 'رأسي',
  'TOP': 'القمة',
  'BELOW': 'تحت',
  'TURNS': 'بيتحول',
  'AT THE': 'عند',
  'LINE': 'خط',
  'ALL': 'كل',
  'BARS': 'أسياخ',
  'BAR': 'سيخ',
  'ONE FLIGHT': 'قلبة واحدة',
  'FLIGHT': 'قلبة',
  'GOINGS': 'قائمة',
  'RISERS': 'قائم',
  'STEPS': 'درجة',
  'STRAIGHT': 'مستقيم',
  'TWO': 'اتنين',
  'CRANKS': 'كسر',
  'NO': 'بدون',
  'AND': 'و',
  'IN THE': 'في',
  'OF': 'من',
  'THE': '',
  'ON': 'على',
  'WITH': 'بـ',
  'MM': 'مم',
  'mm': 'مم',
  'm': 'م',
};

/// A drawing's word, in the language the page is in.
///
/// The phrase is looked up whole first; then each word of it, with the numbers,
/// the punctuation and the bar marks left where they are. A word this file does
/// not know is left as it came, and the guard test names it rather than letting
/// an English word stand on an Arabic drawing.
String drawingText(String en) {
  final String whole = en.trim();
  if (whole.isEmpty) return en;
  if (!isArabic) return en;
  final String? phrase = _phrases[whole];
  if (phrase != null) return phrase;

  // Word by word, keeping what is not a word: the numbers, the separators and
  // the marks (S1, Ld, T, R, ⌀, Ø).
  final StringBuffer out = StringBuffer();
  // One word at a time: a run with the spaces in it was looked up whole and
  // never found, which left `HORIZONTAL IN THE LANDING` in English.
  final RegExp token = RegExp(r'[A-Za-z]+');
  int at = 0;
  for (final RegExpMatch m in token.allMatches(whole)) {
    out.write(whole.substring(at, m.start));
    final String word = m.group(0)!;
    if (_mark.hasMatch(word)) {
      out.write(word);
    } else {
      final String? single = _phrases[word] ?? _phrases[word.toUpperCase()];
      if (single != null) {
        if (single.isNotEmpty) {
          if (out.isNotEmpty && !out.toString().endsWith(' ')) out.write(' ');
          out.write(single);
        }
      } else {
        out.write(word);
      }
    }
    at = m.end;
  }
  out.write(whole.substring(at));
  // A double space where a dropped word was: the drawing prints it as one.
  return out.toString().replaceAll(RegExp(' +'), ' ').trim();
}

/// A bar mark or an abbreviation: printed as it is, in either language.
final RegExp _mark = RegExp(
  r'^(S\d+[A-Z]?|S\d+[A-Z]?\s?BARS|Ld|Lb|T|R|R\d+|C\d+|B\d+|H\d+|mm|MPa|kN|m)$',
);

/// The words a drawing can print, for the test that keeps a painter from
/// writing an English sentence into an Arabic sheet.
Map<String, String> get drawingWords => _phrases;

/// The faces a drawing falls back to when its own face has no Arabic glyphs.
///
/// Inter, Roboto and the sheet's Latin face have none of them an Arabic glyph,
/// and a label set in them prints a row of empty boxes: the words were there
/// all along. NotoSansArabic first, then the app's own Arabic family.
const List<String> kArabicFallback = <String>[
  'NotoSansArabic',
  'IBM Plex Sans Arabic',
];

/// A style that can draw Arabic, whatever face it was given.
///
/// A caller's style is a face and a size, not a promise that the face carries
/// Arabic. Every painter that takes a style from outside passes it through
/// here, so the fallback is added once and a style that brings its own keeps
/// it. The guard test refuses a painter that takes a `TextStyle?` and does not
/// use this.
TextStyle arabicReady(TextStyle? base) => (base ?? const TextStyle())
    .copyWith(fontFamilyFallback: base?.fontFamilyFallback ?? kArabicFallback);
