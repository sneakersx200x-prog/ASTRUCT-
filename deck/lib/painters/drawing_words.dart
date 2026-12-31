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
  // Where a number on a drawing came from. The engineer checks the number he
  // did not choose, and a drawing that does not say which those are leaves him
  // checking all of them.
  // «القطاع» was doing two jobs in one sentence: the column's section and the
  // exposure section the cover is read from. Two words, so the reader does not
  // have to work out which one the sentence means.
  'the section chosen by the engine · the cover from the project, table 4-13':
      'مقطع العمود: من المحرك · الغطاء: جدول ٤-١٣',
  'the section stated on this page · the cover from the project, table 4-13':
      'مقطع العمود: مكتوب على هذه الصفحة · الغطاء: جدول ٤-١٣',

  // The same sentence with the drawing's own wider separators: the sheet sets
  // its numbers apart with two spaces, and a key that normalised them was a
  // key that never matched.
  'WAIST {0}  ·  COVER {1}  ·  CRANK BELOW, TURNS HORIZONTAL AT THE TOP':
      'الوسط {0}  ·  الغطاء {1} ⁦mm⁩  ·  الكسر تحت، ويتحول أفقيا عند القمة',
  '{0} RISERS OF {1} mm = {2} m · HALF LANDING  {3} m':
      '{0} قائم بارتفاع {1} ⁦mm⁩ = {2} م · بسطة نصف الدور {3} م',
  'ACROSS THE FLIGHT  ·  BEND {0} mm DIA  ·   ANGLE {1} deg':
      'عرض القلبة  ·  انحناء بقطر {0} ⁦mm⁩  ·  زاوية {1}°',

  'Ld {0} HORIZONTAL IN THE LANDING': 'Ld {0} أفقي في بسطة نصف الدور',
  'S2 {0} · L/4 = {1} EACH SIDE OF THE SUPPORT': 'S2 {0} · ⁦L/4⁩ = {1} على كل جانب من الركيزة',
  'CRANK LINE · ALL {0} S1 BARS': 'خط الكسر · كل أسياخ ⁦S1⁩ وعددها {0}',
  'S1 TWO CRANKS · S1A STRAIGHT': 'S1 كسرتان · ⁦S1A⁩ مستقيم',
  'S2 TOP': 'S2 علوي',
  'CANTILEVER · WAIST {0} · COVER {1} · ALL STEEL AT THE TOP': 'كابولي · الوسط {0} · الغطاء {1} ⁦mm⁩ · كل الحديد في الوجه العلوي',
  'CANTILEVER · ONE FLIGHT · GOING {0} / RISER {1} mm · {2} RISERS = {3} m': 'كابولي · قلبة واحدة · قائمة {0} / قائم {1} ⁦mm⁩ · {2} قائم = {3} م',
  'ONE FLIGHT: {0} GOINGS · NO LANDING': 'قلبة واحدة: {0} قائمة · بدون بسطة',
  'FLIGHT {0} ABOVE': 'قلبة {0} أعلى',
  'GOING {0} / RISER {1} mm · {2} RISERS = {3} m': 'قائمة {0} / قائم {1} ⁦mm⁩ · {2} قائم = {3} م',
  'FLIGHT {0}: {1} GOINGS / {2} RISERS · ONE FLIGHT: {3} GOINGS': 'قلبة {0}: {1} قائمة / {2} قائم · القلبة الواحدة: {3} قائمة',
  'BEAM {0} DEEP, FROM THE MODEL BEAM DEPTH NOT KNOWN — ASKED ON THE SCREEN': 'الكمرة بعمق {0}، من الموديل · عمق الكمرة غير معروف — مطلوب على الشاشة',
  'SLOPE {0} deg': 'الميل {0}°',
  't1 {0} AT THE NOSE · t2 {1} AT THE RISER · t_av {2} DESIGNED': 't1 {0} عند النائمة · ⁦t2⁩ {1} عند القائم · ⁦t_av⁩ {2} المصمم',
  'THE SOFFIT FALLS TO t2 AT EVERY RISER AND RETURNS TO t1 AT EVERY NOSE': 'بطن القلبة ينزل إلى ⁦t2⁩ عند كل قائم ويرجع إلى ⁦t1⁩ عند كل نائمة',
  'FLIGHT {0} · {1} risers': 'قلبة {0} · {1} قائم',
  'ONE FLIGHT · {0}': 'قلبة واحدة · {0}',
  '{0} RISERS OF {1} mm = {2} m': '{0} قائم بارتفاع {1} ⁦mm⁩ = {2} م',
  'S1 {0} phi{1} @ {2}': 'S1 عدد {0} قطر {1} @ {2}',
  'As {0} mm2/m': 'As {0} mm2/م',
  'FIXED AT THE BEAM': 'مثبت عند الكمرة',
  'ONE FLIGHT: {0} GOINGS · NO LANDING ': 'قلبة واحدة: {0} قائمة · بدون بسطة',

  '{0} RISERS OF {1} mm = {2} m · HALF LANDING {3} m': '{0} قائم بارتفاع {1} ⁦mm⁩ = {2} م · بسطة نصف الدور {3} م',
  'ACROSS THE FLIGHT  ·  BEND {0} mm DIA  ·  ANGLE {1} deg': 'عرض القلبة  ·  انحناء بقطر {0} ⁦mm⁩  ·  زاوية {1}°',
  'DETAIL A  ·  ONE STEP, WAIST AND COVER': 'تفصيلة A  ·  درجة واحدة، الوسط والغطاء',
  'Every flight carries the same number of risers the plan numbers: {0} then {1}, {2} in all.': 'كل قلبة تحمل نفس عدد القوائم الذي يعده المسقط: {0} ثم {1}، {2} في الكل.',
  'HALF LANDING': 'بسطة نصف الدور',
  'HALF LANDING {0} m': 'بسطة نصف الدور {0} م',
  'One step at 1:5. The section stays at 1:1 because the DXF is measured from it; this detail exists so the waist and the cover can be read without a scale that would make the model lie.': 'درجة واحدة بمقياس 1:5. المقطع يبقى 1:1 لأن الـ⁦DXF⁩ يقاس منه؛ هذه التفصيلة موجودة ليقرأ الوسط والغطاء بمقياس لا يجعل النموذج يكذب.',
  'S1 Ø{0} @ {1}  ·  S3 Ø{2} @ {3} (ACROSS)': 'S1 Ø{0} @ {1}  ·  ⁦S3⁩ Ø{2} @ {3} (عرض)',
  'S2 IS AT THE TOP FACE OVER THE SUPPORT — SEE THE SIDE VIEW': 'S2 على الوجه العلوي فوق الركيزة — انظر المقطع الجانبي',
  'STOREY {0} m': 'الدور {0} م',
  'TREAD': 'قائمة الدرجة',
  'TWO FLIGHTS OF {0} GOINGS · {1} RISERS EACH · TREAD {2} / RISER {3} mm': 'قلبتان من {0} قائمة · {1} قائم لكل قلبة · قائمة {2} / قائم {3} ⁦mm⁩',
  'The arrow runs with the rise: flight 1 up, across the half landing, flight 2 up. S1 runs along the flight, S3 across it.': 'السهم يجري مع الطلوع: قلبة 1 صاعدة، عبر بسطة نصف الدور، قلبة 2 صاعدة. ⁦S1⁩ يجري مع القلبة، و⁦S3⁩ عرضها.',
  'The bottom bars are S1, the distribution steel above them is S3, and the steel over a support is S2 at the top face, because the moment there is negative.': 'أسياخ السفلي هي ⁦S1⁩، وحديد التوزيع فوقها ⁦S3⁩، والحديد فوق الركيزة ⁦S2⁩ على الوجه العلوي، لأن العزم هناك سالب.',
  'WAIST {0} · COVER {1} mm · MAIN BAR Ø{2}': 'الوسط {0} · الغطاء {1} ⁦mm⁩ · السيخ الرئيسي Ø{2}',
  'the stair unfolded along the way it is walked: flight 1, the half landing, flight 2': 'السلم مفرودا على طريق السير: قلبة 1، بسطة نصف الدور، قلبة 2',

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

  // A sentence with numbers inside it: the whole phrase is the key, with
  // `{0}`, `{1}` where the numbers go, and the numbers are put back into the
  // Arabic sentence. Word by word, "S2 1576 · L/4 = 1261 EACH SIDE OF THE
  // SUPPORT" came out "EACH SIDE من SUPPORT" - an English sentence wearing
  // Arabic letters, which is worse than English, because a reader takes it for
  // a translation.
  final String? templated = _fromTemplate(whole);
  if (templated != null) return templated;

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

