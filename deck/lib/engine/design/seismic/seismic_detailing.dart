// What each ductility grade asks of the detailing, item by item, and whether
// this build actually computes it.
//
// ECP 203-2025 6-8-2-1, printed p.6-81: the grade is not a claim the engineer
// makes about his intentions, it is a statement about detailing that exists.
// "تنقسم الإطارات المقاومة للزلازل إلى إطارات ذات مطاولية محدودة وإطارات ذات
// مطاولية كافية طبقا للاشتراطات الواردة في كل من البند 6-8-2-2 ... والبند
// 6-8-2-3 ... ويتم تحديد معامل تعديل ردود الأفعال (R) لكل منها طبقا للكود
// المصري لحساب الأحمال على المنشآت (كود رقم 201 وتعديلاته)" - and a frame that
// does not comply with 6-8-2-2 takes 85 % of the limited value.
//
// Table (8-8) of ECP 201, printed p.155: 7.0 for a frame of adequate ductility,
// 5.0 for one of limited ductility, with the footnote "تؤخذ قيم حالة المطاولية
// الكافية في الإطارات المقاومة للعزوم، إذا روعي في التصميم والتفاصيل الإنشائية
// إمكانية تكوين مفاصل لدنة في أماكن الوصلات، بحيث يمكن افتراض تشكيل آلية لدنة
// مستمرة". 85 % of 5.0 is 4.25.
//
// So the number follows the detailing. This file is where the build says which
// items of the detailing it computes, and `where` is the file and line that
// computes it, so a reader can check the claim instead of trusting it. An item
// with no `where` is not computed, whatever the page says about the grade.
//
// The states are about this build, not about the engineer:
//   applied  - the engine computes it and a page shows it.
//   partial  - something of it is computed, or it is computed but not enforced.
//   missing  - nothing computes it.
//
// Nothing in this file decides R by hand. `SeismicActions.responseFactor`
// reads it, so the day an item becomes `applied` the number moves by itself and
// nobody has to remember to move it.

import '../foundation/footing_engine.dart';
import './seismic_engine.dart';

/// Table (8-8) of ECP 201, printed p.155: the response factor a grade earns when
/// its detailing exists in the build. 6-8-2-1 p.6-81 then gives a frame that
/// does not comply with 6-8-2-2 85 % of the limited value.
///
/// The page prints the equation these constants make, never a retyped result: a
/// reader who multiplies what the page shows gets the number beside it, and the
/// day one of these changes the sentence changes with it. `responseFactor` reads
/// the same three, so the number on the page and the number in the calculation
/// cannot drift apart.
const double kAdequateResponseFactor = 7.0;
const double kLimitedResponseFactor = 5.0;
const double kUngradedFactor = 0.85;
const double kUngradedResponseFactor = kLimitedResponseFactor * kUngradedFactor;

/// A number, an equation or a reference as one left-to-right run.
///
/// Inside an Arabic sentence bidi puts the segments of "5.0 × 0.85 = 4.25" in
/// the opposite order, and the page then shows a multiplication that does not
/// work: the reader saw exactly that, and read 0.80 where the sentence said 5.0.
/// The isolate is the same mark `sym` in l10n.dart puts on a symbol, kept here
/// so the engine does not import the app's string table.
String _ltr(String s) => '\u2068$s\u2069';

/// How much of one requirement of a grade this build carries.
enum DetailingState { applied, partial, missing }

/// One item of a clause: its letter, what it asks in one line, its state here,
/// and where the code computes it when it does.
class DetailingItem {
  const DetailingItem({
    required this.item,
    required this.text,
    required this.state,
    this.textEn = '',
    this.where = '',
    this.note = '',
    this.noteEn = '',
  });

  /// The clause's own letter: 'أ', 'ب', 'ج' …
  final String item;

  /// The requirement in one line, in the clause's own words where they fit.
  final String text;

  /// The same requirement in English, written beside the Arabic: this card is
  /// printed on a page that runs in one language, and an Arabic paragraph under
  /// an English heading is a sheet that reads as unfinished. Clause numbers,
  /// symbols and numbers stay as they are - they are the code's, not the
  /// sentence's.
  final String textEn;

  /// The English of [note], the sentence under the row.
  final String noteEn;

  String textIn({required bool arabic}) =>
      arabic ? text : (textEn.isEmpty ? text : textEn);

  String noteIn({required bool arabic}) =>
      arabic ? note : (noteEn.isEmpty ? note : noteEn);

  final DetailingState state;

  /// The file and line that computes it, empty when nothing does.
  final String where;

