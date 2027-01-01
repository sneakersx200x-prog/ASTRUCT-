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
  'الدرجتان بيطبعوا رقمين مختلفين لنفس الحد: 6-8-2-2-2 (د) بيسقف مسافة الكانات في المنطقة الحرجة عند 200 مم، و6-8-2-3-1 (ه) عند 150 مم. الرقمين مش خطأ واحد فيهم، الفرق في درجة المطاولية المعلنة.',
  'العزوم المحتملة ناقصة في المدخل مش في الصيغة: 6-8-2-2-2 (ج) للكمرات و6-8-2-2-3 (ج) للأعمدة بيطلبوا القص من عزوم محتملة عند النهايتين، والمحرك بيحسب على غلاف التحليل.',
];

const List<BeamClause> beamGuideClauses = [
  BeamClause(
    '6-8-2-2-2',
    'ص.⁦6⁩-83 و6-84',
    printed:
        'أ. يصمم قطاع الكمرة عند وجه الركيزة لمقاومة عزوم موجبة قصوى لا يقل مقدارها عن ثلث العزوم السالبة القصوى الناتجة من التحليل الإنشائي للمبنى.\n'
        'ب. يجب ألا يقل مقدار مقاومة القطاع لكل من العزوم السالبة أو الموجبة عند أي قطاع في الكمرة عن خمس قيمة أكبر عزم عند وجه أي من الركيزتين.\n'
        'ج. تحسب قوى القص التصميمية القصوى بفرض تولد عزوم الانحناء القصوى بإشارتين مختلفتين عند نهايتي الكمرة (شكل 6-39) مع أخذ تأثير الأحمال الرأسية المصاحبة للزلازل في الاعتبار.\n'
        'د. أول كانة على مسافة لا تزيد عن 50 مم من وجه الركيزة، ومسافة الكانات في المنطقة الحرجة أقل القيم من h/4 و8×أصغر قطر سيخ طولي و24×قطر الكانة و200 مم.\n'
        'هـ. باقي البحر لا يزيد عن الأقل من h/2 و200 مم.',
    provenance: ClauseProvenance.read,
    engineValue: 'المنطقة الحرجة: أقل من \u2066h/4\u2069 و\u20668d_b\u2069 و\u206624d_s\u2069 و200 مم؛ أول كانة 50 مم؛ باقي البحر \u2066min(h/2, 200)\u2069',
  ),
  BeamClause(
    '6-8-2-2-3',
    'ص.⁦6⁩-84',
    printed:
        'أ. يجب ألا تزيد المسافة بين الكانات على \u2066(s_o)\u2069 وذلك في المناطق الحرجة، حيث \u2066(s_o)\u2069 تساوي القيمة الأصغر مما يلي: ثمانية أمثال أصغر قطر سيخ تسليح بالعمود عند إجهاد خضوع 420 ن/مم²، وستة أمثال أصغر قطر سيخ تسليح بالعمود عند إجهاد خضوع 500 ن/مم²، و24 مثل قطر كانة العمود، ونصف أصغر بعد لقطاع العمود، و150 مم. كما يجب وضع أول كانة على مسافة s_o/2 من وجه اتصال العمود مع الكمرة، ولا تزيد المسافة بين الكانات في باقي ارتفاع العمود على ضعف s_o ويحد أقصى 200 مم.\n'
        'ب. يجب أن يحتوي العمود على ثلاثة أسياخ طولية على الأقل في كل وجه.\n'
        'ج. تحسب قوى القص التصميمية القصوى بالأعمدة بفرض تولد عزوم الانحناء القصوى في اتجاهين متضادين عند نهايتي العمود (شكل 6-39)، ويتم حساب العزوم باستخدام قيمة الحمل المحوري الذي يعطي أكبر مقاومة لعزوم الانحناء.',
    provenance: ClauseProvenance.read,
    engineValue: '',
  ),
  BeamClause(
    '6-3-1-8',
    'ص.⁦6⁩-38 و6-39',
    provenance: ClauseProvenance.read,
    engineValue: 'العرض الفعال للشفة: \u2066(16 t_s + b)\u2069 و\u2066(L₂/5 + b)\u2069 في 6-27-أ، و\u2066(6 t_s + b)\u2069 و\u2066(L₂/10 + b)\u2069 في 6-27-ب',
  ),
  BeamClause(
    '6-3-1-7',
    'ص.⁦6⁩-38',
    provenance: ClauseProvenance.read,
    engineValue: 'حد النحافة: ⁦40b_c⁩ و\u2066200b_c²/d\u2069 للمستمرة، و⁦20b_c⁩ و\u206680b_c²/d\u2069 للكابولي',
  ),
  BeamClause('6-3-1-9', 'ص.⁦6⁩-39', provenance: ClauseProvenance.read),
  BeamClause(
    '6-2-4',
    'ص.⁦6⁩-16',
    printed:
        'البلاطات ذات الكمرات المتقاطعة — بند وصفي: شكل الشبكة، ونظرية المرونة لتوزيع العزوم بين الكمرات المتقاطعة، والإحالة إلى بند تصميم الكمرات في القسم السادس.',
    provenance: ClauseProvenance.read,
  ),
  BeamClause(
    '6-2-1-4',
    'ص.⁦6⁩-10',
    printed:
        'تصميم البلاطات بطريقة خطوط الكسر: معادلة [6-10] للنسبة بين عزمي الانحناء M′_u/M_u من 0.75 إلى 1.5، وشرط c/d لا يزيد على 0.25.',
    provenance: ClauseProvenance.read,
  ),
  BeamClause('6-8-2-3-1', 'غير مثبتة'),
  BeamClause('6-3-1-6', 'ص.⁦6⁩-38'),
  BeamClause('6-2-1-2-3', 'غير مثبتة'),
  // The print sets the strut's clauses as 6-11-3-4 (ص.6-107) and 6-11-3-5
  // (ص.6-108); 6-11-3-2-2 and 6-11-3-3 were this tree's spelling, not the
  // book's. Both pages are read - see strut_and_tie_engine.dart's header.
  BeamClause('6-11-3-4', 'ص.٦-١٠٧'),
  BeamClause('6-11-3-5', 'ص.٦-١٠٨'),
];
