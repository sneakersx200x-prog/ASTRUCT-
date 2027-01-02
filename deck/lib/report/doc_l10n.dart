import 'dart:io' show Platform;

import 'package:astruct/l10n/l10n.dart';
import '../engine/design/schedule/schedule_engine.dart';

/// The language of the document, which is not the language of the interface.
///
/// He asked for both: «التقارير تتعمل عربي و انجليزي و انا اختار». A man reading
/// the app in English may hand a sheet to an Arabic-speaking site engineer, and
/// the other way round, so the sheet carries its own language, chosen once and
/// passed down to every writer as a parameter. Nothing here reads
/// AppState.instance.language or the platform locale: a report that changed
/// language because a phone was set to Arabic is the bug this exists to stop.
///
/// The key is the English sentence, the same convention lib/l10n.dart uses, so a
/// phrase that already has an Arabic translation there is not typed twice. A
/// missing entry returns the English rather than an empty line, and the test
/// beside this file refuses a missing entry instead of leaving it to be seen.
class DocLang {
  const DocLang._();

  static const String english = 'en';
  static const String arabic = 'ar';

  /// The stored value, or English for anything that is not 'ar'.
  static String of(String? code) => code == arabic ? arabic : english;

  static bool isArabic(String lang) => of(lang) == arabic;
}

/// The Arabic of one phrase, or null when this file has no entry for it.
///
/// [docAr] is the report's own dictionary. [translations] is lib/l10n.dart's,
/// read as a second source: a sentence that already carries an Arabic
/// translation for a screen is the same sentence on paper, and two copies of it
/// are two translations that drift.
String? docArabicOf(String en) => docAr[en] ?? translations[en];

/// The Arabic of a sentence the writer assembled at runtime, with the numbers in
/// it cut to `{}` before the lookup. A citation is such a sentence - "punching
/// 357, shear 281, flexure 226" is the engine's numbers inside the sheet's own
/// words - and a direct lookup would miss every one of them.
String? docSentenceArabic(String en) {
  final direct = docArabicOf(en);
  if (direct != null) return direct;
  final ar = _canon[_canonSlots(_canonNumbers(en))];
  if (ar == null) return null;
  // The dictionary holds the sentence with its numbers cut to `{}`, and the
  // sentence in hand has the numbers: they go back in, in the order they were
  // cut. Without this the sheet prints the braces - "الإجمالي {} kg" - which
  // is worse than the English it replaced.
  final List<String> numbers =
      _numberRun.allMatches(en).map((m) => m.group(0)!).toList();
  var i = 0;
  return ar.replaceAllMapped(
    RegExp(r'\{\}'),
    (m) => i < numbers.length ? numbers[i++] : '',
  );
}

/// One phrase in the document's language.
/// Every sentence an Arabic sheet was asked for and the dictionary did not
/// have. A miss is silent in production - the sheet prints English rather than
/// nothing - and loud in a test, because a sheet that prints an English line on
/// an Arabic page is a defect the reader sees and the build does not.
final Set<String> docMissingTemplates = <String>{};

/// True in `flutter test`, false in a built app.
bool get _inTest => Platform.environment.containsKey('FLUTTER_TEST');

/// Whether a missing sentence throws. A test that wants the whole list at once
/// turns it off and reads [docMissingTemplates] afterwards: a check that stops
/// at the first miss reports one sentence per run.
/// A miss is recorded, not thrown: a reference like `Eq 4-66` or `p.6-6` is
/// not a sentence, and the sheets print references through the same lookup.
/// The coverage test reads [docMissingTemplates] and reports every one of them.
bool docTrThrowOnMissing = false;

String docTr(String lang, String en) {
  if (!DocLang.isArabic(lang)) return en;
  // The lookup cuts the numbers to {} first: a sheet writes "Ø12 @ 280 mm" and
  // the dictionary carries "Ø{} @ {} mm", and asking for the literal sentence
  // would miss every row whose words are its own but whose numbers are the
  // engine's.
  final String? ar = docSentenceArabic(en);
  if (ar != null) return ar;
  // A code is not a sentence: `M+`, `q`, `qcu` are symbols the sheet prints as
  // they are, and asking the dictionary for them would report every formula on
  // every sheet as a missing translation.
  if (!en.contains(' ') && en.length <= 4) return en;
  // A reference is not a sentence. `6-2-1-2-3` and `p.6-6` are printed as
  // they are on every stair sheet, and asking the dictionary for them reported
  // whole sheets as missing translations. A word with a digit in it and no
  // space is a reference: a sentence is words.
  if (!en.contains(' ') && RegExp(r'[0-9]').hasMatch(en)) return en;
  {
    docMissingTemplates.add(en);
    if (_inTest && docTrThrowOnMissing) {
      throw StateError('an Arabic sheet asked for a sentence the dictionary '
          'does not have: "$en". Every sentence a sheet can print is a key in '
          'doc_l10n.dart; a missing one prints English on an Arabic page.');
    }
  }
  return en;
}

/// A phrase with slots. The numbers keep the order the Arabic sentence wants,
/// not the order the English one had, because the Arabic is a whole sentence
/// and not a word-for-word replacement.
String docTrf(String lang, String en, List<String> args) {
  var s = docTr(lang, en);
  for (var i = 0; i < args.length; i++) {
    s = s.replaceAll('{$i}', args[i]);
  }
  return s;
}

/// The engine's refusal keys and the sentences they stand for.
///
/// An engine hands the report a key - `beam.refusal.loads` - because the key is
/// what a screen resolves and a sheet prints sentences. The key is turned into
/// its English sentence here and that sentence goes through the same lookup as
/// every other line, so an Arabic sheet prints Arabic and an English sheet never
/// prints a key. A key with no entry comes back as itself, which is visible on
/// the page rather than silent.
const Map<String, String> docKeys = <String, String>{
  'beam.refusal.grades':
      'the concrete and steel grades are not entered ({0}), and the section '
          'depth and its steel are computed from them. Set the grades in the '
          'project and this page designs itself',
  'beam.refusal.loads':
      'the loads are not entered, so the line carries no load and is not '
          'designed',
  'beam.refusal.cover':
      'the concrete cover is not entered, and the section depth and the bar '
          'positions are read from it. Enter the cover in the project and this '
          'page designs itself',
  'beams.no_panel':
      'the span on {0} has no slab beside it, so there is no load share to take '
          'from it. This span is designed on its own weight if we give it zero, '
          'so the line refuses instead of inventing a number',
};

/// The Arabic form of a counted noun, by the count's own rule.
///
/// One takes the singular, two the dual, three to ten the plural, and eleven
/// and up the singular again - the rule the language uses and the one the cover
/// of every Arabic report prints. A single "sheets" entry printed "4 ورقة" on
/// the first page a client sees, which is why this is a function and not a
/// dictionary line.
String docCountAr(
  int n, {
  required String one,
  required String two,
  required String few,
}) {
  if (n == 1) return one;
  if (n == 2) return two;
  if (n >= 3 && n <= 10) return few;
  return one;
}

/// How many sheets, in the sheet's language and its own grammar.
///
/// One place, so the English "1 sheet" and the Arabic four cases are one rule
/// and not four call sites that drift.
String docSheets(String lang, int n) {
  if (DocLang.isArabic(lang)) {
    return docCountAr(
      n,
      one: 'ورقة',
      two: 'ورقتان',
      few: 'ورقات',
    );
  }
  return n == 1 ? 'sheet' : 'sheets';
}

/// A keyed sentence with its slots, in the sheet's language.
String docKeyf(String lang, String key, List<String> args) =>
    docTrf(lang, docKeys[key] ?? key, args);

/// A sentence the writer assembled at runtime: the numbers in it are cut back to
/// `{0}`, `{1}` … and the sentence is looked up as a template, so a row that
/// says "required 4 bars, 16 mm" and the same row on another project saying
/// "required 6 bars, 20 mm" are one entry and not two.
///
/// This is how the writers that interpolate directly - `'required ${n} bars'` -
/// are translated without rewriting eight thousand lines of them. A template
/// that is not in the dictionary comes back as the sentence itself, which is
/// visible on the page and caught by the coverage test.
final RegExp _numberRun = RegExp(r'\d+(?:[.\-/×,\u060CΦφ]\d+)*');

/// A run of slots, with only punctuation between them, is one slot: the key
/// written from a source literal says `{}{}` where the sentence prints '4-2-5-1'
/// and the writer cuts it into two numbers, and the same sentence at runtime
/// says `{}` because the whole clause number is one run. Both sides are put
/// through this before they are compared, so a key never misses because of how
/// many numbers a clause reference happens to contain.
final RegExp _slotRun = RegExp(r'(\{\}[\s\-/×,.\u060C]*)+');

String _canonNumbers(String s) => s.replaceAll(_numberRun, '{}');
String _canonSlots(String s) => s.replaceAll(_slotRun, '{}');

/// The dictionary as it is looked up: keys and values through the same two
/// cuts, so a key and the sentence it was written from meet in the middle.
final Map<String, String> _canon = () {
  final m = <String, String>{};
  for (final e in docAr.entries) {
    m.putIfAbsent(
      _canonSlots(_canonNumbers(e.key)),
      // The value is kept as it was written: canonising it collapsed the spaces
      // around each `{}`, and the numbers then landed glued to the words -
      // "الثقب357" instead of "الثقب 357".
      () => e.value,
    );
  }
  return m;
}();

/// The Arabic of a sentence the writer assembled at runtime, or null when this
/// file has no entry for it.
String? _sentenceArabic(String en) {
  final direct = docArabicOf(en);
  if (direct != null) return direct;
  return _canon[_canonSlots(_canonNumbers(en))];
}

/// A writer that appends a note to a finished sentence ('... the same engine.
/// $kSeismicNote') hands over two sentences in one string, and the dictionary
/// carries each of them. This translates what it can and leaves what it cannot:
/// a half-translated line is visible on the page and named by the leak test,
/// which is better than the whole line going back to English.
String? _bySentence(String en) {
  // The longest opening that is in the dictionary wins, and what is left is
  // translated the same way. A note a writer appended after a finished sentence
  // is exactly this: the dictionary carries the sentence, and the tail is either
  // another entry or is left as it is, visible and named by the leak test.
  for (
    var cut = en.lastIndexOf('. ');
    cut > 0;
    cut = en.lastIndexOf('. ', cut - 1)
  ) {
    final head = en.substring(0, cut + 1);
    final headArabic = _sentenceArabic(head);
    if (headArabic == null) continue;
    final tail = en.substring(cut + 1).trim();
    final tailArabic = _sentenceArabic(tail) ?? _bySentence(tail) ?? tail;
    return '$headArabic $tailArabic';
  }
  return null;
}

/// The Arabic of a sentence with its numbers in place, or the sentence itself
/// when nothing matches.
String docTrSentence(String lang, String en) {
  if (!DocLang.isArabic(lang)) return en;
  final slots = _numberRun.allMatches(en).map((m) => m.group(0)!).toList();
  final arabic = _sentenceArabic(en) ?? _bySentence(en);
  if (arabic == null) {
    // A sentence assembled at run time that nothing matches is the same defect
    // as a key with no entry, and it printed English without a word in the log:
    // the four the reference project's report prints took this path, and a
    // guard reading the log saw nothing. The filters are [docTr]'s, for the
    // same reason: a symbol with no space and four letters or fewer is not a
    // sentence, and a reference with a digit and no space is not a sentence.
    final bool isSymbol = !en.contains(' ') && en.length <= 4;
    final bool isReference =
        !en.contains(' ') && RegExp(r'[0-9]').hasMatch(en);
    // Already in Arabic: the sheet handed this function a sentence it had
    // translated itself, and there is nothing missing about it. A label under
    // twenty characters is a heading or a unit, not a sentence.
    final bool alreadyArabic = RegExp('[\u0621-\u064A]').hasMatch(en);
    final bool isSentence =
        en.length >= 20 && RegExp('[A-Za-z]{3,}').hasMatch(en);
    if (!isSymbol && !isReference && !alreadyArabic && isSentence) {
      docMissingTemplates.add(en);
    }
    return en;
  }
  var out = arabic;
  for (final v in slots) {
    if (!out.contains('{}')) break;
    out = out.replaceFirst('{}', v);
  }
  return out;
}

/// Why a member is not computed, said in the sheet's language.
///
/// The reader hands over a code (continuity, load) and never a sentence: a
/// sentence written in the reader prints in one language on every sheet. An
/// unknown code is printed as it came, so a code nobody taught this file is
/// visible on the page instead of vanishing.
String docGap(String lang, String code) {
  const Map<String, String> en = <String, String>{
    'continuity': 'end continuity (0, 1 or 2) is not entered',
    'load': 'the design load is not entered',
  };
  const Map<String, String> ar = <String, String>{
    'continuity': 'استمرارية الطرف — 0 أو 1 أو 2 — غير مدخلة',
    'load': 'حمل التصميم غير مدخل',
  };
  if (DocLang.isArabic(lang)) return ar[code] ?? code;
  return en[code] ?? code;
}