  /// Why it is partial or missing, or the number it computes to. Printed under
  /// the row, so it is written for the reader of the page.
  final String note;
}

/// One clause's worth of items, with the clause and the page it was read on.
class DetailingClause {
  const DetailingClause({
    required this.clause,
    required this.page,
    required this.title,
    this.titleEn = '',
    required this.items,
    this.printedItems = 0,
  });

  final String clause;

  /// The printed page, as the print numbers it. A clause that runs over two
  /// pages carries both: p.6-83 and p.6-84.
  final String page;

  final String title;

  /// The clause's title in English, written beside the Arabic.
  final String titleEn;

  String titleIn({required bool arabic}) =>
      arabic ? title : (titleEn.isEmpty ? title : titleEn);

  final List<DetailingItem> items;

  /// How many items the clause prints on its pages, the ones this build has not
  /// transcribed included. The count the page shows is out of this number, not
  /// out of [items]: a denominator that counts only what we carry makes the gap
  /// look smaller than the clause, and the reader who opens the print finds
  /// items missing from a number he was told was the clause.
  final int printedItems;

  /// The clause's own item count: the printed one when it has been counted, and
  /// what this build carries when it has not.
  int get printed => printedItems > items.length ? printedItems : items.length;

  /// True only when every item is applied. A partial item is not a requirement
  /// that half exists: the clause asks for the whole of it.
  bool get met => items.every((i) => i.state == DetailingState.applied);
}

/// 6-8-2-2, printed p.6-83 and p.6-84: the beams of a frame of limited ductility.
/// The clause runs across the two pages; أ and ب are on p.6-83, ج to هـ on p.6-84.
const DetailingClause limitedBeamClause = DetailingClause(
  clause: '6-8-2-2',
  page: 'p.6-83, p.6-84',
  title: 'كمرات الإطارات ذات المطاولية المحدودة',
  titleEn: 'The beams of a frame of limited ductility',
  items: [
    DetailingItem(
      item: 'أ',
      text: 'عزم موجب عند وجه الركيزة لا يقل عن ثلث أكبر عزم سالب',
      textEn: 'a positive moment at the support face of at least one third of '
          'the largest negative moment',
      state: DetailingState.missing,
      note:
          'محرك الكمرات بيصمم العزم اللي التحليل بيديه، ومش بيحط حد أدنى '
          'للجانب الموجب.',
      noteEn: 'The beam engine designs the moment the analysis hands it, and '
          'sets no minimum on the positive side.',
    ),
    DetailingItem(
      item: 'ب',
      text: 'مقاومة أي قطاع لا تقل عن خمس أكبر عزم عند وجه الركيزة',
      textEn: 'the resistance of any section at least one fifth of the largest '
          'moment at the support face',
      state: DetailingState.missing,
      note: 'مفيش مغلف بيتحسب على طول البحر.',
      noteEn: 'No envelope is computed along the span.',
    ),
    DetailingItem(
      item: 'ج',
      text: 'قوى القص من العزوم القصوى بإشارتين عند النهايتين',
      textEn: 'the shear forces from the maximum moments with both signs at the '
          'two ends',
      state: DetailingState.missing,
      note: 'القص اللي على السطر هو قص التحليل، مش المغلف ده.',
      noteEn: 'The shear on the line is the analysis shear, not this envelope.',
    ),
    DetailingItem(
      item: 'د',
      text: 'أول كانة ≤ 50 مم، والمسافة في المنطقة الحرجة ≤ الأصغر من \u2066h/4\u2069 و\u20668d_b\u2069 و\u206624d_s\u2069 و200 مم',
      textEn: 'the first stirrup at most 50 mm from the face, and the spacing in '
          'the critical region at most the least of h/4, 8d_b, 24d_s and 200 mm',
      state: DetailingState.applied,
      where: 'beam_engine.dart#seismicStirrupLimits',
      note: 'بتتحسب للكمرة اللي المشروع بيقول إنها جزء من إطار زلزالي.',
      noteEn: 'Computed for the beam the project declares part of a seismic '
          'frame.',
    ),
    DetailingItem(
      item: 'ه',
      text: 'المسافة في باقي الطول ≤ نصف العمق أو 200 مم',
      textEn: 'the spacing over the rest of the length at most half the depth '
          'or 200 mm',
      state: DetailingState.applied,
      where: 'beam_engine.dart#seismicStirrupLimits',
    ),
  ],
);

