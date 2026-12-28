// Every question the seismic run can stop on, in the order it asks them.
//
// The run stopped at the first gate and returned only that one, so a page that
// printed `report.gates` printed one row and a count: the reader could not see
// what else the chapter asks, and a run that stopped on a missing soil class
// looked like a chapter with one condition in it. The gates are declared here
// once, the run reads its clause, page and printed line from this list instead
// of carrying its own copy, and the page prints the list with the state of each
// gate: refused the run, asked and answered, or not reached because the run
// stopped above it.
//
// A gate is not a warning. A `codeRefusal` gate is the code refusing the
// building or the method; an `inputGate` is a question nobody has answered yet,
// and the sentence under it is the same for all twelve of them because the
// defect is the same: a number that is not there is not a zero.
class SeismicGateSpec {
  const SeismicGateSpec({
    required this.key,
    required this.clause,
    required this.page,
    required this.printed,
    required this.printedEn,
    required this.message,
    required this.messageEn,
    this.codeRefusal = true,
    this.inputGate = false,
  });

  /// Stable key: the run tags the gate it stops on with this, and the page
  /// matches it against the row. A key is what a test can name.
  final String key;

  /// The clause as the print numbers it, and the printed page.
  final String clause;
  final String page;

  /// What the clause prints, in both languages.
  final String printed;
  final String printedEn;

  /// Why the run stopped, in both languages. A gate the page prints without
  /// the run stopping on it still carries its sentence: the reader is asking
  /// what the clause says, not only what happened.
  final String message;
  final String messageEn;

  /// True where the clause refuses the building or the method rather than
  /// naming an input that is not entered.
  final bool codeRefusal;

  /// True for the twelve "not entered" gates, whose message is composed from
  /// [printed] and [printedEn] instead of written twice.
  final bool inputGate;

  /// The line in the language the page is read in. The English is written
  /// beside the Arabic, never translated when the row is drawn.
  String printedIn({required bool arabic}) =>
      arabic ? printed : (printedEn.isEmpty ? printed : printedEn);

  String messageIn({required bool arabic}) =>
      arabic ? message : (messageEn.isEmpty ? message : messageEn);
}