/// Every phrase the report writers print, in Arabic.
///
/// Keyed by the English sentence. A sentence that has slots carries `{0}`, `{1}`
/// in the order the numbers were written in the English, and the Arabic places
/// those same slots where its own word order wants them.
const Map<String, String> docAr = {
  // The beam and column notes that were Arabic inside the engines. The key is
  // the English sentence the row already carried, so the two languages cannot
  // drift: one string, printed in the page's language.
  'the largest moment over every case the frame solved, and the case that '
      'produced it: the design moment is that one':
      'أكبر عزم في كل الحالات اللي الإطار حلها، والحالة اللي طلّعته: عزم التصميم هو ده',
  'no lateral case reached this column, so the design fell back to the plane '
      'frame and the moment carries no case name':
      'مفيش حالة أفقية وصلت للعمود ده، فالتصميم رجع للإطار المستوي والعزم مالوش اسم حالة',
  'the storey forces sum to the base shear: the analysis closes':
      'قوى الأدوار بتجمع على قاعدة القص: التحليل بيقفل',
  'the storey forces do not sum to the base shear: every number carried from '
      'this run is suspect':
      'قوى الأدوار مش بتجمع على قاعدة القص: كل رقم جاي من الرن ده مشكوك فيه',
  'clause 6-8-2-3-1 is written for a beam in a frame detailed for adequate '
      'ductility, and this beam is not one':
      'البند 6-8-2-3-1 مكتوب لكمرة في إطار مفصّل لمطاوعة كافية، والكمرة دي مش كده',
  'the quarter is met on the steel the engine holds, and the ratio is 1.00 '
      'because no curtailment is drawn: the span carries the same steel as the '
      'face. REVIEW until a cut is represented':
      'الربع متحقق على التسليح اللي المحرك شايله، والنسبة 1.00 لأن مفيش كمس مرسوم: '
      'البحر شايل نفس تسليح الوش. مراجعة لحد ما الكمس يتمثّل',
  'the clause asks for at least half: {0} kNm positive against {1} kNm negative '
      'at the face':
      'البند بيطلب النص على الأقل: {0} kNm موجب مقابل {1} kNm سالب عند الوش',
  'the part added after the finishes: {8} mm against {9} mm (L/{10}, Eq {11})':
      'الجزء المضاف بعد التشطيبات: {8} مم مقابل {9} مم (حد \u2066L/{10}\u2069، معادلة \u2066{11}\u2069)',
  'the part added after the finishes: {8} mm, and its limit is not chosen: '
      'cl. 4-3-1-2 prints L/480 (Eq 4-78) where the adjoining elements are '
      'affected by the deflection and L/240 (Eq 4-79) where they are not, '
      'p.4-63 - the answer is on the slab page, and until it is given the '
      'numbers above are not a verdict':
      'الجزء المضاف بعد التشطيبات: {8} مم، وحدّه لسه مش متحدد: البند 4-3-1-2 بيطبع '
      'L/480 (معادلة 4-78) لما العناصر الملاصقة بتتأثر بالترخيم، وL/240 (معادلة 4-79) '
      'لما ما بتتأثرش، ص.4-63، والإجابة على صفحة البلاطة',
  // The separator between two limbs of a requirement, which is a word like any
  // other: «و» and a comma in Arabic, "and" in English.
  ', and ': '، و',
  // The wind exposure category, on the sheet that names it: the sentence the
  // log found once it started recording the run-time path too.
  'C, large obstructions, the centres of large cities · table (7-3) p.7-88':
      'C، عوائق كبيرة، مراكز المدن الكبيرة · جدول (7-3) ص.7-88',

  // The other side of each ternary in element_summary: the sentence a sheet
  // prints when the design refused a member, which no render of a clean project
  // reaches.
  'one row per beam line the model draws, flexure and shear from the line its own load was applied to':
      'صف لكل خط كمرة الموديل بيرسمه، والعزم والقص من الخط اللي حمله اتطبّق عليه',
  'one row per column pad, sized on the bearing pressure the soil report states':
      'صف لكل قاعدة عمود، متحددة على ضغط التحمّل اللي تقرير التربة بيقوله',
  'the ties between the pads, one row per run':
      'كمرات الربط بين القواعد، صف لكل بحر',

  // Twelve sentences the sheets ask for and the dictionary did not hold. Four of
  // them print on the reference project's report and eight wait on sheets that
  // project does not build - a stair, a ribbed panel, a circular column - so
  // they leak the first time one of those is printed. The list is every docTr
  // literal in lib/report that has no entry, not only the four a render showed.
  'NO SECTION: the diameter or the bars are not entered, so the sheet has no section to draw.':
      'مفيش مقطع: القطر أو الأسياخ مش مدخلة، فالورقة مالهاش مقطع يترسم.',
  'Every number on this sheet is a field of the circular column design. A check that was never compared is printed as not computed, and no number stands in its place.':
      'كل رقم على الورقة دي حقل من تصميم العمود الدائري. والفحص اللي ما اتقارنش '
          'بيتطبع «مش محسوب»، ومفيش رقم بيقف مكانه.',
  'one row per column group the frame gave a moment to; a column the analysis did not reach is not on this sheet and is named on the checks page. M_d is the envelope of the column line, not the storey the band stands on, so two bands of one column can print one moment':
      'صف لكل مجموعة أعمدة الإطار إداها عزم؛ والعمود اللي التحليل ماوصلهوش مش على '
          'الورقة دي ومسمّى على صفحة الفحوصات. و\u2066M_d\u2069 غلاف خط العمود، '
          'مش الدور اللي الشريحة واقفة عليه، فشريحتين من عمود واحد ممكن يطبعوا '
          'عزم واحد.',
  'Eq (3-1) 1.40 dead and 1.60 live; Eq (3-2) 1.50 of both under it':
      'معادلة (3-1): \u20661.40\u2069 ميت و\u20661.60\u2069 حي؛ ومعادلة '
          '(3-2): \u20661.50\u2069 من الاتنين لو الحي أقل من كده',
  'the share each beam takes is the practice of the two-way panel; the clause sends a crossing grid to an elastic analysis and prints no coefficients':
      'نصيب كل كمرة من ممارسة البلاطة العاملة في الاتجاهين؛ والبند بيحوّل الشبكة '
          'المتقاطعة لتحليل مرن وما بيطبعش معاملات',
  'The panel meets the dimensional limits the app holds.':
      'البلاطة مستوفية الحدود الهندسية اللي التطبيق ماسكها.',
  'This panel is outside the one-way engine: its thickness is checked and its moments are not designed here.':
      'البلاطة دي بره محرك الاتجاه الواحد: سماكتها بتتفحص وعزومها مش بتتصمم هنا.',
  'waist on the slope, steps and half landing':
      'سماكة الشاحط على الميل، والدرج، ونص البسطة',
  'soffit of both flights and the face of every riser':
      'بطن الشاحطين ووش كل قائمة',
  'The design, the checks, and where each number came from':
      'التصميم والفحوصات ومنين كل رقم جاي',
  'ECP 203-2025 · the flight, the landing and the bars, and the clause or the formula behind every number':
      'الكود 203-2025 · الشاحط والبسطة والأسياخ، والبند أو المعادلة اللي ورا كل رقم',
  'The source column names the clause and the printed page the number was read from. A row this app computed says "app formula" and does not borrow a clause number for it, and a row nothing established prints a dash.':
      'عمود المصدر بيسمّي البند والصفحة المطبوعة اللي الرقم اتقرا منها. والصف اللي '
          'التطبيق حسبه بيقول «معادلة التطبيق» وما بيستعيرش رقم بند، والصف اللي '
          'محدش أثبته بيطبع شرطة.',
  'The bars the 250 mm spacing forces put {0} % on the section, against the {1} % the clause allows at this column\'s place in the frame. This is a ceiling the bars can pass while the section\'s own ceiling still holds, and the answer is a bigger section, not fewer bars.{2}':
      'الحديد الذي يفرضه تباعد ٢٥٠ مم يضع {0}٪ على المقطع، مقابل {1}٪ التي يسمح بها البند في موضع هذا العمود من الإطار. هذا سقف يتجاوزه الحديد مع بقاء سقف المقطع سليماً، والحل مقطع أكبر لا أسياخ أقل.{2}',
  'The grid draws {0} lines in X and {1} of them resist: {2} are not part of the lateral system in this direction.':
      'ترسم الشبكة {0} خطاً في X، و{1} منها مقاوم: {2} ليست جزءاً من النظام المقاوم في هذا الاتجاه.',
  'The grid draws {0} lines in Y and {1} of them resist: {2} are not part of the lateral system in this direction.':
      'ترسم الشبكة {0} خطاً في Y، و{1} منها مقاوم: {2} ليست جزءاً من النظام المقاوم في هذا الاتجاه.',
  'The minimum steel is {0} mm2/m and the moment gives {1} mm2/m: the steel is above the minimum.':
      'الحد الأدنى للحديد {0} مم²/م، والعزم بيدّي {1} مم²/م — فالحديد زيادة على الحد الأدنى.',
  'The minimum steel is {0} mm2/m and it governs: the moment gives {1} mm2/m, which is less. The steel carried is the minimum itself.':
      'الحد الأدنى للحديد {0} مم²/م هو الحاكم — العزم بيدّي {1} مم²/م، وهو أقل. الحديد المسلّح هو الحد الأدنى نفسه.',
  'Governing': 'الحاكم',

  // The beam's bearing and lateral rows: two checks the engine made and no
  // page printed.
  'BEARING AND LATERAL STABILITY':
      'التحمل والاستقرار الجانبي',
  'Lateral stability':
      'الاستقرار الجانبي',
  'Bearing at the support':
      'التحمل عند الركيزة',
  'NOT CHECKED':
      'غير مفحوص',
  'no section was sized, so nothing governed the depth':
      'لم يُصمَّم قطاع، فلم يحكم العمق شيء',
  'cl 6-3-1-7: not checked, the unbraced lateral length is not held':
      'بند 6-3-1-7: غير مفحوص، الطول الحر جانبيًا غير مُدخل',
  'cl 6-3-1-7: the unbraced length of the compression zone against the clause limit, {0}':
      'بند 6-3-1-7: الطول الحر لمنطقة الضغط مقابل حد البند، ⁦{0}⁩',
  'cl 4-2-4-1: not checked, the support width is not entered':
      'بند 4-2-4-1: غير مفحوص، عرض الركيزة غير مُدخل',
  'cl 4-2-4-1: the reaction at the support against the concrete bearing capacity, on {0} mm assumed from the column: the verdict changes when the width is entered':
      'بند 4-2-4-1: رد الفعل عند الركيزة مقابل تحمل الخرسانة، على ⁦{0}⁩ مم مفترضة من العمود: يتغير الحكم عند إدخال العرض',
  'cl 4-2-4-1: the reaction at the support against the concrete bearing capacity':
      'بند 4-2-4-1: رد الفعل عند الركيزة مقابل تحمل الخرسانة',
  'the concrete and steel grades are not entered ({0}), and the section depth and its steel are computed from them. Set the grades in the project and this page designs itself':
      'رتب الخرسانة والحديد غير مدخلة ({0})، وعمق المقطع وحديده يُحسبان منها. أدخل الرتب في المشروع فتُصمَّم هذه الصفحة',
  'the loads are not entered, so the line carries no load and is not designed':
      'الأحمال غير مدخلة، فلا يحمل الخط أي حمل ولا يُصمَّم',
  'the span on {0} has no slab beside it, so there is no load share to take from it. This span is designed on its own weight if we give it zero, so the line refuses instead of inventing a number':
      'البحر على {0} مالوش بلاطة جنبه، فمفيش حصة حمل تتاخد منه. البحر ده بيتصمم على وزنه لو اديناه صفر، فالخط رافض بدل ما يخترع رقم',
  'the panel is not designed: {0} is not entered':
      'البلاطة غير مصممة: {0} غير مدخل',
  'every panel the project holds, designed on its own numbers; the sheet for one panel carries the moments, the steel and the checks':
      'كل بلاطة في المشروع، المصممة على أرقامها؛ وورقة البلاطة الواحدة فيها العزوم والحديد والفحوص',
  'every panel the project holds: the ones designed on their own numbers, and the ones the design refused with the reason it gave; the sheet for one panel carries the moments, the steel and the checks':
      'كل بلاطة في المشروع: المصممة على أرقامها، والمرفوضة بسببها المكتوب؛ وورقة البلاطة الواحدة فيها العزوم والحديد والفحوص',
  'one row per beam line the model designs; a line the design refused is named under the table with the reason it gave':
      'صف لكل خط كمرة التصميم بيصممه؛ والخط المرفوض مكتوب تحت الجدول بسببه',
  'one row per column pad the design sized; a pad it refused is named under the table with the reason it gave':
      'صف لكل قاعدة صممها التصميم؛ والقاعدة المرفوضة مكتوبة تحت الجدول بسببها',
  'one row per column on a cap the design sized; a cap it refused is named under the table with the reason it gave':
      'صف لكل عمود على طوفة صممها التصميم؛ والطوفة المرفوضة مكتوبة تحت الجدول بسببها',
  'one row per tie run the design sized; a run it refused is named under the table with the reason it gave':
      'صف لكل ميدة صممها التصميم؛ والميدة المرفوضة مكتوبة تحت الجدول بسببها',
  'one row per column on a cap, from the piles the project states; a cap the design refused says so':
      'صف لكل عمود على طوفة، من الخوازيق التي يذكرها المشروع؛ والطوفة المرفوضة تذكر ذلك',
  'the ties between the pads, one row per run; a run the design refused says so':
      'الميدات بين القواعد، صف لكل امتداد؛ والامتداد المرفوض يذكر ذلك',
  // The summary sheets: one per element family.
  'Slab': 'البلاطة',
  'Columns': 'الأعمدة',
  'Pile caps': 'الطوافات',
  'Tie beams': 'الميدات',
  'one sheet for the whole family': 'ورقة واحدة للعائلة كلها',
  'Short span, m': 'البحر القصير، م',
  'Long span, m': 'البحر الطويل، م',
  'Thickness, mm': 'السماكة، مم',
  'Length, m': 'الطول، م',
  'Height, m': 'الارتفاع، م',
  'one row per wall the plan draws; the concrete and the steel are the '
          "family's, read from the bill":
      'صف لكل حيطة يرسمها المسقط؛ الخرسانة والحديد للمجموعة، مقروءين من الحصر',
  'the model holds no designed wall, so no concrete is counted for one':
      'الموديل مافيهوش حيطة متصممة، فمفيش خرسانة بتتحسب لحائط',
  'the {0} walls on the Walls page, each run x its own thickness x its own '
          'height':
      'الحوائط الـ{0} في صفحة الحوائط، كل حائط طوله × سماكته × ارتفاعه',
  'Design': 'التصميم',
  'Section, mm': 'القطاع، مم',
  'Axial, kN': 'الضغط المحوري، \u2066kN\u2069',
  'M_dx, kNm': 'ع.ت-x، \u2066kN.m\u2069',
  'M_dy, kNm': 'ع.ت-y، \u2066kN.m\u2069',
  'Line': 'الخط',
  'A_s bot., mm²': 'ح.س سفلي، مم²',
  'A_s top, mm²': 'ح.س علوي، مم²',
  'Stirrups, mm': 'الكانات، مم',
  'Base, m': 'القاعدة، م',
  'Depth, mm': 'العمق، مم',
  'Pressure, kPa': 'الضغط، ك.باسكال',
  'A_s B, mm²': 'ح.س ب، مم²',
  'A_s L, mm²': 'ح.س ل، مم²',
  'Service, kN': 'الخدمة، \u2066kN\u2069',
  'Capacity, kN': 'المقاومة، \u2066kN\u2069',
  'Piles': 'الخوازيق',
  'Flights': 'القلبات',
  'Waist, mm': 'الصدر، مم',
  'Bar, mm': 'السيخ، مم',
  'Marks': 'العلامات',
  'Mass, kg': 'الوزن، كجم',
  'Run': 'الامتداد',
  'From': 'من',
  'To': 'إلى',
  'A_s, mm²': 'ح.س، مم²',
  'computed': 'مصمم',
  'not settled': 'لم يستقر',
  'the column section did not settle: it was still being enlarged when the sizing stopped': 'قطاع العمود لم يستقر: كان لا يزال يتكبّر عند توقف التحجيم',
  'the column design produced no group': 'تصميم الأعمدة لم ينتج مجموعة',
  'the footing design produced no pad': 'تصميم القواعد لم ينتج قاعدة',
  'a pile cap is entered and none is designed': 'الطوفة مدخلة ولا واحدة مصممة',
  'the plan marks a stair bay and the stair is not detailed': 'المسقط يعلّم بحر السلم والسلم غير مفصل',
  'the stair is marked on a bay this grid does not have, so no stair is designed':
      'السلم معلّم على بحر مش موجود في الشبكة دي، فمفيش سلم متصمم',
  'the reason is not recorded': 'السبب غير مسجل',
  'the grades are not entered: {0}': 'الرتب غير مدخلة: {0}',
  'the frame gave no moment to {0} column(s), so none is designed': 'الإطار لم يعط عزما لـ{0} عمود، فلا عمود مصمم',
  'no beam line carries a design load, so no beam is designed': 'لا خط كمرة عليه حمل تصميم، فلا كمرة مصممة',
  'the footings are short of: {0}': 'القواعد ناقصة: {0}',
  'the ties between the pads are not designed': 'الميدات بين القواعد غير مصممة',
  'the stair the plan marks, refused by the room it has': 'السلم الذي يعلّمه المسقط، مرفوض لأن المساحة لا تكفي',
  'the stair the plan marks, detailed once; the sheet for it carries the flights, the bars and the checks': 'السلم الذي يعلّمه المسقط، مفصَّل مرة واحدة؛ وورقته تحمل القلبات والأسياخ والفحوص',
  'table (7-1) p.7-86 prints': 'جدول (7-1) ص.7-86 يطبع',
  'GeoNames, CC BY 4.0, 30 December 2026': 'GeoNames، رخصة ⁦CC⁩ ⁦BY⁩ 4.0، 30 ديسمبر 2026',
  'two bars run to the support, this app\'s own floor': 'السيخان اللذان يستمران إلى الركيزة قرار التطبيق',
  'the print sets no moment along the span, so this app claims no cut-off point: every bar runs to the support': 'لا تطبع الطبعة عزما على طول البحر، فلا يدعي التطبيق نقطة قطع: كل سيخ يمتد إلى الركيزة',
  'The project': 'المشروع',
  'The client': 'العميل',
  'The design code': 'كود التصميم',
  'the concrete code': 'كود الخرسانة',
  'The loads code': 'كود الأحمال',
  'wind chapter 7 and seismic chapter 8': 'باب الرياح 7 وباب الزلازل 8',
  'f_cu': 'مقاومة الخرسانة ⁦f_cu⁩',
  'f_y': 'إجهاد التسليح f_y',
  'The cover': 'الغطاء',
  'The exposure': 'فئة التعرض',
  'not entered: no exposure was assumed': 'غير مدخلة: ولم تفترض فئة تعرض',
  'The live load': 'الحمل الحي',
  'The founding level': 'منسوب التأسيس',
  'below ground': 'تحت سطح الأرض',
  'assumed': 'مفترض',
  'not assumed': 'لم يفترض',
  'the exposure is not entered, so no k was read': 'فئة التعرض غير مدخلة، فلم يقرأ معامل التعرض',
  'the cover is not entered, so no cover was chosen for it': 'الغطاء غير مدخل، ولم يختر له غطاء',
  'no site is recorded, so no wind speed and no zone were read': 'لا موقع مسجل، فلم تقرأ سرعة رياح ولا منطقة زلزالية',
  'Project data': 'بيانات المشروع',
  'what this design was made on': 'الأساس الذي بني عليه هذا التصميم',
  'The assumptions': 'الافتراضات',
  'no value was assumed and no input is missing': 'لا قيمة مفترضة ولا مدخل ناقص',
  'a value the project does not hold is printed as not entered, and no default stands in its place': 'القيمة التي لا يحملها المشروع تطبع «غير مدخلة»، ولا يقوم افتراضي مقامها',
  'The governorate': 'المحافظة',
  'sheets': 'ورقة',
  'The accuracy the device stated': 'الدقة التي أعلنها الجهاز',
  'The fix was taken at': 'وقت القراءة',
  'revision': 'مراجعة',
  'The site': 'الموقع',
  'ECP 201-2012 · the site the wind and the seismic chapters read': 'ECP 201-2012 · الموقع الذي يقرأ منه باب الرياح وباب الزلازل',
  'the coordinate is read when the engineer asks for it, and the site works without it': 'الإحداثي يقرأ عند طلب المهندس، والموقع يعمل بدونه',
  'The seismic zone': 'المنطقة الزلزالية',
  'The design ground acceleration': 'عجلة التصميم الأرضية',
  'typed by you': 'مدخل يدويا',
  'the table prints': 'الجدول يطبع',
  'The basic wind speed': 'سرعة الرياح الأساسية',
  'the nearest printed site': 'أقرب موقع مطبوع',
  'clause 7-4-2': 'بند 7-4-2',
  'approved by you': 'بموافقتك',
  'The coordinate the site was read from': 'الإحداثي الذي أخذ منه الموقع',
  'The zone is the governorate row': 'المنطقة من سطر المحافظة',
  'its coordinate is the governorate capital, not the project site': 'إحداثياته عاصمة المحافظة وليست موقع المشروع',
  'The coordinates came from': 'الإحداثيات من',
  // S-04, the pile layout: what the plate says about the piles it draws.
  '{0} piles \u03c6{1}': '{0} خازوق \⁦u03c6⁩{1}',
  '{0} pile \u03c6{1}': '{0} خازوق \⁦u03c6⁩{1}',
  '{0} cap(s) are designed and not on this plan: their code names no column in the model.': '{0} قاعدة مصممة وليست على هذا المخطط: ترميزها لا يسمي عمودا في النموذج.',
  "Pile centres are the design's own, from the cap the engine checked.": 'مراكز الخوازيق من التصميم نفسه، من القاعدة التي فحصها المحرك.',
  "The spacing and the arrangement are practice: ECP 203 has no pile clause. The cap checks are the code's (6-7).": 'المسافات والترتيب ممارسة: ليس في الكود 203 بند للخوازيق. وفحوص القاعدة من بنود الكود — 6-7 —.',
  'Allowable capacity of one pile: {0} kN at the service load.': 'القدرة المسموحة للخازوق الواحد: {0} ⁦kN⁩ على الحمل الخدمي.',
  'SECTION {0}': 'قطاع {0}',
  'ELEVATION  {0}': 'مسقط  {0}',
  'SECTION': 'قطاع',
  '{0} x {1} mm   COVER {2} mm': '{0} x {1} مم   الغطاء {2} مم',
  '{0} Ø{1} main bars': '{0} Ø{1} حديد رئيسي',
  'TIES Ø{0} @ {1} c/c over {2} mm': 'الكانات Ø{0} @ {1} c/c على {2} مم',
  'TIES Ø{0} @ {1} c/c elsewhere': 'الكانات Ø{0} @ {1} c/c في باقي العمود',
  'As {0} mm2 provided, min {1} mm2':
      'الحديد {0} مم2 المتوفر، والحد الأدنى {1} مم2',
  '(Pd {0} kN, mu {1} %)': '\u2066(Pd {0} kN، ميو {1} %)\u2069',
  '[clause - pending]': '[البند - قيد المراجعة]',
  'HEIGHT {0} m': 'الارتفاع {0} م',
  'ECP 203-2025 · dimensions in mm': 'ECP 203-2025 · الأبعاد بالمليمتر',
  'bar call from the schedule': 'نداء الحديد من الجدول',
  'COLUMN {0}   {1} x {2}   (mm)': 'عمود {0}   {1} x {2}   مم',
  'Project: {0}': 'المشروع: {0}',
  'Rev {0}   {1}   plot 1:{2}': 'مراجعة {0}   {1}   مقياس 1:{2}',
  'not an anchorage: distribution bar': 'سيخ توزيع: ليس تثبيتا، والغطاء 25 مم',
  'distribution': 'توزيع',
  'cranks': 'كرنك',
  'straight': 'مستقيم',
  'marks': 'علامة',
  'BAR MARK': 'علامة السيخ',
  'SECTION B-B  1:20': 'قطاع ⁦B-B⁩ 1:20',
  'SECTION A-A  1:40  (THROUGH FLIGHT 1, FLIGHT 2 BEHIND)': 'قطاع ⁦A-A⁩ 1:40 — خلال القلبة الأولى، الثانية خلفها',
  'DATA CHECK: OK': 'فحص البيانات: سليم',
  'FLIGHT': 'القلبة',
  'Bars are placed as scheduled; no substitution without the engineer.': 'الأسياخ تركب حسب الجدول ولا تبديل بدون المهندس.',
  'Concrete grade and steel grade as stated in the STAIR DATA table.': 'رتبة الخرسانة ورتبة الحديد حسب جدول بيانات السلم.',
  'All dimensions in millimetres unless noted otherwise.': 'كل الأبعاد بالمليمتر ما لم يذكر غير ذلك.',
  'ALL DIMENSIONS IN MILLIMETRES': 'كل الأبعاد بالمليمتر',
  '{} risers': '{} قائمة',
  'Crack width': 'اتساع الشرخ',
  'Lap splices staggered': 'تراكب الأسياخ متبادل',
  'Anchorage into the landing': 'التثبيت في البسطة',
  'arithmetic': 'حسابي',
  'STRUCTURAL NOTES AND SCHEDULES': 'ملاحظات وجداول إنشائية',
  'bottom': 'سفلي',
  'top': 'علوي',
  'nosing': 'أنف الدرجة',
  'noising': 'أنف الدرجة',
  'Flight 1': 'القلبة 1',
  'Flight 2': 'القلبة 2',
  'Floor landing': 'بسطة الدور',
  'waist': 'سماكة',
  'thick': 'سماكة',
  'Main steel provided against required': 'الحديد الرئيسي المنفذ مقابل المطلوب',
  'Bottom steel at the supports': 'الحديد السفلي عند الركائز',
  'Main bar spacing': 'تباعد الأسياخ الرئيسية',
  'Hogging steel provided against required': 'حديد الأعلى المنفذ مقابل المطلوب',
  'Distribution steel': 'حديد التوزيع',
  'Comfort relation 2R + T': 'علاقة الراحة ⁦2R⁩ + T',
  'Risers in one flight': 'القوائم في القلبة الواحدة',
  'Riser, minimum': 'القائمة — الحد الأدنى',
  'Riser, maximum': 'القائمة — الحد الأقصى',
  'Going, minimum': 'النائمة — الحد الأدنى',
  'Going, maximum': 'النائمة — الحد الأقصى',
  'Clear height between stacked flights': 'الخلوص بين القلبتين',
  'Landing top steel over the flight edge': 'حديد أعلى البسطة عند حد القلبة',
  'Anchor into the landing': 'التثبيت في البسطة',
  'Main bar diameter against the minimum': 'قطر السيخ الرئيسي مقابل الحد الأدنى',
  'Section design': 'تصميم القطاع',
  'Bends and hooks': 'الانحناءات والخطافات',
  'Deflection': 'الترهل',
  'Loads': 'الأحمال',
  'REF': 'المرجع',
  'LIMIT': 'الحد',
  'Crank fits inside the waist': 'الكرنك داخل السماكة',
  'the project': 'المشروع',
  'the cover module': 'وحدة الغطاء',
  // Where a section's numbers came from, under the drawing. The report writes
  // its sentences here, not in the writer: a literal in a writer is a sentence
  // the dictionary never sees, and the guard counts it as a translation nobody
  // made.
  'the section chosen by the engine · the cover from the project, table 4-13':
      'مقطع العمود: من المحرك؛ الغطاء: جدول 4-13',
  'the section stated on this page · the cover from the project, table 4-13':
      'مقطع العمود: مكتوب على هذه الصفحة؛ الغطاء: جدول 4-13',
  'not stated': 'غير معلن',
  'not verified yet': 'لم يتحقق منه بعد',
  'none': 'لا يوجد',
  'CHECKS ON THIS STAIR': 'التحققات على هذا السلم',
  'This sheet has no project name, so it cannot be filed or traced back to a job. Give the project a name and the sheet will print it in the title block.': 'هذه الورقة ليس فيها اسم مشروع، فلا يمكن حفظها في ملف ولا ردها إلى عمل. سم المشروع، وستطبعه الورقة في بلوك العنوان.',
  'REVIEW: a check on this wall has no verdict at all, so the wall is not closed':
      'مراجعة: فحص على هذا الحائط بلا حكم على الإطلاق، فالحائط غير مقفل.',

  // --- the shell: the words every sheet carries -------------------------
  'DRAWING': 'الرسم',
  'demo model, not a project of his': 'نموذج تجريبي، وليس مشروعا له',
  'Integrated RC Design & Quantity Takeoff':
      'تصميم المنشآت الخرسانية المسلحة وحصر الكميات',

  'WIND ON THE BUILDING': 'الريح على المبنى',
  'WHAT THIS PAGE DOES NOT DO': 'ما لا تفعله هذه الصفحة',
  'ECP {}{} · chapter {} · V to q to k to the net on a surface': 'الكود المصري {}{} · الباب {} · من V إلى q إلى k إلى الضغط الصافي على السطح',
  'NOT COMPUTED, {} refused': 'لم يحسب، {} مرفوض',
  'The refusals are printed where the numbers would have been, in the same words the screen uses. A page that printed a pressure without the gate behind it would be worse than a blank one.': 'يطبع الرفض في موضع الأرقام، بالكلمات نفسها التي تستخدمها الشاشة. وورقة تطبع ضغطا بلا البوابة التي أنتجته أسوأ من ورقة فارغة.',
  'DRAWN SECTION, WITH ITS DIMENSIONS AND ITS BARS':
      'قطاع مرسوم، بأبعاده وأسياخه',
  'MAIN BARS': 'الحديد الرئيسي',
  // The rows a bar is drawn beside. A row label that stayed English on an
  // Arabic sheet was a bar with no name in the reader's language.
  // The footing sheet's rows: the label and the sentence beside it, both of
  // which were English under an Arabic heading.
  // A bar call is a code, not a sentence: the numbers are the count, the
  // diameter and the spacing, and the form stays the same in both languages.
  'Ø{} @ {} mm': 'Ø{} @ {} mm',
  '{} Ø{} @{}': '{} Ø{} @{}',
  // The beam sheet's.
  'Design moment  M': 'عزم التصميم  M',
  'Steel required  As+': 'التسليح السفلي المطلوب  ⁦As+⁩',
  'Steel required  As-': 'التسليح العلوي المطلوب  ⁦As-⁩',
  'Minimum steel  As min': 'الحد الأدنى للتسليح  ⁦As⁩ ⁦min⁩',
  'Moment capacity  Mu': 'مقاومة العزم  ⁦Mu⁩',
  'Design shear  Q': 'قوة القص  Q',
  'Concrete stress  q': 'إجهاد الخرسانة  q',
  'Stirrups': 'الكانات',
  'Section': 'القطاع',
  'Position': 'الوضع',
  'AXIAL': 'محوري',
  'BENDING AND SLENDERNESS': 'الانحناء والنحافة',
  'ECP 203-2025 · reinforced concrete column · one group':
      'ECP 203-2025 · عمود خرسانة مسلحة · مجموعة واحدة',
  'ECP 203-2025 · circular reinforced concrete column':
      'ECP 203-2025 · عمود خرسانة مسلحة دائري',
  'ECP 203-2025 · reinforced concrete beam · one line':
      'ECP 203-2025 · كمرة خرسانة مسلحة · خط واحد',
  'ECP 203-2025 · isolated footing · one pad':
      'ECP 203-2025 · قاعدة منفصلة · لباد واحدة',
  'FLEXURE': 'الانحناء',
  'SHEAR': 'القص',
  "the span's own moment": 'عزم البحر نفسه',
  'sagging, from M': 'سفلي، من العزم M',
  'hogging, over the supports': 'علوي، فوق الركائز',
  'ECP 203-2025, the smaller of the two rules': 'ECP 203-2025، الأصغر من القاعدتين',
  'the section as detailed, against Mu lim {}': 'القطاع المنفذ، مقابل ⁦Mu⁩ ⁦lim⁩ {}',
  'at the face of the support': 'عند وش الركيزة',
  'against q cu {} and q u,max {}': 'مقابل q ⁦cu⁩ {} و q ⁦u,max⁩ {}',
  'spacing required, against a maximum of {} mm':
      'التقسيط المطلوب، مقابل حد أقصى {} مم',
  // The stirrups row names the number that set the spacing, because the
  // spacing, the requirement and the maximum are three different numbers and
  // the row used to print two of them with no word saying which governed.
  'the shear asks {0} mm, against a maximum of {1} mm':
      'القص بيطلب {0} مم، مقابل حد أقصى {1} مم',
  'the shear asks {0} mm and that governs, against a maximum of {1} mm':
      'القص بيطلب {0} مم وهو الحاكم، مقابل حد أقصى {1} مم',
  'minimum shear reinforcement at the maximum spacing, {0} mm':
      'حد أدنى لتسليح القص على أقصى مسافة، {0} مم',
  'the torsion spacing {0} mm governs, against a maximum of {1} mm':
      'مسافة كانات الالتواء {0} مم هي الحاكمة، مقابل حد أقصى {1} مم',
  'the {0} mm limit over the compression bars governs, against a maximum of {1} mm':
      'حد {0} مم فوق أسياخ الضغط هو الحاكم، مقابل حد أقصى {1} مم',
  'ARITHMETIC ONLY': 'حساب فقط',
  'no section to draw. Enter the section and print again.':
      'لا يوجد قطاع يرسم. أدخل القطاع واطبع مرة أخرى.',
  'Pad': 'القاعدة',
  'Code': 'كود',
  'QUANTITY': 'كميات',
  'CODE': 'كود',
  'Footing  B × L': 'القاعدة  B × L',
  'from the allowable bearing pressure': 'من جهد التربة المسموح',
  'Uplift': 'الرفع',
  'not verified: no smallest axial for this column': 'مش متحقق: مفيش أقل حمل محوري للعمود',
  'the pad does not lift': 'القاعدة مش هترتفع',
  'the tension is inside what holds the pad down': 'الشد أقل من اللي ماسك القاعدة',
  'the tension is more than what holds the pad down': 'الشد أكتر من اللي ماسك القاعدة',
  'Thickness  h': 'السماكة  h',
  'the deepest of punching, one-way shear and flexure':
      'الأعمق من الثقب والقص باتجاه واحد والانحناء',
  'Net allowable pressure': 'جهد التربة الصافي المسموح',
  'from the soil report': 'من تقرير التربة',
  'Max pressure under the pad': 'أقصى جهد تحت القاعدة',
  'against the net allowable': 'مقابل الصافي المسموح',
  'Bearing utilisation': 'نسبة استغلال التحمل',
  'max pressure / net allowable': 'أقصى جهد / الصافي المسموح',
  'Moment  B direction': 'العزم  اتجاه B',
  'Moment  L direction': 'العزم  اتجاه L',
  'at the column face, per metre': 'عند وش العمود، لكل متر',
  'punching {}, shear {}, flexure {}': 'الثقب {}، القص {}، الانحناء {}',
  'Depth required': 'العمق المطلوب',
  'the band the short-direction steel is densified in':
      'الشريط الذي يكثف فيه حديد الاتجاه القصير',
  'Central band  cl 6-59': 'الباند المركزي  بند 6-59',
  'from the column into the pad': 'من العمود للقاعدة',
  'Dowels': 'أشاير الربط',
  'total {} kg': 'الإجمالي {} ⁦kg⁩',
  'Steel  mesh / dowels': 'الحديد  الشبكة / الأشاير',
  'the pad only': 'القاعدة بس',
  'Concrete': 'الخرسانة',
  // The column sheet's.
  'Axial load  Pu': 'الحمل المحوري  ⁦Pu⁩',
  'on the group, from the frame': 'على المجموعة، من الإطار',
  'Magnified axial  Pd': 'المحوري المكبر  ⁦Pd⁩',
  'raised for slenderness and eccentricity': 'مكبر بسبب النحافة واللامركزية',
  'at the section designed': 'عند القطاع المصمم',
  'Pd / P cap': 'Pd / قدرة القطاع',
  'Axial utilisation': 'نسبة استغلال المحوري',
  'Design moment  Mx': 'عزم التصميم  ⁦Mx⁩',
  'about the strong axis': 'حول المحور القوي',
  'Design moment  My': 'عزم التصميم  ⁦My⁩',
  'about the weak axis': 'حول المحور الضعيف',
  'biaxial, from the section designed': 'ثنائي المحور، من القطاع المصمم',
  'Slenderness  λ': 'النحافة  λ',
  'minimum {} mm²': 'الحد الأدنى {} mm²',
  "ECP 203-2025 cl. 6-4-7-b, by the column's position":
      'ECP 203-2025 بند ⁦6-4-7-b⁩، حسب موقع العمود',
  'Steel ratio  μ': 'نسبة الحديد  μ',
  '{} on the b face, {} on the h face': '{} على وش b، و{} على وش h',
  // The slenderness state is one word, and it is the engine's enum name.
  'short': 'قصير',
  'slender': 'نحيف',
  'refused': 'مرفوض',
  // What a wall drawing is waiting for, named one by one.
  '{0} footing(s) are designed and not on this plan: their code names no '
          'column in the model. They are in the schedule with the reason.':
      '{0} قاعدة مصممة وليست على هذا المسقط: ترميزها لا يسمي عمودا في النموذج. '
          'وهي في الجدول مع السبب.',
  'the wall thickness t': 'سمك الحائط t',
  'the wall length': 'طول الحائط',
  'the wall height': 'ارتفاع الحائط',
  'Date not stated': 'التاريخ غير مذكور',
  'one spacing over the whole column': 'تقسيط واحد على طول العمود',
  'the tight spacing runs from the joint face for {} mm; the rest of the column is at the wider one':
      'التقسيط الضيق من وش الوصلة لمسافة {} مم؛ وباقي العمود على التقسيط الأوسع',
  'Steel provided  As': 'الحديد الموضوع  ⁦As⁩',
  'Bending and slenderness': 'العزم والنحافة',
  'Axial': 'المحوري',
  'Steel': 'الحديد',
  'Bars': 'الحديد الطولي',
  'Ties': 'الكانات',
  // The number is the area the section needs, and the call beside it is the
  // bars that give it: the label says which of the two it is.
  'Steel required  B direction': 'الحديد المطلوب اتجاه B',
  'Steel required  L direction': 'الحديد المطلوب اتجاه L',
  '{} mm to the links': '{} مم للكانات',
  'ECP {}{} · depth {}{}{} and {}{}{}, dowel anchorage {}{}{}{}-c':
      'ECP {}{} · عمق {}{}{} و{}{}{}، تثبيت الوتد {}{}{}{}⁦-c⁩',
  'from the column bars, cl {}{}{}{}-c, p {}{}':
      'من أسياخ العمود، البند {}{}{}{}-c، ص {}{}',
  'Geometry limits: {} (the building code, not ECP {}). Top steel over a support: the moment there is negative. Ld = {} mm.':
      'حدود الهندسة: {} — كود البناء، وليس ⁦ECP⁩ {} —. الحديد العلوي فوق الركيزة: العزم هناك سالب. ⁦Ld⁩ = {} مم.',
  'ECP {}{} has no stair clause: the flight is designed as a one-way solid slab under {}{}{}{}{}, {}{}{}{} and {}{}{}{}. Geometry limits: {} (the building code, not ECP {}). The steel over a support is at the top face: the moment there is negative. Landing bars: Ld = {} mm straight, {} mm with a {} deg hook, {} mm available (bearing {} plus a {} mm support).':
      'ECP {}{} ليس فيه بند للسلم: تصمم القلبة كبلاطة مصمتة باتجاه واحد تحت {}{}{}{}{} و{}{}{}{} و{}{}{}{}. حدود الهندسة: {} — كود البناء، وليس ⁦ECP⁩ {} —. حديد فوق الركيزة يكون في الوجه العلوي: العزم هناك سالب. أسياخ الهبوط: ⁦Ld⁩ = {} مم مستقيما، و{} مم بخطاف {} درجة، والمتاح {} مم — ارتكاز {} زائد {} مم ركيزة —.',
  "Bars, links, section and cover are the section schedule's own row for {}. The bar mark on this drawing is the mark on that row.": 'الحديد والكانات والقطاع والغطاء هي نفس صف جدول القطاعات للعنصر {}. وعلامة السيخ على الرسم هي العلامة الموجودة على هذا الصف.',
  'Dimension lines print the section in millimetres. The link is the dashed line; the bars are the filled circles, each at the cover, the link and half a bar from the face.': 'تعطي خطوط الأبعاد القطاع بالمليمتر. الكانة هي الخط المتقطع، والأسياخ هي الدوائر الممتلئة، كل سيخ على الغطاء والكانة ونصف قطر من الوجه.',
  'Column drawing {}': 'رسم العمود {}',
  'cover {} to links': 'غطاء {} للكانات',
  'Bar schedule': 'جدول الحديد',
  ' (table 4-12, p.4-69)': ' — جدول 4-12، ص.4-69',
  'Schedules · bars, counts, weights': 'الجداول · الحديد والأعداد والأوزان',
  'BARS BY MEMBER': 'الحديد حسب العنصر',
  'Stirrups end / max': 'نهاية الكانة / الأقصى',
  'ld (cl {}{}{}{}) {} mm · needs ld + {}d = {} mm · has {}(Mu/Qu) + la = {} mm ·': 'ld — بند {}{}{}{} — {} مم · يحتاج ld + {}d = {} مم · وعنده {}\u2066(Mu/Qu)\u2069 + la = {} مم ·',
  'Slab marks': 'علامات البلاطات',
  'ECP {}{} · bar-bending schedule · the marks of every slab sheet':
      'الكود المصري {}{} · جدول تقطيع الحديد · علامات كل ورقة بلاطة',
  'SLAB MARKS, FROM THEIR OWN SHEETS': 'علامات البلاطات، من ورقاتها',
  'hooked both': 'بعقافتين',
  'hooked one': 'بعقافة واحدة',
  'main bars only': 'الحديد الرئيسي بس',
  "The schedule is built from the designs this set carries, so a bar here is the bar the member was designed with and not a second opinion. Nothing on this page carries a lap, and the lengths stop at the support. The line under each row prints the code's ld, what cl {}{}{}{}{} asks at a simple support, what the row's own geometry gives, and his ladder beside it as his own sheet's test. This sheet carries the beam lines; the slab marks are on the next sheet, each naming the slab sheet it comes from. The column and wall bars are on their own sheets.": 'الجدول مبني على التصميمات التي تحملها هذه المجموعة، فالسيخ هنا هو السيخ الذي صمم به العنصر وليس رأيا آخر. ولا وصلة تراكب على هذه الصفحة، والأطوال تقف عند الركيزة. والسطر الذي تحت كل صف يطبع ⁦ld⁩ من الكود، والذي يطلبه البند {}{}{}{}{} عند ركيزة بسيطة، والذي تعطيه هندسة الصف نفسه، وسلمه إلى جانبها كاختبار ورقته. وهذه الورقة فيها خطوط الكمرات؛ وعلامات البلاطات في الورقة التالية، وكل واحدة تقول ورقة البلاطة التي جاءت منها. وحديد الأعمدة والحيطان في ورقاتهم.',
  'Each mark is the mark its own slab sheet prints, with the same cut length and the same weight, so the two cannot disagree. The cut lengths carry the anchorage his own rules give them and no lap: cl {}{}{}{}{} on printed {}{} is not transcribed. The weights use his own d squared over {}.': 'كل علامة هي نفس العلامة التي تطبعها ورقة البلاطة الخاصة بها، بطول القطع نفسه والوزن نفسه، فلا يمكن أن يختلف الاثنان. وأطوال القطع تحمل التثبيت الذي تعطيه قواعده ولا تراكب: البند {}{}{}{}{} في ص {}{} غير منقول. والأوزان تحسب بـ d تربيع على {}.',
  'Design report': 'تقرير التصميم',
  'ASTRUCT design report': 'تقرير تصميم ⁦ASTRUCT⁩',
  'Abdelrahman Mamdouh Khalaf': 'عبدالرحمن ممدوح خلف',
  'ECP {}{} · one floor, every member designed':
      'الكود المصري {}{} · دور واحد، كل عنصر متصمم',
  'WHAT IS IN THIS SET': 'ما في هذه المجموعة',
  'not in set': 'ليس في المجموعة',
  // The cover's contents table: the member names, the page range and the sheet
  // count. A reader of an Arabic set decides what to open from this table.
  'Inputs and loads': 'المدخلات والأحمال',
  'Slab panels': 'البلاطات',
  'Column groups': 'مجموعات الأعمدة',
  'Stair': 'السلم',
  'p {}': 'ص {}',
  'p {} to {}': 'ص {} إلى {}',
  '{} sheet': '{} ورقة',
  '{} sheets': '{} ورقة',
  // The lines that stand in a member's place when the set carries none of it.
  'no combined footing in this project': 'لا توجد قاعدة مشتركة في هذا المشروع',
  'no pile cap in this project': 'لا توجد قاعدة خازوق في هذا المشروع',
  'no stair in this project': 'لا يوجد سلم في هذا المشروع',
  'the stair does not fit the room it has, so there is no flight to draw':
      'السلم لا يتسع للحيز المتاح، فلا توجد قلبة ترسم',
  'The seismic page has not been filled in this project: no zone, no soil class, no storeys. Chapter 8 needs them before a base shear exists.': 'صفحة الزلازل غير مستوفاة في هذا المشروع: لا منطقة ولا نوع تربة ولا أدوار. والباب 8 يحتاجها قبل أن تصير هناك قوة قاعدة.',
  // The verdict word on the sheet, and the sentence under it. The word is the
  // one the legend at the foot of the page explains, so a sheet that prints
  // REVIEW under a legend that says «مراجعة» explains a word it does not print.
  'DEFINITION': 'تعريف',
  'CLEARS': 'سليم',
  'A route is over its capacity, or the wall is under the seismic minimum of 6-8-3-3, and the numbers are printed above.': 'مسار واحد فوق قدرته، أو الحيطة أقل من الحد الزلزالي في 6-8-3-3، والأرقام مطبوعة فوق.',
  'The exact stress clears qcup. The model still disclaims itself: C_CD is defined in neither print, and the Eq 6-25 pairing is a REVIEW on his own page.': 'الإجهاد الفعلي يعبر ⁦qcup.⁩ والنموذج لا يزال يبرئ نفسه: ⁦C_CD⁩ غير معرفة في أي من الطبعتين، وتزويج معادلة 6-25 مراجعة على ورقته هو.',
  'The sheet refuses to pass this row: {}.': 'الورقة ترفض أن تجيز هذا الصف: {}.',
  'the block is gated on an interior column': 'البلوك مشروط بعمود داخلي',
  'M is not held, so there is nothing to compare':
      'M غير متحقق، فلا شيء يوضع في المقارنة',
  '{} sheets including this cover.': '{} ورقة بما فيها هذا الغلاف.',
  'HOW TO READ A SHEET': 'كيف تقرأ الورقة',
  'WHAT THIS SET IS NOT': 'ما ليست عليه هذه المجموعة',
  "Every quantity on every sheet carries a tag. HIS SHEET means the workbook's own cell or line, reproduced. CODE-VERIFIED means the check was made against the clause named beside it. ARITHMETIC ONLY means the arithmetic was checked and the clause behind it was not. REVIEW means a value could not be established and nothing was assumed to fill it.": 'كل قيمة على كل ورقة معها تصنيف. «ورقته» تعني خلية أو سطرا من شيته، منقولا كما هو. و«متحقق من الكود» يعني أن الفحص جرى على البند المكتوب إلى جانبه. و«حساب فقط» يعني أن الحساب روجع والبند الذي وراءه لا. و«مراجعة» يعني أن قيمة لم تتأسس ولم تفترض قيمة أخرى أنها تملؤها.',
  'Each sheet also checks itself: a cover, a bar diameter or a section that appears in two places has to agree in both, and the arithmetic printed beside a number has to reproduce that number.': 'وكل ورقة تفحص نفسها أيضا: الغطاء أو قطر السيخ أو القطاع الذي يظهر في مكانين يجب أن يتفق في الاثنين، والحساب المطبوع بجانب أي رقم يجب أن يخرج بالرقم نفسه.',
  "It is not a checked drawing set. What is in it is listed above and nothing else: the members this set carries, the bar schedule built from their own designs, the punching check when the project holds one, and the foundation sheet. The foundation sheet prints the twelve footings of his workbook through the app engine, which reproduces his own summary block; it is not a footing designed from this model yet, and it says so on the page. The set carries no frame analysis, and the bar schedule carries no lap lengths. The anchorage verdict on the bar schedule is pending the clause that says what a simple support needs, so it is printed as pending and not as a verdict. Every number is the app's own computation, written so a man can read it and check it by hand.": 'هذه المجموعة ليست طقم رسومات متحققا منه. وما فيها مكتوب أعلاه ولا غيره: العناصر التي تحملها المجموعة، وجدول الحديد المبني على تصميماتها، وفحص الثقب إن كان للمشروع ثقب، وورقة الأساسات. وورقة الأساسات تطبع القواعد الاثنتي عشرة التي في شيته من محرك التطبيق، وذلك ينتج بلوك الملخص نفسه؛ وليست قاعدة مصممة من هذا النموذج بعد، وهذا مكتوب على الصفحة. ولا تحليل إطارات في المجموعة، ولا أطوال تراكب في جدول الحديد. وحكم التثبيت في جدول الحديد موقوف على البند الذي يبين ما تحتاجه الركيزة البسيطة، فمطبوع «معلقا» وليس حكما. وكل رقم هو حساب التطبيق نفسه، مكتوبا بصورة يستطيع مهندس أن يقرأها ويتحقق منها بيده.',

  'SECTION, mm': 'القطاع، مم',
  'As, mm{}': 'As، مم{}',
  'BARS, dir B': 'الحديد، اتجاه B',
  'BARS, dir L': 'الحديد، اتجاه L',
  'Sections and bars': 'القطاعات والحديد',
  'every member the set designs, with the bars it was given':
      'كل عنصر تصممه المجموعة، بالحديد الذي أدخل له',
  'COLUMNS, ONE ROW PER GROUP': 'الأعمدة، صف لكل مجموعة',
  'BEAMS, ONE ROW PER LINE': 'الكمرات، صف لكل خط',
  'Lines': 'السطور',
  'overview': 'نظرة عامة',
  'the ld line, one for the table': 'طول التماسك: البند 4-2-5-1',
  scheduleNote:
      'سطر ⁦ld⁩ تحت كل صف هو طول التماسك من الكود مقابل ما عند السيخ: '
      'البند 4-2-5-1 بمعاملاته المكتوبة على السطر، ومقارنة البند 4-2-5-3-1 '
      'عند ركيزة بسيطة، \u2066(Mu/Qu)\u2069 + la مقابل ld + 0.30 d. '
      'والسطر لا يستطيع فحص أمرين ويقولهما: أن ثلث الحديد الموجب داخل في '
      'الركيزة، والـ150 ⁦mm⁩ من محور الركيزة لنهاية السيخ. '
      'وأطوال التراكب غير مبنية، فلا طول هنا يشمل وصلة. '
      'والأوزان بمعامل d تربيع على 162.2 وتعد الحديد الرئيسي فقط. '
      'وهذه الورقة فيها خطوط الكمرات؛ وعلامات البلاطات في ورقة كل بلاطة، '
      'وحديد الأعمدة والحيطان في ورقاتهم.',
  'Beams': 'الكمرات',
  'Tonnes': 'الأطنان',
  'Every row is the design object that produced the sheet for that member, so a mark here and a mark there are the same mark. The column cover is the family cover the design used; where a family chooses no bar the row says so on the next sheet rather than leaving a blank.': 'كل صف هو كائن التصميم نفسه الذي طلعت منه ورقة العنصر، فالعلامة هنا والعلامة هناك هي العلامة نفسها. وغطاء العمود هو غطاء العائلة التي استخدمها التصميم؛ وإذا لم تختر عائلة سيخا، قال الصف ذلك في الورقة التالية بدل أن يترك خانة فارغة.',
  'footings, and the families that choose no bar':
      'القواعد، والعائلات التي لم تختر سيخا',
  '{} designed, no bar chosen': '{} مصمم، ولا سيخ مختار',
  'FOOTINGS, ONE ROW PER FOOTING': 'القواعد، صف لكل قاعدة',
  'The slab marks are on the bar schedule: {} bars across the panels, each with its mark, its shape, its number and its cut length. They are not repeated here, because the schedule is the sheet the fixer works from and a second copy is a second thing to keep in step.': 'علامات البلاطات في جدول الحديد: {} سيخ على البلاطات، كل واحد بعلامته وشكله وعدده وطول قطعه. وهي غير مكررة هنا، لأن الجدول هو الورقة التي يعمل منها الحداد، والنسخة الثانية شيء آخر يجب أن يتطابق معها.',
  'No wall is designed in this set.': 'لا يوجد حائط مصمم في هذه المجموعة.',
  '{} walls are designed on the Wall pages. That engine chooses no bar and computes no steel, so no row is printed here: the section it designed is on the wall page, and its reinforcement is a REVIEW until the engine makes the choice.': '{} حائطا مصمما في صفحات الحيطان. وهذا المحرك لا يختار سيخا ولا يحسب تسليحا، فلا صف مطبوع هنا: القطاع الذي صممه على صفحة الحائط، وتسليحه «مراجعة» حتى يختار المحرك.',
  'A schedule is only as good as its worst row. The footing bar diameter is the family diameter the design used, and the count and spacing on each row are that footing own; a row that could not be designed would say so rather than print a section.': 'الجدول بقدر أضعف صف فيه. وقطر حديد القاعدة هو قطر العائلة التي استخدمها التصميم، والعدد والتباعد في كل صف للقاعدة نفسها؛ وأي صف لا يستطيع أن يصمم سيقول ذلك بدل أن يطبع قطاعا.',
  'NOT COMPUTED, {} open': 'لم يحسب، {} مفتوح',
  'A CHECK FAILS': 'في فحص راسب',
  'The place': 'المكان',
  'read from the map': 'مقروء من الخريطة',
  'The soil class': 'رتبة التربة',
  'The importance group': 'مجموعة الأهمية',
  'The spectral type': 'نوع الطيف',
  'The ductility': 'المطاوعة',
  'below limited': 'أقل من المحدودة',
  'The storeys': 'الأدوار',
  'The plan': 'المسقط',
  'eq ({}{}) p.{} and {}{}{}{} p.{}': 'معادلة ({}{}) ص.{} و {}{}{}{} ص.{}',
  'The period from': 'الدور من',
  'the code formula': 'معادلة الكود',
  'the analysis': 'التحليل',
  'annex {}-B p.{} and {}{}{}{} p.{}': 'الملحق {}-ب ص.{} و {}{}{}{} ص.{}',
  'ECP {}{} · chapter {} · the zone to the base shear and the storey forces':
      'الكود المصري {}{} · الباب {} · من المنطقة إلى القص القاعدي وقوى الأدوار',
  'Every line names the clause and the page it came from in ECP {} ({}) chapter {}. A missing input is printed where the number would have been, with the clause that asks for it, and nothing under it was filled in with a plausible number.': 'كل سطر يسمي البند والصفحة التي جاء منها في الكود المصري {} — {} — الباب {}. وأي مدخل ناقص يطبع في موضع الرقم مع البند الذي يطلبه، ولا شيء تحته ملئ برقم معقول.',
  'THE CHAIN': 'السلسلة',
  'THE INPUTS': 'المدخلات',
  'Seismic (storeys and checks)': 'الزلازل — الأدوار والفحوص',
  'Seismic (assumptions and limits)': 'الزلازل — الافتراضات والحدود',
  'ECP {}{} · chapter {} · what the numbers assume and what is not carried':
      'الكود المصري {}{} · الباب {} · ما تفترضه الأرقام وما لا يتحمل',
  'Every assumption the calculation made, said out loud, and every part of the chapter this sheet does not carry - each with the clause and page it would have come from.': 'كل افتراض عمله الحساب يقال صريحا، وكل جزء من الباب لا تحمله هذه الورقة، كل واحد ببنده والصفحة التي كان سيأتي منها.',
  'ECP {}{} · chapter {} · the storey forces, the checks, and what is not carried':
      'الكود المصري {}{} · الباب {} · قوى الأدوار والفحوص وما لا يتحمل',
  'Storey forces top down, one line per storey; each check carries the limit the chapter states, and every gap is named.': 'قوى الأدوار من أعلى إلى أسفل، سطر لكل دور؛ وكل فحص معه الحد الذي يقوله الباب، وكل نقص مسمى.',
  'THE STOREYS': 'الأدوار',
  'THE CHECKS': 'الفحوص',
  'ASSUMPTIONS ON THE RECORD': 'الافتراضات المسجلة',
  'WHAT THIS SHEET DOES NOT DO': 'ما لا تفعله هذه الورقة',
  "The sheet's language": 'لغة الورقة',
  'A sheet is set in one language from top to bottom, the one the document was given, so no line is half of each. The screen follows the interface language and the sheet does not: they are two choices and either can be the other.': 'تكتب الورقة بلغة واحدة من أعلى إلى أسفل، هي التي أعطاها المستند، فلا سطر نصفه من هنا ونصفه من هنا. والشاشة تتبع لغة الواجهة والورقة لا: اختياران وكل واحد منهما يمكن أن يكون الآخر.',

  'ECP {}{} · shear wall · Eq {}{} and {}{}{} to {}{}{}':
      'الكود المصري {}{} · حيطة قص · معادلة {}{} و {}{}{} إلى {}{}{}',
  'SLENDERNESS AND THE STATE WORD': 'النحافة وكلمة الحالة',
  'H over the laterally supported length': 'H على الطول المدعوم جانبيا',
  'from r and the bracing class': 'من r ورتبة التدعيم',
  'limit {}: {}, or {} when ρ ≥ {} %; {} for bracing {}':
      'الحد {}: {}، أو {} لما ρ ≥ {} %؛ و{} لتدعيم {}',
  'short below {}, slender above it': 'قصيرة تحت {}، ونحيفة فوقها',
  'Slenderness check': 'فحص النحافة',
  'CAPACITY, EQ {}{}': 'المقاومة، معادلة {}{}',
  'Pu over {} × {} f_cu ({} − (kH/{}t)²)':
      'Pu على {} × {} f_cu \u2066({} − (kH/{}t)\u2069²)',
  'As,min / As,max': 'As,min / As,max',
  '{} % of Areq, {} % of Ac': '{} % من ⁦Areq⁩، و{} % من ⁦Ac⁩',
  'the same bracket, on Ac': 'نفس الشريحة، على ⁦Ac⁩',
  'Pu over the capacity printed above': 'Pu على المقاومة المطبوعة فوق',
  'MOMENT ROUTE, {}{}{} TO {}{}{}': 'مسار العزم، {}{}{} إلى {}{}{}',
  'mm / kN·m': 'مم / ⁦kN·m⁩',
  'λ² t / {}, then Pu δ / {}; zero for a short wall':
      'λ² t / {}، وبعدها ⁦Pu⁩ δ / {}؛ وصفر للحيطة القصيرة',
  'the largest of M{}, Mi + Madd, M{} + Madd/{} and Pu emin':
      'الأكبر من M{}، وMi + Madd، وM{} + Madd/{}، وPu emin',
  'cover + d_cs + d_c/{}, then L − {} d-prime':
      'الغطاء + ⁦d_cs⁩ + ⁦d_c/⁩{}، وبعدها L − {} ⁦d-prime⁩',
  'As,prov / per face': 'As,prov / لكل وش',
  'ρ % of Ac, split between the two faces': 'ρ % من ⁦Ac⁩، مقسومة على الوشين',
  'Pb {} kN, Mcb {} kN·m, P{} {} kN': 'Pb {} kN، Mcb {} kN·m، P{} {} kN',
  'A route is over its capacity, or the wall is under the seismic minimum of {}{}{}{}, and the numbers are printed above.': 'مسار فوق مقاومته، أو الحيطة أقل من الحد الزلزالي الأدنى {}{}{}{}، والأرقام مطبوعة فوق.',
  'A value could not be established, so nothing was assumed to fill it.':
      'قيمة لم تتأسس، فلم تفترض قيمة أخرى أنها تملؤها.',
  'Both routes clear on the numbers printed above. The clause behind them has not been checked against a worked example of his, because his walls table holds no rows.': 'المساران جازا على الأرقام المطبوعة أعلاه. والبند الذي وراءهما غير متحقق منه على مثال محلول، لأن جدول حوائطه ليس فيه صفوف.',
  'short wall': 'حيطة قصيرة',
  'slender wall': 'حيطة نحيفة',
  'PASS on both routes; wall code/model not otherwise verified':
      'ناجح في المسارين؛ حائط الكود/النموذج غير متحقق منه بغير ذلك',
  'The wall in elevation, to its own proportions, with the vertical bars as placed and the beam it carries across the top. Not computed here, as his own sheet says: the biaxial moment ({}{}, {}{}) because a wall bends in its own plane, the β factor, and the distribution of the steel along the length. In-plane shear is not computed either: section {}{} has one shear clause, {}{}{}{} (p {}{}), and it is for walls treated as plain concrete, waived when the horizontal shear is under {} of the axial or the working shear stress is under {} N/mm². Nothing on this sheet is a shear pass for a reinforced wall. Bar selection is not made here either: the steel is stated as the area each face needs, and no bar size is chosen, so no Ld is printed for a bar this sheet never picked.': 'الحائط في مسقط رأسي، بنسبه، والحديد الرأسي كما وضع، والكمرة التي تحمله في الأعلى. ولا يحسب هنا، كما تقول ورقته: العزم ثنائي الاتجاه ({}{}، {}{}) لأن الحائط يلتوي في مستواه، ومعامل β، وتوزيع الحديد على الطول. والقص في المستوى غير محسوب أيضا: القسم {}{} فيه بند قص واحد، {}{}{}{} — ص {}{} —، وهو لحوائط تعامل كخرسانة عادية، ومعفى عندما يكون القص الأفقي أقل من {} من المحوري أو إجهاد القص التشغيلي أقل من {} N/mm². ولا شيء على هذه الورقة يجيز قصا لحائط مسلح. واختيار الأسياخ لا يجري هنا أيضا: التسليح مكتوب كمساحة كل وجه يحتاجها، ولا قطر سيخ مختار، فلا ⁦Ld⁩ مطبوع لسيخ لم تختره هذه الورقة قط.',

  'the minimum)': 'الحد الأدنى)',
  'This stair is not detailed, so there is no sheet to draw.':
      'هذا السلم غير مفصل، فلا ورقة ترسم.',
  'Stair: plan, side view, elevation, sections and schedule':
      'السلم: مسقط، منظر جانبي، واجهة، قطاعات وجدول',
  'FLIGHT {} · {} risers · span {} m': 'القلبة {} · {} قائمة · بحر {} م',
  'As {} mm{}/m  ·  S{} top · S{} across': 'As {} مم{}/م · ⁦S⁩{} علوي · ⁦S⁩{} عرضي',
  'ECP {}{} has no design clause for stairs: the flight is designed as a one-way solid slab under {}{}{}{}{}, {}{}{}{} and {}{}{}{}.': 'الكود المصري {}{} مفيهوش بند تصميم للسلالم: القلبة متصممة كبلاطة مصمتة باتجاه واحد تحت {}{}{}{}{} و{}{}{}{} و{}{}{}{}.',
  'Geometry limits: {} (the building code, not ECP {}). Top steel over a support: the moment there is negative. L_d = {} mm.': 'حدود الهندسة: {} — كود المباني، وليس الكود المصري {} —. والحديد العلوي على الركيزة: العزم هناك سالب. L_d = {} مم.',
  'WHAT IT IS': 'ما هو',
  'TOTAL LENGTH': 'الطول الكلي',
  'BAR SCHEDULE': 'جدول الحديد',
  'Stair: plan, elevation, sections, schedule':
      'السلم: مسقط، واجهة، قطاعات، جدول',
  'SHEET NO.': 'رقم الورقة',
  'ONE FLIGHT': 'قلبة واحدة',
  'TWO FLIGHTS': 'قلبتين',
  'THREE FLIGHTS': 'تلات قلبات',
  'ECP {}{} has no stair clause: the flight is designed as a one-way solid slab under {}{}{}{}{}, {}{}{}{} and {}{}{}{}. Geometry limits: {} (the building code, not ECP {}). The steel over a support is at the top face: the moment there is negative. Landing bars: L_d = {} mm straight, {} mm with a {} deg hook, {} mm available (bearing {} plus a {} mm support).': 'الكود المصري {}{} ليس فيه بند للسلم: القلبة مصممة كبلاطة مصمتة باتجاه واحد تحت {}{}{}{}{} و{}{}{}{} و{}{}{}{}. وحدود الهندسة: {} — كود المباني، وليس الكود المصري {} —. والحديد على الركيزة في الوجه العلوي: العزم هناك سالب. وحديد البسطة: L_d = {} مم على طول، و{} مم بعقافة {} درجة، والمتاح {} مم — ارتكاز {} زائد ركيزة {} مم —.',

  'ECP {}{} · punching shear · Eqs {}{}, {}{} to {}{}, {}{}':
      'الكود المصري {}{} · قص الثقب · معادلات {}{} و{}{} إلى {}{} و{}{}',
  'Punching check': 'فحص الثقب',
  'not computed': 'لم يحسب',
  // The marker a row prints instead of an English sentence on an Arabic page.
  // A note with no entry is a gap, and a gap that says it is a gap is honest;
  // the English sentence in its place is not, because it reads as finished
  // work in the wrong language. The row keeps the English in `noteEn` for the
  // sheet that is printed in English.
  'this row has no translated note': 'ملاحظة هذا الصف غير مترجمة',
  'cl 4-2-4-1: on a support width assumed from the column, the verdict changes '
      'when the width is entered':
      'البند ⁦4-2-4-1⁩: على عرض ركيزة مفترض من العمود، والحكم بيتغيّر لما العرض يتدخل',
  'not entered': 'غير مدخل',
  "Nothing on this sheet is a capacity: the block divides by sqrt(fcu / gamma_c), so without the project's grade there is no capacity to print.": 'لا شيء على هذه الورقة مقاوما: البلوك يقسم على جذر — ⁦fcu⁩ / ⁦gamma_c⁩ —، فبغير رتبة المشروع لا مقاومة تطبع.',
  'This sheet': 'هذه الورقة',
  'the concrete grade f_cu is not entered': 'رتبة الخرسانة ⁦f_cu⁩ غير مدخلة',
  'This stair is not detailed: {0} is not entered.':
      'هذا السلم غير مفصل: {0} غير مدخلة.',
  'This stair is not detailed: {0} is not entered. Every one of those is the '
          "project's to state, so the stair waits for them rather than "
          'designing on a number this app picked.':
      'هذا السلم غير مفصل: {0} غير مدخلة. وكل واحدة منها على المشروع أن '
          'يقولها، فالسلم ينتظر بدل أن يصمم على رقم اختاره التطبيق.',
  'CRITICAL PERIMETER AND CAPACITY, EQ {}{}':
      'المحيط الحرج والمقاومة، معادلة {}{}',
  'Fig {}{}: {}(a+b+{}d) interior, {}a+b+{}d edge, a+b+d corner':
      'شكل {}{}: {}\u2066(a+b+{}d)\u2069 داخلي، و{}a+b+{}d حافة، وa+b+d ركن',
  '{} interior, {} edge, {} corner': '{} داخلي، و{} حافة، و{} ركن',
  '({}/d)^{}, capped at {}': '\u2066({}/d)\u2069^{}، بحد أقصى {}',
  'Eq {}{}-a, -b and -c': 'معادلة {}{}-أ و-ب و-ج',
  'qcup used': 'qcup المستخدم',
  'the smallest of the three, with the {} N/mm² cap':
      'أصغر التلاتة، بحد {} N/mm²',
  'qup = Qup / (bo d)': 'qup = Qup / (bo d)',
  'qup / qcup': 'qup / qcup',
  'Capacity = qcup bo d': 'المقاومة = ⁦qcup⁩ ⁦bo⁩ d',
  'MOMENT TRANSFER, SIMPLIFIED, EQ {}{}': 'نقل العزم، مبسط، معادلة {}{}',
  'q = Q beta / (bo d)': 'q = Q beta / (bo d)',
  'Q max = qcup bo d / beta': 'أقصى Q = qcup bo d / beta',
  'EXACT METHOD, EQS {}{} TO {}{}': 'الطريقة الدقيقة، معادلات {}{} إلى {}{}',
  'interior column only': 'عمود داخلي فقط',
  'his sheet computes this block only at C{} = {}, and leaves it blank otherwise':
      'ورقته تحسب هذا البلوك عند C{} = {} فقط، وتتركها فارغة فيما عدا ذلك',
  'term {} of Jcy': 'الحد {} من ⁦Jcy⁩',
  'd((c{}+d)/{})^{}, built as printed': 'd\u2066((c{}+d)\u2069/{})^{}، مبني كما هو مطبوع',
  'term {} / Jcy': 'الحد {} / ⁦Jcy⁩',
  'from the two figures beside it on this sheet':
      'من الرقمين المجاورين له على هذه الورقة',
  'The pairing of the Eq {}{} capacity with the Eq {}{} stress is a REVIEW on his own page, not a pass. Nothing on this sheet transfers a moment for an edge or corner column.': 'ربط مقاومة معادلة {}{} بإجهاد معادلة {}{} «مراجعة» على ورقته هو، وليس تجويزا. ولا شيء على هذه الورقة ينقل عزما إلى عمود حافة أو ركن.',
  'interior only': 'داخلي فقط',
  'M not held': 'العزم غير متحمل',
  'The exact stress is above the capacity printed above, on the numbers on this sheet.':
      'الإجهاد الدقيق فوق المقاومة المطبوعة أعلاه، على أرقام هذه الورقة.',
  'The exact stress clears qcup. The model still disclaims itself: C_CD is defined in neither print, and the Eq {}{} pairing is a REVIEW on his own page.': 'الإجهاد الدقيق أقل من ⁦qcup.⁩ والنموذج لا يزال يبرئ نفسه: ⁦C_CD⁩ غير معرف في أي نسخة مطبوعة، وربط معادلة {}{} «مراجعة» على ورقته هو.',
  'bo = {} mm, {} column': 'bo = {} مم، عمود {}',

  'ECP {}{} · isolated footings · cl {}{}{}, {}{}{}{}':
      'الكود المصري {}{} · قواعد منفصلة · بند {}{}{} و{}{}{}{}',
  'Foundation sheet': 'ورقة الأساسات',
  'each column ground group, named on its row':
      'كل مجموعة عمود عند الأرض، مسماة على صفها',
  'net allowable {} kN/m²': 'صافي المسموح {} kN/m²',
  'Service ratio': 'نسبة الخدمة',
  'Pu / not entered: the dead-to-live split comes from the loads':
      'Pu / غير مدخل: تقسيم الدائم والحي يأتي من الأحمال',
  "Pu / {}, this project's loads": 'Pu / {}، أحمال هذا المشروع',
  'THE FOOTINGS OF THIS MODEL, FROM ITS OWN COLUMNS':
      'قواعد هذا النموذج، من أعمدته',
  'THE FOOTINGS OF THIS MODEL, CONTINUED ({}–{} of {})':
      'قواعد هذا النموذج، تكملة — {}–{} من {} —',
  '{} · d {} · As {} / {} mm²/m · steel {} kg · q {} kN/m²':
      '{} · d {} · ⁦As⁩ {} / {} مم²/م · حديد {} كجم · q {} kN/m²',
  '{} · d {} · As {} / {} mm²/m · steel {} kg · q {} kN/m² · {}':
      '{} · d {} · ⁦As⁩ {} / {} مم²/م · حديد {} كجم · q {} kN/m² · {}',
  'M from the frame, first storey: Mx {} / My {} kNm · ':
      'M من الإطار، الدور الأول: ⁦Mx⁩ {} / ⁦My⁩ {} كيلو نيوتن.متر · ',
  'M not from a frame · ': 'لا إطار وراء هذا العزم · ',
  'Footings, detail': 'القواعد، التفصيل',
  'Footings, continued': 'القواعد، تكملة',
  'Nothing on this sheet is a design: with no allowable bearing pressure there is no size to draw.':
      'لا شيء على هذه الورقة تصميما: بغير ضغط تحمل مسموح لا مقاس يرسم.',
  'NO FOOTING IS DESIGNED': 'لا قاعدة مصممة',
  'the design produced no footing': 'التصميم مطلعش قاعدة',
  'THE GOVERNING FOOTING: THE DEPTH IT NEEDED AND THE DOWELS IT CARRIES':
      'القاعدة الحاكمة: العمق الذي احتاجته وال⁦dowels⁩ التي تحملها',
  'Governing footing': 'القاعدة الحاكمة',
  'the highest utilisation of the {} rows above': 'أعلى استغلال في {} صف فوق',
  'd for punching': 'd للثقب',
  'from the punching check, cl {}{}{}{}': 'من فحص الثقب، بند {}{}{}{}',
  'd for shear': 'd للقص',
  'from one-way shear, cl {}{}{}{} with eq {}{}, p.{}{}':
      'من القص باتجاه واحد، بند {}{}{}{} بمعادلة {}{}، ص.{}{}',
  'd for flexure': 'd للانحناء',
  'from the flexure check, cl {}{}{}': 'من فحص الانحناء، بند {}{}{}',
  'the largest of the three, which is what fixes the thickness':
      'أكبر الثلاثة، وهو الذي يحدد السمك',
  'Thickness adopted': 'السمك المعتمد',
  'at {} mm, {} mm²/m against {} minimum':
      'عند {} مم، {} مم²/م مقابل حد أدنى {}',
  'Band B, central strip': 'شريحة B، الشريط الأوسط',
  'Band L, central strip': 'شريحة L، الشريط الأوسط',
  'Bar length B / L': 'طول السيخ B / L',
  'the cut length the detail needs, before laps (laps are not carried)':
      'طول القطع الذي يحتاجه التفصيل، قبل التراكب — والتراكب غير متحمل',
  'Dowel count': 'عدد ال⁦dowels⁩',
  'Dowel anchorage into the footing': 'تثبيت ال⁦dowels⁩ في القاعدة',
  'Dowel steel / mesh steel': 'حديد ال⁦dowels⁩ / حديد الشبكة',
  'the two quantities that are in the total but were never on this page':
      'الكميتان في الإجمالي ولم تكونا على هذه الورقة',
  'SUMMARY OF THIS MODEL, RECOMPUTED FROM THE ROWS ABOVE':
      'ملخص هذا النموذج، محسوب مرة أخرى من الصفوف أعلاه',
  'Footing area': 'مساحة القاعدة',
  'Reinforced concrete': 'خرسانة مسلحة',
  'Plain concrete': 'خرسانة عادية',
  'The governing footing is the one whose utilisation is highest. {} The dowel count and its compression length are what the column detail needs and were never on this page before. The summary below is recomputed from the rows on page one and not copied from anywhere.': 'القاعدة الحاكمة هي التي استغلالها أعلى. {} وعدد ال⁦dowels⁩ وطول ضغطها هي ما يحتاجه تفصيل العمود ولم يكن على هذه الورقة قبل الآن. والملخص أدناه محسوب مرة أخرى من صفوف الصفحة الأولى وليس منقولا من أي موضع.',
  'Every number on this page is the app footing engine on this model, the same call the Footings screen makes: each footing takes its column ground group axial and moments, the column section and the column bar count, because the dowels continue the column bars. The service action is his method, the factored load over one global ratio, labelled as a ratio wherever it prints, and the net allowable pressure is an input from the geotechnical report. Where a size differs from his, the row says by how many grid steps; where it is smaller than his, the row is REVIEW and says both plan areas rather than printing a smaller footing. His own twelve are on the next sheet, through the same engine.': 'كل رقم على هذه الصفحة هو محرك قواعد التطبيق على هذا النموذج، النداء نفسه الذي تجريه شاشة القواعد: كل قاعدة تأخذ الحمل المحوري والعزوم لمجموعة عمودها عند الأرض، وقطاع العمود وعدد أسياخه، لأن ال⁦dowels⁩ تكمل حديد العمود. والفعل الخدمي هو طريقته، والحمل المصمم على نسبة عامة واحدة، ومكتوب «نسبة» في كل موضع يطبع فيه، وصافي الضغط المسموح مدخل من تقرير الجيوتقنية. وإذا اختلف مقاس عن مقاسه، قال الصف بكم خط شبكة؛ وإذا صار أصغر منه، كان الصف «مراجعة» وقال مساحتي المسقط بدل أن يطبع قاعدة أصغر. والاثنتا عشرة في الورقة التالية، بالمحرك نفسه.',

  '{} × {} m, {} mm, set by {}': '{} × {} م، {} مم، محدد ب{}',
  'd actual {} mm, so the depth check clears by {} mm. cl {}{}{}, p.{}{}: not less than {} mm, not less than the smaller column dimension, with shear on the concrete alone per {}{}{}{} (eq {}{}) and punching per {}{}{}{}': 'd الفعلي {} مم، ففحص العمق يجوز ب{} مم. بند {}{}{}، ص.{}{}: ليس أقل من {} مم، وليس أقل من أصغر بعد في العمود، والقص على الخرسانة وحدها حسب {}{}{}{} — معادلة {}{} — والثقب حسب {}{}{}{}',
  'the middle {} mm carries {}% of the B steel: {} mm²/m in the strip against {} mm²/m spread evenly, the rest taken from the edges, cl {}{}{}{}{}, Eq [{}{}], p.{}{}': 'النص الأوسط {} مم يحمل {}% من حديد B: {} مم²/م في الشريط مقابل {} مم²/م موزعة بالتساوي، والباقي تأخذه الأطراف، بند {}{}{}{}{}، معادلة [{}{}]، ص.{}{}',
  'the middle {} mm carries {}% of the L steel: {} mm²/m against {} mm²/m spread evenly, cl {}{}{}{}{}, Eq [{}{}]': 'النص الأوسط {} مم يحمل {}% من حديد L: {} مم²/م مقابل {} مم²/م موزعة بالتساوي، بند {}{}{}{}{}، معادلة [{}{}]',

  'bored cast in situ': 'خازوق مصبوب في المكان',
  'driven precast': 'خازوق مدقوق سابق الصب',
  'micro pile': 'خازوق دقيق',
  'continuous flight auger': 'خازوق حفر مستمر \u2066(CFA)\u2069',
  'Foundation and piles': 'الأساسات والخوازيق',
  'The {} print has no pile chapter: no capacity clause, no spacings and no minimum pile reinforcement. The capacity on this sheet is an engineering practice calculation, stated as such, with its factors printed.': 'النسخة {} المطبوعة ليس فيها باب للخوازيق: لا بند مقاومة، ولا تباعدات، ولا حد أدنى لتسليح الخازوق. والمقاومة على هذه الورقة حساب ممارسة هندسية، ومكتوب ذلك، بمعاملاتها مطبوعة.',
  'Borehole {} · practice calculation, no pile clause in this print':
      'جسة {} · حساب ممارسة، لا بند خوازيق في هذه النسخة',
  'Capacity source': 'مصدر المقاومة',
  'engineering practice, not a clause': 'ممارسة هندسية، وليست بندا',
  'see the note above': 'انظر الملاحظة أعلاه',
  'FOUNDATION TYPE': 'نوع الأساس',
  'The soil recommends': 'التربة بتوصي ب',
  'from the boreholes and the founding level': 'من الجسات ومنسوب التأسيس',
  'The engineer chose': 'المهندس اختار',
  'chosen against the recommendation, no reason entered':
      'مختار خلاف التوصية، ولا سبب مدخل',
  'YOUR CHOICE': 'اختيارك',
  'rejected by the soil; the reason is on the screen':
      'مرفوض من التربة؛ والسبب على الشاشة',
  'SOIL PROFILE': 'قطاع التربة',
  'level {} to {}': 'منسوب {} إلى {}',
  'level not entered': 'المنسوب غير مدخل',
  'PILE CAPACITY': 'مقاومة الخازوق',
  'Base area': 'مساحة القاعدة',
  'from diameter': 'من القطر',
  'Shaft perimeter': 'محيط الساق',
  'Unit end bearing': 'مقاومة ارتكاز الوحدة',
  '{} cu or Nq sigma': '{} cu أو Nq sigma',
  'End bearing': 'ارتكاز القاعدة',
  'unit × area': 'الوحدة × المساحة',
  'Skin friction': 'الاحتكاك الجانبي',
  'sum over the layers': 'مجموع على الطبقات',
  'bearing + skin': 'ارتكاز + احتكاك',
  'FROM THE TOTAL LOAD': 'من الحمل الكلي',
  'Total load': 'الحمل الكلي',
  'Pile count': 'عدد الخوازيق',
  'load ÷ capacity at the chosen length': 'الحمل ÷ المقاومة عند الطول المختار',
  'Load per pile': 'الحمل على الخازوق',
  'load ÷ count': 'الحمل ÷ العدد',
  'Length that carries it': 'الطول الذي يحمله',
  'shortest length whose capacity carries the share':
      'أقصر طول مقاومته بتشيل النصيب',
  'Tip level': 'منسوب النهاية',
  'ground level less founding less length':
      'منسوب الأرض ناقص التأسيس ناقص الطول',
  'Bearing layer': 'طبقة الارتكاز',
  'the layer at the tip': 'الطبقة عند النهاية',
  'the design as entered': 'التصميم كما أدخل',
  'INCOMPLETE INPUTS': 'مدخلات ناقصة',
  'A sand layer carries SPT and no friction angle, so its skin is zero. The capacity above is short, not a result.': 'طبقة رملية فيها ⁦SPT⁩ ولا زاوية احتكاك، فاحتكاكها صفر. والمقاومة أعلاه ناقصة، وليست نتيجة.',
  'enter phi from the report': 'اكتب ⁦phi⁩ من التقرير',
  'REVIEW: {} warning(s) about where the pile tip lands':
      'مراجعة: {} تحذير عن مكان نهاية الخازوق',
  'PRACTICE: the capacity is an engineering calculation; this print of the code has no pile clause': 'ممارسة: المقاومة حساب هندسي؛ والنسخة المطبوعة من الكود مفيهاش بند خوازيق',

  'Footings, reinforced': 'قواعد مسلحة',
  'the {} footings on the Footings pages': 'ال{} قاعدة التي في صفحات القواعد',
  'Footings, plain (lean)': 'قواعد عادية، نظافة',
  'the same pages, the blinding under each footing':
      'نفس الصفحات، النظافة تحت كل قاعدة',
  'the {} column groups on the Column pages':
      'ال{} مجموعة أعمدة في صفحات الأعمدة',
  'Footings': 'القواعد',
  'Pile cap': 'قاعدة الخازوق',
  'the cap on the Pile cap pages: {} × {} × {} mm':
      'القاعدة التي في صفحات قاعدة الخازوق: {} × {} × {} مم',
  'Combined footing': 'قاعدة مشتركة',
  'from its self weight {} kN over {} kN/m³, on the Combined footing pages':
      'من وزنها الذاتي {} ⁦kN⁩ على {} kN/m³، في صفحات القاعدة المشتركة',
  'Concrete, total': 'الخرسانة، الإجمالي',
  'Concrete, m³': 'الخرسانة، ⁦m³⁩',
  'Steel, kg': 'الحديد، ⁦kg⁩',
  'Total': 'الإجمالي',
  'not measured': 'ناقص',
  'the concrete total is the reinforced pads; the blinding under them is the bill\'s own line':
      'إجمالي الخرسانة هو القواعد المسلحة؛ والنظافة تحتها سطر مستقل في الحصر',
  'the bill has no line for this family: nothing of it was weighed, and the two columns say so rather than printing a zero':
      'لا يوجد سطر في الحصر لهذه العائلة: لم يُوزن منها شيء، والعمودان يقولان ذلك بدلًا من طباعة صفر',
  'the bill has no line for one of these two columns: the total says so rather than counting nothing as zero':
      'لا يوجد سطر في الحصر لأحد هذين العمودين: الإجمالي يقول ذلك بدلًا من حساب لا شيء كصفر',
  'a member marked "not measured" has no figure of its own in the bill: the family total is the bill\'s line, and it holds what the bill could weigh':
      'العنصر المعلَّم «ناقص» ليس له رقم خاص به في الحصر: الإجمالي هو سطر الحصر، وفيه ما استطاع الحصر وزنه',
  'Concrete, stair': 'الخرسانة، السلم',
  'the five lines above, added': 'الخمسة سطور أعلاه، مجموعة',
  'REINFORCEMENT, kg': 'التسليح، كجم',
  'bars, dowels and mesh, summed from the Footings pages':
      'أسياخ و⁦dowels⁩ وشبكة، مجموعة من صفحات القواعد',
  'main steel and stirrups, summed from the Column pages':
      'حديد رئيسي وكانات، مجموعة من صفحات الأعمدة',
  'bottom {} and top {}, from the Pile cap pages':
      'سفلي {} وعلوي {}، من صفحات قاعدة الخازوق',
  'the bar schedule is one storey: {} x \$storeys storeys; stirrups are outside that schedule':
      'جدول الحديد لدور واحد: {} × \$\u2066storeys\u2069 دور؛ والكانات خارج هذا الجدول',
  'the slab marks are one floor: {} x \$storeys floors':
      'علامات البلاطات لدور واحد: {} × \$\u2066storeys\u2069 دور',
  'Steel, total': 'الحديد، الإجمالي',
  'Steel, stair': 'الحديد، السلم',
  'the five lines above, added; laps and beam stirrups are in no page of this set': 'الخمسة سطور أعلاه، مجموعة؛ والتراكب وكانات الكمرات ليس في أي صفحة في هذه المجموعة',
  'from the Footings pages': 'من صفحات القواعد',
  'Formwork, footings': 'الشدات، القواعد',
  'the sides of the {} footings': 'جوانب ال{} قاعدة',
  'Formwork, pile cap': 'الشدات، قاعدة الخازوق',
  'the four sides of the cap': 'الأربع جوانب للقاعدة',
  'Formwork, total': 'الشدات، الإجمالي',
  'Formwork, stair': 'الشدات، السلم',
  'the two lines above, added': 'السطران أعلاه، مجموعان',
  'SETTING OUT, m²': 'التوقيع، م²',
  'Footing plan area': 'مساحة مسقط القواعد',
  'the sum of the {} plan areas, for the setting out':
      'مجموع {} مساحة مسقط، للتوقيع',
  'Bill of quantities': 'حصر الكميات',
  'summed from the designs in this set, each line naming its sheets':
      'مجموع من التصميمات التي في هذه المجموعة، وكل سطر يسمي ورقاته',
  '{} footings, {} column groups': '{} قاعدة، و{} مجموعة أعمدة',
  'NOT CARRIED, AND WHY': 'غير متحمل، وسببه',
  'no quantity': 'لا كمية',
  '\$wallCount walls are designed on the Wall pages; that engine picks no bar and rolls up no steel or concrete, so a line would be a guess': '\$\u2066wallCount\u2069 حائطا مصمما في صفحات الحيوط؛ وهذا المحرك لا يختار سيخا ولا يجمع حديدا ولا خرسانة، فالسطر سيكون تخمينا',
  'Combined footing steel': 'حديد القاعدة المشتركة',
  'the sheet designs the area per metre and the bar count, but rolls nothing into kilograms, so no line is printed': 'الورقة تصمم المساحة لكل متر وعدد الأسياخ، لكنها لا تحول شيئا إلى كيلوجرام، فلا سطر مطبوع',
  'Slabs and beams, concrete': 'البلاطات والكمرات، خرسانة',
  'no page in this set computes their concrete; the bar schedule carries their reinforcement only':
      'لا صفحة في المجموعة تحسب خرسانتهم؛ وجدول الحديد يحمل تسليحهم فقط',
  'not applied': 'غير مطبق',
  'no page in this set carries a wastage factor, so every figure here is net':
      'لا صفحة في المجموعة تحمل معامل هالك، فكل رقم هنا صاف',
  'not included': 'غير داخل',
  'no page in this set carries lap lengths, so no quantity may assume them':
      'لا صفحة في المجموعة تحمل أطوال تراكب، فلا كمية تفترضها',
  'Blockwork, finishes, waterproofing': 'مباني وتشطيبات وعزل',
  'not in this set': 'ليس في هذه المجموعة',
  'nothing in this set designs them': 'لا شيء في المجموعة يصممهم',
  'Every figure here is the sum of numbers the pages in this set print, and each line names the sheets it came from, so a reader can walk a quantity back to the member that produced it. The lines under NOT CARRIED are as important as the totals: a bill that quietly omits a family looks complete and is not, and one that guesses it is worse. Read this page as the bill of what this set designs, not of the whole building.': 'كل رقم هنا مجموع أرقام تطبعها صفحات هذه المجموعة، وكل سطر يسمي الورقات التي جاء منها، فيستطيع القارئ أن يرد أي كمية إلى العنصر الذي أنتجها. والسطور تحت «غير متحمل» في أهمية الإجماليات: حصر يترك عائلة في السكوت يبدو كاملا وهو ليس كاملا، والذي يخمنها أسوأ. اقرأ هذه الصفحة كحصر لما تصممه المجموعة، لا المبنى كله.',

  '{} − {} cover − {} stirrup − half a {} bar':
      '{} − {} غطاء − {} كانة − نص سيخ {}',
  'T{} stirrups at {} mm': 'كانات T{} كل {} مم',
  'shear stress  V over b d': 'إجهاد القص  V على b d',
  'effective depth  depth less cover, stirrup and half a bar':
      'العمق الفعال = العمق ناقص الغطاء والكانة ونص سيخ',
  'a stirrup diameter is missing from the strip, the note or the drawing':
      'قطر الكانة ناقص من الشريط أو الملاحظة أو الرسم',
  'effective depth: the note gives {}, the design says {}':
      'العمق الفعال: الملاحظة تعطي {}، والتصميم يقول {}',
  'shear stress: V over b d gives {}, the design says {}':
      'إجهاد القص: V على b d يعطي {}، والتصميم يقول {}',
  'ECP {}{} · reinforced concrete beam · one line':
      'الكود المصري {} · كمرة خرسانة مسلحة · خط واحد',
  'This row is not a design': 'هذا السطر ليس تصميما',
  'LOADS AND SECTION': 'الأحمال والقطاع',
  'Design moment  M+': 'عزم التصميم  M+',
  "the beam line's own solve": 'حل خط الكمرة نفسه',
  'Redistribution': 'إعادة التوزيع',
  'redistribution {} % on the interior supports; the end supports and the sum of the moments are unchanged': 'إعادة توزيع {}٪ على السنادات الداخلية؛ سنادات الطرف ومجموع العزوم ما بيتغيروش',
  'redistribution {} % - the section ratio allows no more, so the requested {} % is reduced to it': 'إعادة توزيع {}٪ — نسبة تسليح المقطع ما تسمحش بأكتر، فالـ{}٪ المطلوبة اتنزلت ليه',
  // The split sheets, in Arabic: the titles and captions the page split added
  // printed English on an Arabic set until these lines existed, and the
  // coverage test that guards them was the one test nobody ran.
  'Sections and bars (beams)': 'القطاعات والأسياخ، كمرات',
  'every beam line the set designs, with the bars it was given':
      'كل خط كمرة صممته المجموعة، بالأسياخ التي أخذت له',
  'on the sheet before this one': 'في الورقة السابقة',
  'One row per beam line, with its bars. Column groups: the sheet before. Footings: the sheet after.': 'صف لكل خط كمرة، بأسياخه. مجموعات الأعمدة: الورقة السابقة. القواعد: الورقة التالية.',
  'Foundation and piles (soil profile)': 'الأساسات والخوازيق، قطاع التربة',
  'Borehole {} · the layers the capacity was taken from':
      'الجسة {} · الطبقات التي أخذت منها القدرة',
  'The log as entered, with the founding level. Sheet one\'s capacity is their sum; nothing here is a design.': 'السجل كما سجل بمنسوب التأسيس. وقدرة الورقة الأولى مجموعها؛ ولا تصميم هنا.',
  '{} of the log': '{} من السجل',
  'Loads (each beam line)': 'الأحمال (كل خط كمرة)',
  'the load every beam line was designed against, moment and shear':
      'الحمل الذي صمم عليه كل خط كمرة، عزما وقصا',
  'Each line\'s arithmetic adds up. Shear uses his Q, a different slab load: it sizes the stirrups.':
      'حساب كل سطر بيجمع. القص بحمله الـQ، حمل بلاطة تاني: بيسيز الكانات.',
  'after the {} % redistribution on this line':
      'بعد إعادة التوزيع {}٪ على هذا الخط',
  'after the {} % redistribution; {} kN·m before it':
      'بعد إعادة التوزيع {}٪؛ {} ⁦kN.m⁩ قبلها',
  'Hogging moment  M-': 'عزم عند الركيزة  M-',
  'Design shear  V': 'قص التصميم  V',
  'taken at the face of the {} m column': 'مأخوذ عند وش العمود {} م',
  'the shallowest section that works, in {} mm steps':
      'أقل قطاع بيمشي، بخطوات {} مم',
  'Effective depth  d': 'العمق الفعال  d',
  'Sagging  As': 'حديد السفلي  ⁦As⁩',
  'the flexure route on M+': 'مسار الانحناء على M+',
  'Hogging  As': 'حديد العلوي  ⁦As⁩',
  'the flexure route on M-': 'مسار الانحناء على M-',
  'Minimum  As,min': 'الحد الأدنى  ⁦As,min⁩',
  'his own minimum rule': 'قاعدة الحد الأدنى الخاصة به',
  'Moment capacity  Mu,lim': 'مقاومة العزم  ⁦Mu,lim⁩',
  'his own Mu,lim expression': 'تعبير ⁦Mu,lim⁩ الخاص به',
  'SHEAR AND STIRRUPS': 'القص والكانات',
  'Shear stress  q': 'إجهاد القص  q',
  'V × {} over b × d = {} × {} over {} × {}':
      'V × {} على b × d = {} × {} على {} × {}',
  'Concrete shear  q_cu': 'قص الخرسانة  ⁦q_cu⁩',
  '{} × √(f_cu / {}) = {} × √({} / {}), {} when q exceeds it':
      '{} × √\u2066(f_cu / {})\u2069 = {} × √({} / {})، و{} لما q يعديه',
  'Stirrup spacing': 'تباعد الكانات',
  'not a design: this is the minimum-spacing fallback, and the review at the top of this sheet says why': 'ليس تصميما: هذا الحد الأدنى للتباعد كحل احتياطي، والمراجعة أعلى الورقة تقول لماذا',
  'from the shear the concrete does not carry':
      'من القص الذي لا تتحمله الخرسانة',
  'NOT A DESIGN': 'ليس تصميما',
  'Maximum spacing': 'أقصى تباعد',
  'his own cap on the spacing': 'سقف التباعد الخاص به',
  'FIRE, AND WHAT GOVERNED THE SECTION': 'الحريق، والذي حكم القطاع',
  "HIS SHEET · the sheet's own fire line, quoted":
      'ورقته · سطر الحريق في ورقته، منقول',
  'ARITHMETIC ONLY · what governed the section': 'حساب فقط · ما حكم القطاع',
  'The section to scale, the stirrup inside the cover and a bar at each corner of it. The steel areas are the ones in the table; this drawing is not a bar schedule.': 'القطاع بمقياس رسم، والكانة داخل الغطاء وسيخ في كل ركن. ومساحات الحديد هي التي في الجدول؛ وهذا الرسم ليس جدول حديد.',
  "The section, the steel and the stirrups are the beam engine's own route, and their arithmetic was checked. Nothing on this sheet is claimed as verified against a code clause. The fire line is his sheet's own words, printed as they are.": 'القطاع والحديد والكانات هي مسار محرك الكمرة نفسه، وحسابها روجع. ولا شيء على هذه الورقة متحقق منه على بند من الكود. وسطر الحريق هو كلام ورقته، مطبوع كما هو.',
  "ARITHMETIC ONLY means the arithmetic was checked and the clause behind it was not. HIS SHEET means the line is the workbook's own, reproduced. REVIEW would mean a value could not be established and nothing was assumed to fill it.": '«حساب فقط» يعني أن الحساب روجع والبند الذي وراءه لا. و«ورقته» يعني أن السطر من الشيت نفسه، منقول. و«مراجعة» يعني أن قيمة لم تتأسس ولم تفترض قيمة أخرى أنها تملؤها.',
  'As {} / {} mm²': 'As {} / {} مم²',

  'axial utilisation  Pd / P cap': 'استغلال المحوري  ⁦Pd⁩ / P ⁦cap⁩',
  'steel ratio  As / (b h)': 'نسبة الحديد  As / \u2066(b h)\u2069',
  'bending utilisation  the higher of Meq x / M cap x and Meq y / M cap y':
      'استغلال الانحناء = الأكبر من ⁦Meq⁩ x / M ⁦cap⁩ x و⁦Meq⁩ y / M ⁦cap⁩ y',
  'axial utilisation: Pd {} over P cap {} gives {}, the design says {}':
      'الاستغلال المحوري: ⁦Pd⁩ {} على P ⁦cap⁩ {} يعطي {}، والتصميم يقول {}',
  'steel ratio: As over b h gives {} %, the design says {} %':
      'نسبة الحديد: ⁦As⁩ على b h تعطي {} %، والتصميم يقول {} %',
  'bending utilisation: the two ratios give {}, the design says {}':
      'استغلال الانحناء: النسبتان تعطيان {}، والتصميم يقول {}',
  'ECP {}{} · tied column · group {}':
      'الكود المصري {}{} · عمود مربوط · مجموعة {}',
  'LOADS AND MOMENTS': 'الأحمال والعزوم',
  'Axial  Pu': 'المحوري  ⁦Pu⁩',
  "the beam line's reaction at this column": 'رد فعل خط الكمرة عند هذا العمود',
  'Design moment  Md x / y': 'عزم التصميم  ⁦Md⁩ x / y',
  'checked against these; each already carries his {} factor {}':
      'يتحقق عليها؛ وكل واحد يحمل معامله {} وهو {}',
  'his own slenderness expression': 'تعبير النحافة الخاص به',
  'SECTION AND STEEL': 'القطاع والحديد',
  'raised to the group above': 'مرفوع إلى المجموعة أعلاه',
  'settled one grid step up, where its own demand asked for it':
      'رفع خط شبكة واحدا، حيث طلبه حمله',
  'the engine sized it from the load': 'المحرك حجمه من الحمل',
  'Steel required  As, axial route': 'الحديد المطلوب  ⁦As⁩، مسار المحوري',
  'from the axial demand': 'من الحمل المحوري',
  'Steel minimum  As,min': 'الحد الأدنى للحديد  ⁦As,min⁩',
  '{}, ratio {} %; {} bars on b, {} on h':
      '{}، بنسبة {} %؛ و{} سيخ على b و{} على h',
  'CAPACITIES AND UTILISATIONS': 'المقاومات والاستغلال',
  'Axial capacity  P cap': 'مقاومة المحوري  P ⁦cap⁩',
  'Design axial  Pd': 'المحوري المصمم  ⁦Pd⁩',
  'Pu raised for slenderness and the joint moments':
      'Pu مرفوع للنحافة وعزوم الوصلة',
  'Axial utilisation  Pd / P cap': 'استغلال المحوري  ⁦Pd⁩ / P ⁦cap⁩',
  'Equivalent moment  Meq x / y': 'العزم المكافئ  ⁦Meq⁩ x / y',
  'the joint moments after the biaxial beta':
      'عزوم الوصلة بعد بيتا ثنائي الاتجاه',
  'Moment capacity  Mx / My': 'مقاومة العزم  ⁦Mx⁩ / ⁦My⁩',
  'Bending utilisation': 'استغلال الانحناء',
  'STIRRUPS AND QUANTITIES': 'الكانات والكميات',
  'Stirrup spacing, middle': 'تباعد الكانات، الوسط',
  'Stirrup spacing, ends': 'تباعد الكانات، الأطراف',
  'Confinement length': 'طول الإحاطة',
  'Stirrup count': 'عدد الكانات',
  'Steel, main / stirrups': 'الحديد، رئيسي / كانات',
  'main steel and stirrups for this group':
      'الحديد الرئيسي والكانات لهذه المجموعة',
  'The section to scale, the main bars as placed and the stirrup around them. The bars are drawn where the layout puts them, not to their own scale.': 'القطاع بمقياس رسم، والحديد الرئيسي كما وضع، والكانة حوله. والأسياخ مرسومة في موضعها الذي يضعه التوزيع، لا بمقياسها.',
  'The published size does not carry its own demand: at {} x {} mm the demand asks for {} x {} mm, and the capacity at the published size is {} kN against a demand of {} kN at that same size. The numbers below belong to the size shown, and the size itself is a decision, not a result.': 'المقاس المنشور لا يحمل حمله: عند {} × {} مم يطلب الحمل {} × {} مم، والمقاومة عند المقاس المنشور {} ⁦kN⁩ مقابل حمل {} ⁦kN⁩ عند المقاس نفسه. والأرقام أدناه للمقاس المعروض، والمقاس نفسه قرار، لا نتيجة.',
  'The section was raised to the size of the group above: this group sized smaller on its own load and was lifted to match. The numbers below belong to the size shown.': 'رفع القطاع إلى مقاس المجموعة أعلاه: كانت هذه المجموعة ستخرج أصغر على حملها، فرفعت لتطابق. والأرقام أدناه للمقاس المعروض.',
  "Every quantity tagged HIS SHEET reproduces the workbook's own cached cell for this row, pinned row by row by the column engine test. The quantities tagged ARITHMETIC ONLY are the engine's own route and were checked as arithmetic; the clause behind them was not checked. Nothing on this sheet is claimed as verified against a code clause.": 'كل كمية مصنفة «ورقته» هي خلية الشيت المخزنة للصف نفسه، مثبتة صفا بصف بتست محرك الأعمدة. والكميات المصنفة «حساب فقط» هي مسار المحرك نفسه وروجعت كحساب؛ والبند الذي وراءها لم يراجع. ولا شيء على هذه الورقة متحقق منه على بند من الكود.',
  "HIS SHEET means the workbook's own cell, reproduced. ARITHMETIC ONLY means the arithmetic was checked and the clause behind it was not. REVIEW means a value could not be established and nothing was assumed to fill it.": '«ورقته» يعني خلية الشيت نفسه، منقولة. و«حساب فقط» يعني أن الحساب روجع والبند الذي وراءه لا. و«مراجعة» يعني أن قيمة لم تتأسس ولم تفترض قيمة أخرى أنها تملؤها.',
  'Φ{} @ {} ends, {} middle': 'Φ{} @ {} في الأطراف، و{} في الوسط',

  'Two-way solid slab': 'بلاطة مصمتة باتجاهين',
  '{} mm · REVIEW': '{} مم · مراجعة',
  '{} − {} cover − half a {} bar': '{} − {} غطاء − نص سيخ {}',
  'shear stress  w_u s/{} share factor over d':
      'إجهاد القص  w_u s/{} معامل النصيب على d',
  'effective depth  thickness less cover and half a bar':
      'العمق الفعال = السمك ناقص الغطاء ونص سيخ',
  'shear stress: w_u s/{} share factor over d gives {}, the design says {}':
      'إجهاد القص: w_u s/{} معامل النصيب على d يعطي {}، والتصميم يقول {}',
  'the drawing dimension does not match the panel':
      'بعد الرسم غير مطابق للبلاطة',
  'the strip panel does not match the design': 'بلاطة الشريط غير مطابقة للتصميم',
  'GEOMETRY AND LOAD': 'الهندسة والحمل',
  'Thickness required': 'السمك المطلوب',
  'his own solid-slab expression': 'تعبير البلاطة المصمتة الخاص به',
  'the model': 'الموديل',
  'Design load w_u': 'حمل التصميم w_u',
  'the loads screen': 'شاشة الأحمال',
  'Shear share  ratio⁴ / ({} + ratio⁴)': 'نصيب القص  ratio⁴ / \u2066({} + ratio⁴)\u2069',
  '× {} for a continuous panel': '× {} للبلاطة المستمرة',
  'Effective depth d': 'العمق الفعال d',
  'Shear stress at the support q_u': 'إجهاد القص عند الركيزة q_u',
  'w_u × s / {} × share × {}, over d': 'w_u × s / {} × النصيب × {}، على d',
  'Concrete shear q_cu': 'قص الخرسانة ⁦q_cu⁩',
  'MOMENTS, kN·m': 'العزوم، ⁦kN·m⁩',
  'M+ short, code route': 'M+ القصير، مسار الكود',
  'M+ short, table route': 'M+ القصير، مسار الجدول',
  'M+ short, design': 'M+ القصير، التصميم',
  'the larger of the two routes': 'الأكبر من المسارين',
  'M+ long, design': 'M+ الطويل، التصميم',
  'M− short / long': 'M− القصير / الطويل',
  'the table route alone': 'مسار الجدول لوحده',
  'STEEL, mm²/m': 'الحديد، مم²/م',
  'Sagging, short': 'سفلي، القصير',
  'Hogging, short': 'علوي، القصير',
  'Sagging, long': 'سفلي، الطويل',
  'Hogging, long': 'علوي، الطويل',
  'PLAN OF THE PANEL': 'مسقط البلاطة',
  'page content does not fit: {} pt left for the plan':
      'محتوى الصفحة غير داخل: يتبقى {} نقطة للمسقط',
  'Both bar directions at the bar diameter above, drawn schematically; this design does not state a spacing, so none is printed. Hatched sides are the two continuous (supported) edges; the other two are free.': 'اتجاها الحديد بالقطر نفسه أعلاه، مرسومان تخطيطيا؛ وهذا التصميم لا يحدد تباعدا، فلا تباعد مطبوع. والجوانب المتهشرة هي الحافتان المستمرتان — المسندتان —، والاثنان الآخران حران.',
  'ECP {}{} · two-way solid slab · one panel':
      'الكود المصري {}{} · بلاطة مصمتة باتجاهين · بلاطة واحدة',
  'minimum steel, cl {}{}{}{}{}; this sheet puts {}/fy on d instead of Ac and reads the steel class from fy instead of the steel type': 'الحد الأدنى للحديد، بند {}{}{}{}{}؛ وهذه الورقة تضع {}⁦/fy⁩ على d بدل ⁦Ac⁩ وتقرأ رتبة الحديد من ⁦fy⁩ بدل نوع الحديد',

  'Eq {}{} / Eq {}{}': 'معادلة {}{} / معادلة {}{}',
  'Table {}{}, cl {}{}{}{}, Eqs {}{}a/b/c and {}{}':
      'جدول {}{}، بند {}{}{}{}، معادلات {}{}أ/ب/ج و{}{}',

  'the values every sheet in this set was designed with':
      'القيم التي صممت بها كل ورقة في هذه المجموعة',
  'fcu / fy': 'fcu / fy',
  '{} families, see below': '{} عائلة، شوف تحت',
  'Moved since': 'اتغير من',
  'MATERIALS, THE SAME ON EVERY SHEET': 'المواد، نفسها على كل ورقة',
  'his Inputs C{}; slabs, beams, columns, walls, footings and the cap all read it': 'Inputs الخاصة به ⁦C⁩{}؛ والبلاطات والكمرات والأعمدة والحيوط والقواعد وقاعدة الخازوق كلها تقرأ منها',
  'his Inputs C{}; every flexure routine in the set':
      'Inputs الخاصة به ⁦C⁩{}؛ وكل روتين انحناء في المجموعة',
  'fcu / γc, the design stress': 'fcu / γ⁦c⁩، إجهاد التصميم',
  'k = {} fcu / γc with γc {}, the stress block every section uses':
      'k = {} ⁦fcu⁩ / γc وγc {}، وهذا بلوك الإجهاد الذي يستخدمه كل قطاع',
  'his Inputs C{}, C{}': 'Inputs الخاصة به C{} وC{}',
  'COVERS, AND THE FIRE CHECK EACH ONE CARRIES':
      'الأغطية، وفحص الحريق الذي يحمله كل واحد',
  'Slab cover': 'غطاء البلاطة',
  'his Inputs C{}; used by every slab sheet':
      'Inputs الخاصة به ⁦C⁩{}؛ وكل ورقة بلاطة تستخدمه',
  'Slab design fcu': 'fcu تصميم البلاطة',
  'not set': 'غير محدد',
  'the project has not set it, so no slab sheet is designed':
      'المشروع لم يكتبها، فلا ورقة بلاطة مصممة',
  'the Slab screen; every slab sheet reads it':
      'شاشة البلاطة؛ وكل ورقة بلاطة بتقراها',
  'Slab design fy': 'fy تصميم البلاطة',
  'the project has not set it': 'المشروع مكتبهاش',
  'the Slab screen': 'شاشة البلاطة',
  'Slab design bar': 'سيخ تصميم البلاطة',
  'Slab durability cover': 'غطاء دوام البلاطة',
  'not set in this project, so the greater of durability and fire cannot be taken':
      'الخلية غير مقروءة هنا بعد: رقم جدول الدوام نفسه لم يثبت في الشجرة، فلا يمكن أخذ الأكبر من الدوام والحريق',
  'the cover card; cov_s = MAX(durability, fire)':
      'كارت الغطاء؛ ⁦cov_s⁩ = ⁦MAX(⁩الدوام، الحريق)',
  'Beam cover': 'غطاء الكمرة',
  'his Inputs C{}; used by every beam line sheet':
      'Inputs الخاصة به ⁦C⁩{}؛ وكل ورقة خط كمرة تستخدمه',
  'Column cover': 'غطاء العمود',
  'his Inputs C{}; used by every column sheet. This is the one the fire table refuses: {} mm is asked at {} h': 'Inputs الخاصة به ⁦C⁩{}؛ وكل ورقة عمود تستخدمه. وهذا ما يرفضه جدول الحريق: مطلوب {} مم عند {} ساعة',
  'Footing cover': 'غطاء القاعدة',
  'his Inputs C{}; used by the footing sheets':
      'Inputs الخاصة به ⁦C⁩{}؛ وصفحات القواعد تستخدمه',
  'Durability cover': 'غطاء الدوام',
  'read off Tables {}{} to {}{} and typed by the user':
      'مقروء من جدول {}{} إلى {}{} ومكتوب بيد المستخدم',
  'not read off the table yet, so no durability verdict is claimed anywhere in this set': 'لم يقرأ من الجدول بعد، فلا حكم دوام مدعى في أي موضع في هذه المجموعة',
  'Exposure class': 'قسم التعرض',
  'Tables {}{} to {}{} print {}; the class does not pick the number, the user does': 'جدول {}{} إلى {}{} يطبع {}؛ والقسم ليس هو الذي يختار الرقم، بل المستخدم هو الذي يختاره',
  'Fire period': 'زمن مقاومة الحريق',
  'his own setting; the fire covers above are read at this period':
      'إعداده هو؛ وأغطية الحريق أعلاه تقرأ عند هذا الزمن',
  'BAR SIZES, AS EACH FAMILY USES THEM':
      'أقطار الأسياخ، كما تستخدمها كل عائلة',
  'main / secondary, his Inputs C{}, C{}':
      'رئيسي / ثانوي، ⁦Inputs⁩ الخاصة به C{} وC{}',
  'bottom / top / stirrup, the ones the beam sheets were designed with':
      'سفلي / علوي / كانة، التي صممت بها ورقات الكمرات',
  'main / stirrup, his Inputs C{}, C{}': 'رئيسي / كانة، ⁦Inputs⁩ الخاصة به C{} وC{}',
  'main / stirrup, the ones the wall sheets were designed with':
      'رئيسي / كانة، التي صممت بها ورقات الحيوط',
  'footing bar / column bar, which the dowel lengths are multiples of':
      'سيخ القاعدة / سيخ العمود، وأطوال الـ⁦dowels⁩ مضاعفاتهم',
  'GEOTECHNICAL AND SOIL INPUTS': 'المدخلات الجيوتقنية والتربة',
  'Allowable bearing': 'ضغط التحمل المسموح',
  'an input from the geotechnical report, never derived here':
      'مدخل من تقرير الجيوتقنية، ومش مستنتج هنا أبدا',
  'Soil density': 'كثافة التربة',
  'used by the footing sheets for the overburden':
      'تستخدمها صفحات القواعد للتربة أعلاه',
  'Founding depth': 'منسوب التأسيس',
  'used by the footing sheets': 'بتستخدمها صفحات القواعد',
  'Concrete density': 'كثافة الخرسانة',
  'self weight in the footing and cap sheets':
      'الوزن الذاتي في صفحات القواعد وقاعدة الخازوق',
  'THE SCREEN HAS MOVED ON SINCE THIS DESIGN': 'تغيرت الشاشة بعد هذا التصميم',
  'Every value on this page is the one the sheets in this set were designed with, taken from the design objects and not from the screens. Where the two disagree the row above says so and names both, because a report that prints a load the numbers were not computed from is worse than a report with no load page. The soil pressure, the elastic modulus and the subgrade modulus are inputs from the geotechnical report; nothing here derives them.': 'كل قيمة على هذه الصفحة هي التي صممت بها ورقات المجموعة، مأخوذة من كائنات التصميم لا من الشاشات. وإذا اختلف الاثنان، قال الصف أعلاه ذلك وسمى الاثنين، لأن تقريرا يطبع حملا لم تحسب منه الأرقام أسوأ من تقرير ليس فيه صفحة أحمال. وضغط التربة ومعامل المرونة ومعامل التربة تحت الأساس مدخلات من تقرير الجيوتقنية؛ ولا شيء هنا يستنتجها.',
  'the loads the beams, columns and slabs were designed against':
      'الأحمال التي صممت عليها الكمرات والأعمدة والبلاطات',
  'Factored areal': 'الحمل المصمم للمساحة',
  'Beam lines': 'خطوط الكمرات',
  'from the designs': 'من التصاميم',
  'AREAL LOADS, HIS LOADS SHEET': 'أحمال المساحة، ورقة أحماله',
  'Slab self weight': 'الوزن الذاتي للبلاطة',
  'his Loads C{}: {} mm of concrete at {}':
      'Loads الخاصة به ⁦C⁩{}: {} مم خرسانة عند {}',
  'Superimposed dead': 'الدائم المضاف',
  'his Loads C{}: flooring, soffit plaster, partitions':
      'Loads الخاصة به ⁦C⁩{}: أرضيات ومحارة باطن وقواطيع',
  'Dead factor / live factor': 'معامل الدائم / معامل الحي',
  'Factored areal load': 'الحمل المصمم للمساحة',
  'dead and live, each with its factor; the figure the columns were sized on':
      'دائم وحي، كل واحد بمعامله؛ والرقم الذي حجمت عليه الأعمدة',
  'Wall line load': 'حمل خط الحيطة',
  'his Loads C{}: added, factored, to every exterior beam line':
      'Loads الخاصة به ⁦C⁩{}: مضاف، مصمم، لكل خط كمرة خارجي',
  'EACH BEAM LINE, WITH THE LOADS IT WAS DESIGNED AGAINST':
      'كل خط كمرة، بالأحمال التي صمم عليها',
  'slab {} (factored) + wall {} x {} = {} + self {} x {} = {}':
      'بلاطة {} مصممة + حيطة {} × {} = {} + ذاتي {} × {} = {}',
  'THE SHEAR SIDE, A DIFFERENT SLAB LOAD': 'ناحية القص، حمل بلاطة مختلف',
  'his Q: the slab equivalent that reproduces the panel shear, lower than the {} moment equivalent; it sizes the stirrups and the support reaction, not the moment steel': 'Q الخاص به: المكافئ من البلاطة الذي يخرج قص البلاطة نفسه، وأقل من مكافئ العزم {}؛ يحجم الكانات ورد الفعل عند الركيزة، لا حديد العزم',
  'These are the loads the beam sheets in this set were designed against, read from the designs themselves and not from the Loads screen, so the number a checker finds here is the number the section was measured with. Each row prints its own arithmetic and the parts add up to the total: the slab figure is already factored, and the wall and the beam self weight are each multiplied by the dead factor on the row itself. The shear side is a different slab load, his Q, which reproduces the panel shear and sizes the stirrups; printing it beside the moment load without saying so is what made the two look like they should agree.': 'هذه الأحمال التي صممت عليها ورقات الكمرات في هذه المجموعة، مقروءة من التصاميم نفسها لا من شاشة الأحمال، فالرقم الذي يجده المراجع هنا هو الرقم الذي قيس به القطاع. وكل صف يطبع حسابه، والأجزاء تجمع إلى الإجمالي: رقم البلاطة مصمم أصلا، والحيطة والوزن الذاتي للكمرة كل واحد مضروب في معامل الدائم على الصف نفسه. وناحية القص حمل بلاطة مختلف، Q الخاص به، يعيد إنتاج قص البلاطة ويحجم الكانات؛ وطبعه بجانب حمل العزم دون أن يقال ذلك هو ما جعل الاثنين يبدوان كأنهما يجب أن يتفقا.',

  'his Loads C{}': 'Loads الخاصة به ⁦C⁩{}',
  'his Tables C{}': 'Tables الخاصة به ⁦C⁩{}',

  'ECP {}{} · combined footing · cl {}{}{}, {}{}{}, {}{}{}{}{}':
      'الكود المصري {}{} · قاعدة مشتركة · بند {}{}{} و{}{}{} و{}{}{}{}{}',
  'GEOMETRY AND CENTROID, CL {}{}{}': 'الهندسة ومركز الثقل، بند {}{}{}',
  'Sum of service loads': 'مجموع أحمال الخدمة',
  'the two columns service loads, summed': 'حملي العمودين عند الخدمة، مجموعين',
  'Resultant from column {}': 'المحصلة من العمود {}',
  'each column load times its distance from column {}':
      'حمل كل عمود في مسافته من العمود {}',
  'Required area': 'المساحة المطلوبة',
  'the service load over the allowable bearing pressure':
      'حمل الخدمة على ضغط التحمل المسموح',
  'Required length': 'الطول المطلوب',
  'the required area over the width': 'المساحة المطلوبة على العرض',
  'Adopted length': 'الطول المعتمد',
  'rounded up to {} mm': 'مقرب لفوق لـ{} مم',
  'Footing self weight': 'الوزن الذاتي للقاعدة',
  'the footings own weight, from its size and depth':
      'وزن القاعدة نفسها، من مقاسها وعمقها',
  'Total service load': 'إجمالي حمل الخدمة',
  'the service loads plus the footing self weight':
      'أحمال الخدمة زائد الوزن الذاتي للقاعدة',
  'the adopted length less the columns, halved':
      'الطول المعتمد ناقص الأعمدة، على اتنين',
  'Eccentricity of the resultant': 'لا مركزية المحصلة',
  'the resultant against the centre of the adopted length':
      'المحصلة بالنسبة لمركز الطول المعتمد',
  'q average / max / min': 'q المتوسط / الأقصى / الأدنى',
  'the load over the area, with the eccentricity both ways':
      'الحمل على المساحة، باللامركزية في الاتجاهين',
  'q max / q allowable': 'q الأقصى / q المسموح',
  'q max against the allowable pressure': 'أقصى q مقابل الضغط المسموح',
  'RIGIDITY GATE, CL {}{}{}{}{}, EQ {}{}':
      'بوابة الجساءة، بند {}{}{}{}{}، معادلة {}{}',
  'I per metre of strip': 'I لكل متر من الشريط',
  'b t cubed over {} for a metre strip': 'b t تكعيب على {} لمتر شريط',
  'Relative stiffness K_r': 'الجساءة النسبية K_r',
  'the column stiffness against the strips, limit {}':
      'جساءة العمود على الشرائط، الحد {}',
  'from the relative stiffness K_r': 'من الجساءة النسبية K_r',
  '{} over beta': '{} على ⁦beta⁩',
  'Adjacent spacing': 'المسافة للقاعدة المجاورة',
  'the clear distance to the adjacent footing':
      'المسافة الصافية للقاعدة المجاورة',
  'linear pressure allowed, so no redistribution is taken':
      'الضغط الخطي مسموح، فلا إعادة توزيع مأخوذة',
  'a linear pressure is not allowed': 'الضغط الخطي غير مسموح',
  'ULTIMATE PRESSURE AND THE GOVERNING SECTIONS':
      'الضغط النهائي والقطاعات الحاكمة',
  'the factored loads of the two columns': 'الأحمال المصممة للعمودين',
  'q ultimate max / min': 'q النهائي الأقصى / الأدنى',
  'the factored load over the area, with the eccentricity':
      'الحمل المصمم على المساحة، باللامركزية',
  'Strip load w': 'حمل الشريط w',
  'the factored columns only, spread over the strip':
      'الأعمدة المصممة بس، موزعة على الشريط',
  'Largest sagging M': 'أكبر عزم سفلي M',
  'the factored strip load on the span, at the column centre':
      'حمل الشريط المصمم على البحر، عند مركز العمود',
  'Largest hogging M': 'أكبر عزم علوي M',
  'the factored strip load at the support': 'حمل الشريط المصمم عند الركيزة',
  'ONE-WAY SHEAR AND PUNCHING': 'القص باتجاه واحد والثقب',
  'Sections at d from the faces': 'قطاعات على d من الأوشاش',
  'd from each column face': 'd من وش كل عمود',
  'V at those sections': 'V عند هذه القطاعات',
  'the factored load outside each section': 'الحمل المصمم خارج كل قطاع',
  'q_u / q_cu, length': 'q_u / ⁦q_cu⁩، الطولي',
  'demand against capacity, ratio {}': 'الطلب مقابل المقاومة، نسبة {}',
  'q_u / q_cu, transverse': 'q_u / ⁦q_cu⁩، العرضي',
  'the transverse section, demand against capacity':
      'القطاع العرضي، الطلب مقابل المقاومة',
  'Punching perimeter b_o': 'محيط الثقب b_o',
  'at d/{} from the column, with rounded corners':
      'على d/{} من العمود، بأركان مدورة',
  'Punching load / stress': 'حمل / إجهاد الثقب',
  '{} kN / {} N/mm²': '{} kN / {} N/mm²',
  'the punching load over the perimeter area': 'حمل الثقب على مساحة المحيط',
  'q_cup used': 'q_cup المستخدم',
  'the lesser of the three {}{} expressions': 'الأقل من تعبيرات {}{} التلاتة',
  'q_up / q_cup': 'q_up / q_cup',
  'demand against capacity': 'الطلب مقابل المقاومة',
  'Combined footing, steel': 'القاعدة المشتركة، الحديد',
  'ECP {}{} · flexure cl {}{}{}, minimum steel {}{}{}, strap beam block {}': 'الكود المصري {}{} · انحناء بند {}{}{}، حد أدنى للحديد {}{}{}، بلوك كمرة الربط {}',
  'FLEXURE, CL {}{}{} AND {}{}{}': 'الانحناء، بند {}{}{} و{}{}{}',
  'Moments, strip basis': 'العزوم، على أساس الشريط',
  'Bottom steel from M+': 'الحديد السفلي من M+',
  '{} mm² across the {} mm width': '{} مم² على عرض {} مم',
  'Minimum / strip minimum': 'الحد الأدنى / الحد الأدنى للشريط',
  '{} percent at fy {} ({} mm² total), and {} phi {} per metre ({} total)':
      '{} في المية عند ⁦fy⁩ {} ({} مم² إجمالي)، و{} قطر {} لكل متر ({} إجمالي)',
  'Adopted bottom steel': 'الحديد السفلي المعتمد',
  'Which moment designs the bottom steel': 'أنهي عزم بيصمم الحديد السفلي',
  'the sagging one': 'السفلي',
  'Top steel from the hogging moment': 'الحديد العلوي من عزم الركيزة',
  'APP DESIGN': 'تصميم التطبيق',
  'Adopted top steel': 'الحديد العلوي المعتمد',
  'Transverse moment per metre': 'العزم العرضي لكل متر',
  'Transverse steel per metre': 'الحديد العرضي لكل متر',
  'Transverse shear stress / capacity': 'إجهاد / مقاومة القص العرضي',
  'Strap beam limit / stress': 'حد / إجهاد كمرة الربط',
  'kN·m / N/mm²': 'kN·m / N/mm²',
  'Strap beam': 'كمرة الربط',
  'NOT REQUIRED: e = {}': 'غير مطلوبة: e = {}',
  'the resultant sits at the centre, so there is no eccentricity for the beam to carry':
      'المحصلة في المركز، فلا لامركزية للكمرة تحملها',
  'the moments are for the full {} mm strip, as the steel formula above shows (it multiplies by the width); per metre they are {} and {} kN·m/m': 'العزوم للشريط الكامل {} مم، كما توضح معادلة الحديد أعلاه — تضرب في العرض —؛ ولكل متر هما {} و{} ⁦kN·m/⁩م',
  '{} mm² provided against {} required, bars along the {} mm length at {} mm across the {} mm width, {} mm clear': '{} مم² موضوع مقابل {} مطلوب، أسياخ على طول {} مم كل {} مم على عرض {} مم، و{} مم صافي',
  'the bottom steel is designed from the sagging moment at the column centre; the hogging moment at the support designs the top steel. Both moments are printed above, so the basis of each is on the page': 'الحديد السفلي متصمم من العزم السفلي عند مركز العمود؛ وعزم الركيزة بيصمم الحديد العلوي. والعزمين مطبوعين فوق، فأساس كل واحد على الصفحة',
  'the app design: {} mm² across the {} mm width, d {} mm from the top face, cover per {}{}; the ported sheet carries none for this moment': 'تصميم التطبيق: {} مم² على عرض {} مم، وd {} مم من الوجه العلوي، والغطاء حسب {}{}؛ والورقة المرحلة ليس فيها شيء لهذا العزم',
  '{} mm across the {} mm width, {} mm clear against the {} mm cl {}{}{}{} floor (the greater of the bar and {} x the {} mm aggregate); provided {} mm² against {} required': '{} مم على عرض {} مم، و{} مم صافي مقابل حد {} مم بند {}{}{}{} (الأكبر من السيخ و{} × الركام {} مم)؛ والموضوع {} مم² مقابل {} مطلوب',
  'the cantilever measured from the column face, half the projection, not the full projection: a doubled arm would give four times the moment. The transverse steel is the minimum either way, so the choice of arm does not change it': 'الكتليف مقاس من وجه العمود، نصف البروز، لا البروز كله: ذراع مضاعف يعطي أربعة أضعاف العزم. والحديد العرضي حد أدنى في الحالتين، فاختيار الذراع لا يغيره',
  'required / adopted in the transverse direction from the app arm, the same terms in the transverse direction; the minimum is {} mm²/m': 'المطلوب / الموضوع في الاتجاه العرضي من ذراع التطبيق، بنفس الحدود في الاتجاه العرضي؛ والحد الأدنى {} مم²/م',
  'the transverse section the app uses, computed and never printed until now':
      'القطاع العرضي الذي يستخدمه التطبيق، محسوب ولم يكن مطبوعا قبل الآن',
  'the limit the strap ratio above divides by, and the stress it is a ratio of; with the resultant at e = {} the beam is not required, so the stress is zero and no verdict is claimed': 'الحد الذي تقسم عليه نسبة كمرة الربط أعلاه، والإجهاد الذي هي نسبة منه؛ وعندما تكون المحصلة عند e = {} فالكمرة غير مطلوبة، فالإجهاد صفر ولا حكم مدعى',
  'clear span {} mm, d {} mm, As {} mm², q/q_cu {}':
      'بحر صافي {} مم، d {} مم، ⁦As⁩ {} مم²، ⁦q/q_cu⁩ {}',

  'required: M {} kN·m, V {} kN': 'مطلوبة: M {} ⁦kN·m⁩، وV {} ⁦kN⁩',
  'The bottom steel is designed from the sagging moment at the column centre and the top steel from the hogging moment at the support; both moments are printed above so the basis of each is on the page. The top steel is the app own design - the sheet this was ported from carries none for the hogging moment. The transverse arm is the cantilever from the column face, half the projection, because a doubled arm gives four times the moment; the transverse steel is the minimum either way. The strap beam is designed in full: with the resultant at the centre there is no eccentricity, so it prints NOT REQUIRED, and with the resultant off centre it designs and says so when a {} x {} section cannot carry the moment it is given. The soil pressure, the elastic modulus and the subgrade modulus are inputs from the geotechnical report; nothing here derives them.': 'الحديد السفلي مصمم من العزم السفلي عند مركز العمود، والعلوي من عزم الركيزة؛ والعزمان مطبوعان أعلاه فأساس كل واحد على الصفحة. والحديد العلوي تصميم التطبيق، والورقة التي رحل منها ليس فيها شيء لعزم الركيزة. والذراع العرضي هو الكتليف من وجه العمود، نصف البروز، لأن ذراعا مضاعفا يعطي أربعة أضعاف العزم؛ والحديد العرضي حد أدنى في الحالتين. وكمرة الربط مصممة بالكامل: عندما تكون المحصلة في المركز لا لامركزية، فتطبع «غير مطلوبة»، وعندما تكون بعيدة عن المركز تصمم وتقول عندما لا يستطيع قطاع {} × {} أن يحمل العزم الذي أعطي لها. وضغط التربة ومعامل المرونة ومعامل التربة تحت الأساس مدخلات من تقرير الجيوتقنية؛ ولا شيء هنا يستنتجها.',

  'REVIEW: the strut-and-tie stress limit is not in this print of the code, so the tie is sized and its stress is not checked. Every other check on this sheet is computed and within limit.': 'مراجعة: حد إجهاد الشدة والعضادة ليس في هذه النسخة المطبوعة من الكود، فالشدة محجمة وإجهادها غير متحقق. وكل فحص آخر على هذه الورقة محسوب وداخل الحد.',
  'The soil pressure, the elastic modulus and the subgrade modulus are inputs from the geotechnical report; nothing here derives them.': 'ضغط التربة ومعامل المرونة ومعامل التربة تحت الأساس مدخلات من تقرير الجيوتقنية؛ ولا شيء هنا يستنتجها.',
  'ECP {}{} · punching {}{}{}{}, shear {}{}{}{} (eq {}{}), flexure {}{}{}, cracking {}{}{}': 'الكود المصري {}{} · ثقب {}{}{}{}، قص {}{}{}{} (معادلة {}{})، انحناء {}{}{}، تشقق {}{}{}',
  'INPUTS AND GRID': 'المدخلات والشبكة',
  'Cap length B': 'طول القاعدة B',
  'Cap width L': 'عرض القاعدة L',
  'Cap thickness t': 'سمك القاعدة t',
  't less cover less one bar diameter': 't ناقص الغطاء ناقص قطر سيخ',
  'Column centre x / y': 'مركز العمود x / y',
  'the column is not over the pile group': 'العمود ليس فوق مجموعة الخوازيق',
  'Pile capacity Qall': 'مقاومة الخازوق ⁦Qall⁩',
  'from the geotechnical report, never derived here':
      'من تقرير الجيوتقنية، ومش مستنتج هنا أبدا',
  'Edge distance': 'مسافة الحافة',
  'against φ/{} + {} = {} mm; the {} is practice, not code':
      'مقابل φ/{} + {} = {} مم؛ وال{} ممارسة، لا كود',
  'Pile spacing': 'تباعد الخوازيق',
  'against {} φ = {} mm': 'مقابل {} φ = {} مم',
  'Group capacity': 'مقاومة المجموعة',
  'n times Qall against Pu {} kN': 'n في ⁦Qall⁩ مقابل ⁦Pu⁩ {} ⁦kN⁩',
  'Eccentricity ex / ey': 'اللامركزية ⁦ex⁩ / ⁦ey⁩',
  'the moments are zero, so the resultant sits at the centre':
      'العزوم صفر، فالمحصلة في المركز',
  'PILE REACTIONS': 'ردود فعل الخوازيق',
  'the pile grid, from the count and the fractions':
      'شبكة الخوازيق، من العدد والكسور',
  'Sum of squares': 'مجموع المربعات',
  'identical both ways, the group is symmetric':
      'متساوي في الاتجاهين، المجموعة متماثلة',
  'Q max / Q min': 'أقصى Q / أدنى Q',
  'rigid distribution, every pile equal': 'توزيع جاسئ، كل خازوق كالآخر',
  'Q max / Q allowable': 'أقصى Q / Q المسموح',
  'no service load entered: Q allowable is a service value and Q max here is the ultimate one':
      'لا حمل خدمة مدخل: Q المسموح قيمة خدمية وأقصى Q هنا نهائي',
  'Q max at the service load against the pile capacity':
      'أقصى Q عند حمل الخدمة مقابل مقاومة الخازوق',
  'PUNCHING AT THE COLUMN': 'الثقب عند العمود',
  '{}(b+h) + {}d, sharp corners, Fig {}{}':
      '{}\u2066(b+h)\u2069 + {}d، أركان حادة، شكل {}{}',
  'Piles deducted': 'الخوازيق المخصومة',
  'the taper runs over one pile diameter at d/{}':
      'المخروط بيمتد على قطر خازوق عند d/{}',
  'Pu less the piles inside the perimeter': 'Pu ناقص الخوازيق داخل المحيط',
  'Q_up over b_o d': 'Q_up على b_o d',
  'q_cup adopted': 'q_cup المعتمد',
  'the lesser of the three; λs {} and q_umax {}':
      'الأقل من التلاتة؛ λs {} و⁦q_umax⁩ {}',
  'demand over capacity': 'الطلب على المقاومة',
  'PUNCHING AT THE PILE AND ONE-WAY SHEAR':
      'الثقب عند الخازوق والقص باتجاه واحد',
  'Perimeter at the pile': 'المحيط عند الخازوق',
  'q_up at the pile': 'q_up عند الخازوق',
  'Q max over b_o d': 'أقصى Q على b_o d',
  'q_cup {}{}-a at the pile': 'q_cup {}{}-أ عند الخازوق',
  'the first of the three, computed and not printed until now':
      'أول الثلاثة، محسوب ولم يكن مطبوعا قبل الآن',
  'q_cup at the pile': 'q_cup عند الخازوق',
  'the {}{}-c cap governs again': 'سقف {}{}-ج هو الحاكم مرة أخرى',
  'q_up / q_cup at the pile': 'q_up / ⁦q_cup⁩ عند الخازوق',
  'Shear section right / left': 'قطاع القص يمين / شمال',
  'd from the column face': 'd من وش العمود',
  'Q at the governing section': 'Q عند القاطع الحاكم',
  'three piles beyond the section': 'تلات خوازيق بعد القاطع',
  'Q at the section over b d': 'Q عند القاطع على b d',
  '{} sqrt(fcu/γc), cl {}{} via {}{}{}{}{}':
      '{} جذر \u2066(fcu/γc)\u2069، بند {}{} عن طريق {}{}{}{}{}',
  'q_u against q_cu, each way': 'q_u مقابل ⁦q_cu⁩، في كل اتجاه',
  'Every figure here is computed by the app engine, and each row names where its number comes from. The reactions are a rigid distribution: the cap and the soil are not in the calculation. The punching perimeter is the sharp corner {}(b+h) + {}d of Fig {}{}.': 'كل رقم هنا محسوب بمحرك التطبيق، وكل صف يسمي مصدر رقمه. وردود الفعل توزيع جاسئ: القاعدة والتربة ليست في الحساب. ومحيط الثقب هو الركن الحاد {}\u2066(b+h)\u2069 + {}d من شكل {}{}.',
  'Pile cap, steel': 'قاعدة الخازوق، الحديد',
  'ECP {}{} · flexure {}{}{}, minimum steel {}{}{}, cracking {}{}{} and Table {}{}': 'الكود المصري {}{} · انحناء {}{}{}، حد أدنى للحديد {}{}{}، تشقق {}{}{} وجدول {}{}',
  '{} φ{} at {} mm': '{} φ{} كل {} مم',
  'Moment at the face, x': 'العزم عند الوش، x',
  'pile reaction times the arm to the column face':
      'رد فعل الخازوق في الذراع لوش العمود',
  'Moment at the face, y': 'العزم عند الوش، y',
  'As required, x': 'As المطلوب، ⁦x⁩',
  'k {} N/mm², d {} mm': 'k {} N/mm²، d {} مم',
  'As required, y': 'As المطلوب، y',
  'M over fy {} d': 'M على ⁦fy⁩ {} d',
  'Mu,max, x': 'أقصى ⁦Mu⁩، x',
  'Rmax {} from Table {}{} at fy {}': 'أقصى R {} من جدول {}{} عند ⁦fy⁩ {}',
  'Mu,max, y': 'أقصى ⁦Mu⁩، y',
  'Rmax from Table {}{} at fy': 'أقصى R من جدول {}{} عند ⁦fy⁩',
  'at {} mm centres': 'كل {} مم',
  'Minimum steel': 'الحد الأدنى للحديد',
  '{} percent of Ac at fcu {}': '{} في المية من ⁦Ac⁩ عند ⁦fcu⁩ {}',
  'Strip minimum': 'الحد الأدنى للشريط',
  '{} φ{} per metre': '{} φ{} لكل متر',
  'Clear spacing': 'المسافة الصافية',
  'the floor is the greater of the bar and {} x the {} mm aggregate, {} mm; no maximum applies':
      'الحد هو الأكبر من السيخ و{} × الركام {} مم، {} مم؛ ولا حد أقصى',
  'Crack steel, x / y': 'حديد التشقق، x / y',
  'x from the cracked section; both directions are computed and the cap is square':
      'x من القطاع المتشقق؛ والاتجاهين محسوبين والقاعدة مربعة',
  'Governing requirement, x / y': 'المطلب الحاكم، x / y',
  'the greater of the flexure and the crack requirement, each direction':
      'الأكبر من مطلب الانحناء والتشقق، في كل اتجاه',
  'As provided per metre': 'As الموضوع لكل متر',
  '{} bars over {} mm': '{} سيخ على {} مم',
  'measured from the bar centre, cover plus half a bar':
      'مقاس من مركز السيخ، الغطاء زائد نص سيخ',
  'As over A_cef': 'As على A_cef',
  '{} + {} k{} k{} φ / rho, Eq {}{}': '{} + {} k{} k{} φ / ⁦rho⁩، معادلة {}{}',
  'Service moment': 'عزم الخدمة',
  'M over {}; the {} is an assumption, not a code factor':
      'M على {}؛ وال{} افتراض، لا معامل من الكود',
  'M over As {} d': 'M على ⁦As⁩ {} d',
  'beta {}, Eq {}{}': 'beta {}، معادلة {}{}',
  'against Table {}{}, exposure class {} mm':
      'مقابل جدول {}{}، قسم التعرض {} مم',
  'DIAMETER LOOP': 'حلقة الأقطار',
  'Pile cap, checks and status': 'قاعدة الخازوق، الفحوص والحالة',
  'ECP {}{} · strut and tie {}{}{}, bearing {}{}{}{}, anchorage {}{}{}{}':
      'الكود المصري {}{} · عضادة وشدة {}{}{}، ارتكاز {}{}{}{}، تثبيت {}{}{}{}',
  'Strut angle': 'زاوية العضادة',
  'STRUT AND TIE': 'العضادة والشدة',
  'Strut arm': 'ذراع العضادة',
  'from the column face to the governing pile': 'من وش العمود للخازوق الحاكم',
  'd over the arm; θ = {}°': 'd على الذراع؛ θ = {}°',
  'Tie force T': 'قوة الشدة T',
  'Q max over tan θ': 'أقصى Q على ⁦tan⁩ θ',
  'Strut force C': 'قوة العضادة C',
  'Q max over sin θ': 'أقصى Q على ⁦sin⁩ θ',
  'Strut and node stress': 'إجهاد العضادة والعقدة',
  'this edition prints no strut or node stress limit, and {}{}{}{} permits the model without one. Closing it needs a limit from another print': 'هذه النسخة لا تطبع حد إجهاد للعضادة أو العقدة، والبند {}{}{}{} يسمح بالنموذج من دونه. وإقفالها يحتاج حدا من نسخة أخرى',
  'BEARING AND ANCHORAGE': 'الارتكاز والتثبيت',
  'Bearing area': 'مساحة الارتكاز',
  'the column footprint': 'مسقط العمود',
  'Bearing factor': 'معامل الارتكاز',
  'sqrt(A{}/A{}) capped at {}': 'جذر \u2066(A{}/A{})\u2069 بحد أقصى {}',
  'cl {}{}{}{}; Pu {} kN, ratio {}': 'بند {}{}{}{}؛ ⁦Pu⁩ {} ⁦kN⁩، النسبة {}',
  'Eq {}{}; the minimum is {} φ = {} mm':
      'معادلة {}{}؛ والحد الأدنى {} φ = {} مم',
  'column face to cap edge less cover; ratio {}':
      'من وش العمود لحافة القاعدة ناقص الغطاء؛ النسبة {}',
  'Bottom steel': 'الحديد السفلي',
  '{} φ{} each way': '{} φ{} في كل اتجاه',
  'Top steel': 'الحديد العلوي',
  '{} φ{} at {} each way, from {}% of the section ({}{}{}{}{})':
      '{} φ{} كل {} في كل اتجاه، من {}% من القطاع ({}{}{}{}{})',
  'the plan size and the depth, less the lean':
      'مقاس المسقط والعمق، ناقص النظافة',
  'the sides and the soffit': 'الجوانب والباطن',
  'STATUS AND OPEN ITEMS': 'الحالة والبنود المفتوحة',
  'no stress limit in this print of the code, as above':
      'لا حد إجهاد في هذه النسخة من الكود، كما أعلاه',
  'Settlement and group effects': 'الهبوط وتأثيرات المجموعة',
  'settlement, group interaction and negative skin friction are outside this sheet':
      'الهبوط وتفاعل المجموعة والاحتكاك الجانبي السالب خارج هذه الورقة',
  'Soil pressure under the cap': 'ضغط التربة تحت القاعدة',
  'the reaction is a rigid distribution, so no pressure under the cap is formed':
      'رد الفعل توزيع جاسئ، فلا ضغط يتكون تحت القاعدة',
  'not read': 'غير مقروء',
  'cl {}{}{} is not in this print of the code and is not covered':
      'البند {}{}{} ليس في هذه النسخة من الكود وغير مغطى',
  'Unbalanced column moments': 'عزوم الأعمدة غير المتوازنة',
  'not carried': 'غير متحمل',
  'the moment is not transferred to the punching perimeter; the distribution is rigid':
      'العزم غير منقول إلى محيط الثقب؛ والتوزيع جاسئ',
  'Punching reinforcement': 'تسليح الثقب',
  'not designed': 'غير مصمم',
  'this sheet checks concrete only; if a ratio ever exceeds {} the detail of Fig {}{} is required':
      'هذه الورقة تفحص الخرسانة فقط؛ وإذا تجاوزت نسبة {} صار تفصيل شكل {}{} مطلوبا',
  'Service-load factor': 'معامل حمل الخدمة',
  'the crack check uses M / {} and the f_r term is omitted, which is conservative; the {} is an assumption, not a code factor': 'فحص التشقق يستخدم M / {} وحد f_r محذوف، وذلك في الجانب الآمن؛ وال{} افتراض، لا معامل من الكود',
  'The status is REVIEW, and the limits behind it are listed here one row each: a reader can act on a named gap and cannot act on a number. Nothing on this page is an app assumption except the {} service factor, which is marked as an assumption and not as a code factor.': 'الحالة «مراجعة»، والحدود التي وراءها مسرودة هنا صفا لكل واحد: القارئ يستطيع أن يتصرف في نقص مسمى ولا يستطيع أن يتصرف في رقم. ولا شيء على هذه الصفحة افتراض من التطبيق غير معامل الخدمة {}، وهو معلم كافتراض لا كمعامل من الكود.',

  "{} bars: his count. φ{} at {} mm gives {} each way, from {}% of the section ({}{}{}{}{}). The count is his, the bar and the spacing are the engine's.": '{} سيخ: العدد منه. وφ{} كل {} مم يعطي {} في كل اتجاه، من {}% من القطاع ({}{}{}{}{}). والعدد منه، والسيخ والتباعد للمحرك.',

  'the central band covers the full width, so the short-direction steel is uniform':
      'الشريط المركزي يغطي العرض كله، فحديد الاتجاه القصير متساو',
  'One beam · {0} spans · {1} m · ordinates per unit load':
      'كمرة واحدة · {0} بحر · {1} م · الإحداثيات لكل وحدة حمل',
  'engine · influence line': 'المحرك · خط تأثير',
  'Every line of the set over the span, drawn to the scale printed beside it, with the value at the peak written on the line it belongs to. The ordinates are per unit load; the table carries the same numbers.':
      'كل خط في المجموعة على البحر، مرسوم بالمقياس المكتوب إلى جانبه، والقيمة عند القمة مكتوبة على الخط الذي يخصه. والإحداثيات لكل وحدة حمل، والجدول فيه الأرقام نفسها.',
  'Lines {0} to {1} of {2} · the values are on sheet 1':
      'الخطوط من {0} إلى {1} من {2} · والقيم في الورقة 1',
  'detail · {0} mm of {1} mm shown': 'تفصيلة · {0} ⁦mm⁩ من {1} ⁦mm⁩ معروضة',
  'Scale 1:{0} on A4 · dimensions in mm':
      'مقياس 1:{0} على ⁦A4⁩ · الأبعاد بـ ⁦mm⁩',
  'Date': 'التاريخ',
  'NOTES': 'ملاحظات',
  'Notes': 'ملاحظات',
  'Level': 'المنسوب',
  'Scale': 'المقياس',
  'Rev': 'الإصدار',
  'FOUNDATION LEVEL': 'منسوب التأسيس',
  'FOUNDATION PLAN': 'مسقط القواعد',
  'Section through the panel, drawn at the scale printed beside it: the thickness and cover it was designed for, and the bars its steel area works out to at the entered diameter.':
      'قطاع في البلاطة، مرسوم بالمقياس المكتوب إلى جانبه: السماكة والغطاء اللذان صممت عليهما، والأسياخ التي تخرج مساحة حديدها عند القطر المدخل.',
  'Ø{0} @ {1} c/c (bottom)': 'Ø{0} @ {1} c/c سفلي',
  'Ø{0} @ {1} c/c (top)': 'Ø{0} @ {1} c/c علوي',
  'no top steel required': 'لا حديد علوي مطلوب',
  'B is the short direction of the pad, L is the long one':
      // The pad has no بحر: a بحر is the span a beam or a slab runs over, and
      // an isolated footing has none. The key says the words the man on site
      // says, not a translation of the English.
      'B هو الاتجاه القصير للقاعدة، وL هو الطويل',
  'ECP · cl. {0}': 'ECP · بند {0}',
  'ECP · cl. {0} · printed {1}': 'ECP · بند {0} · ص {1}',
  'ECP · cl. {0} · printed {1} (PDF {2})': 'ECP · بند {0} · ص {1} \u2066(PDF {2})\u2069',
  'sheet': 'الشيت',
  'sheet · {0}': 'الشيت · {0}',
  'engine': 'المحرك',
  'engine · {0}': 'المحرك · {0}',
  'engineering judgement': 'حكم هندسي',
  'engineering judgement · {0}': 'حكم هندسي · {0}',
  'Values': 'القيم',
  '{0} · max': '{0} · أقصى',
  '{0} · min': '{0} · أدنى',
  'One beam · span {0} m · ordinates per unit load':
      'كمرة واحدة · بحر {0} م · الإحداثيات لكل وحدة حمل',
  'Every number on this sheet is a field of the beam design: the moment from the continuous-beam solve, the steel from the section design, the shear at the support face. Nothing here is typed in by the report.':
      'كل رقم على هذه الورقة حقل من تصميم الكمرة: العزم من حل الكمرة المستمرة، والحديد من تصميم القطاع، والقص عند وجه الركيزة. ولا رقم هنا مكتوب في التقرير.',
  'Every number on this sheet is a field of the column design: the load and the moments from the frame, the section from the sizing loop, the steel and the ties from the engine. Nothing here is typed in by the report.':
      'كل رقم على هذه الورقة حقل من تصميم العمود: الحمل والعزوم من الإطار، والقطاع من لوب التحجيم، والحديد والكانات من المحرك. ولا رقم هنا مكتوب في التقرير.',
  'Every number on this sheet is a field of the footing design: the size from the allowable pressure, the depth from the three checks, the mesh from the moments. The central band is the one cl 6-59 densifies.':
      'كل رقم على هذه الورقة حقل من تصميم القاعدة: المقاس من ضغط التحمل، والعمق من الفحوص الثلاثة، والشبكة من العزوم. والشريط المركزي هو الذي يكثف فيه البند 6-59.',
  '{0} · right of the section': '{0} · يمين القطاع',
  '{0} · left of the section': '{0} · شمال القطاع',
  'Drawing colours: black = outline, dimensions, text - red = main steel - blue = links - green = secondary steel and mesh - orange = notes - mustard = warning. Line widths follow the same order.': 'ألوان الرسم: أسود = الحدود والأبعاد والنص، أحمر = الحديد الرئيسي، أزرق = الكانات، أخضر = الحديد الثانوي والشبكة، برتقالي = الملاحظات، أصفر خردلي = التحذير. وسماكات الخطوط بنفس الترتيب.',
  'Tables {} to {} print {} to {} ({}) mm; the class does not pick the number, the user does': 'جدول {} إلى {} يطبع {} إلى {} ({}) مم؛ والقسم ليس هو الذي يختار الرقم، بل المستخدم هو الذي يختاره',
  'the concrete grade f_cu is not entered; the steel grade f_y is not entered':
      'رتبة الخرسانة ⁦f_cu⁩ غير مدخلة؛ ورتبة الحديد ⁦f_y⁩ غير مدخلة',
  'checked against these; each already carries his corner factor {}':
      'يتحقق عليها؛ وكل واحد يحمل معامل الركن الخاص به {}',
  'checked against these; each already carries his edge factor {}':
      'يتحقق عليها؛ وكل واحد يحمل معامل الحافة الخاص به {}',
  'checked against these; each already carries his interior factor {}':
      'يتحقق عليها؛ وكل واحد يحمل معامل الداخلي الخاص به {}',
  'Meq x {} / {} = {}, the higher of the two':
      'Meq ⁦x⁩ {} / {} = {}، الأكبر من الاتنين',
  'Meq y {} / {} = {}, the higher of the two':
      'Meq ⁦y⁩ {} / {} = {}، الأكبر من الاتنين',

  '{} on the bar schedule': '{} في جدول الحديد',
  '{} walls are designed on the Wall pages; that engine picks no bar and rolls up no steel or concrete, so a line would be a guess': '{} حائطا مصمما في صفحات الحيوط؛ وهذا المحرك لا يختار سيخا ولا يجمع حديدا ولا خرسانة، فالسطر سيكون تخمينا',
  'Two-way solid slab {}': 'بلاطة مصمتة باتجاهين {}',
  'the bar schedule is one storey: {} x {} storeys; stirrups are outside that schedule':
      'جدول الحديد لدور واحد: {} × {} دور؛ والكانات خارج هذا الجدول',
  'the slab marks are one floor: {} x {} floors':
      'علامات البلاطات لدور واحد: {} × {} دور',

  'Two-way solid slab S{}': 'بلاطة مصمتة باتجاهين S{}',
  'ECP {} · depth {} and {}, dowel anchorage {}-ج':
      'الكود المصري {} · عمق {} و{}، تثبيت ال⁦dowels⁩ {}-ج',

  // The detail sheet's own two lines, keyed the way the coverage test keys a
  // literal: every number in the source becomes a {}, so '203-2025' is two of
  // them. They are here because the sheet prints them and the dictionary did
  // not carry them, which the coverage test refuses.
  'ECP {}{} · depth {}{}{} and {}{}{}, dowel anchorage {}{}{}{}-ج':
      'الكود المصري {}{} · عمق {}{}{} و{}{}{}، تثبيت الأشاير {}{}{}{}-ج',
  'from the column bars, cl {}{}{}{}-ج, p {}{}':
      'من أسياخ العمود، بند {}{}{}{}-ج، ص {}{}',

  'Not checked against seismic actions: no seismic case reaches this calculation. This design carries gravity and the other loads alone; carry the seismic case in yourself until the two are joined.': 'غير متحقق من أحمال الزلازل: لم تصل تركيبة زلزالية إلى هذا الحساب بعد، ولم تصل حالة زلزالية إلى هذا الحساب.',
  'This design carries gravity and the other loads alone; carry the seismic case in yourself until the two are joined.': 'هذا التصميم يحمل الجاذبية وباقي الأحمال وحدها؛ وحمل حالة الزلازل بنفسك حتى يتصل الاثنان.',

  'Sheet {} of {}': 'ورقة {} من {}',
  'Revision  {}': 'المراجعة  {}',
  'Date  {}': 'التاريخ  {}',

  'nothing': 'لا شيء',

  'OK {} (Eq {}{}, p {}{})': 'سليم {} (معادلة {}{}، ص {}{})',
  'PASS | qu ≤ q_cu (Eq {}{})': 'ناجح | ⁦qu⁩ ≤ ⁦q_cu⁩ (معادلة {}{})',
  'FAIL | qu > q_cu (Eq {}{})': 'راسب | ⁦qu⁩ > ⁦q_cu⁩ (معادلة {}{})',

  'ECP {}{} · combined footing · cl {}{}{}{}, {}{}{}, {}{}{}{}':
      'الكود المصري {}{} · قاعدة مشتركة · بند {}{}{}{} و{}{}{} و{}{}{}{}',
  'RIGIDITY GATE, CL {}{}{}{}, EQ {}{}':
      'بوابة الجساءة، بند {}{}{}{}، معادلة {}{}',
  'this edition prints no strut or node stress limit, and {}{}{}{} (item {}, printed p.{}{}) permits the model without one. Closing it needs a limit from another print': 'هذه النسخة لا تطبع حد إجهاد للعضادة أو العقدة، والبند {}{}{}{} — البند {}، ص.{}{} — يسمح بالنموذج من دونه. وإقفالها يحتاج حدا من نسخة أخرى',

  'ARITHMETIC': 'حساب',
  'Backfill': 'ردم',
  'Beam': 'كمرة',
  'Bracing': 'تدعيم',
  'CONCRETE': 'خرسانة',
  'Capacity': 'المقاومة',
  'Case': 'حالة',
  'Check': 'فحص',
  'Column': 'عمود',
  'Covers': 'الأغطية',
  'EARTHWORK': 'أعمال ترابية',
  'Eq': 'معادلة',
  'Excavation': 'حفر',
  'FAIL': 'راسب',
  'FORMWORK': 'شدات',
  'Factors': 'المعاملات',
  'Families': 'العائلات',
  'Formwork': 'شدات',
  'Group': 'مجموعة',
  'Laps': 'التراكبات',
  'MEASURE': 'القياس',
  'OK': 'سليم',
  'Panel': 'الباكية',
  'SLABS': 'البلاطات',
  'STEEL': 'الحديد',
  'Slenderness': 'النحافة',
  'Soil': 'التربة',
  'State': 'الحالة',
  'Status': 'الحالة',
  'Tables': 'الجداول',
  'Utilisation': 'الاستغلال',
  'Wall': 'حيطة',
  'Wastage': 'الهالك',
  'cap': 'سقف',
  'clears': 'بيعدي',
  'exact': 'دقيق',
  'groups': 'مجموعات',
  'legs': 'أرجل',
  'lines': 'سطور',
  'lim': 'حد',

  'Sheet': 'ورقة',
  'of': 'من',

  // --- tags ------------------------------------------------------------
  'HIS SHEET': 'ورقته',
  'REFUSED': 'مرفوض',
  'WITHIN': 'داخل المسموح',
  'OVER': 'فوق المسموح',
  'PENDING': 'معلق',
  'UNVERIFIED': 'غير متحقق',
  'AS HIS FILE': 'كما في ملفه',
  'LOCAL': 'محلي',
  'CODE-VERIFIED': 'متحقق من الكود',
  'REVIEW': 'مراجعة',
  'VERDICT': 'الحكم',
  'EMPTY': 'فاضي',
  'corner': 'ركنية',
  'edge': 'طرفية',
  'interior': 'داخلية',
  'The published size does not carry its own demand: at {0} x {1} mm the demand asks for {2} x {3} mm, and the capacity at the published size is {4} kN against a demand of {5} kN at that same size. The numbers below belong to the size shown, and the size itself is a decision, not a result.': 'المقاس المنشور لا يحمل طلبه: على {0} × {1} مم يطلب الطلب {2} × {3} مم، والقدرة على المقاس المنشور {4} ⁦kN⁩ مقابل طلب {5} ⁦kN⁩ على المقاس نفسه. والأرقام أدناه للمقاس الظاهر، والمقاس نفسه قرار لا نتيجة.',
  'Open': 'مفتوح',
  'Checks marked CODE-VERIFIED were made against the clause named beside them. ARITHMETIC ONLY means the arithmetic was checked and the clause behind it was not. REVIEW means a value could not be established and nothing was assumed to fill it.': 'الفحوصات المكتوب عليها «متحقق من الكود» أجريت على البند المكتوب إلى جانبها. «حساب فقط» يعني أن الحساب روجع والبند الذي وراءه لا. «مراجعة» يعني أن قيمة لم تتأسس ولم تفترض قيمة أخرى أنها تملؤها.',

  'CODE-VERIFIED: plate coefficients ECP 203-2025 Table 6-1, cl 6-3-1-2 (pp 6-8), divisors Eq 6-7a/b/c, closed forms Eq 6-8; his alpha and beta pairs match the table. The clause limits the live load to 5 kN/m2 and this model is at 2. The code route, Eq 4-82 and Eq 6-8, gives {0} and {1} sagging; the table gives {2} and {3}. The design takes the larger, so the sagging steel is {4} and {5} mm²/m, and the hogging steel comes from the table route alone, because the code route gives no support moment of its own.': 'متحقق من الكود: معاملات البلاطة من جدول 6-1 في الكود المصري 203/2025، بند 6-3-1-2 — ص 6-8 —، والمقسومات من معادلات 6-7أ/ب/ج، والصيغ المقفولة من معادلة 6-8؛ وأزواج ألفا وبيتا مطابقة للجدول. والبند يحدد الحمل الحي بـ5 kN/m² وهذا النموذج على 2. ومسار الكود، معادلة 4-82 ومعادلة 6-8، يعطي {0} و{1} عزما موجبا؛ والجدول يعطي {2} و{3}. والتصميم يأخذ الأكبر، فحديد العزم الموجب {4} و{5} مم²/م، وحديد العزم السالب يأتي من مسار الجدول وحده، لأن مسار الكود لا يعطي عزما عند الركيزة من عنده.',

  'Dimension lines print the section in millimetres. The link is the dashed line, hooked at {} degrees; the bars are the filled circles, each at the cover, the link and half a bar from the face, and the four ringed circles are the corner bars.': 'خطوط الأبعاد ترسم القطاع بالمليمتر. والكانة هي الخط المتقطع، وليتها على {} درجة؛ والأسياخ هي الدوائر الممتلئة، كل واحد على الغطاء والكانة ونصف سيخ من السطح، والدوائر الأربعة المحلوقة هي أسياخ الأركان.',
  'To scale: the bars as placed, the link hooked at {} degrees, the corner bars ringed. HIS SHEET = his own cell, reproduced · ARITHMETIC ONLY = arithmetic checked, clause not · REVIEW = a value not established, nothing assumed. The bars are drawn where the layout puts them, not to their own scale. {}': 'بمقياس الرسم: الأسياخ كما وضعت، والكانة ليتها على {} درجة، وأسياخ الأركان محلوقة. «ورقته» = خليته منقولة كما هي · «حساب فقط» = الحساب روجع والبند لا · «مراجعة» = قيمة لم تتأسس ولم تفترض قيمة أخرى. والأسياخ مرسومة في موضعها الذي يضعه التوزيع، لا بمقياسها. {}',

  'not designed: the project has not entered f_cu and f_y':
      'غير مصمم: المشروع ليس فيه ⁦f_cu⁩ و ⁦f_y⁩',
  'Thickness {0} the required {1} mm; flexure {2}, shear {3}, deflection {4} on the span/depth rule that set the thickness.{5}{6}': 'السماكة {0} المطلوب {1} مم؛ الانحناء {2}، القص {3}، الترخيم {4} على قاعدة البحر/العمق التي حددت السماكة.{5}{6}',
  'meets': 'مستوفية',
  'does not meet': 'غير مستوفاة',
  'passes': 'ناجح',
  'fails': 'فاشل',
  'ld (cl 4-2-5-1) {0} mm · needs ld + 0.30d = {1} mm · has 1.00(Mu/Qu) + la = {2} mm · {3} · his ladder {4} / {5} mm': 'ld — بند 4-2-5-1 — {0} مم · يحتاج ld + 0.30d = {1} مم · وعنده 1.00\u2066(Mu/Qu)\u2069 + la = {2} مم · {3} · سلمه {4} / {5} مم',
  'met': 'مستوفي',
  'below': 'أقل',
  'His M294 sentence, English half: {0}':
      'جملة ⁦M294⁩ الخاصة به، الجزء الإنجليزي: {0}',
  'Every law on this sheet is a printed clause of ECP 203/2025, cited to its page. Nothing here is an office rule.': 'كل قانون على هذه الورقة بند مطبوع من الكود المصري 203/2025، ومكتوب معه صفحته. ولا قاعدة مكتب هنا.',
  'NOT VERIFIED - NOT A CODE CLAUSE': 'غير متحقق، وليس بند كود',
  '{0}: {1}. The number is computed on a rule of this office, not on a printed clause, and it is not to be cited as one.': '{0}: {1}. والرقم محسوب على قاعدة من قواعد المكتب، لا على بند مطبوع، ولا يصح الاستشهاد به كبند.',
  '{0} sheets including this cover.': '{0} ورقة بهذا الغلاف.',
  'The slab marks are on the bar schedule: {0} bars across the panels, each with its mark, its shape, its number and its cut length. They are not repeated here, because the schedule is the sheet the fixer works from and a second copy is a second thing to keep in step.': 'علامات البلاطات في جدول التسليح: {0} سيخ على البلاطات، كل واحد بعلامته وشكله وعدده وطول قطعه. وهي غير مكررة هنا، لأن الجدول هو الورقة التي يعمل منها الحداد، والنسخة الثانية شيء آخر يجب أن يتطابق معه.',
  "Bars, links, section and cover are the section schedule's own row for {0}. The bar mark on this drawing is the mark on that row.": 'الأسياخ والكانات والقطاع والغطاء كلها من صف جدول القطاعات الخاص بـ{0}. وعلامة السيخ على هذا الرسم هي العلامة نفسها على هذا الصف.',

  // The slab sheet's own rows. These are the ones the man on site reads first:
  // what the panel is, what steel goes in it, and whether the numbers were
  // checked. The units stay Latin beside them - mm, kN.m/m, MPa are the same
  // in every office.
  'SLAB DESIGN SHEET': 'ورقة تصميم بلاطة',
  'Geometry': 'الأبعاد',
  'Materials': 'المواد',
  'Minimum thickness': 'السمك الأدنى',
  'Flexure': 'الانحناء',
  'Shear': 'القص',
  'Clear span, short direction': 'البحر الصافي في الاتجاه القصير',
  'Panel ratio': 'نسبة البحرين',
  'Thickness entered': 'السمك المدخل',
  'Cover': 'الغطاء',
  'Bar diameter': 'قطر السيخ',
  'Concrete fcu': 'مقاومة الخرسانة ⁦fcu⁩',
  'Steel fy': 'إجهاد الصلب ⁦fy⁩',
  'Required': 'المطلوب',
  'Table 4-10 waiver at': 'حد الإعفاء، جدول 4-10',
  'Thickness check': 'تحقق السمك',
  'As+ required': 'التسليح السفلي المطلوب ⁦As+⁩',
  'As- required': 'التسليح العلوي المطلوب ⁦As-⁩',
  'As min': 'الحد الأدنى للتسليح ⁦As,min⁩',
  'Moment limit': 'حد العزم',
  'Flexure check': 'تحقق الانحناء',
  'Shear check': 'تحقق القص',
  'span moment': 'عزم البحر',
  'support moment': 'عزم الركيزة',
  'at d from the face': 'd من الوجه',
  'applies to this panel': 'على البلاطة',
  'not reached': 'لم يبلغ',
  'inputs': 'المدخلات',
  'long / short': 'طويل / قصير',
  'SAFE': 'آمن',
  'NOT SAFE': 'غير آمن',
  'Project': 'المشروع',
  'Revision': 'المراجعة',
  'Sheets': 'الأوراق',
  'Source': 'المصدر',

  // The clause references and the thickness sentence. The words around a
  // reference are the sheet's language; the number inside it is Latin, because
  // it is read aloud, copied and looked up in the code.
  'cl. {0}': 'بند {0}',
  'cl. {0} · p. {1}': 'بند {0} · ص. {1}',
  'cl. {0} · item {1}': 'بند {0} · النقطة {1}',
  'cl. {0} · item {1} · p. {2}': 'بند {0} · النقطة {1} · ص. {2}',
  't = {0} ≥ {1} mm': 'السمك {0} ≥ {1} ⁦mm⁩',
  't = {0} < {1} mm required': 'السمك {0} < {1} ⁦mm⁩ المطلوب',
  'the absolute minimum · {0}': 'الحد المطلق · {0}',
  '{0}/{1} · {2}': '{0}/{1} · {2}',

  'Solid slab panel': 'بلاطة مصمتة',
  'ECP 203-2025 · one-way solid slab · one panel · {0} mm, fcu {1}, fy {2}':
      'الكود المصري 203-2025 · بلاطة مصمتة باتجاه واحد · بحر واحد · {0} ⁦mm⁩، ⁦fcu⁩ {1}، ⁦fy⁩ {2}',

  'INVALID INPUT': 'مدخل غير صحيح',
  'NOT COMPUTED': 'لم يحسب',
  'COMPUTED': 'محسوب',
  'PASS': 'ناجح',
  'CLEAN': 'سليم',
  'OPEN': 'مفتوح',

  // --- the shop sheet: labels that read Arabic on an Arabic sheet ------
  'Storey height': 'ارتفاع الدور',
  'Total risers': 'عدد القوائم للدور',
  'Risers per flight': 'القوائم لكل قلبة',
  'Riser': 'القائمة',
  'Goings per flight': 'النائمات لكل قلبة',
  'Going (tread)': 'النائمة',
  'Flight run': 'بحر القلبة',
  'Half landing': 'البسطة الوسطية',
  'Opening (run + landing)': 'الفتحة (بحر + بسطة)',
  'Overall width': 'العرض الكلي',
  'Flight width': 'عرض القلبة',
  'Well gap': 'فاصل البئر',
  'Slope': 'الميل',
  'Waist': 'سماكة القلبة',
  'Levels': 'المناسيب',
  'Clear headroom': 'صافي الارتفاع تحت القلبة',
  '2R + T (practice)': '2R + ⁦T⁩ (عادة صناعة)',
  'Cover, flight': 'الغطاء في القلبة',
  'Cover, landing': 'الغطاء في البسطة',
  'Unit weight of steel': 'وزن المتر',
  'Development length': 'طول التثبيت',
  'MARK': 'العلامة',
  'LOCATION': 'الموضع',
  'SPACING': 'المسافة',
  'ITEM': 'البند',
  'VALUE': 'القيمة',
  'PAGE': 'الصفحة',
  'CLAUSE': 'الرقم',
  'ANCHORAGE': 'طول التثبيت',
  'HELD AT': 'التثبيت عند',
  'POSITION': 'الموضع',
  'SHAPE': 'الشكل',
  '(part of the floor slab)': '(جزء من بلاطة الدور)',
  'First flight {}R @ {} rising': 'القلبة الأولى {}R @ {} صاعد',
  'Second flight {}R @ {} rising': 'القلبة التانية {}R @ {} صاعد',
  'Total rise {}': 'إجمالي الصعود {}',
  // The composer's own notes and refusals: what a plate says when it cannot
  // print what was asked. They reach the man the sheet is for, so they are in
  // his language like everything else on it.
  '{0}: its words print at {1} mm{2}, below the plate\'s {3} mm. They are not enlarged - that runs each line into the one under it - so the drawing\'s own text size is what has to change, or the view drawn at a finer scale.':
      '{0}: كلماته تطبع على {1} مم{2}، أقل من {3} مم للوحة. ولن تكبر — فذلك يدخل كل سطر في الذي تحته — فالذي يتغير هو مقاس نص الرسمة نفسها، أو يرسم المنظر بمقياس أدق.',
  '{0}: the smallest word prints at {1} mm{2}, under the {3} mm floor this set is printed at. The scale is already the finest this sheet carries, so the sheet has to be larger.':
      '{0}: أصغر كلمة تطبع على {1} مم{2}، أقل من {3} مم التي يطبع عليها الطقم. وهذا المقياس هو أدق ما تحمله هذه الورقة، فالورقة نفسها يجب أن تكبر.',
  'the title block states no scale and does not say so':
      'البلوك يقول إن اللوحة بلا مقياس ولم يكتبها',
  'the title block states no scale and the sheet prints one: {0}':
      'البلوك يقول بلا مقياس واللوحة طبعت مقياسا: {0}',
  'Waist {}': 'سماكة القلبة {}',
  'Slope {} deg': 'الميل {}°',
  'Stair well': 'بئر السلم',
  '0.000 to +1.530': '0.000 إلى +1.530',
  'Lap length: the clause is not verified yet': 'طول التراكب: البند لم يتحقق بعد',
  'Hook 90 deg, bend radius: the clause is not verified yet': 'خطاف 90°، نصف قطر الانحناء: البند لم يتحقق بعد',
  'hookedOne': 'خطاف واحد',
  'hookedBoth': 'خطافين',
  'closedLink': 'كانة مقفولة',
  'cranked': 'كرنك',
  'two cranks': 'كرنكين',
  'DETAIL 1:10': 'تفصيلة 1:10',
  'BOTTOM BARS INTO THE LANDING': 'أسياخ سفلية داخل البسطة',
  'REINFORCEMENT DETAILS  1:10': 'تفاصيل التسليح 1:10',
  'MAIN': 'رئيسي',
  'DIST': 'توزيع',
  'COVER': 'الغطاء',
  'BARS': 'عدد الأسياخ',
  'LENGTH m': 'الطول م',
  'WEIGHT kg': 'الوزن كجم',
  'waist on the slope': 'سماكة القلبة على الميل',
  'steps': 'الدرجات',
  'per flight': 'القلبة الواحدة',
  'two flights': 'القلبتين',
  'half landing': 'البسطة الوسطية',
  'TOTAL m3': 'الإجمالي م3',
  'CUT': 'القص',
  'CUT LENGTH': 'طول القص',
  'UNIT WT': 'وزن المتر',
  'TOTAL WT': 'الوزن الكلي',
  'No.': 'العدد',
  'DIA': 'القطر',
  'BAR': 'السيخ',
  'TOTAL': 'الإجمالي',
  'GENERAL NOTES': 'ملاحظات عامة',
  'REINFORCEMENT PLAN': 'مسقط التسليح',
  'BAR BENDING SCHEDULE': 'جدول حديد التسليح',
  'STAIR DATA': 'بيانات السلم',
  'WAIST': 'السماكة',
  'SLOPE': 'الميل',
  'REINFORCEMENT LEGEND': 'دليل التسليح',
  'ELEMENT SCHEDULE': 'جدول العناصر',
  'MATERIALS AND COVER': 'المواد والغطاء',
  'REINFORCEMENT SCHEDULE': 'جدول التسليح',
  'CODE REFERENCE': 'مرجع البنود',
  'BARS AND ANCHORAGE': 'الأسياخ والتثبيت',
  'STEEL BY DIAMETER': 'الحديد بالأقطار',
  'Exposure': 'التعرض',
  'ELEMENT': 'العنصر',
  'SIZE': 'المقاس',
  'LEVEL': 'المنسوب',
  'PLAN': 'المسقط',
  'SECTION ACROSS THE FLIGHT': 'قطاع عرضي في القلبة',
  'FLIGHT ALONG: 3 STEPS': 'القلبة طوليا: 3 درجات',
  'SECTION THROUGH THE HALF LANDING': 'قطاع في البسطة الوسطية',
  'SUPPORT: FLIGHT INTO LANDING': 'المسند: القلبة تدخل البسطة',
  'SECTION THROUGH BOTH FLIGHTS': 'قطاع خلال القلبتين',
  'The development and lap lengths in the last column of BARS AND ANCHORAGE come from the development clause; the cell carries a dash until it arrives. A dash means not yet, not zero.': 'أطوال التثبيت والتراكب في العمود الأخير من جدول الأسياخ والتثبيت تحدد من بند التثبيت، والخانة تاركة شرطة حتى يصل البند. والشرطة تعني «بعد» لا صفرا.',
  'A single step detail at 1:5 is added when the sheet can hold more than one scale; at 1:10 one step is 29 x 17 mm and the cover 2 mm, so it would show nothing.': 'تفصيلة الدرجة المنفردة على 1:5 تضاف عندما تصير اللوحة متعددة المقاييس؛ وعلى 1:10 الدرجة الواحدة 29 × 17 مم والغطاء 2 مم، فلا توضح شيئا.',
  'The 3 STEPS box is 87 x 70 mm at 1:10: 87 = three goings, 70 = two risers plus the waist on the slope. The top and bottom covers are inside the box, and no bar of this detail falls outside it.': 'صندوق «القلبة: 3 درجات» 87 × 70 مم على 1:10: 87 = 3 نائمات، و70 = قائمتان — 34 مم — + السماكة المائلة — نحو 35 مم —. والغطاء العلوي والسفلي داخل الصندوق، ولا سيخ من التفصيلة يخرج خارجه.',
  'This detail is at 1:10: the steel and cover dimensions are for explanation; anchorage and laps come from the development clause.': 'هذه التفصيلة على 1:10 — مقاسات الحديد والغطاء للتوضيح، والتثبيت والتراكب من بند التثبيت.',
  'This schedule is built from the engine own marks: the length is the cut length and the weight is d2/162.2. No rounded length and no estimated weight.': 'هذا الجدول مبني على علامات المحرك نفسها: الطول هو طول القص، والوزن من d²/162.2. ولا طول مقرب ولا وزن تقديري.',
  'The shape column prints the shape name from the engine until the bar shape painter lands in the tree; after that the shape is drawn in the same cell.': 'عمود الشكل يكتب اسم الشكل من المحرك حتى يصل رسام شكل السيخ إلى الشجرة، وبعدها يرسم الشكل في الخانة نفسها.',
  'Clause cells print the number with the page it was read on. A dash means the clause has not been verified yet.': 'خانات البنود تطبع الرقم مع الصفحة التي قرئ فيها. والشرطة تعني أن البند لم يتحقق بعد.',

  'PROJECT': 'المشروع',
  'DRAWING TITLE': 'اسم اللوحة',
  'SCALE': 'المقياس',
  'DATE': 'التاريخ',
  'DRAWN': 'رسم',
  'CHECKED': 'راجع',
  'APPROVED': 'اعتمد',
  'REV': 'مراجعة',
  'SHEET No.': 'رقم اللوحة',

  'The development and lap lengths come from the development clause, not from this sheet.': 'أطوال التثبيت والتراكب من بند التثبيت، لا من هذه اللوحة.',

  'Flight, bottom main': 'القلبة، سفلي رئيسي',
  'Flight, top over supports': 'القلبة، علوي عند المساند',
  'Flight, distribution': 'القلبة، توزيع',
  'Flight, top mesh': 'القلبة، شبكة علوية',
  'Landing, bottom main': 'البسطة، سفلي رئيسي',
  'Landing, distribution': 'البسطة، توزيع',
  'Landing, top over the flight edge': 'البسطة، علوي عند حد القلبة',
  'Into both landings': 'في البسطتين',
  'none required': 'غير مطلوب',
  'Over each support': 'على كل مسند',
  'Across the flight': 'عبر القلبة',
  'memo.title': 'مذكرة حسابات التصميم الإنشائي — سلم خرساني مسلح',
  'memo.revision': 'مراجعة',
  'memo.project': 'المشروع',
  'memo.page': 'صفحة',
  'memo.footer': 'كل رقم في هذه المذكرة من محرك التطبيق، ولا رقم مكتوب باليد.',
  'memo.h1': '1. الافتراضات مقابل بيانات المشروع',
  'memo.p1': 'هذا المشروع تجريبي بالكامل، وكل بياناته افتراضية ومكتوبة كذلك على كل لوحة. والأرقام التي تأتي من محرك التطبيق مفصولة عن الافتراضات التي اخترتها أنا، والجدول أدناه يفرق بينها.',
  'memo.h2': '2. الهندسة التي حلها المحرك',
  'memo.p2': 'الفتحة = بحر القلبة + بسطة واحدة، لأن بسطة الدور جزء من بلاطة الدور. مجموع بصمة السلم في المبنى = بحر + بسطتين، والفرق بينهم بسطة واحدة بالظبط.',
  'memo.h3': '3. الأحمال والعزوم',
  'memo.h4': '4. سجل البنود',
  'memo.p3': 'كل بند كودي في هذه المذكرة يجب أن يأتي بنصه ورقم الصفحة والطبعة. والخانات المكتوب فيها شرطة لم يصل بندها بعد، ولن تكتب من الذاكرة ولا من طبعة أخرى. واللوحات الست لا تسلم وفيها خانة بند فارغة.',
  'memo.col.item': 'البند',
  'memo.col.value': 'القيمة',
  'memo.col.unit': 'الوحدة',
  'memo.col.source': 'المصدر',
  'memo.storey': 'ارتفاع الدور',
  'memo.open.available': 'الفتحة المتاحة',
  'memo.open.required': 'الفتحة المطلوبة',
  'memo.open.verdict': 'الحكم: المتاحة ناقص المطلوبة',
  'memo.width': 'عرض القلبة',
  'memo.waist': 'سماكة القلبة',
  'memo.cover': 'الغطاء',
  'memo.fcu': 'الخرسانة',
  'memo.fy': 'الحديد',
  'memo.live': 'الحمل الحي',
  'memo.finishes': 'التشطيبات',
  'memo.risers': 'عدد القوائم للدور',
  'memo.split': 'توزيعها على القلبتين',
  'memo.riser': 'القائمة',
  'memo.tread': 'النائمة',
  'memo.comfort': 'معادلة الراحة',
  'memo.goings': 'النائمات للقلبة',
  'memo.run': 'بحر القلبة',
  'memo.landing': 'البسطة الوسطية',
  'memo.opening': 'الفتحة',
  'memo.overall': 'العرض الكلي',
  'memo.slope': 'الميل',
  'memo.headroom': 'صافي الارتفاع',
  'memo.selfweight': 'الوزن الذاتي',
  'memo.dead': 'الحمل الميت الكلي',
  'memo.factored': 'الحمل التصميمي',
  'memo.span': 'البحر الفعال',
  'memo.moment': 'العزم',
  'memo.depth': 'العمق الفعال',
  'memo.as': 'التسليح المطلوب',
  'memo.asmin': 'الحد الأدنى',
  'memo.asprov': 'التسليح المستخدم',
  'memo.spacing': 'المسافة',
  'memo.distribution': 'التوزيع',
  'memo.cl.minThickness': 'السماكة الأدنى',
  'memo.cl.section': 'تصميم القطاع للعزم',
  'memo.cl.minSteel': 'الحد الأدنى للتسليح',
  'memo.cl.shear': 'فحص القص',
  'memo.cl.cover': 'الغطاء الخرساني',
  'memo.cl.development': 'أطوال التثبيت',
  'memo.cl.laps': 'أطوال التراكب',
  'memo.cl.bends': 'أقطار الثني والخطافات',
  'memo.cl.deflection': 'الهبوط والتشققات',
  'memo.cl.loads': 'أحمال السلالم',
  'memo.cl.seismicDetail': '6-8-1-1 (مستخدم في التفصيل)',
  'memo.src.project': 'بيانات المشروع',
  'memo.src.solver': 'حل المساحة',
  'memo.src.enough': 'كافية',
  'memo.src.short': 'ناقصة',
  'memo.src.assumed': 'افتراض',
  'memo.src.height': 'من ارتفاع الدور',
  'memo.src.flights': 'سقف 14 قائمة',
  'memo.src.comfort': 'معادلة الراحة',
  'memo.src.risersMinusOne': 'القوائم − 1',
  'memo.src.goings': 'نائمات × نائمة',
  'memo.src.landing': 'أربع نائمات أو عرض القلبة',
  'memo.src.runPlusLanding': 'بحر + بسطة واحدة',
  'memo.src.flightsPlusGap': 'قلبتان + فاصل',
  'memo.src.slope': 'atan(قائمة/نائمة)',
  'memo.src.headroom': 'الدور − السماكة المائلة − التشطيبات',
  'memo.src.equivalent': 'السماكة المكافئة',
  'memo.src.selfPlusFinishes': 'ذاتي + تشطيبات',
  'memo.src.factors': 'معاملات الأحمال',
  'memo.src.span': 'الفتحة + العمق',
  'memo.src.simple': 'بحر بسيط الإسناد',
  'memo.src.depth': 'السماكة − الغطاء − نصف القطر',
  'memo.src.section': 'معادلة القطاع المستطيل',
  'memo.src.minClause': 'بند الحد الأدنى',
  'memo.src.barSpacing': 'القطر والمسافة',
  'memo.src.area': 'من المساحة',
  'memo.src.distribution': 'بند التوزيع',
  'memo.src.readOnPaper': 'اتقرأ على الورق',
  'memo.src.pending': 'لم يتحقق بعد',

  'FLIGHT INTO THE LANDING': 'القلبة تدخل البسطة',
  'FLIGHT ON THE LANDING BEAM': 'القلبة على كمرة الارتكاز',
  'BEAM': 'كمرة',
  'DETAIL': 'تفصيلة',

  // --- the seismic sheet ----------------------------------------------
  'Seismic design sheet': 'ورقة تصميم الزلازل',
  'The answer, the chain, and every gate':
      'النتيجة، والسلسلة التي أنتجتها، وكل بوابة',
  'ECP 203-2025 · chapter 8 · the seismic action and the ductility the frame is designed to':
      'الكود المصري 203-2025 · الباب الثامن · الزلازل والمطاولة التي صمم عليها الإطار',
  'Every row carries the clause and the printed page it came from. A row with no number says which of the reasons it is: a question nobody has answered, a run that stopped above it, a refusal by the chapter, or a part of the chapter this build does not carry.':
      'كل سطر معه البند والصفحة المطبوعة التي جاء منها. والسطر الذي ليس فيه رقم يقول أحد الأسباب: سؤال لم يجبه أحد، ولا رن وقف عنده، ولا رفض من الباب، ولا جزء من الباب لا يحمله هذا التطبيق.',
  // --- the circular column and the notes under a label -------------------
  // A note is read under the row it explains, so it says what the number is
  // measured against, not what it is called.
  'the section as detailed, against Mu lim ': 'القطاع كما هو مرسوم، مقابل ⁦Mu⁩ ⁦lim⁩',
  'spacing required, against a maximum of ': 'التقسيط المطلوب، مقابل حد أقصى',
  'circular section': 'قطاع دائري',
  'round the tie': 'حول الكانة',
  'from the circular engine': 'من محرك القطاع الدائري',
  'Demand moment  M': 'عزم الطلب  M',
  'sqrt(Mx² + My²)': 'جذر \u2066(Mx² + My²)\u2069',
  'of the gross area': 'من مساحة المقطع الكلية',
  'Moment capacity': 'مقاومة العزم',
  'not computed (no neutral axis at this axial)':
      'غير محسوب — لا محور متعادل عند هذا المحوري —',
  'no neutral axis was found at this axial': 'لا محور متعادل عند هذا المحوري',
  "at the demand\'s own direction": 'في اتجاه الطلب نفسه',
  'not computed (the clear height is not entered)':
      'غير محسوب — الارتفاع الحر غير مدخل —',
  'the bracing was never stated, so there is no limit':
      'التكتيف غير مذكور، فلا حد أقصى',
  'clear height over the diameter': 'الارتفاع الحر على القطر',


  // --- a refusal, said once and said in the sheet's language ----------
  // A verdict is read by the man who builds the element, so it is one of the
  // few places the sheet speaks a whole sentence rather than a label.
  'the axial capacity is under Pd':
      'مقاومة المحور أقل من ⁦Pd⁩',
  'the axial utilisation is over 1':
      'استغلال المحوري أكبر من 1',
  'the biaxial moment is over capacity':
      'العزم ثنائي المحور أكبر من مقاومته',
  'the slenderness ratio is over its cap and the column is refused':
      'نسبة النحافة أكبر من حدها والعمود مرفوض',
  'the steel ratio is over its ceiling':
      'نسبة الحديد أكبر من حدها الأقصى',
  'the published size does not carry its own demand':
      'المقاس المنشور لا يحمل طلبه',
  'the sizing loop did not settle':
      'دورة التصميم ما استقرتش',
  'NOT A DESIGN: {0}. The numbers above are what the engine reached; the sheet is printed so the refusal can be read, not so the column can be built from it.':
      'ليس تصميما: {0}. والأرقام أعلاه هي التي وصل إليها المحرك؛ والورقة تطبع ليقرأ الرفض، لا ليبنى منها العمود.',
  'NO SECTION: the column has no size or no bars, so the sheet has no section to draw. Enter the section on the card and print again.':
      'لا قطاع: العمود ليس له مقاس ولا حديد، فالورقة ليس لها قطاع ترسمه. أدخل القطاع على الكارت واطبع مرة أخرى.',
  'NO SECTION: the width or the depth is not entered, so the sheet has no section to draw. Enter the section and print again.':
      'لا قطاع: العرض أو العمق غير مدخل، فالورقة ليس لها قطاع ترسمه. أدخل القطاع واطبع مرة أخرى.',
  'NO PLAN: the footing has no size or no mesh, so the sheet has no plan to draw. Enter the load and the soil pressure and print again.':
      'لا مسقط: القاعدة ليس لها مقاس ولا شبكة، فالورقة ليس لها مسقط ترسمه. أدخل الحمل وضغط التربة واطبع مرة أخرى.',
  'NO PLAN: the plan has nothing to draw.':
      'لا مسقط: المسقط ليس فيه ما يرسم.',
  'Nothing is computed for "{0}", so there is no report to make: the set would be a cover over no sheets.':
      'لا شيء محسوب لـ"{0}"، فلا تقرير يعمل: المجموعة تخرج غلافا على ورق لا وجود له.',

  // --- deliberately Latin on every sheet -------------------------------
  // A section letter, a bar mark, a unit and the diameter sign are marks
  // a drawing is read by. An Arabic word in their place is a different
  // mark, and a bar mark that does not match the schedule is a bar set in
  // the wrong place.

  'the building\'s own panel': 'لوحة المبنى نفسه',
  'the grid': 'الشبكة',
  'Topping bar': 'سيخ الطبة',
  'Moment per rib': 'العزم لكل عصب',
  'Effective depth': 'العمق الفعال',
  'As required': 'الحديد المطلوب',
  'As minimum': 'الحديد الأدنى',
  'Governed by': 'الحاكم',
  'As flexure': 'حديد الانحناء',
  'the app\'s own flexure formula': 'صيغة الانحناء الخاصة بالتطبيق',
  'the app\'s own formula on a one-metre strip': 'صيغة التطبيق على شريحة بعرض متر',
  'cl. 6-2-1-2-3 on the topping section': 'البند 6-2-1-2-3 على مقطع الطبة',
  'cl. 6-2-2-2 · p. 6-14: 3 Ø6 per metre': 'البند 6-2-2-2 · ص.6-14: 3 Ø6 لكل متر',
  'Mesh long way': 'شبكة الطبة · الاتجاه الطويل',
  'Mesh short way': 'شبكة الطبة · الاتجاه القصير',
  'cl. 6-2-1-3-4-أ · p. 6-9 caps the spacing at 200 mm - the two-way slab clause, applied to this topping': 'البند 6-2-1-3-4-أ · ص.6-9: سقف 200 مم — بند بلاطات الاتجاهين',
  'Bars per rib': 'أسياخ العصب',
  'arithmetic on the area': 'حساب على المساحة',
  'Running to the support': 'ممتدة إلى الركيزة',
  'the app\'s own decision until 6-2-2-4 is read': 'قرار التطبيق إلى أن يقرأ البند 6-2-2-4',
  'May stop at': 'يجوز أن تنتهي عند',
  'the moment along the span is not known here': 'العزم على طول البحر غير معروف هنا',
  'copied from the main rib: the app\'s own decision': 'منسوخ من العصب الرئيسي: قرار التطبيق',
  'minimum': 'الحد الأدنى',
  'flexure': 'الانحناء',
  'rib': 'عصب',
  'Ribbed slab panel': 'بلاطة مفرغة',
  'Ribbed slab': 'بلاطة مفرغة',
  '{0} sheets · revision {1}{2}': '{0} ورقة · مراجعة {1}{2}',
  'demo': 'تجريبي',
  'Ribs at': 'الأعصاب على',
  'The section is drawn on the screen from the same numbers this sheet prints: one design, two readers.': 'المقطع مرسوم على الشاشة من الأرقام نفسها التي تطبعها هذه الورقة: تصميم واحد وقارئان.',
  'ECP 203-2025 · one-way ribbed slab · {0} × {1} m · t {2} mm, fcu {3}, fy {4}': 'الكود المصري 203-2025 · بلاطة مفرغة باتجاه واحد · {0} × {1} م · t {2} مم، ⁦fcu⁩ {3}، ⁦fy⁩ {4}',
  'Topping': 'الطبة',
  'w l^2/8 on the rib': 'w l²/8 على العصب',
  'Rib bar': 'غطاء سيخ العصب',
  'cl. 6-2-1-2-3 on b·t': 'البند 6-2-1-2-3 على b·t',
  'cl. 6-2-2-2 · pp. 6-14, 6-15': 'البند 6-2-2-2 · ص.6-14، 6-15',
  'Rib bars': 'أسياخ النصب',
  'Panel steel': 'حديد البلاطة',
  'The section is drawn on the screen from the same numbers; the plate is a separate file.': 'المقطع مرسوم على الشاشة من نفس الأرقام؛ واللوحة ملف منفصل.',
  'Rib': 'العصب',
  'Transverse ribs': 'الأعصاب العرضية',
  'The panel': 'البلاطة',
  'The average load': 'المتوسط الحمل',
  'The slab thickness': 'سماكة البلاطة',
  'The slab floor of 100 mm': 'الحد الأدنى للبلاطة ١٠٠ مم',
  'The slab depth': 'عمق البلاطة',
  'The slab steel, each way': 'حديد البلاطة في كل اتجاه',
  'The line load on the beam': 'حمل المتر الطولي على الكمرة',
  'The design moment': 'عزم التصميم',
  'The effective depth': 'العمق الفعال',
  'The steel': 'التسليح',
  'The shear': 'القص',
  'The bars on the legs': 'الأسياخ على الأرجل',
  'The load factors': 'معاملات الحمل',
  'the share of the short-span beam': 'نصيب كمرة البحر القصير',
  'the slab, the beams and the build-up': 'البلاطة والكمرات والتشطيبات',
  'the span allows': 'البحر بيسمح بـ',
  'inside the ratio': 'جوه النسبة',
  'outside the ratio': 'بره النسبة',
  'passed': 'عدّى',
  'failed': 'فشل',
  'short direction': 'الاتجاه القصير',
  'long direction': 'الاتجاه الطويل',
  'lecture 2 slide 19, practice': 'محاضرة ٢ سلايد ١٩، ممارسة',
  'after the skew reduction': 'بعد تخفيض الميل',
  'measured to the steel': 'مقاس للحديد',
  'two layers or more': 'طبقتين أو أكتر',
  'one layer': 'طبقة واحدة',
  'layers': 'طبقات',
  'a bar on every leg': 'سيخ على كل رجل',
  'a detailing decision': 'قرار تفصيل',
  'Crossed beams': 'كمرات متقاطعة',
  'ECP 203-2025 · a two-way panel on a grid of beams · 6-2-4 p.6-16': '⁦ECP 203-2025⁩ · بلاطة تعمل في اتجاهين على شبكة كمرات · ⁨6-2-4⁩ ص.⁨6-16⁩',
};