/// 6-8-2-2-3, printed 6-84: the columns of a frame of limited ductility. The
/// print numbers it 6-8-2-2-3, with no -2-1 or -2-2 on the page.
const DetailingClause limitedColumnClause = DetailingClause(
  clause: '6-8-2-2-3',
  page: 'p.6-84',
  title: 'أعمدة الإطارات ذات المطاولية المحدودة',
  titleEn: 'The columns of a frame of limited ductility',
  items: [
    DetailingItem(
      item: 'أ',
      text:
          'المسافة بين الكانات في المناطق الحرجة ≤ s_o: 8\u2066d_b\u2069 لصلب 420 '
          'أو 6\u2066d_b\u2069 لصلب 500، و24\u2066d\u2069 الكانة، ونصف أصغر بعد، و150 مم',
      textEn: 'the stirrup spacing in the critical regions at most s_o: 8d_b for 420 steel or 6d_b for 500 steel, 24d of the stirrup, half the least dimension, and 150 mm',
      state: DetailingState.partial,
      where:
          'frame_joint_checks.dart · portal_frame_engine.dart '
          '_limitedColumnChecks',
      note:
          'ال420 وال500 في الصفحة إجهادات خضوع مش أطوال. الفحص بيتحسب على '
          'الإطار المفرد: s_o والمسافة المدخلة، ومدخل ناقص = مش محسوب. '
          'محرك الأعمدة نفسه لسه من غير تفصيل زلزالي.',
      noteEn: 'The 420 and 500 on the page are yield stresses, not lengths. The check runs on the single frame: s_o against the entered spacing, and a missing input is not computed. The column engine itself still carries no seismic detailing.',
    ),
  ],
);

/// 6-8-2-3-1, printed 6-86 and 6-87: the beams of a frame of adequate
/// ductility.
const DetailingClause adequateBeamClause = DetailingClause(
  clause: '6-8-2-3-1',
  page: 'p.6-86, p.6-87',
  title: 'كمرات الإطارات ذات المطاولية الكافية',
  titleEn: 'The beams of a frame of adequate ductility',
  // Six items on the print, أ to و, all six carried below.
  printedItems: 6,
  items: [
    DetailingItem(
      item: 'أ',
      text: 'عرض الكمرة ≥ 0.30 من عمقها وبحد أدنى 250 مم',
      textEn: 'the beam width at least 0.30 of its depth and not less than 250 mm',
      state: DetailingState.missing,
      note:
          'ال300 مم اللي على شيت الكمرة بتاعة العمود في البند (أ) ص.⁦6-86⁩؛ '
          'الكمرة بتطلب 250 مم، والمحرك مش بيتحقق من ولا واحد من الرقمين.',
      noteEn: 'The 300 mm on the column\'s beam sheet is item (a) on p.6-86; the beam asks 250 mm, and the engine checks neither number.',
    ),
    DetailingItem(
      item: 'ب',
      text:
          'الموجب عند وجه الركيزة ≥ 50٪ من السالب، وفي البحر ≥ ربع أكبر مقاومة',
      textEn: 'the positive moment at the support face at least 50 % of the negative, and in the span at least a quarter of the largest resistance',
      state: DetailingState.missing,
    ),
    DetailingItem(
      item: 'ج',
      text: 'كل الوصلات وصلات شد، وكانات مغلقة، والمسافة ≤ ربع العمق أو 100 مم، وممنوعة في الوصلة والمنطقة الحرجة',
      textEn: 'every splice a tension splice, the stirrups closed, the spacing at most a quarter of the depth or 100 mm, and no splice at the joint or in the critical region',
      state: DetailingState.missing,
    ),
    DetailingItem(
      item: 'د',
      text: 'إهمال مقاومة الخرسانة في القص داخل المناطق الحرجة',
      textEn: 'the concrete\'s shear resistance neglected inside the critical regions',
      state: DetailingState.missing,
      note: 'تصميم قص الكمرة بياخد نصيب الخرسانة في كل قطاع.',
      noteEn: 'The beam\'s shear design takes the concrete\'s share at every section.',
    ),
    DetailingItem(
      item: 'ه',
      text: 'المسافة في المنطقة الحرجة ≤ الأصغر من \u2066h/4\u2069 و\u20668d_b\u2069 و\u206624d_s\u2069 و150 مم',
      textEn: 'the spacing in the critical region at most the least of h/4, 8d_b, 24d_s and 150 mm',
      state: DetailingState.partial,
      where: 'beam_engine.dart#seismicStirrupLimits',
      note:
          'نفس الأربع حدود بتتحسب، بس الرابع 200 مم: المحرك شايل سقف '
          'الدرجة المحدودة على كمرة كافية.',
      noteEn: 'The same four limits are computed, but the fourth is 200 mm: the engine carries the limited grade\'s ceiling on an adequate beam.',
    ),
    DetailingItem(
      item: 'و',
      text: 'المسافة في باقي الطول ≤ نصف العمق أو 200 مم',
      textEn: 'the spacing over the rest of the length at most half the depth or 200 mm',
      state: DetailingState.applied,
      where: 'beam_engine.dart#seismicStirrupLimits',
    ),
  ],
);