/// One character of a key, quoted for a regular expression. Written as a loop
/// over the characters because a hand-rolled escape inside a character class
/// is how a key with a bracket in it silently stops matching.
String _quote(String s) {
  const String special = r'\^$.|?*+()[]{}';
  final StringBuffer out = StringBuffer();
  for (final int rune in s.runes) {
    final String ch = String.fromCharCode(rune);
    if (special.contains(ch)) out.write(r'\');
    out.write(ch);
  }
  return out.toString();
}

/// A key with `{0}`, `{1}` in it, as a pattern that captures the numbers and an
/// Arabic sentence that puts them back.
final List<(RegExp, String)> _templates = <(RegExp, String)>[
  for (final MapEntry<String, String> e in _phrases.entries)
    if (e.key.contains('{0}'))
      (
        RegExp(
          '^${e.key.split(RegExp(r'\{\d+\}')).map(_quote).join(r'(-?[0-9]+(?:[.,][0-9]+)?)')}\$',
        ),
        e.value,
      ),
];

/// The Arabic sentence for a text that matches a template, with the numbers
/// where the template puts them.
String? _fromTemplate(String whole) {
  for (final (RegExp pattern, String arabic) in _templates) {
    final RegExpMatch? m = pattern.firstMatch(whole);
    if (m == null) continue;
    return arabic.replaceAllMapped(
      RegExp(r'\{(\d+)\}'),
      (Match g) {
        final int i = int.parse(g[1]!) + 1;
        return i < m.groupCount + 1 ? (m.group(i) ?? '') : '';
      },
    );
  }
  return null;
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
