import 'wall_guide.dart' show ClauseProvenance;

// Beam clause guide — the counterpart of wall_guide.dart, same clause shape and
// the same provenance enum, so the two guides cannot drift apart in behaviour.
// Source: ECP 203/2025, pages read from the scanned code (445 pp).

/// One printed clause of the beam chapters, with the page it was read on and
/// what the engine took from it. Same fields and same default as the wall
/// guide's clause: a clause nobody has opened on the scan is `transcribed`.
class BeamClause {
  final String ref;
  final String page;

  /// The clause's printed text, in Arabic, as it stands on the page. Empty when
  /// nobody has written it down yet.
  final String printed;

  final ClauseProvenance provenance;

  /// The number the engine uses and where it came from. Empty when the engine
  /// takes nothing from the clause.
  final String engineValue;

  const BeamClause(
    this.ref,
    this.page, {
    this.printed = '',
    this.provenance = ClauseProvenance.transcribed,
    this.engineValue = '',
  });
}

const List<String> beamGuideIntro = [
  'بند الكمرات اللي بيتكرر في الكود أكتر من غيره هو 6-8-2-2-2، وبيخص الكمرات في الإطارات ذات المطاولية المحدودة — يعني بيتطبق على الكمرة بس لما تكون معلنة إنها جزء من إطار مقاوم للزلازل، مش على أي كمرة.',
  'الدرجتان بيطبعوا رقمين مختلفين لنفس الحد: 6-8-2-2-2 (د) بيسقّف مسافة الكانات في المنطقة الحرجة عند ٢٠٠ مم، و6-8-2-3-1 (ه) عند ١٥٠ مم. الرقمين مش خطأ واحد فيهم، الفرق في درجة المطاولية المعلنة.',
  'العزوم المحتملة ناقصة في المدخل مش في الصيغة: 6-8-2-2-2 (ج) للكمرات و6-8-2-2-3 (ج) للأعمدة بيطلبوا القص من عزوم محتملة عند النهايتين، والمحرك بيحسب على غلاف التحليل.',
];

const List<BeamClause> beamGuideClauses = [
  BeamClause(
    '6-8-2-2-2',
    'ص.⁦⁩-٨٣ و٦-٨٤',
    printed:
        'أ. يُصمّم قطاع الكمرة عند وجه الركيزة لمقاومة عزوم موجبة قصوى لا يقل مقدارها عن ثلث العزوم السالبة القصوى الناتجة من التحليل الإنشائي للمبنى.\n'
        'ب. يجب ألا يقل مقدار مقاومة القطاع لكل من العزوم السالبة أو الموجبة عند أي قطاع في الكمرة عن خمس قيمة أكبر عزم عند وجه أي من الركيزتين.\n'
        'ج. تُحسب قوى القص التصميمية القصوى بفرض تولّد عزوم الانحناء القصوى بإشارتين مختلفتين عند نهايتي الكمرة (شكل ٦-٣٩) مع أخذ تأثير الأحمال الرأسية المصاحبة للزلازل في الاعتبار.\n'
        'د. أول كانة على مسافة لا تزيد عن ٥٠ مم من وجه الركيزة، ومسافة الكانات في المنطقة الحرجة أقل القيم من h/4 و٨×أصغر قطر سيخ طولي و٢٤×قطر الكانة و٢٠٠ مم.\n'
        'هـ. باقي البحر لا يزيد عن الأقل من h/2 و٢٠٠ مم.',
    provenance: ClauseProvenance.read,
    engineValue: 'المنطقة الحرجة: أقل من h/4 و8d_b و24d_s و٢٠٠ مم؛ أول كانة ٥٠ مم؛ باقي البحر min(h/2, 200)',
  ),
  BeamClause(
    '6-8-2-2-3',
    'ص.⁦⁩-٨٤',
    printed:
        'أ. يجب ألا تزيد المسافة بين الكانات على (s_o) وذلك في المناطق الحرجة، حيث (s_o) تساوي القيمة الأصغر مما يلي: ثمانية أمثال أصغر قطر سيخ تسليح بالعمود عند إجهاد خضوع ٤٢٠ ن/مم²، وستة أمثال أصغر قطر سيخ تسليح بالعمود عند إجهاد خضوع ٥٠٠ ن/مم²، و٢٤ مثل قطر كانة العمود، ونصف أصغر بعد لقطاع العمود، و١٥٠ مم. كما يجب وضع أول كانة على مسافة s_o/2 من وجه اتصال العمود مع الكمرة، ولا تزيد المسافة بين الكانات في باقي ارتفاع العمود على ضعف s_o ويحد أقصى ٢٠٠ مم.\n'
        'ب. يجب أن يحتوي العمود على ثلاثة أسياخ طولية على الأقل في كل وجه.\n'
        'ج. تُحسب قوى القص التصميمية القصوى بالأعمدة بفرض تولد عزوم الانحناء القصوى في اتجاهين متضادين عند نهايتي العمود (شكل ٦-٣٩)، ويتم حساب العزوم باستخدام قيمة الحمل المحوري الذي يعطي أكبر مقاومة لعزوم الانحناء.',
    provenance: ClauseProvenance.read,
    engineValue: '',
  ),
  BeamClause(
    '6-3-1-8',
    'ص.⁦⁩-٣٨ و٦-٣٩',
    provenance: ClauseProvenance.read,
    engineValue: 'العرض الفعال للشفة: (16 t_s + b) و(L₂/5 + b) في 6-27-أ، و(6 t_s + b) و(L₂/10 + b) في 6-27-ب',
  ),
  BeamClause(
    '6-3-1-7',
    'ص.⁦⁩-٣٨',
    provenance: ClauseProvenance.read,
    engineValue: 'حد النحافة: 40b_c و200b_c²/d للمستمرة، و20b_c و80b_c²/d للكابولي',
  ),
  BeamClause('6-3-1-9', 'ص.⁦⁩-٣٩', provenance: ClauseProvenance.read),
  BeamClause(
    '6-2-4',
    'ص.⁦⁩-١٦',
    printed:
        'البلاطات ذات الكمرات المتقاطعة — بند وصفي: شكل الشبكة، ونظرية المرونة لتوزيع العزوم بين الكمرات المتقاطعة، والإحالة إلى بند تصميم الكمرات في القسم السادس.',
    provenance: ClauseProvenance.read,
  ),
  BeamClause(
    '6-2-1-4',
    'ص.⁦⁩-١٠',
    printed:
        'تصميم البلاطات بطريقة خطوط الكسر: معادلة [6-10] للنسبة بين عزمي الانحناء M′_u/M_u من 0.75 إلى 1.5، وشرط c/d لا يزيد على 0.25.',
    provenance: ClauseProvenance.read,
  ),
  BeamClause('6-8-2-3-1', 'غير مثبتة'),
  BeamClause('6-3-1-6', 'ص.⁦⁩-٣٨'),
  BeamClause('6-2-1-2-3', 'غير مثبتة'),
  BeamClause('6-11-3-2-2', 'غير مثبتة'),
  BeamClause('6-11-3-3', 'غير مثبتة'),
];