/// 6-8-2-3-2, printed 6-87: the columns of a frame of adequate ductility.
///
/// The number is printed with its digit groups in the reverse order: read in
/// visual order the heading comes out backwards, and a first transcription of
/// it named a clause of the neighbouring sub-section that the chapter does not
/// contain at all. The clause read here runs from printed p.6-86 to p.6-89, and
/// the shear walls' sub-section starts on p.6-90. The items below are the ones
/// read on p.6-87; the clause runs on to p.6-88 and p.6-89 and prints eleven
/// items there, أ to ك. Three are carried below, eight are not: the smallest
/// dimension and the 0.40 ratio of أ, then د to ك.
const DetailingClause adequateColumnClause = DetailingClause(
  clause: '6-8-2-3-2',
  page: 'p.6-87, p.6-88, p.6-89',
  title: 'أعمدة الإطارات ذات المطاولية الكافية',
  titleEn: 'The columns of a frame of adequate ductility',
  // Eleven items on the print: أ, ب, ج on p.6-87, د on p.6-88, ه to ك on p.6-89.
  printedItems: 11,
  items: [
    DetailingItem(
      item: 'أ',
      text: 'أصغر بعد ≥ 300 مم، ونسبة الأصغر إلى الأكبر ≥ 0.40',
      textEn: 'the least dimension at least 300 mm, and the ratio of the least to the largest at least 0.40',
      state: DetailingState.partial,
      // No `where`: the only code that computes either number is
      // column_seismic_detail.dart, and nothing in the app imports it.
      note:
          'أصغر بعد والنسبة ٠٫٤٠ بيحسبهم ⁦column_seismic_detail.dart⁩ اللي مفيش حاجة في التطبيق بتستورده، '
          'فالرقمين مش بيتطبعوا ومش بيرفضوا؛ والـ٠٫٤٠ الحي في ⁦frame_joint_checks.dart:237⁩ حكم على وصلة الإطار مش على القطاع.',
      noteEn: 'The least dimension and the 0.40 ratio are computed by column_seismic_detail.dart, which nothing in the app imports, so neither number is printed and neither refuses; the live 0.40 in frame_joint_checks.dart:237 is a verdict on the frame joint, not on the section.',
    ),
    DetailingItem(
      item: 'ب',
      text: 'بعد العمود في اتجاه الكمرة ≥ 20 مثل قطر أكبر سيخ ممتد عبر الوصلة',
      textEn: 'the column dimension in the beam\'s direction at least 20 times the diameter of the largest bar running through the joint',
      state: DetailingState.partial,
      where: 'portal_frame_engine.dart#_jointChecks',
      note:
          'بيتحسب على الإطار المفرد: بعد العمود مقابل 20 × قطر السيخ، '
          'وإطار بيقع بيسقط في الحكم. أعمدة المبنى نفسها لسه من غير الفحص ده.',
      noteEn: 'Computed on the single frame: the column dimension against 20 times the bar diameter, and a failing frame fails the verdict. The building\'s own columns still carry no such check.',
    ),
    DetailingItem(
      item: 'ج',
      text: '\u2066ΣM_c ≥ 1.2 ΣM_g\u2069 حيث الضغط المحوري > 0.04 \u2066A_g f_cu\u2069',
      textEn: '\u2066ΣM_c ≥ 1.2 ΣM_g\u2069 where the axial compression exceeds 0.04 \u2066A_g f_cu\u2069',
      state: DetailingState.partial,
      where: 'portal_frame_engine.dart#_jointChecks',
      note:
          'الدالة بتتنادى من مسار الإطار: ΣM_c مقابل 1.2 ΣM_g على وصلة '
          'الإطار المفرد، والرقمين بيتطبعوا على الشاشة، وإطار بيقع بيسقط في '
          'الحكم. اللي لسه مش موجود: نفس الفحص على أعمدة المبنى، لأن مجموع '
          'مقاومة الأعمدة فوق وتحت كل وصلة مش محسوب في موديل المبنى.',
      noteEn: 'The function is called from the frame path: ΣM_c against 1.2 ΣM_g at the single frame\'s joint, both numbers printed on the screen, and a failing frame fails the verdict. What is still missing: the same check on the building\'s own columns, because the sum of the columns\' resistance above and below each joint is not computed in the building model.',
    ),
  ],
);