/// The gates, in the order the run asks them.
const List<SeismicGateSpec> seismicGateRegister = <SeismicGateSpec>[
  SeismicGateSpec(
    key: 'baseIsolated',
    clause: '8-4-2-5',
    page: 'p.126',
    printed: 'الطيف التصميمي غير كافٍ لمنشآت ذات قواعد مطاطية أو مخمدات',
    printedEn:
        'The design spectrum is not sufficient for a base-isolated or damped '
        'structure',
    message:
        'المنشأ فيه عزل قاعدي أو مخمدات — الباب الثامن مش بيغطيه، '
        'ومفيش حساب بطيف مش معمول للحالة دي.',
    messageEn:
        'The structure is base isolated or damped — chapter 8 does not cover '
        'it, and nothing is computed with a spectrum that was not made for it.',
  ),
  SeismicGateSpec(
    key: 'soil',
    clause: '8-4-2-2',
    page: 'p.123',
    printed: 'فئة التربة',
    printedEn: 'the soil class',
    message: 'مُدخل ناقص: فئة التربة — مفيش رقم بيتحسب من غيره.',
    messageEn: 'Missing input: the soil class — no number is computed without it.',
    inputGate: true,
  ),
  SeismicGateSpec(
    key: 'spectralType',
    clause: '8-4-2-1-3',
    page: 'p.120',
    printed: 'نوع الطيف (1) أو (2)',
    printedEn: 'the spectrum type, (1) or (2)',
    message: 'مُدخل ناقص: نوع الطيف — مفيش رقم بيتحسب من غيره.',
    messageEn: 'Missing input: the spectrum type — no number is computed '
        'without it.',
    inputGate: true,
  ),
  SeismicGateSpec(
    key: 'importance',
    clause: 'table 8-9',
    page: 'p.149',
    printed: 'مجموعة الأهمية',
    printedEn: 'the importance group',
    message: 'مُدخل ناقص: مجموعة الأهمية — مفيش رقم بيتحسب من غيره.',
    messageEn: 'Missing input: the importance group — no number is computed '
        'without it.',
    inputGate: true,
  ),
  SeismicGateSpec(
    key: 'system',
    clause: 'table 8-8',
    page: 'p.155',
    printed: 'النظام الإنشائي',
    printedEn: 'the structural system',
    message: 'مُدخل ناقص: النظام الإنشائي — مفيش رقم بيتحسب من غيره.',
    messageEn: 'Missing input: the structural system — no number is computed '
        'without it.',
    inputGate: true,
  ),
  SeismicGateSpec(
    key: 'ductility',
    clause: '6-8-2-1',
    page: 'p.6-81',
    printed: 'مستوى المطاولة (كافية / محدودة / أقل من المحدودة)',
    printedEn: 'the ductility level (adequate / limited / less than limited)',
    message: 'مُدخل ناقص: مستوى المطاولة — مفيش رقم بيتحسب من غيره.',
    messageEn: 'Missing input: the ductility level — no number is computed '
        'without it.',
    inputGate: true,
  ),
  SeismicGateSpec(
    key: 'use',
    clause: 'table 8-7',
    page: 'p.134',
    printed: 'نوع المنشأ (سكني / عام / طويل الأحمال) — يغذي ψ_EI وα وγ_I',
    printedEn:
        "the building's use (residential / general / long-term loads) — it sets "
        'ψ_EI, α and γ_I',
    message: 'مُدخل ناقص: نوع المنشأ — مفيش رقم بيتحسب من غيره.',
    messageEn: "Missing input: the building's use — no number is computed "
        'without it.',
    inputGate: true,
  ),
  SeismicGateSpec(
    key: 'storeys',
    clause: '8-7-1',
    page: 'p.134',
    printed: 'أدوار المبنى بأحمالها',
    printedEn: 'the storeys with their loads',
    message: 'مُدخل ناقص: أدوار المبنى — مفيش رقم بيتحسب من غيره.',
    messageEn: 'Missing input: the storeys with their loads — no number is '
        'computed without them.',
    inputGate: true,
  ),
  SeismicGateSpec(
    key: 'storeyRowsGap',
    clause: '8-7-1',
    page: 'p.134',
    printed: 'صف دور فيه رقم ناقص',
    printedEn: 'a storey row with a number missing',
    message: 'مُدخل ناقص: صف دور فيه رقم ناقص — مفيش رقم بيتحسب من غيره.',
    messageEn: 'Missing input: a storey row with a number missing — no number '
        'is computed without it.',
    inputGate: true,
  ),
  SeismicGateSpec(
    key: 'regularInPlan',
    clause: '8-6-3-2',
    page: 'p.129',
    printed: 'انتظام المسقط الأفقي',
    printedEn: 'regularity in plan',
    message: 'مُدخل ناقص: انتظام المسقط الأفقي — مفيش رقم بيتحسب من غيره.',
    messageEn: 'Missing input: regularity in plan — no number is computed '
        'without it.',
    inputGate: true,
  ),
  SeismicGateSpec(
    key: 'regularInElevation',
    clause: '8-6-3-3',
    page: 'p.130',
    printed: 'انتظام المسقط الرأسي',
    printedEn: 'regularity in elevation',
    message: 'مُدخل ناقص: انتظام المسقط الرأسي — مفيش رقم بيتحسب من غيره.',
    messageEn: 'Missing input: regularity in elevation — no number is computed '
        'without it.',
    inputGate: true,
  ),
  SeismicGateSpec(
    key: 'analysisPeriod',
    clause: '8-7-3-2-2',
    page: 'p.137',
    printed: 'الزمن الدوري من التحليل',
    printedEn: 'the period from the analysis',
    message: 'مُدخل ناقص: الزمن الدوري من التحليل — مفيش رقم بيتحسب من غيره.',
    messageEn: 'Missing input: the period from the analysis — no number is '
        'computed without it.',
    inputGate: true,
  ),
  SeismicGateSpec(
    key: 'massRatio',
    clause: '8-4-2-6',
    page: 'p.126',
    printed: 'نسبة الكتلة المشاركة',
    printedEn: 'the participating mass ratio',
    message: 'مُدخل ناقص: نسبة الكتلة المشاركة — مفيش رقم بيتحسب من غيره.',
    messageEn: 'Missing input: the participating mass ratio — no number is '
        'computed without it.',
    inputGate: true,
  ),
  SeismicGateSpec(
    key: 'massRatioFloor',
    clause: '8-4-2-6',
    page: 'p.126',
    printed: 'الزمن الدوري يجب أن يحقق كتلة مشاركة أكبر من 90٪',
    printedEn: 'The period must come with a participating mass above 90 %',
    message:
        'الكتلة المشاركة أقل من 90٪ المطلوبة. الزمن الدوري ده مش مقبول، '
        'وكل اللي بعده غلط مهما كان صح.',
    messageEn:
        'The participating mass is under the 90 % the clause asks. That period '
        'is not admissible, and every number after it is wrong however right it '
        'is.',
  ),
  SeismicGateSpec(
    key: 'regularityMethod',
    clause: '8-7-3-2-1',
    page: 'p.136',
    printed: 'الطريقة المبسطة مسموحة للمنتظم في المسقطين فقط',
    printedEn:
        'The simplified method is permitted only for a building regular in both '
        'plans',
    message:
        'المبنى غير منتظم — الطريقة المبسطة مرفوضة بالنص، '
        'والبديل تحليل مركب متعدد الأنماط (8-7-3-3 p.139) مش منفّذ هنا. '
        'مفيش قص قاعدي ولا توزيع ولا إزاحة من الموديول ده.',
    messageEn:
        'The building is irregular — the simplified method is refused by the '
        'text, and the alternative, a multimodal analysis (8-7-3-3 p.139), is '
        'not built here. No base shear, no distribution and no drift comes out '
        'of this module.',
  ),
  SeismicGateSpec(
    key: 'zone',
    clause: '8-4-1-1',
    page: 'p.116',
    printed: 'المناطق الزلزالية — جدول (8-2-a) وخريطة شكل (8-1) p.118',
    printedEn: 'Seismic zones — table (8-2-a) and the map, figure (8-1) p.118',
    message:
        'المدينة مش في جدول (8-2-b) p.119، ومفيش a_g مدخلة. '
        'الخريطة (شكل 8-1 p.118) كنتورات بالسنتيمتر/ث² ومش مرقمنة هنا، '
        'فالمطلوب a_g من الخريطة أو مدينة من الجدول.',
    messageEn:
        'The city is not in table (8-2-b) p.119 and no a_g is entered. The map '
        '(figure 8-1 p.118) is contoured in cm/s² and is not numbered here, so '
        'what is needed is an a_g read off the map, or a city from the table.',
    codeRefusal: false,
  ),
  SeismicGateSpec(
    key: 'responseFactor',
    clause: 'table 8-8',
    page: 'p.155',
    printed: 'R للإطارات المقاومة للعزوم: 7.0 كافية · 5.0 محدودة',
    printedEn: 'R for moment-resisting frames: 7.0 adequate · 5.0 limited',
    message: 'مستوى المطاولة مش متحدد، وR مفيش رقم من غيره.',
    messageEn:
        'The ductility level is not chosen, and R has no number without it.',
    codeRefusal: false,
  ),
  SeismicGateSpec(
    key: 'flatSlab',
    clause: '6-8-2-3',
    page: 'p.6-86',
    printed: 'لا يسمح باستخدام البلاطات المسطحة في الإطارات ذات المطاولية الكافية',
    printedEn: 'A flat slab is not permitted inside a frame of adequate ductility',
    message:
        'بلاطة مسطحة داخل إطار بمطاولية كافية — ممنوع بالنص (6-8-2-3 p.6-86). '
        'يا إما مطاولية محدودة، يا إما بلاطة مش مسطحة.',
    messageEn:
        'A flat slab inside a frame of adequate ductility — not permitted by the '
        'text (6-8-2-3 p.6-86). Either a limited ductility, or a slab that is '
        'not flat.',
  ),
  SeismicGateSpec(
    key: 'periodHeight',
    clause: '8-b-2',
    page: 'p.156',
    printed: 'المعادلة (B-1) للمنشآت حتى ارتفاع 60 متراً',
    printedEn: 'Equation (B-1) for structures up to 60 m high',
    message:
        'الارتفاع أكبر من 60 م، فـ(B-1) مش مسموحة. '
        'محتاج زمن من تحليل (B-2 أو حاسب) بسقف 1.2 × قيمة (B-1).',
    messageEn:
        'The height is over 60 m, so (B-1) is not permitted. A period from an '
        'analysis is needed (B-2 or a computer), capped at 1.2 × the (B-1) '
        'value.',
  ),
  SeismicGateSpec(
    key: 'analysisPeriodCap',
    clause: '8-b-3',
    page: 'p.157',
    printed: 'T من التحليل يجب ألا يزيد عن 1.2 × قيمة (B-1)',
    printedEn: 'The period from an analysis may not exceed 1.2 × the (B-1) value',
    message: 'الزمن من التحليل أكبر من السقف 1.2 × قيمة (B-1) — مرفوض بالنص.',
    messageEn:
        'The period from the analysis is over the 1.2 × (B-1) cap — refused by '
        'the text.',
  ),
  SeismicGateSpec(
    key: 'periodLimit',
    clause: '8-4-2-5',
    page: 'p.126',
    printed: 'آخر معادلة للطيف تنتهي عند T ≤ 4 ثانية',
    printedEn: "The spectrum's last equation ends at T ≤ 4 s",
    message:
        'T أكبر من 4 ثواني — الكود مابيديش معادلة بعد 4 ثواني. '
        'محتاج تحليل ديناميكي زمني (8-4-3 p.126).',
    messageEn:
        'T is over 4 s — the code gives no equation past 4 s. A time-history '
        'analysis is needed (8-4-3 p.126).',
  ),
  SeismicGateSpec(
    key: 'simplifiedMethod',
    clause: '8-7-3-2-1',
    page: 'p.136',
    printed: 'T₁ ≤ 4T_C أو T₁ ≤ 2.0 ثانية',
    printedEn: 'T₁ ≤ 4T_C, or T₁ ≤ 2.0 s',
    message:
        'T₁ أكبر من 4T_C وأكبر من 2.0 ث — الطريقة المبسطة مرفوضة، والمطلوب '
        'تحليل مركب (8-7-3-3 p.139) مش منفّذ هنا.',
    messageEn:
        'T₁ is over 4T_C and over 2.0 s — the simplified method is refused, and '
        'the multimodal analysis it asks for (8-7-3-3 p.139) is not built here.',
  ),
  SeismicGateSpec(
    key: 'thetaMissing',
    clause: '8-8-2-2',
    page: 'p.150',
    printed: 'θ = P_tot d_r / (V_tot h) لكل الأدوار',
    printedEn: 'θ = P_tot d_r / (V_tot h) at every storey',
    message:
        'الإزاحة المرنة لكل دور (d_e) مش مدخلة، فـθ مش محسوب. '
        'الحد ده هو اللي بيقول إذا كان المنشأ مسموح أصلاً (θ > 0.30 ممنوع)، '
        'ومفيش قص قاعدي بيتسلّم من غير θ.',
    messageEn:
        'The elastic drift of each storey (d_e) is not entered, so θ is not '
        'computed. That limit is what says whether the structure is permitted at '
        'all (θ > 0.30 is not), and no base shear is handed over without θ.',
    codeRefusal: false,
  ),
  SeismicGateSpec(
    key: 'thetaNotPermitted',
    clause: '8-8-2-2',
    page: 'p.151',
    printed: 'غير مسموح أن يزيد المعامل θ عن 0.30',
    printedEn: 'θ is not permitted to exceed 0.30',
    message:
        'θ أكبر من 0.30 — المنشأ غير مسموح بالكود. '
        'محتاج تقوية أو إعادة تصميم، ومفيش قوى زلزالية بتتسلّم من الحالة دي.',
    messageEn:
        'θ is over 0.30 — the code does not permit the structure. It needs '
        'stiffening or a redesign, and no seismic force is handed over from that '
        'state.',
  ),
  SeismicGateSpec(
    key: 'thetaPDelta',
    clause: '8-8-2-2',
    page: 'p.151',
    printed: 'في حالة 0.20 < θ ≤ 0.30 يجب التحليل بطريقة (P-Δ)',
    printedEn: 'For 0.20 < θ ≤ 0.30 the analysis must be a (P-Δ) analysis',
    message:
        'θ أكبر من 0.20 — الكود بيطلب تحليل (P-Δ) كامل، والمعامل التقريبي '
        '1/(1−θ) مسموح للنطاق 0.10–0.20 بس.',
    messageEn:
        'θ is over 0.20 — the code asks for a full (P-Δ) analysis, and the '
        'approximate factor 1/(1−θ) is permitted in the 0.10–0.20 band only.',
    codeRefusal: false,
  ),
];

/// The spec a key names, or null where the key is not in the register. A null
/// is a programming error, not a state: the page and the run read the same
/// list, so a key that is not in it names nothing.
SeismicGateSpec? seismicGateSpecOf(String key) {
  for (final SeismicGateSpec s in seismicGateRegister) {
    if (s.key == key) return s;
  }
  return null;
}
