import 'eq/eq_node.dart';

// GENERATED from ribbed-guide.json - do not hand-edit.
// Source: ECP 203/2025 where a clause was read, and the lecture where the rule
// is the lecture's - a card whose rule is practice says so in its note, with
// the slide it came from.
// Regenerate with: python3 tools/gen_guides.py --ribbed <file.json>

enum RibbedStepStatus {
  missing,
  sheetOnly,
  partial,
  inApp,
  assumption,
  notRead,
}

class RibbedClause {
  final String ref;
  final String page;
  const RibbedClause(this.ref, this.page);
}

class RibbedGuideStep {
  final String id;
  final String key;
  final String n, title, check;
  final String? cell, note;
  final List<RibbedClause> clauses;
  final RibbedStepStatus status;
  final EqRef? eq;
  const RibbedGuideStep({
    this.id = '',
    required this.key,
    required this.n,
    required this.title,
    required this.check,
    this.cell,
    this.note,
    required this.clauses,
    required this.status,
    this.eq,
  });
}

class RibbedGap {
  final String title, clause, app, why;
  const RibbedGap(this.title, this.clause, this.app, this.why);
}

class RibbedMove {
  final String ref, was, now;
  const RibbedMove(this.ref, this.was, this.now);
}

const List<String> ribbedGuideIntro = [
  'كل خطوة جنبها بندها وصفحتها من 203/2025. الرقم اللي مش مطبوع مكتوب كده، واللي مش منفّذ مكتوب كده.',
];
const List<RibbedGuideStep> ribbedGuideSteps = [
  RibbedGuideStep(
    id: 'RIB-01',
    key: 'blocks_inactive',
    n: '1',
    title: 'القوالب المفرغة لا تعتبر فعالة إستاتيكياً',
    check: 'أي مساحة أو جساءة داخلة في الحساب ما تكونش من القوالب.',
    cell: 'عند حساب البلاطة ذات القوالب المفرغة، القوالب نفسها مش بتتحسب كجزء إنشائي، والحساب على الخرسانة والأعصاب بس.',
    note: '**203/2025** — ص.6-14: «عند حساب البلاطات ذات القوالب المفرغة **لا تعتبر هذه القوالب فعالة إستاتيكيا**.»\n\n**مفيش في المحرك خطوة للبند ده — مش منفّذ.** القاعدة بتخص القطاع اللي بيتحسب، مش الأبعاد.',
    clauses: [RibbedClause('6-2-2-1', 'ص.6-14')],
    status: RibbedStepStatus.missing,
  ),
  RibbedGuideStep(
    id: 'RIB-02',
    key: 'spacing',
    n: '2',
    title: 'المسافة الخالصة بين الأعصاب',
    check: 'e من القطاع، والمقارنة بحد 700 مم.',
    cell: 'المسافة الخالصة بين الأعصاب e لا تزيد على 700 مم.',
    note: '**203/2025** — ص.6-14 فقرة 1 من اشتراطات الأبعاد، وشكل (6-4) «قطاع وأبعاد البلاطات ذات الأعصاب والقوالب المفرغة» على نفس الصفحة.\n\nالتطبيق بيقارن بحد 700 مم للهوردي.',
    clauses: [
      RibbedClause('6-2-2-1', 'ص.6-14'),
      RibbedClause('شكل 6-4', 'ص.6-14'),
    ],
    status: RibbedStepStatus.inApp,
  ),
  RibbedGuideStep(
    id: 'RIB-03',
    key: 'rib_width',
    n: '3',
    title: 'عرض العصب',
    check: 'b يقارن بالأكبر من 100 مم وثلث العمق.',
    cell: 'عرض العصب b لا يقل عن 100 مم ولا عن ثلث العمق t، أيهما أكبر.',
    note: '**203/2025** — ص.6-14 فقرة 2: «لا يقل عرض الأعصاب b عن **100 مم** أو **ثلث العمق t** أيهما أكبر».\n\n**⚠️ وده مش نفسه في الوافل:** البند 6-2-3 ص.6-15 بيدي **ربع** العمق للوافل. **رقمين لنفس البعد في بلاطتين مختلفتين، والخلط بينهم بيطلّع عصب رفيع.**',
    clauses: [
      RibbedClause('6-2-2-1', 'ص.6-14'),
      RibbedClause('شكل 6-4', 'ص.6-14'),
    ],
    status: RibbedStepStatus.inApp,
  ),
  RibbedGuideStep(
    id: 'RIB-04',
    key: 'topping',
    n: '4',
    title: 'سمك بلاطة الضغط',
    check: 't_e يقارن بالأكبر من 50 مم وe/10.',
    cell: 'سمك بلاطة الضغط t_e لا يقل عن 50 مم ولا عن عُشر المسافة بين الأعصاب e، أيهما أكبر.',
    note: '**203/2025** — ص.6-14 فقرة 3: «لا يقل سمك بلاطة الضغط t_e عن **50 مم** أو **عُشر المسافة e** أيهما أكبر».\n\n**⚠️ والوافل بيدي e/12 مش e/10** (6-2-3 ص.6-15) — نفس عيلة الفرق السابق.',
    clauses: [
      RibbedClause('6-2-2-1', 'ص.6-14'),
      RibbedClause('شكل 6-4', 'ص.6-14'),
    ],
    status: RibbedStepStatus.inApp,
  ),
  RibbedGuideStep(
    id: 'RIB-05',
    key: 'concentrated',
    n: '5',
    title: 'الأحمال المركزة بين الأعصاب',
    check: 'فحص حمل مركّز على البلاطة بين عصبين، مش على العصب.',
    cell: 'البلاطة بين الأعصاب تتحمل بأمان الأحمال المركزة اللي ممكن تأثر عليها مباشرة.',
    note: '**2025** — ص.6-14: «يجب أن تتحمل البلاطة بين الأعصاب بأمان **الأحمال المركزة** التي قد تؤثر مباشرة عليها.»\n\n**مفيش في المحرك خطوة للبند ده — مش منفّذ.**',
    clauses: [RibbedClause('6-2-2-1', 'ص.6-14')],
    status: RibbedStepStatus.missing,
  ),
  RibbedGuideStep(
    id: 'RIB-06',
    key: 'transverse',
    n: '6',
    title: 'الأعصاب العرضية عند الأحمال الحية العالية',
    check: 'الحمل الحي يقارن بـ3 ك.ن/م²، والبحر يتحدد 400–700 ولا أكبر من 700، وعدد الأعصاب العرضية يتبع.',
    cell: 'لو الحمل الحي زاد على 3 كيلو نيوتن/م²: بحور من 400 إلى 700 مم ← عصب عرضي واحد؛ بحور أكبر من 700 مم ← ثلاثة أعصاب عرضية بنفس أبعاد وتسليح الأعصاب.',
    note: '**203/2025** — ص.6-15 (تكملة 6-2-2-2 من ص.6-14): «وإذا زاد الحمل الحي على **3 كيلو نيوتن/م²** وكانت البحور تتراوح بين **400 و 700 مم** تزود البلاطة **بعصب عرضي واحد**، أما إذا زادت البحور على **700 مم** تزود البلاطة **بثلاثة أعصاب عرضية** وتكون هذه الأعصاب العرضية بنفس الأبعاد والتسليح المذكورة فيما سبق.»\n\n**⚠️ النص بيكمل على الصفحة اللي بعدها — «مقطوع» كان نتيجة قراءة صفحة واحدة، مش حالة الطبعة.**\n\nالتطبيق بيعملها في `TransverseRibs` (عدد + تحذير).',
    clauses: [RibbedClause('6-2-2-2', 'ص.6-15')],
    status: RibbedStepStatus.inApp,
  ),
];
const List<RibbedGap> ribbedGuideGaps = [];
const List<RibbedMove> ribbedGuideMoves = [];
const List<String> ribbedGuideNotRead = [];