/// The clauses of a grade, in the order the chapter takes them.
List<DetailingClause> detailingClauses(
  DuctilityLevel? level,
) => switch (level) {
  DuctilityLevel.adequate => const [adequateBeamClause, adequateColumnClause],
  DuctilityLevel.limited => const [limitedBeamClause, limitedColumnClause],
  // A frame that claims neither grade is judged against the limited rules: the
  // 85 % of 6-8-2-1 is what it takes for not complying with them.
  _ => const [limitedBeamClause, limitedColumnClause],
};

/// Whether the detailing of a grade exists in this build, which is the only
/// thing that lets R leave 4.25.
bool detailingMet(DuctilityLevel level) =>
    detailingClauses(level).every((c) => c.met);

/// The items that stand between the grade and its own R value. Empty when the
/// grade is met, which is the day the number moves.
List<DetailingItem> detailingOpen(DuctilityLevel level) => [
  for (final c in detailingClauses(level))
    for (final i in c.items)
      if (i.state != DetailingState.applied) i,
];

/// How many of the grade's requirements this build carries, out of how many.
/// The pair is printed beside R, because a number without its count reads as a
/// verdict and a count reads as a list of work.
({int applied, int all}) detailingCount(DuctilityLevel level) {
  final clauses = detailingClauses(level);
  final items = [for (final c in clauses) ...c.items];
  return (
    applied: items.where((i) => i.state == DetailingState.applied).length,
    // Out of the clauses' own printed items, not out of what we transcribed: the
    // gap the reader has to close includes the items no row names yet.
    all: clauses.fold<int>(0, (sum, c) => sum + c.printed),
  );
}

/// How many items the grade's clauses print and this build has no row for. Zero
/// on a grade whose pages have all been transcribed; the count the page shows is
/// the number of rows, and this is the number of rows missing from it.
int detailingNotTranscribed(DuctilityLevel level) =>
    detailingClauses(level).fold<int>(0, (sum, c) => sum + (c.printed - c.items.length));

/// The sentence the page prints for a grade: the number, and the reason it is
/// that number rather than the table's.
String detailingReason(DuctilityLevel level) {
  final clauses = detailingClauses(level).map((c) => c.clause).join(' و');
  if (detailingMet(level)) {
    return 'كل اشتراطات \u2066$clauses\u2069 محققة في هذه النسخة، فـ \u2066R\u2069 بياخد قيمته من '
        'جدول (8-8) على ص155.';
  }
  final c = detailingCount(level);
  final percent = _ltr('${(kUngradedFactor * 100).toStringAsFixed(0)}٪');
  final equation = _ltr(
    '${kLimitedResponseFactor.toStringAsFixed(1)} × '
    '${kUngradedFactor.toStringAsFixed(2)} = '
    '${kUngradedResponseFactor.toStringAsFixed(2)}',
  );
  // The reason does not open with the number: the box and the card both print
  // "R = 4.25" on their own line above it, and a sentence that starts by
  // repeating it reads as a second, different R.
  return 'البند 6-8-2-1 بيربط \u2066R\u2069 بالالتزام باشتراطات \u2066$clauses\u2069، و'
      '${_ltr('${c.applied}')} من ${_ltr('${c.all}')} مطبق في البرنامج، '
      'فالالتزام مش موجود، واللي ماحققش 6-8-2-2 بياخد \u2066$percent\u2069 من قيمة '
      'المطاولية المحدودة.\n\u2066$equation\u2069\n'
      'المطاولية المحدودة من جدول (8-8) ص.⁦155⁩، والنسبة من البند 6-8-2-1 ص.⁦6-81⁩.';
}

/// 6-7-5-1, printed p.6-77: the footings of a building under seismic action.
///
/// The clause prints three items on the same page. The first two are about the
/// bars of the element above reaching into the base: -1 the column's and the
/// wall's, -2 the pile's. A pad carries no pile, so -2 has nothing to ask of it
/// and is not listed here; -1 and -3 are computed from this footing's own
/// numbers.
///
/// -3 is the one that decides a design: where a column may see tension from the
/// earthquake, the base carries top steel for the moment that tension makes.
/// This engine does not design that steel, and says so on the row rather than
/// leaving a reader to assume the bottom mat covers it. The words of the clause
/// are the page's, in `screens/seismic/footing_detailing_clause.dart`: an engine
/// returns numbers and states, not a sentence in one language.
