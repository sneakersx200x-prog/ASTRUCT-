import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/results/punch_state.dart';

// One dictionary, one function. Every visible string that is not an engineering
// symbol goes through tr(); engineering symbols and units stay as they are,
// because f_cu, wL, mm and kN are not words and translating them would be
// wrong, and they are wrapped so a right-to-left layout cannot reorder them.
//
// A missing key returns the English, which is visible in a render rather than
// silently blank.

/// The fy-correction line the layout screen prints beside the deflection table.
/// cl 4-3-1-3-1 (ب) on printed p.4-65 divides the table's L/d values by Eq
/// [4-81] when the steel is not f_y = 420; the engine divides, so the line has
/// to say divided. The map key, the screen and the test all read this one
/// constant, so the sentence cannot drift away from the arithmetic.
const String kWaiverFyCorrectionNote =
    'cl 4-3-1-3-1 (b), printed p.4-65: the table\'s L/d values are divided by Eq [4-81]. The table is stated for fy = 420 MPa and this project is at {0} MPa, so the L/d ratios are divided by 0.40 + fy/700 = {1}: above 420 the ratio shrinks and the slab is thicker, below 420 it grows and the slab is thinner';

// The panelled slab's basis sentences: the words under its numbers.
//
// They were built in the engine, an English string and an Arabic twin beside
// it, so the engine held a paragraph in one language and a page in the other
// printed it as it stood. They live here now: the engine passes a key and its
// slots, and `trf` answers in the page's language. The prefix is the reader's
// warning, and every sentence below takes PRACTICE: each one leans on
// something no register has transcribed yet.
const String kPanelledDepthBasis =
    'PRACTICE | the symbol is the code: Appendix 3, clause 3-5, PDF 410 '
    'prints d = "effective depth of the section", and no clause prints '
    'the arithmetic. t - cover - link - phi/2 in one layer, and t - '
    'cover - link - phi - clear/2 in two. The cover is measured to the '
    'outside of the link, so the link is between the cover and the main '
    'steel. The lecture measures t - cover (slide 17).';
const String kPanelledAverageBasis =
    'PRACTICE | lecture 2 slides 9-10: W_av = the slab load plus the '
    'grid own weight over the panel area, with the beam length entered. '
    'The factors are {0}: {1}. 6-2-4 p.6-16 prints no build-up.';
const String kPanelledShareBasis =
    'PRACTICE | lecture 2 slide 7: alpha = g^4/(1+g^4), beta = '
    '1/(1+g^4), g = span ratio. 6-2-4 p.6-16 prints no distribution '
    'coefficients. 6-2-4 p.6-16 item هـ sends the crossing beams to a '
    'theory-of-elasticity analysis with equilibrium and compatibility, '
    'and item د sends the bays between them to 6-2-1-2 or 6-2-2, or to '
    'the yield-line method of 6-2-1-4 p.6-10 (Eq [6-10]).';
const String kPanelledShareBasisPrinted =
    'PRACTICE | Dr Shaker El-Beheiry p.178 (lecture 2 slide 45): alpha '
    'and beta multiply W_av, they are not shares and do not add to one. '
    'The printed row r = {0}.';
const String kPanelledShareBasisInterpolated =
    'PRACTICE | Dr Shaker El-Beheiry p.178 (lecture 2 slide 45): alpha '
    'and beta multiply W_av, they are not shares and do not add to one. '
    'Interpolated linearly between r = {0} and r = {1}.';
const String kPanelledSlabSteelBasis =
    'PRACTICE | lecture 2 slide 19: 5 phi 10/m in both directions. The '
    'code minimum is the ratio of 6-2-1-2-3 pp.6-6 to 6-7, which the '
    'app applies in slab_engine.dart.';
const String kPanelledSlabThicknessBasis =
    'PRACTICE | the thickness ratios are the lecture (slides 6-8): ts = '
    'Ls/(35 to 45), d = ts - {0} in the short direction and ts - {1} in '
    'the long, none of them a clause. The {2} mm floor is the code: '
    '4-3-1-3-2 p.4-66. The cover is table (4-13) p.4-72. The load '
    'factors are {3}: {4}.';

const Map<String, String> _ar = {
  // The tools tab's own member: the page the engineer types into, and the
  // sentences it answers with. Written here and not at the call site because
  // the map is where a sentence lives in this tree, and a sentence beside the
  // widget is a sentence nothing translates.
  'Your member': 'عضو من عندك',
  'Reference cases': 'حالات مرجعية',
  'The member you enter': 'العضو اللي بتدخله',
  'the span, the section and the two supports; every number under it is the '
      "kernel's answer, not a drawing of it":
      'البحر والقطاع والركيزتين؛ وكل رقم تحته جواب المحرك نفسه، مش رسمة ليه',
  'Section width': 'عرض القطاع',
  'Section depth': 'عمق القطاع',
  'Modulus of elasticity': 'معامل المرونة',
  'The load on the member': 'الحمل على العضو',
  'leave a field empty and its load is not on the member':
      'سيب أي خانة فاضية وحملها مش على العضو',
  'Uniform load': 'حمل منتظم',
  'Its position from the left end': 'مكانه من الطرف الشمال',
  'Applied moment, counter-clockwise positive':
      'عزم مسلط، عكس عقارب الساعة بالموجب',
  'The station the section is read at': 'القطاع اللي بيتقرا عنده',
  'every load is entered downward-positive; the sign is turned over once, '
      'where the model is built':
      'كل حمل بيتكتب لتحت بالموجب؛ والإشارة بتتقلب مرة واحدة عند بناء الموديل',
  'The answer': 'الجواب',
  'No load on the model, so there is nothing to analyse':
      'مفيش حمل على الموديل، فمفيش حاجة تتحلل',
  'the geometry above stands; the numbers wait for a load':
      'الهندسة اللي فوق زي ما هي، والأرقام مستنية حمل',
  'the count the kernel refuses on': 'العد اللي المحرك بيرفض عنده',
  'Reactions': 'ردود الفعل',
  'Internal forces at the member ends': 'القوى الداخلية عند نهايات العضو',
  'At the station': 'عند القطاع',
  'The governing values': 'القيم الحاكمة',
  "the kernel's numbers, each one named with its end and the face it was "
      'read on':
      'أرقام المحرك، وكل واحد منها مكتوب باسم طرفه والوش اللي اتقرا عليه',
  'the internal moment is sagging positive and the reaction moment is the '
      'one the support applies to the member':
      'العزم الداخلي بالموجب لما يكون سفلي، وعزم رد الفعل هو اللي الركيزة '
      'بتطبقه على العضو',
  'there is no closed form beside these rows: this is the member you '
      'entered, and the check on it is the reference cases':
      'مفيش معادلة مغلقة جنب الصفوف دي: ده العضو اللي انت دخلته، والتحقق منه '
      'في الحالات المرجعية',
  'A member of zero length': 'عضو طوله صفر',
  'Not enough support: the model is a mechanism':
      'مفيش سند كافي: الموديل ميكانيزم',
  'A moment at a pinned node': 'عزم عند عقدة مفصلية',
  'A load outside the member': 'حمل بره العضو',
  'Two supports at one point': 'ركيزتين في نقطة واحدة',
  'A negative stiffness or area': 'عزم قصور أو مساحة سالبة',
  'The kernel refused the model': 'المحرك رفض الموديل',
  'the span and the section have to be lengths before the member exists':
      'البحر والقطاع لازم يكونوا أطوال قبل ما العضو يبقى موجود',
  'the member you enter is not saved in the project: close the app and you '
      'type it again':
      'العضو اللي بتدخله مش محفوظ في المشروع: لو قفلت التطبيق هترجع تكتبه من الأول',
  kPanelledDepthBasis:
      'تطبيق | الرمز من الكود: الملحق 3، البند م-3-5، صفحة \u2066PDF '
      '410\u2069 بتطبع \u2066d = «العمق الفعال للقطاع»\u2069، ومفيش بند '
      'بيطبع الحساب. \u2066t - cover - link - phi/2\u2069 في دور واحد، '
      'و\u2066t - cover - link - phi - clear/2\u2069 في دورين. الغطاء '
      'بيتقاس على السطح الخارجي للكانة، فالكانة بين الغطاء والحديد '
      'الرئيسي. والمحاضرة بتقيس \u2066t - cover\u2069 (سلايد 17).',
  kPanelledAverageBasis:
      'تطبيق | محاضرة 2 سلايد 9-10: \u2066W_av\u2069 = حمل البلاطة زائد '
      'وزن الشبكة على مساحة البلاطة، وطول الكمرات مدخل. المعاملات {0}: '
      '{1}. والبند 6-2-4 ص.6-16 مابيطبعش تركيب الحمل.',
  kPanelledShareBasis:
      'تطبيق | محاضرة 2 سلايد 7: \u2066alpha = g^4/(1+g^4)\u2069، '
      '\u2066beta = 1/(1+g^4)\u2069، و\u2066g\u2069 = نسبة البحرين. البند '
      '6-2-4 ص.6-16 مابيطبعش معاملات توزيع. والفقرة هـ من 6-2-4 ص.6-16 '
      'بتحوّل الكمرات المتقاطعة لتحليل بنظرية المرونة مع الاتزان '
      'والتوافق، والفقرة د بتحوّل البلاطات اللي بينها للبند 6-2-1-2 أو '
      '6-2-2، أو لطريقة خطوط الخضوع في 6-2-1-4 ص.6-10، معادلة \u2066[6-10]\u2069.',
  kPanelledShareBasisPrinted:
      'تطبيق | د. شاكر البهي ص.178 (محاضرة 2 سلايد 45): \u2066alpha\u2069 '
      'و\u2066beta\u2069 بيضربوا \u2066W_av\u2069، وهما مش نسب وما '
      'بيجمعوش لواحد. الصف المطبوع \u2066r = {0}\u2069.',
  kPanelledShareBasisInterpolated:
      'تطبيق | د. شاكر البهي ص.178 (محاضرة 2 سلايد 45): \u2066alpha\u2069 '
      'و\u2066beta\u2069 بيضربوا \u2066W_av\u2069، وهما مش نسب وما '
      'بيجمعوش لواحد. متوسط خطي بين \u2066r = {0}\u2069 و\u2066r = '
      '{1}\u2069.',
  kPanelledSlabSteelBasis:
      'تطبيق | محاضرة 2 سلايد 19: 5 أسياخ 10 مم/م في الاتجاهين. والحد '
      'الأدنى في الكود هو نسبة البند 6-2-1-2-3 من ص.6-6 لص.6-7، والتطبيق '
      'بيطبّقها في slab_engine.dart.',
  kPanelledSlabThicknessBasis:
      'تطبيق | نسب السماكة من المحاضرة (سلايد 6-8): \u2066ts = Ls/(35 إلى '
      '45)\u2069، و\u2066d = ts - {0}\u2069 في الاتجاه القصير و\u2066ts - '
      '{1}\u2069 في الطويل، ومفيش حد منهم بند. والحد {2} مم من الكود: '
      '4-3-1-3-2 ص.4-66. والغطاء من جدول (4-13) ص.4-72. ومعاملات الحمل '
      '{3}: {4}.',
  'S = {0} · T_B = {1} · T_C = {2} · T_D = {3} — type ({4}) and soil class {5} '
      '(table 8-3 p.123)':
      'S = {0} · T_B = {1} · T_C = {2} · T_D = {3} — النوع ({4}) وفئة {5} '
      '(جدول ⁦8-3 p.123⁩)',
  'ΣF_i = {0} kN and F_b = {1} kN — {2} (8-18 p.138)':
      'ΣF_i = {0} kN وF_b = {1} kN — {2} ⁦(8-18 p.138)⁩',
  'matching': 'مطابق',
  'not matching': 'غير مطابق',
  'S_d(T₁) = {0} — Eq ({1}) p.126{2}':
      'S_d⁦(T₁)⁩ = {0} — المعادلة ({1}) ص.126{2}',
  ' · the floor 0.20 a_g γ_I governs (the value before it {0})':
      ' · الأرضية 0.20 a_g γ_I حاكمة (القيمة قبلها {0})',
  'W = Σ(D + ψ_EI L) = {0} kN — ψ_EI = {1} (table 8-7 p.134)':
      'W = Σ⁦(D + ψ_EI L)⁩ = {0} kN — ψ_EI = {1} (جدول 8-7 ص.134)',
  'F_b = S_d λ W = {0} × {1} × {2} = {3} kN — not divided by g again '
      '(S_d is in g) (8-16 p.136)':
      'F_b = S_d λ W = {0} × {1} × {2} = {3} kN — من غير قسمة تانية على g '
      '(⁦S_d⁩ بـ⁦g⁩) (8-16 ص.136)',
  'T₁ = {0} s — {1} (appendix 8-B p.156)':
      'T₁ = {0} ث — {1} (ملحق 8-ب ص.156)',
  'the code formula (B-1): C_t {0} × H^0.75':
      'المعادلة ⁦(B-1)⁩: C_t {0} × H^0.75',
  'from the analysis, capped at 1.2 × (B-1) = {0} s':
      'من التحليل، بسقف 1.2 × ⁦(B-1)⁩ = {0} ث',
  'θ = {0} at storey {1} — {2} (8-8-2-2 p.150-151)':
      'θ = {0} في الدور {1} — {2} (8-8-2-2 ص.150-151)',
  'the secondary effects are neglected (θ ≤ 0.10)':
      'التأثيرات الثانوية تهمل (θ ≤ 0.10)',
  'the forces are multiplied by 1/(1−θ) = {0}':
      'القوى مضروبة في 1/(1−θ) = {0}',
  'a (P-Δ) analysis is required': 'تحليل ⁦(P-Δ)⁩ مطلوب',
  'R of the foundation = max(0.60 × {0}, 1.0) = {1} · R of the piles = {2} '
      '(8-8-2-6 p.152)':
      'R الأساس = max(0.60 × {0}, 1.0) = {1} · الخوازيق R = {2} ⁦(8-8-2-6 p.152)⁩',
  '100 % + 0.30 (figure 8-4)':
      '100٪ + 0.30 (شكل 8-4)',
  'method': 'طريقة',
  'say whether the wall is part of the seismic-resisting system':
      'قول إذا كان الحائط جزء من النظام المقاوم للزلازل',
  'λ = {0} — T1 {1} s {2} 2T_C = {3} s and the storey count {4} '
      '(8-7-3-2-2 p.137) [claim: not a transcribed reading — the page was '
      'visited, the text was not copied]':
      'λ = {0} — T₁ {1} ث {2} 2T_C = {3} ث وعدد الأدوار {4} '
      '(8-7-3-2-2 p.137) [claim: not a transcribed reading — the page was '
      'visited, the text was not copied]',
  'T1 = {0} s > 4T_C = {1} s and > 2.0 s — the simplified method is refused, '
      'and the multimode analysis it asks for ⁦(8-7-3-3 p.139)⁩ is not implemented '
      'here. [claim: not a transcribed reading — the page was visited, the text '
      'was not copied]':
      'T₁ = {0} ث > 4T_C = {1} ث و> 2.0 ث — الطريقة المبسطة مرفوضة، والمطلوب '
      'تحليل مركب ⁦(8-7-3-3 p.139)⁩ مش منفذ هنا. [claim: not a transcribed '
      'reading — the page was visited, the text was not copied]',
  'The building is irregular — the simplified method is refused by the text, '
      'and the multimode analysis it puts in its place ⁦(8-7-3-3 p.139)⁩ is not '
      'implemented here. No base shear, no distribution and no displacement come '
      'out of this module. [claim: not a transcribed reading — the page was '
      'visited, the text was not copied]':
      'المبنى غير منتظم — الطريقة المبسطة مرفوضة بالنص، والبديل تحليل مركب '
      'متعدد الأنماط ⁦(8-7-3-3 p.139)⁩ مش منفذ هنا. مفيش قص قاعدي ولا توزيع ولا '
      'إزاحة من الموديول ده. [claim: not a transcribed reading — the page was '
      'visited, the text was not copied]',
  'Zone {0} → a_g = {1}{2} — table (8-2-a) p.116':
      'المنطقة {0} ← a_g = {1}{2} — جدول ⁦(8-2-a)⁩ p.116',
  ' (floor, 8-4-2-1-4 p.120: a_g is not below 0.15) [claim: not a transcribed '
      'reading — the page was visited, the text was not copied]':
      ' (أرضية ⁦8-4-2-1-4 p.120: a_g⁩ لا تقل عن 0.15) [claim: not a transcribed '
      'reading — the page was visited, the text was not copied]',
  'Ordinary frame — no 6-8-2-2 detailing': 'إطار عادي — من غير تفاصيل 6-8-2-2',
  'Intermediate frame — limited ductility 6-8-2-2':
      'إطار متوسط — مطاولية محدودة 6-8-2-2',
  'Special frame — adequate ductility 6-8-2-3':
      'إطار خاص — مطاولية كافية 6-8-2-3',
  'Layer {0}: no cu (undrained cohesion), so the skin friction and the end '
      'bearing in it are taken as zero - enter cu from the soil report before '
      'the number is used':
      'طبقة {0}: مفيش cu (التماسك غير المصروف)، والاحتكاك والارتكاز فيها '
      'اتحسبوا صفر — إدخل cu من تقرير الجسات قبل ما تعتمد الرقم',
  // The seismic run's own sentences. The English is the key and this is the
  // page's: the engine asks arf() for one side and enf() for the other, so a
  // plate printed in either language reads the sentence in that language.
  'Missing input: {0} — no number is computed without it.':
      'مدخل ناقص: {0} — مفيش رقم بيتحسب من غيره.',
  'The relative drift d_r ν = {0} mm at a storey {1} m high — the limit is '
      '{2} mm (8-8-3-2 p.154 · ν = {3} from table 8-10)':
      'الحركة النسبية d_r ν = {0} مم في دور ارتفاعه {1} م — الحد {2} مم '
      '⁦(8-8-3-2 ⁦p.154⁩ · ν = {3} من جدول 8-10)⁩',
  'Overturning: the moment {0} kN·m against a resistance of {1} kN·m '
      '(0.90D + S) = a factor of {2} against the limit {3}. The factor is the '
      "project's input: 8-8-2-4 p.151 asks for the check and prints no factor.":
      'الانقلاب: عزم القلب {0} kN.m مقابل مقاومة {1} kN.m ⁦(0.90D + S)⁩ = معامل '
      '{2} والحد {3} — المعامل ده مدخل المشروع، والبند 8-8-2-4 ص.151 بيطلب '
      'الفحص ومابيديش معامل.',
  'Sliding: the horizontal force {0} kN against a friction of {1} kN '
      '(μ = {2}) = a factor of {3} against the limit {4} (8-8-2-4 p.151)':
      'الانزلاق: قوة أفقية {0} kN مقابل احتكاك {1} kN (μ = {2}) = معامل {3} '
      'والحد {4} ⁦(8-8-2-4 p.151)⁩',
  'computed here, not from a workbook': 'محسوبة هنا، مش من ملف شيت',

  // The footing's shrinkage row: one sentence with two slots, and the two limbs
  // it takes the greater of. The row printed them as English strings joined by
  // hand, so the Arabic page read the requirement in English, and the six rows
  // that differed only by their numbers were six sentences instead of one.
  'the requirement is the greater of {0}':
      'المطلوب هو الأكبر من {0}',
  '{0} per cent of the main steel, {1} mm2 a metre':
      '{0}% من التسليح الرئيسي، \u2066{1}\u2069 مم2 في المتر',

  // The bearing row's method sentence: the page printed the symbol and not the
  // value, and the Arabic field asked the dictionary for a sentence the
  // dictionary did not hold.
  "0.67 A1 f_cu/gamma_c, times sqrt(A2/A1) capped at 2; gamma_c is the caller's reading, the page prints the symbol and not the value":
      '0.67 \u2066A1 f_cu/gamma_c\u2069، مضروبة في \u2066sqrt(A2/A1)\u2069 '
          'بحد أقصى 2؛ و\u2066gamma_c\u2069 هي قراءة اللي بيحسب، والصفحة '
          'بتطبع الرمز مش القيمة',
  'computing the design - the answers arrive when it lands':
      'بيحسب التصميم — الإجابات بتيجي لما يخلص',
  'the design stopped - the reason is in the log; open the project again':
      'التصميم وقف — السبب في السجل؛ افتح المشروع تاني',
  'there is no design yet - design first, then the report':
      'لسه مفيش تصميم، اعمل تصميم الأول وبعدين التقرير',
  'the report did not come out - the reason is in the log':
      'التقرير مطلعش — السبب في السجل',

  // Three sentences the census found by rendering the Arabic page: the pages
  // asked the dictionary through tr() and the dictionary had no entry, so each
  // printed English. A guard that reads call sites saw the literal and could
  // not see that the entry was missing; the page itself could.
  'one verdict for every row it is checked on':
      'حكم واحد على كل صف بيتفحص عليه',
  'the width of a tie is not less than 1/20 of its clear span, subject to the slenderness limit of 6-7-1-3, and it need not exceed 450 mm. The design takes the tie as part of the resisting system, under 6-8':
      'عرض كمرة الربط مش أقل من 1/20 من بحرها الخالص، بشرط حد النحافة في '
          '6-7-1-3، ومش لازم يزيد عن 450 مم. والتصميم بياخد كمرة الربط جزء من '
          'النظام المقاوم، تحت 6-8',
  'the row-by-row arrangement of the bars is not computed in the engine yet: the schedule prints each bar as text, and the clear spacing is a distance between rows':
      'ترتيب الأسياخ صف ورا صف مش محسوب في المحرك لسه: الجدول بيطبع كل سيخ '
          'كنص، والمسافة الصافية مسافة بين صفوف',

  // The seismic run's own reasons, printed on the dashboard when there is no
  // run to read.
  'the seismic run produced no numbers': 'الرن الزلزالي ماطلعش أرقام',
  'the seismic run has no storey forces': 'الرن الزلزالي مفيهوش قوى أدوار',
  'the seismic run stopped at {0} {1}: {2}':
      'الرن الزلزالي وقف عند {0} {1}: {2}',

  // The reports page, in its own voice: the page already prints «مشروع لسه
  // مفيهوش قطاع بلاطة» and «الخطوة: افتح شاشة البلاطة…», so the nineteen below
  // follow that pattern instead of inventing a second one. Nineteen sentences
  // printed English on an Arabic page because `tr()` was handed them from a
  // switch function, which a literal-only guard cannot see.
  'the project holds no design yet, so there is no sheet for the cover to index':
      'المشروع لسه مفيهوش تصميم، فمفيش ورقة الفهرس يتربط بيها الغطاء',
  'A file written and not shared is still on the phone: the path is printed under the button.':
      'الملف اللي اتكتب وماتشاركش لسه على التليفون: مساره مطبوع تحت الزرار.',
  'The shop drawings are not a report on their own, and the button is off until something has been designed.':
      'لوحات التنفيذ مش تقرير لوحدها، والزرار مقفول لحد ما يتصمم حاجة.',
  'Step: open Slabs, enter the five numbers and the panel':
      'الخطوة: افتح شاشة البلاطة، دخل الخمس أرقام والبلاطة',
  'Step: open Pile caps and state the pile count':
      'الخطوة: افتح قواعد الخوازيق وحدد عدد الخوازيق',
  'Step: open the plan and mark the stair bay':
      'الخطوة: افتح المسقط وحدد بحر السلم',
  'Step: open Footings and enter the bearing pressure: the ties are designed from the pads':
      'الخطوة: افتح القواعد واكتب ضغط التحمّل: كمرات الربط بتتصمم من القواعد',
  'the project holds no column design yet': 'المشروع لسه مفيهوش تصميم عمود',
  'the project holds no beam line yet': 'المشروع لسه مفيهوش خط كمرة',
  'the project holds no footing design yet': 'المشروع لسه مفيهوش تصميم قاعدة',
  'the project holds no pile cap yet': 'المشروع لسه مفيهوش قاعدة خوازيق',
  'the plan marks no stair yet': 'المسقط مابيحددش سلم لسه',
  'the project holds no footing for a tie to join':
      'المشروع مفيهوش قاعدة تتربط بيها كمرة ربط',
  'one row per column group the frame gave a moment to':
      'صف لكل مجموعة أعمدة الإطار إداها عزم',
  'one row per beam line the model draws': 'صف لكل خط كمرة الموديل بيرسمه',
  'one row per pad, sized on the bearing pressure':
      'صف لكل قاعدة، متحددة على ضغط التحمّل',
  'one row per column on a cap': 'صف لكل عمود على قاعدة خوازيق',
  'one row per tie run between the pads': 'صف لكل كمرة ربط بين القواعد',
  'the stair the plan marks, detailed once':
      'السلم اللي المسقط بيحدده، بيتفصّل مرة واحدة',

  // The site gate's refusal: one sentence the engine writes and every shut
  // page prints, so it lives here with the page's other words.
  'no place is recorded for this project: the wind speed, the exposure and the seismic zone all come from the place, and without one there is nothing to read them from':
      'مفيش مكان مسجّل للمشروع ده: سرعة الرياح والتعرّض والنطاق الزلزالي كلهم جايين من المكان، ومن غير مكان مفيش حاجة تتقرا منها',

  // The storey-weight page: what the weight leaves out, and which storeys carry
  // a number the engineer typed over the model's. The engine carries the fact
  // (wallsNotCounted, notCountedBillParts) so these are the words only.
  'the walls: the material takeoff has no inputs for this building, so their weight is not in this number':
      'الحوائط مش في الوزن ده: الحصر مالوش مدخلات للمبنى ده، فوزنها مش داخل الرقم',
  'the bill did not count {0}': 'الحصر ماعدّش {0}',
  'written by hand on this screen: storey {0}': 'مكتوب بالإيد على الشاشة: الدور {0}',

  // The dashboard's own words, and the frame's row: three of them were
  // printed in English inside an Arabic page because they were never keys.
  'The lateral cases': 'حالات القوى الجانبية',
  'SPAN X': 'البحر X',
  'SPAN Y': 'البحر Y',
  'Frame {0}': 'إطار {0}',

  // The hand tool on the plan: three sentences it says while it is on.
  'Hand: tap to move the sheet by dragging': 'إيد: دوس عشان تحرك اللوحة بالسحب',
  // The hand's own words: a man dragging the sheet has to be told that the drag
  // moves the sheet and does not draw, in his language - this is the sentence
  // that explains why his finger is not leaving a wall.
  'Hand: tap to draw again': 'إيد: دوس عشان ترسم تاني',
  'Hand: drag the sheet, do not draw on it': 'إيد: اسحب اللوحة، مش بترسم عليها',
  'More tools': 'أدوات أكتر',
  'close': 'اقفل',
  'Hand is on: tap to go back to the pen': 'الإيد شغالة: دوس عشان ترجع للقلم',
  'two fingers to move': 'الصباعين للتحريك',

  // The beam's bearing and lateral rows: two checks the engine made and no
  // page printed.
  'Lateral stability':
      'الاستقرار الجانبي',
  'cl 6-3-1-7: not checked, the unbraced lateral length is not held':
      'بند 6-3-1-7: مش متفحص، الطول الحر جانبيًا مش مدخل',
  'cl 6-3-1-7: the unbraced length of the compression zone against the clause limit, {0}':
      'بند 6-3-1-7: الطول الحر لمنطقة الضغط مقابل حد البند، ⁦{0}⁩',
  'cl 4-2-4-1: not checked, the support width is not entered':
      'بند 4-2-4-1: مش متفحص، عرض الركيزة مش مدخل',
  'cl 4-2-4-1: the reaction at the support against the concrete bearing capacity, on {0} mm assumed from the column: the verdict changes when the width is entered':
      'بند 4-2-4-1: رد الفعل عند الركيزة مقابل تحمل الخرسانة، على ⁦{0}⁩ مم مفترضة من العمود: الحكم بيتغيّر لما العرض يتدخل',
  'cl 4-2-4-1: the reaction at the support against the concrete bearing capacity':
      'بند 4-2-4-1: رد الفعل عند الركيزة مقابل تحمل الخرسانة',
  // The defect report on the tools page: the words he reads before he sends.
  'Defect report': 'تقرير عيب',
  'What happened? (optional)': 'إيه اللي حصل؟ (اختياري)',
  'Save the report': 'احفظ التقرير',
  'Saved reports': 'التقارير المحفوظة',
  'Share': 'شارك',
  'No reports yet': 'مفيش تقارير لسه',
  'Report saved': 'التقرير اتحفظ',
  'Shared': 'اتشارك',
  'saving the report': 'حفظ التقرير',
  'sharing the report': 'مشاركة التقرير',
  'The report carries the page, the build and its commit, the words on the screen and the last log lines. Nothing is sent from inside the app: the file leaves with the share sheet, the way a drawing does.': 'التقرير فيه الصفحة والبناء ورقم البناء والكلمات التي على الشاشة وآخر سطور السجل. لا شيء يُرسل من داخل التطبيق: الملف يُحفظ، مثل الرسمة.',
  'A report is kept on the phone. The browser build keeps none.': 'التقرير بيتحفظ على الموبايل. نسخة المتصفح مابتحفظش حاجة.',
  'The train\'s largest response':
      'أكبر استجابة للعربية',
  'The train\'s smallest response':
      'أصغر استجابة للعربية',
  'first axle at':
      'المحور الأول عند',
  'The response at the load position':
      'الاستجابة عند موضع الحمل',
  'The ordinate at the load position':
      'الإحداثية عند موضع الحمل',
  'The sheet': 'الورقة',

  // The frame engines' refusals: the key the engine returns, the sentence the
  // page prints. The Arabic is the sentence the engine used to hold.
  'the beam has no span: draw at least one span':
      'مفيش بحر. ارسم بحر واحد على الأقل.',
  'a span length has to be greater than zero':
      'طول البحر لازم يكون أكبر من صفر.',
  'the beam has no support, so it is not stable':
      'مفيش ركيزة. الكمرة مش ثابتة.',
  'one simple support is not enough: make it fixed (a cantilever) or add a support':
      'ركيزة واحدة بسيطة مش كفاية. خليها مثبتة (كابولي) أو ضيف ركيزة.',
  'a distributed load has to run over a length greater than zero':
      'الحمل الموزع لازم يمتد لمسافة أكبر من صفر.',
  'a load sits outside the length of the beam':
      'الحمل خارج طول الكمرة.',
  'a truss needs at least 3 joints':
      'الجمالون محتاج ⁦3⁩ عقد على الأقل.',
  'the truss has no members':
      'مفيش أعضاء في الجمالون.',
  'the truss has no support':
      'مفيش ركيزة.',
  'one support is not enough: add a second one':
      'ركيزة واحدة مش كفاية. ضيف ركيزة تانية.',
  'a member joins a joint that does not exist':
      'عضو بيوصل لعقدة مش موجودة.',
  'a member joins a joint to itself':
      'عضو بيوصل العقدة بنفسها.',
  'a member has zero length':
      'عضو طوله صفر.',
  'the truss is not stable: its members or its supports do not stop it moving':
      'الجمالون مش ثابت: الأعضاء أو الركائز مش مانعة الحركة.',

  // The influence and internal-force page.
  'Internal forces and influence lines':
      'أفعال القوى الداخلية وخطوط التأثير',
  'the member, the load on it, and the line a moving unit load draws':
      'العضو، والحمل اللي عليه، والخط اللي بيرسمه حمل وحدة ماشي',
  'the member is not stable yet':
      'العضو لسه مش ثابت',
  'The beam':
      'الكمرة',
  'Moment M':
      'العزم M',
  'N = 0: the beam carries vertical loads only, so it has no axial force. The engine reports the zero by construction, not by a calculation it did not do.':
      'N = 0: الكمرة شايلة أحمال رأسية بس، فمفيش قوة محورية. المحرك بيقول الصفر لأنه صفر بالبناء، مش لأنه عمل حساب ومطلعش',
  'Supports: pin, roller or fixed as chosen above. Shear: kN, positive upward on the left face. Moment: kN·m, sagging positive, drawn on the tension side.':
      'الركائز: مفصلة أو رول أو مثبتة زي ما اخترت فوق. القص: ⁦kN⁩، موجب لفوق على الوش الشمال. العزم: ⁦kN·m⁩، موجب للترخيم، ومرسوم على جهة الشد',
  'The influence lines':
      'خطوط التأثير',
  'the influence lines need a stable member':
      'خطوط التأثير محتاجة عضو ثابت',
  'every line of this beam on one sheet, with the values they were drawn from underneath':
      'كل خطوط الكمرة دي على ورقة واحدة، والقيم اللي اترسمت منها تحتها',
  'Influence lines, one unit load travelling the span':
      'خطوط التأثير، حمل وحدة واحد ماشي على البحر',
  'The values the lines were drawn from':
      'القيم اللي الخطوط اترسمت منها',
  'line':
      'الخط',
  'value':
      'القيمة',
  'unit':
      'الوحدة',
  'right of the section':
      'يمين القطاع',
  'left of the section':
      'شمال القطاع',
  'An influence line belongs to the member and the section, not to the load: moving the load does not move the line, it reads a different ordinate on it. The line changes when the supports, the spans or the section change.':
      'خط التأثير بتاع العضو والقطاع، مش بتاع الحمل: تحريك الحمل مابيحركش الخط، لكن بيقرا عليه إحداثية تانية. الخط بيتغير لما الركائز أو البحور أو القطاع يتغيروا',
  'The line the train runs along':
      'الخط اللي العربية بتمشي عليه',
  'Axles in the train':
      'محاور العربية',
  'Load per axle':
      'حمل المحور',
  'The train, worst each way':
      'العربية، أقصى قيمة في الاتجاهين',
  'Where the first axle stands then':
      'مكان المحور الأول ساعتها',
  'The response at the load you are dragging':
      'الاستجابة عند الحمل اللي بتسحبه',
  'The numbers the drawings were made from':
      'الأرقام اللي الرسمات اتعملت منها',
  'the engine\'s own, printed rather than measured off the picture':
      'أرقام المحرك، مطبوعة مش مقاسة من الرسمة',
  'Shear, worst each way':
      'القص، أقصى قيمة في الاتجاهين',
  'Moment, worst each way':
      'العزم، أقصى قيمة في الاتجاهين',
  'The sagging moment happens at':
      'عزم الترخيم بيحصل عند',
  'The hogging moment happens at':
      'عزم الشد بيحصل عند',
  'The line peaks at':
      'الخط بيوصل قمته عند',
  'The line bottoms at':
      'الخط بيوصل قاعه عند',
  'The ordinate under the load you are dragging':
      'الإحداثية تحت الحمل اللي بتسحبه',
  'The member carries, from that one load':
      'العضو شايل، من الحمل الواحد ده',
  'The truss':
      'الجمالون',
  'the truss is not stable yet':
      'الجمالون لسه مش ثابت',
  'The truss and its member forces':
      'الجمالون وقوى أعضائه',
  'the axial force on every member, tension and compression, and the influence line of the member you choose':
      'القوة المحورية على كل عضو، شد وضغط، وخط تأثير العضو اللي تختاره',
  'Member forces N, kN':
      'قوى الأعضاء N، ⁦kN⁩',
  'The member whose line is drawn':
      'العضو اللي خطه مرسوم',
  'Influence line of this member':
      'خط تأثير العضو ده',
  'Member {0} carries':
      'العضو ⁦{0}⁩ شايل',
  'The joint equilibrium check leaves':
      'فحص اتزان العقدة بيسيب',
  'Its line peaks at':
      'خطه بيوصل قمته عند',
  'the influence lines as a page: the drawing and the table it was drawn from, on one paper':
      'خطوط التأثير كصفحة: الرسمة والجدول اللي اترسمت منه، على ورقة واحدة',
  'The influence sheet':
      'ورقة خطوط التأثير',
  'The beam and the load':
      'الكمرة والحمل',
  'change a support, the shape of the load or where it stands, and the drawing follows without a button':
      'غيّر ركيزة، أو شكل الحمل، أو مكانه، والرسمة تتبعه من غير زرار',
  'Spans':
      'البحور',
  'Left support':
      'الركيزة الشمال',
  'Right support':
      'الركيزة اليمين',
  'The section, from the left end':
      'القطاع، من الطرف الشمال',
  'The shape of the load':
      'شكل الحمل',
  'The load length':
      'طول الحمل',
  'The intensity':
      'الشدة',
  'The moment':
      'العزم',
  'The shape of the truss':
      'شكل الجمالون',
  'Warren':
      'وارن',
  'Pratt':
      'برات',
  'Howe':
      'هاو',
  'Panel length':
      'طول البانلة',
  'Where the load stands':
      'مكان الحمل',
  'Point load':
      'حمل مركز',
  'Distributed load':
      'حمل موزع',
  'Applied moment':
      'عزم مسلط',
  'The member and its diagrams':
      'العضو ورسماته',
  'the load where it stands, and the shear and the moment it produces, with the governing values written on them':
      'الحمل في مكانه، والقص والعزم اللي بيطلعهم، والقيم الحاكمة مكتوبة عليهم',
  'linear superposition on the influence line: {0} axles of {1} kN at {2} m, over {3} positions':
      'تركيب خطي على خط التأثير: ⁦{0}⁩ محور × ⁦{1}⁩ kN، مسافة ⁦{2}⁩ م — مسح ⁦{3}⁩ موضع',
  'the train is longer than the span, so there is no position to sweep':
      'طول العربية أكبر من البحر، فمفيش مواضع للمسح',
  'The cover': 'الغطاء',
  'a layer that holds more bars than legs is a detailing decision, named and not passed silently': 'طبقة فيها أسياخ أكتر من الأرجل قرار تفصيل، بيتسمى ومابيعديش في صمت',
  'every number below is the engine\'s, on the clause it cites': 'كل رقم تحت من المحرك، على البند اللي بيستشهد بيه',
  'the demand against the capacity, in the code\'s own terms': 'المطلوب مقابل المتاح، بمصطلحات الكود',
  'the shear against the concrete': 'القص مقابل الخرسانة',
  'set the spans, the floors and the storey heights on Project data': 'اضبط البحور والأدوار وارتفاعات الأدوار في بيانات المشروع',
  'no wall can be drawn until the grid exists: the walls come from the plan': 'مفيش حائط يترسم قبل ما الشبكة توجد: الحوائط بتيجي من البلان',
  'no stair bay can be marked until the grid exists: the stair stands in a bay of the plan': 'مفيش بحر سلم يتحدد قبل ما الشبكة توجد: السلم واقف في بحر من البلان',
  'enter the spans and the floors on Project data, and the building appears here': 'أدخل البحور والأدوار في بيانات المشروع، والمبنى يظهر هنا',

  'read from tables (7-1) (8-2-a) (8-2-b) · the site page holds it': 'مقروءة من جداول \u2066(7-1) ⁦(8-2-a)⁩ ⁦(8-2-b)⁩\u2069 · صفحة الموقع شايلاها',
  'The site': 'الموقع',
  'the site page holds this place: {0}': 'صفحة الموقع شايلة المكان ده: {0}',
  'Your own numbers, if you have them': 'أرقامك إنت، لو عندك',
  'the speed is typed by you, not the table\'s: the row above is the site it was typed for': 'السرعة مكتوبة بيدك، مش من الجدول: السطر اللي فوق هو الموقع اللي اتكتبت له',
  'one row of the table gives the wind speed, the seismic zone and the design ground acceleration': 'سطر واحد من الجدول بيدي سرعة الرياح والمنطقة الزلزالية وعجلة التصميم الأرضية',
  'Use my location': 'استخدم موقعي',
  'the fix is not accurate enough to be a site': 'قراية الموقع مش دقيقة كفاية تبقى موقع',
  'the site is not in the tables': 'الموقع مش في الجداول',
  'What the tables read from this site': 'اللي الجداول بتقراه من الموقع ده',
  'The design ground acceleration': 'عجلة التصميم الأرضية',
  'the zone is the governorate row: its coordinate is the governorate capital, not the project site': 'المنطقة من سطر المحافظة — إحداثياته عاصمة المحافظة مش موقع المشروع',
  'the nearest printed wind site is farther than the auto distance, so this reading waits for your approval': 'أقرب موقع رياح مطبوع أبعد من المسافة التلقائية، فالقراية دي مستنية موافقتك',
  'I approve this printed site': 'موافق على الموقع المطبوع ده',
  'coordinates: GeoNames, CC BY 4.0, downloaded 30 December 2026': 'الإحداثيات من ⁦GeoNames⁩، رخصة ⁦CC⁩ ⁦BY⁩ 4.0، تحميل 30 ديسمبر 2026',
  'The city inside the governorate': 'المدينة داخل المحافظة',
  'typed by you': 'مكتوب بيدك',
  'the table prints': 'الجدول بيطبع',
  // The columns page: the row that says the effective length came from the
  // joint the model holds, not from the end-case table. Numbers and equation
  // references are isolated so a right-to-left line cannot reorder them.
  'The effective length is read at the joint: alpha {0} at the top and {1} at the bottom, from Eq [6-35] on the columns and the beams that meet it, and this group runs on H0/H = {2}. {3}{4}':
      'الطول الفعال متقرا من الوصلة: ألفا ⁦{0}⁩ فوق و⁦{1}⁩ تحت، من المعادلة '
      '[6-35] على الأعمدة والكمرات اللي بتقابلها، والمجموعة دي شغالة على '
      'H0/H = ⁦{2}⁩. {3}{4}',
  'The cap is what governs: 6-33 does not let the ratio pass 1.000, so a joint at alpha 4 or more reads the same length as one at 4.':
      'السقف هو الحاكم: معادلة 6-33 مابتسيبش النسبة تعدي 1.000، فالوصلة عند '
      'ألفا 4 أو أكتر بتقرا نفس الطول اللي بتقراه عند 4.',
  'The beam depth is provisional: the model has not sized a beam yet, so the ratio is read on the depth the config carries.':
      'عمق الكمرة مؤقت: الموديل لسه ماصممش كمرة، فالنسبة متقراة على العمق '
      'اللي في الإعداد.',
  'Effective length from the joint': 'الطول الفعال من الوصلة',
  // The frame drawing and the joint table under it.
  'all numbers are in {0}': 'كل الأرقام بـ ⁦{0}⁩',
  'The joints: one moment each, and the member it came from':
      'العقد: عزم واحد لكل عقدة، والعضو اللي جابه',
  'end': 'النهاية',
  'NOT ENTERED | torsion: no torque is entered for this beam, so the design carries no torsion steel and claims none (cl 4-2-3, p.4-43)':
      'الفتل مش مدخل | مفيش عزم فتل متسجل للكمرة دي، فالتصميم مالوش حديد فتل ومش بيدعي إنه فيه (بند 4-2-3، ص.4-43)',
  'STATED | torsion: 0.0 kNm, stated for this beam. No torsion steel is designed, and the zero is his statement, not an absence':
      'مقرر | الفتل 0.0 ⁦kN.m⁩، متقرر للكمرة دي. مفيش حديد فتل مصمم، والصفر ده قراره هو مش غياب',
  'sum': 'المجموع',
  "The joint's number is the drawing's; the members' ends are each member's own sign, and the sum under them is over those.":
      'رقم العقدة زي ما هو على الرسمة؛ أطراف الأعضاء بإشارة كل عضو، والمجموع تحتها هو مجموعها',
  'end moment': 'عزم النهاية',
  'slab {0} mm': 'بلاطة ⁦{0}⁩ مم',
  'one case: {0}': 'حالة واحدة: ⁦{0}⁩',
  'envelope of {0} cases · governing: {1}':
      'غلاف ⁦{0}⁩ حالات · الحاكمة: ⁦{1}⁩',
  // The slab's deflection row (slab_deflection_check.dart). The engine holds no
  // Arabic: these are the keys it builds the row with, and arFill fills the
  // slots so the sentence is Arabic on an Arabic page and English on an English
  // one. The bidi isolates around the numbers and the equations are
  // load-bearing - without them 4-74 reads in the wrong order inside a
  // right-to-left line.
  'the sustained part of the live load': 'الجزء الدائم من الأحمال الحية',
  'the part added after the finishes: {8} mm against {9} mm (L/{10}, Eq {11})':
      'الجزء اللي بيتضاف بعد التشطيبات: {8} مم مقابل {9} مم، حد \u2066L/{10}\u2069، '
      'معادلة \u2066{11}\u2069',
  'the part added after the finishes: {8} mm, and its limit is not chosen: cl. 4-3-1-2 prints L/480 (Eq 4-78) where the adjoining elements are affected by the deflection and L/240 (Eq 4-79) where they are not, p.4-63 - the answer is on the slab page, and until it is given the numbers above are not a verdict':
      'الجزء اللي بيتضاف بعد التشطيبات: {8} مم، وحدّه لسه ماتحددش: بند \u20664-3-1-2\u2069 '
      'بيطبع \u2066L/480\u2069 معادلة \u20664-78\u2069 لما العناصر المجاورة تكون متأثرة بالترخيم، '
      'و\u2066L/240\u2069 معادلة \u20664-79\u2069 لما ماتكونش، ص.4-63 — والاختيار في شاشة البلاطة، '
      'ولحد ما يتحدد الأرقام اللي فوق مش حكم',
  'whether the adjoining elements are affected by the deflection - answered on the slab page: L/480 (Eq 4-78) if they are, L/240 (Eq 4-79) if they are not, p.4-63':
      'هل العناصر المجاورة متأثرة بالترخيم — الاختيار في شاشة البلاطة: '
      '\u2066L/480\u2069 معادلة \u20664-78\u2069 لو متأثرة، '
      'و\u2066L/240\u2069 معادلة \u20664-79\u2069 لو مش متأثرة، ص.4-63',
  'The limit after the finishes, cl 4-3-1-2':
      'حدّ ما بعد التشطيبات، بند \u20664-3-1-2\u2069',
  'L/480 (Eq 4-78) if the adjoining elements are affected by the deflection, L/240 (Eq 4-79) if they are not, p.4-63':
      '\u2066L/480\u2069 لو العناصر المجاورة متأثرة بالترخيم، و\u2066L/240\u2069 لو مش متأثرة، معادلة \u20664-78\u2069 و\u20664-79\u2069، ص.4-63',
  'are the adjoining elements affected by the deflection?':
      'هل العناصر المجاورة متأثرة بالترخيم؟',
  'yes - L/480, Eq 4-78':
      'نعم - \u2066L/480\u2069، معادلة \u20664-78\u2069',
  'no - L/240, Eq 4-79':
      'لا - \u2066L/240\u2069، معادلة \u20664-79\u2069',
  "the panel's own inputs: a span, a thickness, an effective depth, a grade, "
      'the steel it carries, its service moment and its two service loads':
      'مدخلات البلاطة نفسها: البحر والسمك والعمق الفعال والرتبة والحديد اللي '
          'فيها وعزم التشغيل والحملين الخدميين',
  'the deflection of this panel is not computed: one of the numbers the '
      'calculation needs is not held, and a deflection built on a stand-in '
      'number would be a number about another slab':
      'ترخيم البلاطة دي مش محسوب: واحد من الأرقام اللي الحساب محتاجها مش موجود، '
          'وترخيم مبني على رقم بديل يبقى رقم عن بلاطة تانية',
  'the total is not computed: Eq 4-80 adds the after-finishes part, built on '
      'the sustained share of the live load, which the print leaves to the '
      'designer. The instantaneous part is {0} mm against {1} mm (L/360, '
      'Eq 4-76).':
      'الكلي مش محسوب: معادلة \u20664-80\u2069 بتضيف جزء ما بعد التشطيبات، '
          'وهو مبني على الجزء الدائم من الحمل الحي، والورق بيسيبه للمصمم. '
          'والجزء اللحظي {0} مم مقابل {1} مم (حد \u2066L/360\u2069، معادلة '
          '\u20684-76\u2069).',
  'the total: {0} mm instantaneous + {1} mm after the finishes = {2} mm '
      'against {3} mm (L/250, Eq 4-74)\n'
      'the instantaneous part under live load: {4} mm against {5} mm (L/360, '
      'Eq 4-76)':
      'الكلي: {0} مم لحظي + {1} مم بعد التشطيبات = {2} مم مقابل {3} مم (حد '
          '\u2068L/250\u2069، معادلة \u20684-74\u2069)\n'
          'الجزء اللحظي من الحمل الحي: {4} مم مقابل {5} مم (حد '
          '\u2068L/360\u2069، معادلة \u20684-76\u2069)',
  // The assumptions behind a deflection number (slab_deflection.dart). Each is
  // a key with slots, so the Arabic page prints Arabic: the row shows them
  // behind a disclosure instead of opening on a paragraph.
  'E_c = {0} N/mm2, the code value 4400 sqrt(fcu): Eq 2-1, cl. 2-3-3-1, p.2-23':
      'معامل المرونة \u2066E_c\u00a0=\u00a0{0}\u00a0N/mm2\u2069، قيمة الكود '
          '\u20684400\u00a0×\u00a0الجذر التربيعي لf_cu\u2069: معادلة \u20682-1\u2069، '
          'البند \u20682-3-3-1\u2069، ص.\u20682-23\u2069',
  'the slab carries no compression steel at the section Eq 4-73 names, so the compression-steel ratio is zero and the creep factor equals the time factor':
      'البلاطة مالهاش تسليح ضغط في القطاع اللي معادلة \u20664-73\u2069 بتسميه، '
          'فنسبة تسليح الضغط صفر، ومعامل الترخيم بيساوي معامل الزمن من غير قسمة',
  // NOT "elastic coefficient": 1/185 is the continuity coefficient of the
  // deflection formula, not a modulus. Two lines named «معامل المرونة» with two
  // different meanings made a reader take 1/185 for E.
  'elastic basis of the span: {0} - a stiffness coefficient for the span\'s share of w L^4/(E I), from the structural analysis and not printed in the code':
      'أساس المعامل المرن للبحر: {0} — معامل صلابة بيوزن نصيب البحر في حد '
          'الانحناء، من تحليل إنشائي ومش مطبوع في الكود',
  'simply supported at both ends, 5/384 (structural analysis)':
      'بسيط الارتكاز من الطرفين، \u20665/384\u2069، من تحليل إنشائي',
  'one end continuous, 1/185 (structural analysis)':
      'طرف مستمر، \u20661/185\u2069، من تحليل إنشائي',
  'both ends continuous, 1/384 (structural analysis)':
      'الطرفين مستمرين، \u20661/384\u2069، من تحليل إنشائي',
  'the creep factor is read at zeta = {0}, the age {1} (Eq 4-73)':
      'معامل الزحف مقروء عند \u2066zeta\u00a0=\u00a0{0}\u2069، عند عمر {1} '
          '(معادلة \u20684-73\u2069)',
  'Eq 4-80: zeta1 = {0} at {1}, the whole time; zeta2 = {2} at {3}, the '
      'age the finishes are taken to go on':
      'معادلة \u20684-80\u2069: \u2068zeta1\u00a0=\u00a0{0}\u2069 عند {1}، '
          'الزمن الكلي؛ و\u2066zeta2\u00a0=\u00a0{2}\u2069 عند {3}، العمر اللي '
          'التشطيبات بتتحط عنده',
  'an age the figure does not print': 'عمر مش مطبوع في الشكل',
  'the dead load behind this number: {0} kN/m2, the project\'s own (the slab\'s weight plus what the project carries), not a stand-in':
      'الحمل الميت اللي الرقم ده مبني عليه: \u2066{0}\u00a0كن/م²\u2069، وهو حمل '
          'المشروع نفسه: وزن البلاطة واللي المشروع بيحمله، مش رقم بديل',
  'the instantaneous part is the dead-plus-live deflection less the dead alone, Eq 4-77; the creep factor of Eq 4-73 is not applied to it':
      'الجزء اللحظي هو ترخيم (الميت + الحي) ناقص الميت لوحده، معادلة '
          '\u20664-77\u2069؛ ومعامل الزحف بتاع معادلة \u20664-73\u2069 '
          'مش بيتطبق عليه',
  'the long-term part is not computed: the sustained share of the live load is a project input the code leaves to the designer, and it is not entered':
      'الجزء الطويل الأمد مش محسوب: الجزء الدائم من الحمل الحي مدخل مشروع، والكود '
          'بيسيبه للمصمم، وهو مش مدخل',
  'span {0} of {1} governs.\n'
      'the total: {2} mm against {3} mm (L/{4}, Eq {5})\n'
      'the instantaneous part under live load: {6} mm against {7} mm (L/360, '
      'Eq 4-76)':
      'البحر {0} من {1} هو اللي بيحكم.\n'
          'الكلي: {2} مم مقابل {3} مم (حد \u2066L/{4}\u2069، معادلة '
          '\u2068{5}\u2069)\n'
          'الجزء اللحظي من الحمل الحي: {6} مم مقابل {7} مم (حد '
          '\u2068L/360\u2069، معادلة \u20684-76\u2069)',
  'no span of this line has a deflection: {0} is not held, and a deflection '
      'built on a stand-in number would be a number about another beam':
      'مفيش بحر على الخط ده ليه ترخيم: {0} مش موجود، وترخيم مبني على رقم بديل '
          'يبقى رقم عن كمرة تانية',
  'E_c is the code value 4400 sqrt(fcu), Eq 2-1 p.2-23':
      'معامل المرونة \u2066E_c\u2069 من الكود: \u20664400 sqrt(fcu)\u2069، '
          'معادلة \u20682-1\u2069 ص.\u20682-23\u2069',
  'a span on this line: a beam needs two supports':
      'بحر على الخط ده: الكمرة محتاجة ركيزتين',
  'the line carries no span, so no deflection is computed':
      'الخط مافيهوش بحر، فالترخيم مش محسوب',
  'Creep factor, the long-term age (Eq 4-73)':
      'معامل الزحف — العمر الطويل (معادلة 4-73)',
  'Creep factor, the age the finishes go on (Eq 4-73)':
      'معامل الزحف — عمر وضع التشطيبات (معادلة 4-73)',
  '3 months': '3 شهور',
  '6 months': '6 شهور',
  '12 months': '12 شهر',
  '5 years or more': '5 سنين أو أكتر',
  'assumptions ({0})': 'الافتراضات ({0})',
  'the assumptions behind this number': 'الافتراضات اللي الرقم ده قايم عليها',
  // The crack card's three notes. The engine's constants are the keys, and
  // the Arabic is written by the feature's author: the bidi isolates around
  // the numbers and the Latin are load-bearing - without them 4-12 reads in
  // the wrong order on an Arabic screen.
  'the design holds no crack check, so no width was computed':
      'التصميم مالوش فحص شرخ، فعرض الشرخ مش محتسب',
  'the engine returned a width with no limit to compare it against, so nothing has been checked':
      'المحرك رجع عرض شرخ من غير حد يتقارن بيه، فمفيش حاجة اتفحصت',
  'the limit is Table 4-12, p.4-69: the crack-width limit for the exposure '
      'condition':
      'الحد من جدول \u20684-12\u2069 ص.\u20684-69\u2069: حد عرض الشرخ لشرط التعرض',
  'Nominal maximum aggregate': 'أقصى مقاس اسمي للركام',
  // Six literals the deck handed to tr() with no entry behind them. They were
  // on the screen in English inside an Arabic page, and a key with no entry is
  // the quiet way that happens.
  'no footing is designed': 'مفيش قاعدة متصممة',
  'the columns carry no base load the footings can size a pad on':
      'مفيش حمل قاعدة على الأعمدة تقدر القواعد تحدد بيه مقاس القاعدة',
  'Enter the column end condition': 'أدخل حالة نهاية العمود',
  'the stair plate needs the concrete grade f_cu and the steel grade f_y':
      'لوحة السلم محتاجة رتبة الخرسانة ⁦f_cu⁩ ورتبة الحديد ⁦f_y⁩',
  'no stair bay is marked on the plan: tap the bay the stair stands in':
      'مفيش بيضة سلم معلمة على المسقط: دوس على البيضة اللي السلم واقف فيها',
  // The two loads of a column group, named apart.
  'group load {0} kN · floor reaction {1} kN':
      'حمل المجموعة ⁦{0} kN⁩ · رد فعل الدور ⁦{1} kN⁩',
  // The effective length, table against the general route of p.6-44.
  'Effective length': 'الطول الفعال',
  'the table {0} · the general route {1} · the design is on the {2}':
      'الجدول {0} · الطريقة العامة {1} · التصميم على {2}',
  'table, which the page permits for ordinary buildings (item 3, p.6-45)':
      'الجدول، لأن البند ⁦3⁩ ص.⁦6-45⁩ بيجيز استخدام قيمه في المباني العادية',
  'general route, because the table prints no cell for this pair of ends':
      'الطريقة العامة، لأن الجدول مش مطبوع فيه خلية للطرفين دول',
  // The two alpha fields on the bracing card.
  'alpha at the base (Eq 6-35)': 'α عند القاعدة (6-35)',
  'Effective length factor, stated': 'معامل الطول الفعال، مدخل بخط إيد',
  'alpha at the top (Eq 6-35)': 'α عند الطرف العلوي (6-35)',
  // A stated alpha outside the page's own range, named rather than silently
  // replaced: the page caps alpha at 10 (a pinned end) and floors it at 1 (a
  // fully fixed one), so a typed 0.8 is not a joint the code allows.
  'alpha at the top was stated {0}; the page keeps alpha between 1 and 10, so the design uses {1}':
      'α عند الطرف العلوي مكتوب ⁦{0}⁩، والصفحة بتحصر α بين ⁦1⁩ و⁦10⁩، فالتصميم بيستخدم ⁦{1}⁩',
  'alpha at the base was stated {0}; the page keeps alpha between 1 and 10, so the design uses {1}':
      'α عند القاعدة مكتوب ⁦{0}⁩، والصفحة بتحصر α بين ⁦1⁩ و⁦10⁩، فالتصميم بيستخدم ⁦{1}⁩',
  // The bracing card on the columns page: the two directions, and the one line
  // that stands for the five conditions of cl 6-4-2.
  'direction': 'اتجاه',
  'cl 6-4-2, p.6-41: braced is a claim about the walls and five conditions, '
      'asked for each direction':
      'البند 6-4-2 ص.6-41 بيقول: الاتجاه يبقى «مقيد» لو الحوائط الخرسانية شايلة كل القوة الأفقية فيه، وخمس شروط متحققة. بنسأل عن كل اتجاه لوحده، لأن مبنى ممكن يكون مقيد في X ومش مقيد في Y.',
  'the concrete walls carry every horizontal force, and the five conditions of '
      'cl 6-4-2 hold':
      'الحوائط الخرسانية شايلة كل القوة الأفقية، والشروط الخمسة متحققة: توزيع '
      'متماثل، مفيش فتحات كبيرة، مفيش تغير مفاجئ في الجساءة، والأحمال موزعة '
      'بانتظام.',
  // The unbraced state as a word, so the sentence that names it is translated
  // in the reader's language instead of carrying an English word inside an
  // Arabic line. 'braced' is already in the table further down.
  'unbraced': 'غير مقيد',
  // The column row's bracing sentence, as a key with slots: {0} the direction
  // or directions nobody answered for, or the two states and the one the
  // column was designed on. Table and clause numbers stay Latin inside Arabic.
  'bracing not stated in direction {0}: say whether the building is braced '
      'in that direction (concrete walls carrying every horizontal force, and '
      'the five conditions of cl 6-4-2, p.6-41), and the column is not designed '
      'until you do':
      'التقييد مش مسجل في اتجاه \u2068{0}\u2069. حدد لكل اتجاه: مقيد ولا لأ؟ '
      '(مقيد = حوائط خرسانية شايلة القوة الأفقية، والشروط الخمسة متحققة.) '
      'والعمود مش هيتصمم قبل ما تحدد.',
  'bracing not stated in directions {0} and {1}: say whether the building is '
      'braced in each (concrete walls carrying every horizontal force, and the '
      'five conditions of cl 6-4-2, p.6-41), and the column is not designed '
      'until you do':
      'التقييد مش مسجل في الاتجاهين \u2068{0}\u2069 و\u2068{1}\u2069. حدد '
      'لكل اتجاه: مقيد ولا لأ؟ (مقيد = حوائط خرسانية شايلة القوة الأفقية، '
      'والشروط الخمسة متحققة.) والعمود مش هيتصمم قبل ما تحدد.',
  'braced in X: {0}, braced in Y: {1} - designed on the {2} state, because '
      'one H0 is used about both axes today. The other direction could be '
      'shorter.':
      'مقيد في X: {0}، ومقيد في Y: {1} — التصميم على حالة {2}، لأن الطول '
      'الفعال واحد للمحورين دلوقتي. والاتجاه التاني ممكن يبقى أقصر.',
  'from the footings field of an older project':
      'من خانة القواعد في مشروع قديم',
  // The founding level of a project that carries the ground block and never
  // stated the level on the soil card: the block's own record answered.
  'from the ground block of an older project':
      'من بلوك الأرض في مشروع قديم',
  // The service ratio is computed from the project's own loads now, and the
  // footings field is an override the engineer has to state. The row prints the
  // number the loads give, or his number beside it when the override is on.
  'from the loads: {0}': 'من الأحمال: {0}',
  'your ratio {0} is what the design divides by · the loads give {1}':
      'نسبتك ⁦{0}⁩ هي اللي التصميم بيقسم عليها · والأحمال بتدي ⁦{1}⁩',
  'not computed: the loads are not all entered':
      'مش محسوبة: الأحمال مش كلها متسجلة',
  'not entered: the soil card holds no bearing pressure': 'مش متسجل: كارت التربة مافيهوش قدرة تحمل',
  'the bearing pressure from the footings field of an older project: the ground has no layers, so nothing derives it': 'قدرة التحمل من خانة القواعد في مشروع قديم: الأرض مافيهاش طبقات، فمفيش حاجة بتستنبطها',
  'no layer carries a q_all, so the typed pressure decides - and it is the footings field of an older project': 'مفيش طبقة فيها قدرة تحمل مسموحة، فالرقم المكتوب هو اللي بيحكم — وهو من خانة القواعد في مشروع قديم',
  // The columns page: the heading of the bracing card, and the two sentences
  // the engineer stops at when the effective length has no ratio. Table numbers
  // stay Latin inside the Arabic - 6-10-1-a is a clause number, not a word.
  'Bracing': 'التقييد',
  'The end condition at the top and at the bottom of the column are not '
    'declared, so the effective length H0 has no ratio to take: table 6-10-1-a '
    '(braced) and table 6-10-1-b (unbraced) on p.6-45 both read it from that '
    'pair, and no column is designed until the project states both.':
      'حالة الطرف العلوي والسفلي مش مسجلة، فمفيش نسبة ياخدها الطول الفعال. '
      'جدول ⁦6-10-1-a⁩ للمقيدة وجدول ⁦6-10-1-b⁩ لغير المقيدة في ص.6-45، والعمود '
      'مش متصمم لحد ما تحدد الاتنين.',
  '— no H0/H for this pair: table 6-10-1-b prints a dash for top end case '
    '{0} with bottom end case {1}, so the column is refused rather than '
    'designed on a ratio the paper does not print.':
      '— مفيش نسبة ⁦H0/H⁩ للزوج ده: جدول ⁦6-10-1-b⁩ مطبوع فيه شرطة للحالة {0} فوق '
      'والحالة {1} تحت، فالعمود مرفوض بدل ما يتصمم على نسبة الورق مش طابعها.',
  'not recorded':
      'مش متسجل',
  'WIND ON THE STOREYS':
      'الرياح على الأدوار',
  'the total shared out by the coefficient at each level':
      'الإجمالي موزع بمعامل التعرض عند كل منسوب',
  'not computed: the storey heights are not in the model':
      'مش محسوب: ارتفاعات الأدوار مش في الموديل',
  'Storey at {0} m':
      'الدور عند منسوب {0} م',
  'the sum is {0} kN, the total on the building':
      'المجموع {0} ⁦kN⁩، وهو الإجمالي على المبنى',
  'The roof': 'السقف',
  'Column sheets': 'أوراق الأعمدة',
  'Footing sheets': 'أوراق القواعد',
  'the footing design the project computed, one sheet per footing': 'تصميم القواعد اللي المشروع حسبه، ورقة لكل قاعدة',
  'the project holds no footing design yet: open Footings and enter the bearing pressure': 'المشروع لسه مفيهوش تصميم قواعد: افتح القواعد واكتب ضغط التحمل',
  'Step: open Footings and enter the bearing pressure': 'الخطوة: افتح القواعد واكتب ضغط التحمل',
  'the column design the project computed, one sheet per group': 'تصميم الأعمدة اللي المشروع حسبه، ورقة لكل مجموعة',
  'the project holds no column design yet: open Columns, state the end case, and the sheets follow': 'المشروع لسه مفيهوش تصميم أعمدة: افتح الأعمدة، حدد حالة النهاية، والأوراق بتتبعها',
  'Step: open Columns and choose the end case': 'الخطوة: افتح الأعمدة واختار حالة النهاية',
  // The wind page's neighbours: the row on the project page and the
  // wind-against-earthquake card on the seismic page.
  'the wind page has no input for this project':
      'صفحة الرياح مفيهاش مدخلات للمشروع ده',
  'the chapter\'s own numbers, entered on the wind page':
      'أرقام الباب نفسه، مدخلة في صفحة الرياح',
  'inputs are still missing':
      'مدخلات لسه ناقصة',
  'Open the wind page':
      'افتح صفحة الرياح',
  'the two external faces, times the exposed area':
      'الوشين الخارجيين في المساحة المعرضة',
  'WIND AGAINST THE EARTHQUAKE':
      'الرياح في مقابل الزلزال',
  'ECP 203 3-2-1-1 item 4: the two are never added, and the larger governs':
      'الكود 203 بند 3-2-1-1 فقرة 4: الاتنين مايتجمعوش، والأكبر هو اللي بيحكم',
  'no wind design for this project':
      'مفيش تصميم رياح للمشروع ده',
  'the wind page has no numbers yet':
      'صفحة الرياح لسه مالهاش أرقام',
  'the two are equal':
      'الاتنين متساويين',
  'the earthquake governs':
      'الزلزال هو اللي بيحكم',
  'the wind governs':
      'الرياح هي اللي بتحكم',
  'The design base shear, 203 3-5':
      'قص القاعدة التصميمي، 203 بند 3-5',
  'The wind total force, 201 chapter 7':
      'القوة الكلية للرياح، 201 الباب السابع',
  'the run above, after the P-Delta amplification':
      'الحساب اللي فوق، بعد تكبير تأثير انبعاج الدور',
  'the wind page\'s own total, the two external faces':
      'إجمالي صفحة الرياح، الوشين الخارجيين',
  'The governing lateral load, 203 3-2-1-1 item 4':
      'الحمل الجانبي الحاكم، 203 بند 3-2-1-1 فقرة 4',
  'The seismic weight is the dead load and the live share, and the wind is not mass: the clause never adds the two, it takes the larger. A design that added them would design for a storm and an earthquake at the same moment.':
      'الوزن الزلزالي هو الحمل الميت ونسبة من الحي، والرياح مش كتلة: البند مابيجمعش الاتنين، بياخد الأكبر. التصميم اللي بيجمعهم بيصمم لعاصفة وزلزال في نفس اللحظة.',
  // The wind page, part two: the refusals by code, the notes each face
  // carries, and the three sentences the run prints beside its numbers.
  'Composite':
      'مركب',
  'the design method is not chosen, so nothing below it is computed':
      'طريقة التصميم مش مختارة، فمفيش حاجة تحتها بتتحسب',
  'the special route of 7-1-4 reads the hourly mean wind speed at the nearest weather station, which this page does not offer':
      'المسار الخاص في بند 7-1-4 بياخد متوسط سرعة الرياح بالساعة من أقرب محطة أرصاد، والصفحة دي مش بتقدمه',
  'the basic wind speed is not entered: table (7-1) prints V against a site':
      'السرعة الأساسية للرياح مش مدخلة، وجدول 7-1 بيطبع السرعة مقابل الموقع',
  'the ground topography is not entered: table (7-2) reads C_t from it':
      'تضاريس الأرض مش مدخلة، وجدول 7-2 بياخد معامل التضاريس منها',
  'the exposure is not entered: table (7-3) reads k from it':
      'التعرض مش مدخل، وجدول 7-3 بياخد معامل التعرض منه',
  'the building height is not entered':
      'ارتفاع المبنى مش مدخل',
  'the plan dimensions are not entered':
      'أبعاد المسطح مش مدخلة',
  'the wind direction is not entered':
      'اتجاه الرياح مش مدخل',
  'where most of the openings are is not entered, so C_i has no row':
      'مكان أغلب الفتحات مش مدخل، فمعامل الضغط الداخلي مالوش صف',
  'the roof shape is not entered':
      'شكل السقف مش مدخل',
  'the roof slope is not entered':
      'ميل السقف مش مدخل',
  'which of the three several-bay cases the roof is is not entered':
      'حالة البحر المتعدد اللي عليها السقف مش مدخلة',
  'the height the internal k is read at is not entered':
      'الارتفاع اللي بيتقرا عنده معامل الضغط الداخلي مش مدخل',
  'C_s is not entered, and the annex equation that would compute it is not implemented: its spectrum is printed with an exponent this app cannot defend':
      'معامل المنشأ مش مدخل، ومعادلة الملحق اللي بتحسبه مش منفذة، لأن طيفها مطبوع بأس التطبيق مش قادر يدافع عنه',
  'C_s is zero or less, which would delete the wind':
      'معامل المنشأ صفر أو أقل، وده بيشيل الرياح',
  'the height is above the 240 m table (7-3) stops at':
      'الارتفاع فوق 240 متر اللي جدول 7-3 بيقف عندها',
  'the internal height is above the 240 m table (7-3) stops at':
      'الارتفاع الداخلي فوق 240 متر اللي جدول 7-3 بيقف عندها',
  'table (7-5) has no row for this opening case on a several-bay roof':
      'جدول 7-5 مفيهوش صف لحالة الفتحات دي على سقف بحر متعدد',
  'figure (7-2a) p. 7-90':
      'شكل 7-2أ، صفحة 7-90',
  'the two faces parallel to the wind, not -0.50: a reader who uses the leeward value for a side face under-reads the suction by 28 percent':
      'الوشين الموازيين للرياح، مش سالب 0.50: اللي بياخد قيمة الوش اللي ورا الرياح للوش الجانبي بيقلل الشفط 28 بالمئة',
  'the largest suction on the building, and the figure draws it rather than tabulating it':
      'أكبر شفط على المبنى، والشكل بيرسمه مش بيجدوله',
  'the windward slope: the load is taken once as suction and once as pressure and the design is on the worse':
      'الميل المواجه للرياح: الحمل بيتاخد مرة شفط ومرة ضغط والتصميم على الأوحش',
  'the leeward slope is a constant -0.50 and is not a function of the slope':
      'الميل اللي ورا الرياح ثابت سالب 0.50 ومش دالة في الميل',
  'figure (7-4) p. 7-94: the roof that rises with the wind reads C_e from figure (7-3b) and is taken both ways':
      'شكل 7-4، صفحة 7-94: السقف اللي بيطلع مع الرياح بياخد معامله من شكل 7-3ب وبيتاخد بالاتجاهين',
  'a constant on the figure, not a function of the slope: the same slope gives -0.80 here and a curve on a roof that rises with the wind':
      'ثابت على الشكل مش دالة في الميل: نفس الميل بيدي سالب 0.80 هنا ومنحنى على سقف بيطلع مع الرياح',
  'figure (7-6) p. 7-95: the first bay is the only one that varies':
      'شكل 7-6، صفحة 7-95: البحر الأول هو الوحيد اللي بيتغير',
  'a constant -0.50 whatever the bays are and whatever their slope: a reader who designs every bay on the first one overloads the inner bays':
      'ثابت سالب 0.50 مهما كانت البحور ومهما كان ميلها: اللي بيصمم كل بحر على الأول بيحمل على البحور الداخلية زيادة',
  'The internal pressure cancels in the total force on a closed building and does not cancel on a single surface. That is why the net on each face is computed with its own sign and the total is computed from the two external faces.':
      'الضغط الداخلي بيلغي نفسه في القوة الكلية على مبنى مقفول ومابيلغيش نفسه على وش واحد. عشان كده الصافي على كل وش بيتحسب بإشارته والقوة الكلية بتتحسب من الوشين الخارجيين.',
  'Every number on this page is in kN and kN/m2. Chapter 7 is in kilonewtons throughout; the 1 kgf = 10 N simplification of annex 2-4 belongs to another chapter and is not used here.':
      'كل رقم في الصفحة دي بالكيلونيوتن وبالكيلونيوتن على المتر المربع. الباب السابع كله بالكيلونيوتن، وتبسيط الكيلوجرام للنيوتن في الملحق 2-4 بتاع باب تاني ومش مستخدم هنا.',
  'Clause 7-1 item 5, p. 7-82: whatever method a design uses, wind tunnel, dynamic analysis or this one, its effect on the building is never less than the load this code gives. The floor is on the total effect, not on one coefficient.':
      'بند 7-1 فقرة 5، صفحة 7-82: أي طريقة تصميم، نفق رياح أو تحليل ديناميكي أو الطريقة دي، تأثيرها على المبنى مابيبقاش أقل من الحمل اللي الكود بيديه. الحد الأدنى على التأثير الكلي مش على معامل واحد.',
  'the total force is read from the two external faces, not from a C_f: the chapter prints a total-force coefficient for a fence, a chimney, a tower and a canopy, and none for an ordinary building':
      'القوة الكلية بتتقرا من الوشين الخارجيين مش من معامل قوة كلي: الباب بيطبع معامل قوة كلي لسور ومدخنة وبرج ومظلة، ومفيش واحد لمبنى عادي',
  'entered below 1.00, and the annex floor raises it to 1.00':
      'اتدخل أقل من 1.00، وحد الملحق بيرفعه ل 1.00',
  'entered by the engineer; the annex equation is not implemented here':
      'اتدخل بمعرفة المهندس، ومعادلة الملحق مش منفذة هنا',
  'entered directly on this page':
      'اتدخل مباشرة في الصفحة دي',
  // The wind page: the chapter's own words, from the speed to the pressure on
  // each face. The Arabic is the dictionary's, not the screen's.
  'ECP 201, 2012 edition, chapter 7: from the basic wind speed to the pressure on each face':
      'الكود المصري 201، طبعة 2012، الباب السابع: من السرعة الأساسية للرياح للضغط على كل وش',
  'The design method, 7-1-4':
      'طريقة التصميم، بند 7-1-4',
  'An ordinary building': 'مبنى عادي',
  'the use is ordinary': 'الاستخدام عادي',
  'the finishes tolerate the deflection': 'التشطيبات بتستحمل الترخيم',
  'A structure on the special route':
      'منشأ على المسار الخاص',
  'The exposure, table (7-3)':
      'التعرض، جدول 7-3',
  'A, open and exposed':
      'أ، مكشوف ومفتوح',
  'B, villages and small-town suburbs':
      'ب، قرى وضواحي مدن صغيرة',
  'C, the centres of large cities':
      'ج، وسط المدن الكبيرة',
  'The ground, table (7-2)':
      'تضاريس الأرض، جدول 7-2',
  'Flat, slope not over 5 percent':
      'مستوية، الميل مش أكتر من خمسة بالمئة',
  'Uneven, 5 to 10 percent':
      'غير مستوية، ميل من خمسة لعشرة بالمئة',
  'Uneven, 10 to 15 percent':
      'غير مستوية، ميل من عشرة لخمستاشر بالمئة',
  'Uneven, 15 to 20 percent':
      'غير مستوية، ميل من خمستاشر لعشرين بالمئة',
  'Uneven, over 20 percent':
      'غير مستوية، ميل أكتر من عشرين بالمئة',
  'Foothills of mountains and plateaus':
      'سفوح الجبال والهضاب',
  'Mountain peaks and the tops of cliffs':
      'قمم الجبال وأعالي الجروف',
  'The building height':
      'ارتفاع المبنى',
  'The building level above the ground':
      'منسوب المبنى فوق الأرض',
  'The plan length':
      'طول المسطح',
  'The plan width':
      'عرض المسطح',
  'Which face the wind strikes':
      'الوش اللي الرياح بتضربه',
  'The long face':
      'الوش الطويل',
  'The short face':
      'الوش القصير',
  'The roof shape, figure (7-2a)':
      'شكل السقف، شكل 7-2أ',
  'Walls and a flat roof':
      'حوائط وسقف مستوي',
  'Pitched on both sides':
      'جمالون على الناحيتين',
  'Rising away from the wind':
      'بيطلع بعيد عن الرياح',
  'Falling away from the wind':
      'بينزل بعيد عن الرياح',
  'One roof over several bays':
      'سقف واحد على كذا بحر',
  'Which several-bay case, figure (7-6)':
      'أنهي حالة من حالات البحر المتعدد، شكل 7-6',
  'Rising with the wind':
      'بيطلع مع اتجاه الرياح',
  'Falling with the wind':
      'بينزل مع اتجاه الرياح',
  'The roof slope':
      'ميل السقف',
  'Where most of the openings are, table (7-4)':
      'أغلب الفتحات فين، جدول 7-4',
  'On the windward face':
      'في الوش المواجه للرياح',
  'On the leeward face':
      'في الوش اللي ورا الرياح',
  'On the two faces parallel to the wind':
      'في الوشين الموازيين للرياح',
  'Spread over all four faces':
      'موزعة على الأربع أوجه',
  'On the windward and leeward faces':
      'في الوش المواجه واللي ورا الرياح',
  'C_s, the structure coefficient, annex 7-A':
      'معامل المنشأ، الملحق 7-أ',
  'the annex prints 1.00 for three classes of building; it is entered, not assumed':
      'الملحق بيطبع 1.00 لتلات أنواع من المباني، والقيمة بتتدخل مش بتفترض',
  'The material, for the annex':
      'المادة، للملحق',
  'The height the internal pressure is read at, 7-5-5':
      'الارتفاع اللي بيتقرا عنده الضغط الداخلي، بند 7-5-5',
  'entered directly; the storey mean and the openings mean are the chapter\'s other two routes':
      'بيتدخل مباشرة، ومتوسط الدور ومتوسط الفتحات هما المسارين التانيين في الباب',
  'The storeys are separated, 7-5-5-a':
      'الأدوار منفصلة، بند 7-5-5',
  'A lattice tower, annex 7-A case 2':
      'برج شبكي، الملحق 7-أ الحالة التانية',
  'every number with the page it was read from':
      'كل رقم مع الصفحة اللي اتقرا منها',
  'THE FACES':
      'الأوجه',
  'the outside pressure, the inside one, and the net the face is designed for':
      'الضغط الخارجي والداخلي والصافي اللي الوش بيتصمم عليه',
  'THE ELEVATION':
      'المسقط الرأسي',
  'the face the wind strikes, and the one it leaves':
      'الوش اللي الرياح بتضربه والوش اللي بتسيبه',
  'The velocity pressure':
      'ضغط السرعة',
  'The exposure coefficient':
      'معامل التعرض',
  'The total force':
      'القوة الكلية',
  'The exposed area':
      'المساحة المعرضة',
  'The structure coefficient':
      'معامل المنشأ',
  'The site, table (7-1)':
      'الموقع، جدول 7-1',
  'the speed the table prints for that site; a location it does not list reads the nearest one it does, 7-4-2':
      'السرعة اللي الجدول بيطبعها للموقع ده، والموقع اللي مش في الجدول بياخد أقرب موقع موجود، بند 7-4-2',
  'The ground topography coefficient':
      'معامل تضاريس الأرض',
  'Eq. (7-4), p. 7-85: q = 0.5 x 1.25 x V^2 x C_t x C_s':
      'معادلة 7-4، صفحة 7-85',
  'The exposure coefficient at the height':
      'معامل التعرض عند الارتفاع',
  'The exposure coefficient for the internal pressure':
      'معامل التعرض للضغط الداخلي',
  'The area the wind acts on':
      'المساحة اللي الرياح بتأثر عليها',
  'the width across the wind times the height':
      'العرض المقابل للرياح في الارتفاع',
  'The total force on the building':
      'القوة الكلية على المبنى',
  'into the face':
      'لداخل الوش',
  'away from the face':
      'لبرا الوش',
  'C_e {0} · C_i {1} · {2}':
      'معامل الخارج {0} · معامل الداخل {1} · {2}',
  'The windward face':
      'الوش المواجه للرياح',
  'The leeward face':
      'الوش اللي ورا الرياح',
  'The side faces':
      'الأوجه الجانبية',
  'The roof, the bays after the first':
      'السقف، البحور اللي بعد الأول',
  'windward':
      'مواجه',
  'leeward':
      'ورا الرياح',
  'the drawing needs the height and the width across the wind':
      'الرسمة محتاجة الارتفاع والعرض المقابل للرياح',
  'H {0} m · B {1} m across the wind':
      'الارتفاع {0} م · العرض المقابل للرياح {1} م',
  'clause {0}, printed on pages 3-2 to 3-4':
      'البند {0}، مطبوع على ص.3-2 إلى 3-4',
  'LOAD COMBINATIONS':
      'تركيبات الأحمال',
  'clause {0}, printed {1}':
      'البند {0}، المطبوع {1}',
  'the chain is not computed, so there is nothing to combine':
      'السلسلة مش محسوبة، فمفيش حاجة تتجمع',
  'the largest value':
      'القيمة الأكبر',
  'the smallest value':
      'القيمة الأصغر',
  'equation {0}':
      'المعادلة {0}',
  'not produced: this project has no {0} case':
      'مش محسوبة: المشروع مفيهوش حالة {0}',
  'not produced: its condition is not met - the live load is above three quarters of the dead load':
      'مش محسوبة: شرطها مش متحقق — الحمل الحي أكتر من تلات تربع الحمل الدائم',
  'a floor on 3-10, not a combination of its own':
      'أرضية على 3-10، مش تركيبة لوحدها',
  'raised by the 3-1 floor':
      'رفعتها أرضية 3-1',
  'The building use is not entered on Seismic, so alpha is not known and the seismic equations are not listed: alpha is 0.25 residential, 0.50 general, 1.00 long-term loads, and it has no default.':
      'نوع المنشأ مش مدخل في شاشة الزلازل، فα مش معروف ومعادلات الزلزال مش معروضة: α = 0.25 سكني · 0.50 عام · 1.00 أحمال طويلة، ومفيش قيمة افتراضية.',
  'the project holds no saved design, so there is no sheet for the cover to index':
      'المشروع مش حافظ تصميم، فمفيش ورقة الفهرس يعرضها',
  'Step: open Slabs, enter the five numbers and the panel, and the report is built from them':
      'الخطوة: افتح شاشة البلاطة، دخل الخمس أرقام والبلاطة، والتقرير بيتبني منهم',
  'no plate set has been laid out for this project, and this build hands the set no pages from the composer':
      'مفيش طقم لوحات متعمول للمشروع ده، والبناء ده مابيديش المجموعة صفحات من مجمع اللوحات',
  'No step here: the wiring is missing in this build, not in the project':
      'مفيش خطوة هنا: التوصيل ناقص في البناء ده، مش في المشروع',
  'the project holds no designs for them: each screen designs from its own inputs and does not save the result':
      'المشروع مش حافظ لهم تصميمات: كل شاشة بتصمم من مدخلاتها وبتحفظش النتيجة',
  'No step here: the set has no reader for those designs in this build':
      'مفيش خطوة هنا: المجموعة مفيهاش قارئ للتصميمات دي في البناء ده',
  'the project holds no slab section yet':
      'المشروع لسه مفيهوش قطاع بلاطة',
  'the project does not hold these yet: {0}':
      'المشروع لسه مش حافظ دول: {0}',
  '{0} rows have no state in the register: nobody has opened a page for them, and they are printed as unstated rather than as read':
      '{0} صف مفيهمش حالة في السجل: محدش فتح لهم صفحة، وبيطلعوا مكتوبين «مفيش حالة» مش «مقروء»',
  // The code tables page and the reports page. A register row says how it
  // was established, and the two pages say that in the reader's language:
  // the register's own words are matched in lib/data/code_register.dart and
  // are never printed raw.
  // A report that stopped: report_action wraps whatever the build threw and
  // prints it in the failure, so these two reach the reader.
  'a drawing step has to be greater than zero, and this one is not':
      'خطوة الرسم لازم تكون أكبر من صفر، والخطوة دي مش كده',
  'the end of a drawing run is not a number':
      'نهاية خط الرسم مش رقم',
  // The columns page, when the frame was solved more than once. A section is a
  // fixed point or it is not, and the page says which.
  'Settled': 'مستقر',
  'Not settled': 'لم يستقر',
  'the frame was solved {0} time(s) and the sections stopped moving: these are '
          'a fixed point':
      'حُلّل الإطار {0} مرة وتوقفت القطاعات عن التحرك: هذه نقطة ثبات',
  'the frame was solved {0} time(s) and the sections were still moving: the '
          'last pass is not a fixed point':
      'حُلّل الإطار {0} مرة وكانت القطاعات لا تزال تتحرك: الدورة الأخيرة ليست نقطة ثبات',
  'the moment the section carries, over the moment it was designed for · '
          'utilisation {0}%':
      'العزم الذي يحمله المقطع، مقابل العزم المصمم عليه · نسبة الاستغلال {0}٪',
  // The beam card, the two flexure questions.
  'Moment capacity': 'مقاومة العزم',
  // The top face's utilisation, the sagging row's twin. Without these the row
  // reached an Arabic screen in English: the key is the row's name and the
  // note is what makes the number checkable.
  'Top face utilisation': 'استغلال الوجه العلوي',
  // The four beam rows that printed the "not translated" marker on an Arabic
  // screen: they had no note at all, in either language.
  'the sagging moment at midspan against what the bottom face carries at its '
          'own depth':
      'عزم موجب في منتصف البحر مقابل ما يحمله الوجه السفلي عند عمقه هو',
  'the hogging moment at the support against what the top face carries at its '
          'own depth, and that depth is the shorter of the two because the top '
          'bars sit on a bar':
      'عزم سالب عند الارتكاز مقابل ما يحمله الوجه العلوي عند عمقه هو، والعمق ده '
          'أقصر الاتنين لأن الحديد العلوي قاعد على سيخ تحته',
  'the shear stress against the ceiling Eq 4-27 sets: above it the concrete is '
          'what fails, and no stirrup spacing saves the section':
      'إجهاد القص مقابل السقف اللي بتحدده المعادلة ٤-٢٧: فوقه الخرسانة هي اللي '
          'بتنهار، ومفيش تباعد كانة بينقذ القطاع',
  'the steel the section holds against the most the clause allows in the same '
          'section':
      'الحديد اللي القطاع شايله مقابل أقصى اللي البند بيسمح بيه في نفس القطاع',
  'no printed top bars, so there is no ratio to print':
      'مفيش حديد علوي مطبوع، فمفيش نسبة تتطبع',
  'the hogging moment over what the printed top bars carry at d = '
          '{0} mm on the web width {1} mm - the top face over a support '
          'is in tension, so the flange does not carry it · {2} kNm over '
          '{3} kNm':
      'عزم الارتكاز مقابل ما يحمله الحديد العلوي المطبوع عند d = {0} مم على '
          'عرض القطاع {1} مم — الوجه العلوي عند الارتكاز في الشد، فالجانحة مش '
          'هي اللي شايلاه · {2} \u2066kN.m\u2069 مقابل {3} \u2066kN.m\u2069',
  'Balanced limit': 'حد التوازن',
  'the moment the section carries, over the moment it was designed for':
      'العزم الذي يحمله المقطع، مقابل العزم المصمم عليه',
  'the balanced limit of the section as detailed, over the design moment: '
          'over-reinforcement':
      'حد التوازن للمقطع كما هو مسلَّح، مقابل عزم التصميم: فرط التسليح',
  // The columns page, when the design has no rows. The engine hands a key and
  // its values; the page says it here.
  'the column design has no rows because the project has not entered {0}':
      'تصميم الأعمدة مفيهوش صفوف لأن المشروع مدخلش {0}',
  'the column design has no rows because the frame analysis did not reach '
      '{0} column(s): {1}':
      'تصميم الأعمدة مفيهوش صفوف لأن تحليل الإطار ماوصلش لـ {0} عمود: {1}',
  'the column design has no rows because the model has no columns to design':
      'تصميم الأعمدة مفيهوش صفوف لأن المجسم مافيهوش أعمدة تتصمم',
  'the column design has no rows, and the reason is not one this engine names - that is a defect, not an empty design':
      'تصميم الأعمدة مفيهوش صفوف، والسبب مش من الأسباب اللي المحرك بيسميها — ده عيب، مش تصميم فاضي',
  'THE CODE TABLES':
      'جداول الكود',
  'the registers could not be read':
      'مقدرناش نقرا السجلات',
  'The page shows nothing because the registers are not in this build.':
      'الصفحة فاضية لأن السجلات مش في البناء ده.',
  'Step: the three files have to be declared as assets in pubspec.yaml, and the paths are the repository\'s own.':
      'الخطوة: الملفات التلاتة لازم تكون متسجلة كأصول في ⁦pubspec.yaml⁩، والمسارات مسارات المستودع نفسه.',
  'reading the registers':
      'بنقرا السجلات',
  'Reading the three registers the readings were written into.':
      'بنقرا السجلات التلاتة اللي القراءات اتكتبت فيها.',
  '{0} rows across three registers: the numbered tables, the clauses the app cites, and chapter 4 clause by clause':
      '{0} صف على تلات سجلات: الجداول المرقمة، والبنود اللي التطبيق بيستشهد بيها، والباب الرابع بند بند',
  'THE TABLES':
      'الجداول',
  '{0} rows, one per numbered table of the code':
      '{0} صف، صف لكل جدول مرقم في الكود',
  'nothing here matches the filter':
      'مفيش حاجة هنا مطابقة للفلتر',
  'THE CLAUSES':
      'البنود',
  '{0} rows, one per clause the app cites':
      '{0} صف، صف لكل بند التطبيق بيستشهد بيه',
  'CHAPTER 4, CLAUSE BY CLAUSE':
      'الباب الرابع، بند بند',
  '{0} rows, one per clause of chapter 4':
      '{0} صف، صف لكل بند في الباب الرابع',
  'WHAT THIS PAGE DOES NOT SAY':
      'اللي الصفحة دي مش بتقوله',
  'It does not say a clause is compliant or that a number is right. It says which page was opened, at what resolution, and what the register recorded - and a row nobody read is printed as one.':
      'مش بتقول إن بند مطابق ولا إن رقم صح. بتقول أنهي صفحة اتفتحت، وعلى كام نقطة، والسجل سجل إيه - والصف اللي محدش قراه بيطلع مكتوب كده.',
  'SHOW':
      'إظهار',
  'the rows a page was read for, or every row':
      'الصفوف اللي اتقرالها صفحة، أو كل الصفوف',
  'every row':
      'كل الصفوف',
  'not read on the page':
      'مش مقروء من الورق',
  'Table {0}':
      'جدول {0}',
  'cl. {0}':
      'بند {0}',
  'printed {0}':
      'المطبوع {0}',
  'no page recorded':
      'الصفحة مش مسجلة',
  '{0} dpi':
      '{0} نقطة/بوصة',
  'the number was read, not the text':
      'الرقم اتقرا، النص لأ',
  'partly read':
      'مقروء جزئيا',
  'from the contents list':
      'من قائمة المحتويات',
  'two readings disagree':
      'قراءتين مختلفين',
  'transcribed, not checked on the page':
      'منقول، مش متأكد من الورق',
  'an address the print does not carry':
      'عنوان مش موجود في الطبعة',
  'the register holds no state':
      'السجل مفيهوش حالة',
  'REPORTS':
      'التقارير',
  'the document this project makes':
      'المستند اللي المشروع ده بيعمله',
  'no project is open, so there is nothing to report':
      'مفيش مشروع مفتوح، فمفيش حاجة تتقرر',
  'Step: open a project, or make one, and the document is made from its own numbers':
      'الخطوة: افتح مشروع أو اعمل واحد، والمستند بيتعمل من أرقامه هو',
  'Cover and index':
      'الغلاف والفهرس',
  'the set opens with the project, the date and a line for every member':
      'المجموعة بتفتح بالمشروع والتاريخ وسطر لكل عنصر',
  'the set refuses to print a cover over no sheets':
      'المجموعة بترفض تطبع غلاف على ورق فاضي',
  'Slab sheet':
      'ورقة البلاطة',
  'the five numbers and the panel, from the project':
      'الخمس أرقام والبلاطة، من المشروع',
  'Shop drawings':
      'لوحات التنفيذ',
  'the plate composer hands the set no pages in this build, so the set carries none':
      'مجمع اللوحات مابيديش المجموعة صفحات في البناء ده، فالمجموعة مابتحملش ولا صفحة',
  'Column, beam and footing sheets':
      'أوراق الأعمدة والكمرات والقواعد',
  'THE FILE':
      'الملف',
  'a PDF, written on the phone and handed to its share sheet':
      'PDF بيتكتب على التليفون وبيتبعت لشيت المشاركة',
  'Make the report':
      'اعمل التقرير',
  'Nothing to make until a project is open.':
      'مفيش حاجة تتعمل لحد ما يبقى فيه مشروع مفتوح.',
  'The button is off while the set would be a cover over no sheets. A file written and not shared is still on the phone: the path is printed under the button.':
      'الزرار مقفول طول ما المجموعة هتبقى غلاف على ورق فاضي. والملف اللي اتكتب ومااتشاركش لسه على التليفون: مساره مطبوع تحت الزرار.',
  'the project does not hold these yet:':
      'المشروع لسه مش حافظ دول:',
  'in the set':
      'في المجموعة',
  'not in the set':
      'مش في المجموعة',
  // The verification tab's two small words. The page under a clause is «ص.»,
  // and a row that computed no number says so in words instead of borrowing
  // the verdict for its value cell.
  'p.': 'ص.',
  'no number to compare': 'مفيش رقم نقارن بيه',
  'limit': 'الحد',
  // The water section's card: the inputs, the two checks of 4-3-2-7, and the
  // two rows that say what the code says about a tank and what it does not.
  'THE SECTION': 'المقطع',
  'A 1 m strip: b is the strip, t the wall':
      'شريط بعرض متر: b عرض الشريط، وt سمك الحائط',
  'CLASSIFICATION': 'التصنيف',
  'A section, not an elevation: the strip b x t':
      'قطاع، مش مسقط: شريط b x t',
  'Water tank': 'خزان مياه',
  'Water section': 'مقطع الخزان',
  'Strip width b (mm)': 'عرض الشريط b، مم',
  'Wall thickness t (mm)': 'سمك الحائط t، مم',
  'Moment M_w (kN.m)': 'العزم M_w \u2066(kN.m)\u2069',
  'Axial force N_w (kN)': 'القوة المحورية N_w (⁦kN⁩)',
  'Provided steel ratio (%)': 'نسبة التسليح الموجودة (٪)',
  'Tensile stress in the section': 'إجهاد الشد في المقطع',
  'Minimum steel of sections 3 and 4': 'أدنى تسليح للقسمين الثالث والرابع',
  'Exposure section of table (4-11)': 'قسم التعرض من جدول (4-11)',
  'A tank as a structure': 'الخزان كمنشأ',
  'Not in the code, office practice': 'مش في الكود، عرف تنفيذي',

  // The wall clause guide. The screen carried its own `ar ? x : y` pairs beside
  // this table - a second dictionary in a file that draws the page - so the
  // Arabic lived in two places and only one of them could be checked. These are
  // the four column names of a clause and the two chips that say where a clause
  // came from and whether the engine computes it.
  'No clause recorded for this step': 'مفيش بند مسجل على الخطوة دي',
  'Printed text': 'النص المطبوع',
  'not written down yet': 'مش مكتوب لسه',
  'Engine number': 'رقم المحرك',
  'not recorded on the clause': 'مش مسجل على البند',
  'read on the page': 'مقروء من الورق',
  'transcribed — unconfirmed': 'منقول — محتاج تأكيد',
  'recorded judgment': 'حكم مسجل',
  'in the engine': 'في المحرك',
  'partial': 'جزئي',
  'assumption': 'افتراض',
  'sheet only': 'في الشيت بس',
  // The splash screen's two lines. It read its Arabic from the Directionality
  // its parent gave it, which is a second source for a fact the dictionary
  // already owns.
  'Start': 'ابدأ',
  'Start designing': 'ابدأ التصميم',
  'Not computed: a field above is empty': 'مش محسوب: فيه خانة فوق فاضية',
  'Table (4-11) sorts elements by the exposure of their tension faces, '
      'and its third section names water tanks':
      'جدول (4-11) بيقسم العناصر حسب تعرض أوجه الشد، والقسم الثالث بيسمي خزانات المياه',
  // The tie beams: the sheet's own section inputs and the member this build
  // adds. The estimate and the design are printed side by side, and the two
  // sentences say which is which.
  // The beam line's own refusals, dotted like the rest of the engine's keys.
  'beams.no_span':
      '{0} واقف على {1} من أعمدة الشبكة، فمفيش بحر بين اتنين يتصمم. الخط موجود على الرسمة ومش شايل حاجة في الدور ده: إديه عمود تاني أو شيله من الشبكة.',
  'beams.no_panel':
      'فيه بحر على {0} مالوش بلاطة جنبه، فمفيش حصة حمل تتاخد منه. البحر ده بيتصمم على وزنه لو اديناه صفر، فالخط رافض بدل ما يخترع رقم.',
  'beams.cantilever_two_way':
      'كابولي: الحمل = ⁦wu⁩ × عرض تحميل {0} م، مش حافة بلاطة، والبلاطة اللي فوقه شغالة في اتجاهين. التوزيع اللي الخط ده شايله هو بتاع الاتجاه الواحد، فالبروز متساب في ⁦REVIEW.⁩',
  'beams.cantilever_width': 'عرض تحميل الكابولي',
  'Tie beams': 'كمرات الربط',
  'tightest zone: {0}': 'أضيق منطقة: {0}',
  'the thinnest panel against the thickness it needs: {0}': 'أقل بلاطة مقابل السماكة اللي محتاجاها: {0}',
  'no beam line has an arrangement to measure': 'مفيش خط كمرة عنده ترتيب أسياخ يتقاس',
  'no slab panel has been designed': 'مفيش بلاطة اتصممت',
  'the panel is thinner than the deflection route asks for': 'البلاطة أقل سماكة من اللي بيطلبه طريق الترخيم',
  'the engine checks the larger of the bar and 25 mm and this passes it; the sheet checks 30 mm, and which of the two governs is being read from the code': 'المحرك بيفحص الأكبر بين قطر السيخ و25 مم والرقم ده بيعديه؛ والشيت بيفحص 30 مم، وأيهم الحاكم بيتقرأ من الكود',
  'inside the slabs: the top floor is counted as a slab at the same thickness, and the model holds no separate roof': 'داخل البلاطات: الدور الأخير محسوب بلاطة بنفس السماكة، والموديل ليس فيه سطح منفصل',
  'deducted from the slab of every floor they pierce': 'بتتخصم من بلاطة كل دور بتخترقه',
  'designed from the pads: the bars, the links and the concrete are on the bill': 'مصممة من القواعد: الحديد والكانات والخرسانة على الحساب',
  'the model holds the stair cell and the engine designs a flight, but the model holds no stair geometry - the flight width, the going, the riser and the waist thickness are none of them on it - and the stair engine computes no volume and no weight of its own, so no stair reaches the bill': 'الموديل فيه خلية السلم والمحرك يصمم قلبة، لكن الموديل ليس فيه هندسة السلم - عرض القلبة والقامة والنائمة وسماكة الشاحط مفيش ولا واحد فيهم عليه - ومحرك السلم مش بيحسب حجم ولا وزن، فمفيش سلم يوصل للحصر',
  'Roof slab': 'بلاطة السطح',
  'Drops (meydat)': 'الميدات',
  'Waste': 'الهالك',
  'Laps': 'التشريك',
  'Waste, {0} %': 'الهالك {0}٪',
  '{0}, the sheet\'s row': '{0} — صف الشيت',
  '{0}, execution': '{0} — تنفيذ',
  '{0}, method difference': '{0} — فرق طريقة',

  'Ties': 'كمرات الربط',
  'The ties': 'كمرات الربط',
  'the tie is sized on its own weight: the soil above it and the seismic axial force are not in this number, so this reinforcement is the clause minimum and not an analysis':
      'الميدة محسوبة على وزنها الذاتي: التراب اللي فوقها وقوة الشد الزلزالية مش في الرقم، فالتسليح ده حد أدنى من الكود ومش ناتج تحليل',
  'Formwork, tie beams': 'شدة كمرات الربط',
  'From the sheet and the project': 'من الشيت والمشروع',
  'The tie beams are measured between footings': 'كمرات الربط بتتقاس بين القواعد',
  'No footing has reached this screen: the ties run between the pads the Footings page designs, and without them there is no clear length to measure': 'مفيش قواعد وصلت للشاشة: كمرات الربط بتمشي بين القواعد اللي صفحة القواعد بتصممها، ومن غيرها مفيش طول صافي يتقاس',
  'The design is refused': 'التصميم مرفوض',
  'the column design is refused': 'تصميم الأعمدة مرفوض',
  'the columns have no stated ends': 'الأعمدة ملهاش نهايات متسجلة',
  'no footing has been designed': 'مفيش قاعدة اتصممت',
  'the project has set no cap': 'المشروع محددش هامة',
  'no beam line has been designed': 'مفيش خط كمرة اتصمم',
  'beam lines have no designed depth': 'خطوط كمرات من غير عمق متصمم',
  'slab {0}': 'بلاطة {0}',
  'footing {0}': 'قاعدة {0}',
  'no column group has been designed': 'مفيش مجموعة أعمدة اتصممت',
  'no stair bay is marked on the plan': 'مفيش بيضة سلم متعلمة على المسقط',
  'no stair is detailed for this project': 'مفيش سلم متفوت للمشروع ده',
  'nothing measured': 'مفيش حاجة اتقاست',
  'nothing of this family has been designed': 'مفيش حاجة من العيلة دي اتصممت',
  'the bill has no beam volume to scale': 'مفيش حجم كمرات في الحصر يتقاس عليه',
  'the design produced no run': 'التصميم مطلعش أي تشغيل',
  'the foundation here is the footings on the Footings page':
      'الأساس هنا هو القواعد اللي في صفحة القواعد',
  'Beam plan': 'مسقط الكمرات',
  'What moves the concrete total · not computed: the bill has no rows to compare':
      'اللي بيحرك إجمالي الخرسانة · مش محسوب: مفيش سطور في الحصر تتحاك',
  '{0} · this build does not enter it': '{0} · البناء ده مش بيدخله',
  'No beam line to draw yet': 'مفيش خط كمرة يترسم لسه',
  'No tie here': 'مفيش كمرة ربط هنا',
  'The estimate and the design': 'التقدير والتصميم',
  'one per pair of neighbouring footings': 'واحدة بين كل قاعدتين متجاورتين',
  'Clear length': 'الطول الصافي',
  'Between': 'بين',
  'between the footing faces, not the grid': 'بين أوجه القواعد، مش خط الشبكة',
  'Sheet rate, estimate': 'معدل الشيت — تقديري',
  'the total vertical steel against 0.50 per cent of A_creq':
      'الحديد الرأسي الكلي مقابل 0.50٪ من ⁦A_creq⁩',
  'the horizontal area over both faces against the larger of 6-5-2-2-2 and 6-8-3-3-2 (a), on Ac':
      'مساحة الحديد الأفقي على الوشين مقابل الأكبر من 6-5-2-2-2 و6-8-3-3-2 (أ)، على ⁦Ac⁩',
  'enter the horizontal bars': 'أدخل أقطار الحديد الأفقي',
  'the concentrated steel at each end against 0.2 per cent inside the critical region and 0.1 per cent outside it, bar 12 mm':
      'الحديد المركز عند كل طرف مقابل 0.2٪ داخل المنطقة الحرجة و0.1٪ خارجها، قطر 12 مم',
  'enter the end bars': 'أدخل حديد الأطراف',
  'The panel asks for {0} mm2/m. The largest bar at {1} mm spacing gives {2}, short by {3}.':
      'البلاطة بتطلب {0} مم²/م. أكبر قطر على مسافة {1} مم بيدي {2}، ناقص {3}.',
  'the sheet\'s 100 kg/m3: an estimate, not a design (estimated, BOQ B30 OPEN)': 'معدل الشيت 100 كجم/م³: تقدير مش تصميم \u2066(«تقديري»، وBOQ B30 بيسيب توزيع الأقطار OPEN)\u2069',
  'Designed steel': 'الحديد المصمم',
  'The difference': 'الفرق',
  'the estimate less the design: the sheet never sized a bar here, so the gap is the rate, not an error in the member': 'التقدير ناقص التصميم: الشيت عمره ما قاس سيخ هنا، فالفرق هو المعدل، مش خطأ في العنصر',
  'The clause this member stands on': 'البند اللي العنصر ده واقف عليه',
  'Read from the printed copy': 'مقروء من النسخة المطبوعة',
  'Foundation tie beam': 'كمرة ربط القواعد',
  'ECP 203-2025 has no clause for foundation tie beams: the minimum steel is 6-7-1 item 2 (p.6-69), and the design follows the rectangular-section rules': 'الكود مالهوش بند لكمرات ربط القواعد — الحد الأدنى من 6-7-1، والتصميم بقواعد القطاع المستطيل',
  'Shear-wall coupling beams': 'الكمرات الرابطة بين حوائط القص',
  'a different member: the tie between two coupled shear walls, read on p.6-93 and p.6-94 (figure 6-44, Eq 6-66). It is not the tie between two footings': 'عنصر تاني: الكمرة الرابطة بين حائطي قص مترابطين، مقروءة على ص.6-93 و6-94 — شكل 6-44، معادلة 6-66 —. مش كمرة الربط بين قاعدتين',
  'Minimum steel': 'الحد الأدنى للحديد',
  '0.25 % of the concrete section for mild steel, 0.15 % rising to 0.18 % for ribbed steel at f_cu 30 to 40, and never fewer than five 12 mm bars per metre': '0.25٪ من مقطع الخرسانة للصلب العادي، و0.15٪ لحد 0.18٪ للصلب عالي المقاومة عند ⁦f_cu⁩ من 30 ل40، ومش أقل من خمسة أسياخ 12 مم في المتر',
  'Seismic axial force': 'القوة المحورية الزلزالية',
  'a tie beam between footings exists to carry the frame\'s lateral action into the ground, and that force needs a lateral analysis per member. This design carries the tie\'s own weight only, and says so': 'كمرة الربط بين القواعد موجودة عشان تنقل الأثر الجانبي للإطار للأرض، والقوة دي محتاجة تحليل جانبي لكل عنصر. التصميم ده شايل الوزن الذاتي بس، وبيقول كده',
  'Soil': 'التربة',
  'No project open': 'مفيش مشروع مفتوح',
  'beam {0}': 'كمرة {0}',
  'ECP 203-2025': 'الكود المصري 203-2025',
  'ECP 201-2012': 'الكود المصري 201-2012',
  'no shear entered: the wall is not designed for shear (Eq 6-65)':
      'مفيش قص مدخل: الحائط مش متصمم على قص — معادلة 6-65',
  'the demand of Eq 6-65 against the capacity it prints':
      'الطلب من معادلة 6-65 مقابل المقاومة اللي بيطبعها',
  'table {0}': 'جدول {0}',
  'item {0}': 'بند {0}',
  ', ': '، ',
  'The wall design reads these, and nothing else':
      'تصميم الحيطة بيقرا الأرقام دي وبس',
  "This stair is not detailed: {0} is not entered. Every one of those is the project's to state, so the stair waits for them rather than designing on a number this app picked.":
      'السلم ده مش متفوت: {0} مش مدخل. كل واحد من دول المشروع بيقوله، فالسلم بيستنى بدل ما يتصمم على رقم التطبيق اختاره.',
  'Founding depth': 'عمق التأسيس',
  // The soil card on the inputs screen: three values, each with its cell.
  'Every value and its cell in the sheet': 'كل قيمة وخليتها في الشيت',
  'Allowable bearing': 'قدرة تحمل التربة المسموحة',
  'the resultant is outside the kern: e/B = {0}, above 1/6': 'المحصلة بره قلب القاعدة: ⁦e/B⁩ = {0}، أكبر من 1/6',
  'the factor asks whether the footing turns over, not whether the soil at the toe can carry the pressure':
      'المعامل بيسأل هل القاعدة بتتقلب، مش هل التربة عند الطرف تشيل الضغط',
  'the toe pressure is not computed for the lifted case: cl {0} {1}': 'الضغط عند الطرف: مش محسوب لحالة الرفع، البند {0} {1}',
  'passes on the factor alone, and the resultant is outside the kern (e/B = {0}, above 1/6): the factor asks whether the footing turns over, not whether the soil at the toe can carry the pressure, and that pressure is not computed for the lifted case (6-7-2-1, p.6-69)':
      'بيعدي على المعامل لوحده، والمحصلة بره الkern \u2066(e/B = {0}، فوق 1/6)\u2069: المعامل بيسأل إذا كانت القاعدة بتتقلب ولا لأ، مش إذا كان التراب تحت الطرف يقدر يشيل الضغط، والضغط ده مش محسوب لحالة الرفع (6-7-2-1، ص.6-69)',
  'reduced area: B\' = B - 2e and L\' = L - 2e, the load carried on the contact that is left. This is an analysis method, not a clause of ECP 203-2025 - the print we hold has no rule for the lifted case (6-7-2-1, p.6-69 assumes full contact) - so the row reads REVIEW and not PASS.':
      'مساحة مخفضة: B\' = B − ⁦2e⁩ و L\' = L − ⁦2e⁩، والحمل على التلامس الباقي. دي طريقة تحليل، مش بند في ⁦ECP⁩ 203-2025 — الطبعة اللي في إيدينا مالهاش حكم للحالة المرفوعة — 6-7-2-1، ص.6-69 بتفترض تلامس كامل — — فالصف بيتقري ⁦REVIEW⁩ مش ⁦PASS.⁩',
  'Soil density': 'كثافة التربة',
  'Concrete density': 'كثافة الخرسانة',
  'the soil density': 'كثافة التربة',
  'the concrete density': 'كثافة الخرسانة',
  'the footing self weight': 'وزن القاعدة الذاتي',
  'the soil weight on the footing': 'وزن التراب فوق القاعدة',
  'Soil unit weight': 'وزن التربة فوق القاعدة',
  'Storey heights': 'المناسيب',
  'Ground slab on ground': 'البلاطة الأرضية على الأرض',
  'on ground': 'على الأرض',
  'suspended': 'معلقة',
  'Ground storey height': 'ارتفاع الدور الأرضي',
  'Typical storey height': 'ارتفاع الدور المتكرر',
  'Storey heights not entered': 'مناسيب الأدوار مش مدخلة',
  'Slab design': 'تصميم البلاطة',
  'The soil and the materials': 'التربة والمواد',
  'From the report and the project': 'من التقرير ومن المشروع',
  'Service / factored': 'الخدمة / التصميمي',
  'default': 'افتراضي',
  'No footing for these columns': 'مفيش قاعدة للأعمدة دي',
  'Sliding and overturning': 'الانزلاق والانقلاب',
  'The building model is not entered': 'بيانات المبنى مش مدخلة',
  'the governing combination': 'التركيبة الحاكمة',
  'Bearing under the loaded area': 'الارتكاز تحت مساحة التحميل',
  'every footing: {0}: {1}': 'كل قاعدة: {0}: {1}',
  'Ns is the seismic axial in kN; Uti is q max over q allow': '⁦Ns⁩ هو المحوري الزلزالي بال⁦kN⁩؛ و⁦Uti⁩ هو q ⁦max⁩ على q المسموحة',
  'both checks run as soon as the horizontal load and the overturning moment reach the model': 'الفحصين بيتحسبوا أول ما الحمل الأفقي وعزم الانقلاب يدخلوا الموديل',
  'R is the grade\'s own value only when every item here is applied.': 'قيمة R دي قيمة الرتبة نفسها، بس لما كل بند هنا يتطبق.',
  'The vertical component was not formed, so the two equilibrium checks run on 0.90D alone and their factor is higher than the clause asks for.': 'المركبة الرأسية ما اتكونتش، ففحصي الاتزان شغالين على ⁦0.90D⁩ لوحدها ومعاملهم أعلى من اللي البند بيطلبه.',
  'E_v = S_ve(T1) x W with no R - a judgement, table 8-5 p.124: the page prints the ratio and the spectrum and stops before the force. On 0.90D alone the axial was {0} kN; the vertical component makes it {1} kN.': 'E_v = S_ve\u2066(T1)\u2069 × W من غير R — حكم هندسي، جدول 8-5 ص124: الصفحة بتطبع النسبة والطيف وبتقف قبل القوة. على 0.90D لوحدها كان المحوري {0} kN، والمركبة الرأسية بتخليه {1} kN.',
  'no pile is in the model, so the bearing at the pile head is not computed: 4-2-4-1': 'مفيش خازوق في الموديل، فالارتكاز عند راس الخازوق مش محسوب: 4-2-4-1',
  'gravity': 'الجاذبية',
  '0.90 D - E_v': '0.90 D − Ev',
  'ECP 201-2012 8-8-2-4, p.151': 'كود 201-2012، 8-8-2-4، ص151',
  'Sliding and overturning at the footing are computed on the horizontal load distributed over the lateral elements by their stiffness, with the torsional amplification of 8-7-3-2-4, p.138-139.': 'الانزلاق والانقلاب عند القاعدة محسوبين على الحمل الأفقي الموزع على العناصر الجانبية بجساءتها، مع التضخيم الالتوائي 8-7-3-2-4، ص138-139.',
  'Sliding and overturning at the footing are not computed yet: they need the horizontal load, distributed over the lateral elements by their stiffness (8-7-3-2-3 item 5, p.137) with the torsional amplification of 8-7-3-2-4, p.138-139, and that load is not wired to the footing.': 'الانزلاق والانقلاب عند القاعدة مش محسوبين لسه: محتاجين الحمل الأفقي موزع على العناصر الجانبية بجساءتها (8-7-3-2-3 بند 5، ص137) مع التضخيم الالتوائي 8-7-3-2-4، ص138-139، والحمل ده مش موصل بالقاعدة.',
  'Sliding and overturning at the footing are not computed: the project has '
          'no wind run and no seismic run, so no lateral case reaches the '
          'footing and there is no horizontal load to check against. Run the '
          'wind page or the seismic page and the two rows fill themselves.':
      'الانزلاق والانقلاب عند القاعدة مش محسوبين: المشروع ملهوش تشغيل رياح ولا '
          'تشغيل زلازل، فمفيش حالة أفقية بتوصل للقاعدة ومفيش حمل أفقي يتحقق عليه. '
          'شغّل صفحة الرياح أو صفحة الزلازل والصفين يتملّوا.',
  'Sliding and overturning at the footing are not computed: the row names the '
          'input it is waiting for, and the horizontal load is the one '
          'distributed over the lateral elements by their stiffness '
          '(8-7-3-2-3 item 5, p.137) with the torsional amplification of '
          '8-7-3-2-4, p.138-139.':
      'الانزلاق والانقلاب عند القاعدة مش محسوبين: الصف بيسمّي المدخل اللي '
          'مستنيه، والحمل الأفقي هو الموزع على العناصر الجانبية بجساءتها '
          '(8-7-3-2-3 بند 5، ص137) مع التضخيم الالتوائي 8-7-3-2-4، ص138-139.',
  'The footings are not measured from the columns':
      'القواعد مش مقاسة من الأعمدة',
  'A field the design needs is empty': 'فيه حقل التصميم محتاجه فاضي',
  'Code': 'الكود',
  'q max': 'ضغط',
  'Uti': 'استغلال',
  'The column design did not run': 'تصميم الأعمدة ما اشتغلش',
  'end cases': 'حالتي النهاية',
  'no frame analysis': 'مفيش تحليل إطار',
  'the sizing loop did not settle': 'لوب المقاسات ما استقرش',
  'no base load': 'مفيش حمل قاعدة',
  'not computed: the moments are not entered, so the eccentricity this footing is sized on does not exist':
      'مش محسوب: العزوم مش مدخلة، فاللامركزية اللي القاعدة متقاسة عليها مش موجودة',
  'the column design did not run': 'تصميم الأعمدة ما اشتغلش',
  'Project dashboard': 'لوحة المشروع',
  'Open project': 'المشروع المفتوح',
  'Open a project to see its numbers': 'افتح مشروع عشان تشوف أرقامه',
  'Missing inputs': 'ناقص',
  'Screens': 'الشاشات',
  'Connected': 'موصولة',
  'connected': 'موصولة',
  'Not connected': 'مش موصولة',
  'The group lifts on one side: the eccentric moment leaves {0} pile(s) in tension and the least reaction is {1} kN. A pile in uplift is not carrying less shear, so the shear on this section has no answer here. The cap is not designed for a lifting group: change the layout, or design the piles for tension in their own module.':
      'المجموعة بتقلع من ناحية: العزم الغريب بيسيب {0} خازوق في شد وأقل رد فعل '
          '{1} كن. الخازوق اللي في شد مش بيشيل قص أقل، فالقص على المقطع ده '
          'مالوش جواب هنا. الهامة مش متصممة لمجموعة بتقلع: غير التخطيط، أو صمم '
          'الخوازيق للشد في موديول لوحده.',
  'Refused with the X row: the same lifting group.':
      'مرفوض مع صف X: نفس المجموعة اللي بتقلع.',
  'Not in this build': 'مش في النسخة دي',
  'Open or create one': 'افتح مشروع أو اعمل واحد',
  'Choose a project': 'اختر مشروع',
  'Model 3D': 'المجسم ثلاثي الأبعاد',
  'the building needs its geometry before it can be drawn':
      'المبنى محتاج هندسته قبل ما يترسم',
  'The old application': 'التطبيق القديم',
  'ported': 'منقولة',
  'Ported, not connected': 'منقولة، مش موصولة',
  'Not in this app': 'مش في التطبيق',
  'stated by hand (Inputs!C106)': 'مدخل يدوي — خانة ⁦C106⁩ —',
  'Beam line': 'خط كمرة',
  'The columns': 'الأعمدة',
  'floors': 'أدوار',
  'Effective length factor ke': 'معامل الطول الفعال ⁦ke⁩',
  'from the end-case tables': 'من جداول حالات الطرفين',
  'No design for these columns': 'مفيش تصميم للأعمدة دي',
  'the frame analysis did not reach them': 'تحليل الإطار ماوصلهمش',
  'the project has no grid yet': 'المشروع لسه ملهوش شبكة',
  'what a square metre of floor carries': 'اللي متر مربع الأرضية بيشيله',
  'from the model': 'من الموديل',
  'Other dead load': 'حمل ميت إضافي',
  'Live load, floors': 'الحمل الحي للأدوار',
  'THE CHAIN': 'السلسلة',
  'every step, in the cell the sheet stores it in': 'كل خطوة، في الخانة اللي الشيت بيخزنها فيها',
  'nothing is computed until these are entered': 'مفيش حساب قبل ما دول يتدخلوا',
  'Self weight of the slab': 'الوزن الذاتي للبلاطة',
  'Superimposed dead': 'الحمل الميت الإضافي',
  'Dead load, floor': 'الحمل الميت للأرضية',
  'Dead load, roof': 'الحمل الميت للسطح',
  'Ultimate, floor': 'الحمل التصميمي للأرضية',
  'Ultimate, roof': 'الحمل التصميمي للسطح',
  'Ultimate, governing': 'الحمل التصميمي الحاكم',
  'Service': 'حمل الخدمة',
  'Service to ultimate ratio': 'نسبة حمل الخدمة للتصميمي',
  'capped at {0}: the raw ratio was {1}': 'مقصوص عند {0}: النسبة الخام كانت {1}',
  'computed from this project\'s two totals': 'محسوبة من إجماليي المشروع ده',
  'The factors are the code\'s, not the project\'s: 1.4 on the dead load and 1.6 on the live one, and they are not editable here.': 'المعاملات بتاعة الكود مش المشروع: 1.4 على الحمل الميت و1.6 على الحي، ومش قابلة للتعديل هنا.',
  'Open a project to see its columns': 'افتح مشروع عشان تشوف أعمدته',
  'Column group': 'مجموعة أعمدة',
  'Panel': 'الباكية',
  'span': 'بحر',
  'below the slab': 'تحت البلاطة',
  'taken out of every floor': 'متشالة من كل دور',
  'Blinding under': 'نظافة تحت',
  'lean concrete': 'خرسانة عادية',
  'The effective length factor stated for the columns is not a positive number, so no H0 is taken from it and no column is designed.':
      'معامل الطول الفعال المكتوب للأعمدة مش رقم موجب، فمفيش ⁦H0⁩ بيتأخد منه ومفيش عمود بيتصمم.',
  'ke = {0} is stated by hand. The lowest cell of {1} is {2}: the value is below the table for this building, so the column is designed on the stated factor and the basis of that number is to be reviewed. That number usually comes from a frame analysis: the table is a simplification and the analysis is the sharper one, so the stated factor has to arrive with the analysis that produced it.':
      'ke = {0} مدخل يدوي. أقل خلية في {1} هي {2}: القيمة أقل من الجدول للمبنى ده، فالعمود بيتصمم على المعامل المدخل وأساس الرقم ده محتاج مراجعة. الرقم ده بييجي عادة من تحليل إطار: الجدول تبسيط والتحليل أدق، فالمعامل المدخل لازم يكون معاه التحليل اللي طلعه.',
  'REVIEW: did not settle in {0} passes - the section was still growing when the loop stopped, so the load on it is short by its own last increment of self weight and this row is not a design':
      'مراجعة: ما استقرش في {0} دورة — القطاع كان لسه بيكبر لما اللوب وقف، فالحمل عليه ناقص بآخر زيادة من وزنه الذاتي، والصف ده مش تصميم',
  'REVIEW: the section did not meet its own demand in the passes it took ({0} mm short)':
      'مراجعة: القطاع ما غطاش الحمل المطلوب منه في عدد الدورات اللي أخدها ({0} مم ناقصة)',
  'The sheet holds these five': 'الشيت بيحتفظ بالخمسة دول',
  'Results': 'النتائج',
  'A field still holds the app\'s default value':
      'خانة لسه فيها القيمة الافتراضية بتاعة التطبيق',
  'drawn on the app\'s default values: this is not a design':
      'مرسوم على قيم افتراضية — مش تصميم',
  // The labels the combined footing's refusal card prints: the engine names
  // the number, the card prints the name through `tr`. Without these four the
  // Arabic card carried one English line between two Arabic ones.
  'the allowable bearing pressure from the soil report':
      'قدرة التحمل المسموحة من تقرير التربة',
  'the dead load on the first column': 'الحمل الميت على العمود الأول',
  'the dead load on the second column': 'الحمل الميت على العمود التاني',
  'the soil modulus E_soil': 'معامل مرونة التربة \u2066E_soil\u2069',
  'Not computed': 'مش محسوب',
  'Each row with its own cell': 'كل صف بخانته',
  'Concrete fcu': 'الخرسانة ⁦fcu⁩',
  'Steel fy': 'الحديد ⁦fy⁩',
  'Main bar db': 'قطر السيخ ⁦db⁩',
  'Thickness t': 'السماكة t',
  'One height per storey, and the cell each comes from': 'ارتفاع لكل دور، والخانة اللي جاي منها',
  'Not entered': 'ناقص',
  'the cells of this table are not loaded: the register holds its address and its evidence, not its rows': 'خلايا الجدول ده مش محمّلة: السجل شايل عنوانه وأدلته، مش صفوفه',
  'cl {0}': 'بند {0}',
  'The stair is detailed': 'السلم متعمول تفصيله',
  'read {0}': 'قراءة {0}',
  'read': 'مقروء من الورق',
  'The footing design does not run until all three are entered': 'تصميم القواعد لا يتم حتى تدخل القيم الثلاث',
  'The footing design does not run until all three are known: entered, or derived from the boreholes': 'تصميم القواعد لا يتم حتى تكون القيم الثلاث معلومة: مدخلة، أو مشتقة من الجسات',
  'Cell in the sheet: {0}': 'الخلية في الشيت: {0}',
  'Save': 'حفظ',
  'Not a number': 'مش رقم',
  // The two inputs an element adds for a check that cannot run without them,
  // and the words a field uses to say what is wrong with what was typed.
  'Service load on the cap': 'حمل الخدمة على الهامة',
  'REQUIRED / AVAILABLE': 'المطلوب / المتاح',
  'Bearing width of the support': 'عرض ركيزة الارتكاز',
  'No {0}: the check that needs it is not computed.': 'مفيش {0}: الفحص اللي محتاجه مش محسوب.',
  '{0} is not a number.': '{0} مش رقم.',
  'The value {0} of {1} is outside the range {2} to {3} {4}.': 'القيمة {0} من {1} خارج المدى من {2} ل{3} {4}.',
  'The project has not entered what this design needs: {0}':
      'المشروع مامدخلش اللي التصميم ده محتاجه: \u2068{0}\u2069',
  'Not enough capacity at the spacing the clause allows: needed {0}, the spacing gives {1}, short {2}':
      'السعة مش كفاية على المسافة اللي البند بيسمح بها: المطلوب \u2068{0}\u2069، والمسافة بتوفر \u2068{1}\u2069، والنقص \u2068{2}\u2069',
  'The sizing loop did not settle in {0} passes of {1}: the section was still growing, so the load on it is short by its own last increment':
      'حلقة التحجيم ماستقرتش في \u2068{0}\u2069 باش من \u2068{1}\u2069: القطاع كان لسه بيكبر، فالحمل عليه ناقص بآخر زيادة وزن ذاتي',
  'The value {0} is outside the range this design works in, up to {1}':
      'القيمة \u2068{0}\u2069 خارج المدى اللي التصميم بيشتغل فيه، لحد \u2068{1}\u2069',
  'There is nothing to design this member from: {0}':
      'مفيش حاجة يتصمم منها العنصر ده: \u2068{0}\u2069',
  'The design is refused: {0}': 'التصميم مرفوض: \u2068{0}\u2069',
  'Workspace': 'مساحة العمل',
  'Output': 'المخرجات',
  'Grid & layout': 'الشبكة والمسقط',
  'Quantities (BOQ)': 'حصر الكميات',
  'Concrete mix': 'الخلطة الخرسانية',
  'Code tables': 'جداول الكود',
  'Details': 'تفاصيل',
  'Hide details': 'اخفي التفاصيل',
  'No space left on the phone. Free some space, then save again.':
      'مفيش مساحة على الموبايل. فضي شوية مساحة وجرب تحفظ تاني.',
  'The app is not allowed to write to that folder.': 'التطبيق مش مسموح له يكتب في المجلد ده.',
  'The folder is not there any more.': 'المجلد مش موجود خلاص.',
  'The save did not complete.': 'الحفظ مكملش.',
  'A project needs a name, so nothing was saved.':
      'المشروع محتاج اسم، فمفيش حاجة اتحفظت',
  'There is no place on the device the app can write to, so the work will not be kept.':
      'مفيش مكان على الجهاز التطبيق يقدر يكتب فيه، فالشغل مش هيتحفظ',
  'The project cannot be read, and the work in it is not safe to build on.':
      'مش قادر اقرا المشروع، والشغل اللي فيه مش مضمون',
  'The project cannot be deleted.': 'مش قادر امسح المشروع',
  // The projects screen: the one place a project is made, opened, renamed or
  // deleted.
  'Create': 'إنشاء',
  'Rename': 'غير الاسم',
  'Cancel': 'إلغاء',
  'Dismiss': 'اقفل',
  'Rename project': 'غير اسم المشروع',
  'Last saved {0}': 'آخر حفظ {0}',
  'Reading the projects from the files': 'بيقرا المشاريع من الملفات',
  'A project is created here and nowhere else.': 'المشروع بيتعمل من هنا وبس.',
  'No building yet: the project holds no geometry': 'لسه مفيش مبنى: المشروع مفيهوش هندسة',
  'Floors {0} · width {1} m · depth {2} m': 'أدوار {0} · العرض {1} م · العمق {2} م',
  'Delete {0}? Its file is removed from the phone.': 'تمسح {0}؟ الملف هيتشال من الموبايل.',
  // The project store: a save's own words, and the name a project gets before
  // he names it.
  'Saved': 'اتحفظ',
  'Could not {0}. Path: {1}. Reason: {2}': 'مقدرتش أكمل: {0}. المسار: {1}. السبب: {2}',
  'NOT CALCULATED  {0}, so table 4-10 does not exempt this member and cl. 4-3-1-3-1 requires the calculation: total deflection under all loads not more than L/250 (Eq [4-74]), L/450 for a cantilever (Eq [4-75]), the sustained part times alpha = xi/(1 + 50 mu-prime) (Eq [4-73], xi = 2.00 at five years). {1}, and it is not assumed: enter it in "Sustained share of the live load" on the stair and the row calculates.':
      'مش محسوب — {0}، فجدول 4-10 مش بيعفي العنصر ده والبند 4-3-1-3-1 بيطلب الحساب: الترخيم الكلي تحت كل الأحمال ما يزيدش عن \u2066L/250\u2069 (المعادلة \u2066[4-74]\u2069)، و\u2066L/450\u2069 للكابولي (المعادلة \u2066[4-75]\u2069)، والجزء المستمر مضروب في \u2066alpha = xi/(1 + 50 mu-prime)\u2069 (المعادلة \u2066[4-73]\u2069، \u2066xi = 2.00\u2069 عند خمس سنين). {1}، ومش مفترضة: اكتبها في «نسبة الحمل الحي المستمر» على السلم والسطر يحسب.',
  'Common practice, not a clause: residential stairs usually 25 to 30 per cent, commercial 30 to 40. The number is yours to set.': 'ممارسة شائعة مش بند: السلم السكني عادة 25 ل30 في المية، والإداري 30 ل40. والرقم اختيارك.',
  'Crack width: exposure section of table 4-11 (p.4-68). Section 1 allows 0.30 mm, 2 allows 0.20, 3 allows 0.15 and 4 allows 0.10 mm. This is a different classification from the cover class of tables 2-1 to 2-3: the cover class sets the cover, this one sets the crack limit. Until one is chosen the crack check says so instead of assuming a section.': 'عرض الشرخ: قطاع التعرض من جدول 4-11 (ص.4-68). القطاع 1 يسمح \u20680.30 mm\u2069، و2 يسمح \u20680.20\u2069، و3 يسمح \u20680.15\u2069، و4 يسمح \u20680.10 mm\u2069. وده تصنيف مختلف عن فئة الغطاء في جدول 2-1 ل2-3: فئة الغطاء بتحدد الغطاء، وده بيحدد حد الشرخ. ولحد ما يتختار قطاع، فحص الشرخ بيقول كده بدل ما يفترض قطاع.',
  'The tag on each check says what stands behind the number: CODE-VERIFIED means the rule was read at its printed page, and ARITHMETIC ONLY means the arithmetic is right while the basis is measured on the slab clauses, because this edition has no stair clause to measure it on.': 'علامة كل فحص بتقول السند اللي ورا الرقم: ⁦CODE-VERIFIED⁩ يعني القاعدة اتقرت من صفحتها المطبوعة، و⁦ARITHMETIC⁩ ⁦ONLY⁩ يعني الحساب صح والسند متقاس على بنود البلاطة، لأن الطبعة اللي عندنا مفيهاش بند سلم يتقاس عليه.',
  'span/h = {0} against {1} ({2} from table 4-10{3})': 'span/h = \u2068{0}\u2069 مقابل \u2068{1}\u2069 (\u2068{2}\u2069 من جدول 4-10{3})',
  // The margin beside the two numbers of a row that is close to its limit:
  // the reader signs on 100.6 kN spare, not on 0.966.
  'spare {0} {1}': 'فاضل \u2066{0} {1}\u2069',
  'over by {0} {1}': 'زيادة \u2066{0} {1}\u2069',
  // The one verdict for a column section, above its rows: the worst row it
  // carries, not a count of green ones. 'The section' is already the map's key
  // for a member's cross-section, so this key says which section it means.
  'The section as a whole': 'القطاع ككل',
  'every row of the section passes': 'كل صفوف القطاع عداية',
  'the section is {0}: {1} rows are not a pass':
      'القطاع \u2066{0}\u2069: فيه \u2066{1}\u2069 صف مش عداي',
  // The clear spacing between a column's bars, cl 7-3-3-1 on p.7-6. The
  // aggregate limb is named and not applied, and the sentence says so: a note
  // that quietly dropped half a clause reads as if the clause had one limb.
  'The bars sit {0} mm apart clear, round a perimeter of {1} mm with {2} bars, against the {3} mm the clause asks for at least. The aggregate limb of the same clause (one and a half times the nominal size) is not applied: the column carries no aggregate size.{4}':
      'المسافة الصافية بين الأسياخ \u2066{0}\u2069 مم، على محيط \u2066{1}\u2069 مم بعدد \u2066{2}\u2069 سيخ، مقابل \u2066{3}\u2069 مم اللي البند بيطلبها كحد أدنى. حد الركام في نفس البند — مرة ونصف المقاس الاسمي — مش مطبق: العمود مش شايل مقاس ركام.{4}',

  // Sentences the engine printed and the dictionary did not have. Found by
  // `test/l10n/note_keys_translated_test.dart`, which reads the code's key
  // fields and compares them with this map: 27 of them printed English on
  // the Arabic page until they were added here.
  'Column spacing against 1.75/beta': 'تباعد الأعمدة مقابل ⁦1.75/β⁩',
  'Concrete shear capacity in a deep beam': 'مقاومة القص للخرسانة في كمرة عميقة',
  'Eq 6-33a to 6-34b on p.6-44 need alpha at both ends - Eq 6-35, the joint stiffness - and nobody stated it. The tables print no cell for this pair of ends, so the column has no H0 until alpha is entered: a default alpha is a column designed on a joint nobody measured.': 'المعادلات ⁦6-33a⁩ إلى ⁦6-34b⁩ في ص.⁦6-44⁩ محتاجة α عند الطرفين — المعادلة ⁦6-35⁩، جساءة الوصلة — ومحدش كتبها. الجداول مش مطبوع فيها خلية للطرفين دول، فالعمود مالوش ⁦H0⁩ لحد ما α تتكتب: α افتراضية معناها عمود متصمم على وصلة محدش قاسها.',
  'Horizontal closed stirrups A_h': 'كانات أفقية مقفولة ⁦A_h⁩',
  'Horizontal web steel A_h/s_h': 'حديد الشبكة الأفقي ⁦A_h/s_h⁩',
  'Main steel A_s': 'الحديد الرئيسي ⁦A_s⁩',
  'Maximum soil pressure': 'أقصى ضغط تربة',
  'Plain-concrete layer': 'طبقة خرسانة عادية',
  'Relative stiffness K_r': 'الجساءة النسبية ⁦K_r⁩',
  'Shear stress against the raised ceiling': 'إجهاد القص مقابل السقف المرفوع',
  'Shear the steel has to carry': 'القص اللي الحديد بيشيله',
  'Side steel': 'حديد جانبي',
  'Steel ratio mu': 'نسبة التسليح ⁦μ⁩',
  'Stirrup legs per bar in the layer': 'رجل الكانة لكل سيخ في الطبقة',
  'Strut capacity': 'مقاومة الدعامة',
  'The beam is deep': 'الكمرة عميقة',
  'The element is a corbel': 'العنصر كوربل',
  'The footing is treated as': 'القاعدة بتتعامل ك',
  'The grade the minimum web steel is taken for': 'الرتبة اللي الحد الأدنى لحديد الشبكة محسوب عليها',
  'The pad bears on its whole area': 'القاعدة بتستند على مساحتها كلها',
  // What passes on the same load, on a row that failed: the design's own
  // section, so the reader is told the answer and not only the verdict.
  'The section the engine designs on this load is {0} by {1} mm':
      'المقطع اللي المحرك بيصممه على الحمل ده \u2066{0}×{1}\u2069 مم',
  'Torsion': 'الالتواء',
  'Vertical load against the horizontal': 'الحمل الرأسي مقابل الأفقي',
  'Vertical web steel A_v/s_v': 'حديد الشبكة الرأسي ⁦A_v/s_v⁩',
  'beams.frame_not_converged': 'إطار الكمرات مش مستقر',
  'sliding and overturning': 'الزحف والانقلاب',
  'The section or the concrete grade is not there to calculate on': 'القطاع أو رتبة الخرسانة مش موجودين للحساب',
  'The sustained share entered is {0}%, which is not a share between 0% and 100%': 'النسبة المكتوبة \u2068{0}\u2069٪ مش نسبة بين 0٪ و100٪',
  'The sustained share of the live load is not stated for this stair': 'نسبة الحمل الحي المستمر مش مذكورة للسلم ده',
  'Sustained share of the live load': 'نسبة الحمل الحي المستمر',
  'CHECKS FAIL': 'فيه فحص فاشل',
  // Panelled beams: the panel load built from geometry, the slab, and the
  // method the live load picks.
  'THE PANEL LOAD': 'حمل الباكية',
  'THE SLAB': 'البلاطة',
  'W_av, built from the panel': '⁦W_av⁩ من هندسة الباكية',
  'Slab thickness': 'سمك البلاطة',
  "Slab's own load ws": 'حمل البلاطة ⁦ws⁩',
  'd, short direction': 'العمق الفعال d في القصير',
  'd, long direction': 'العمق الفعال d في الطويل',
  "Slab's main steel": 'الحديد الرئيسي للبلاطة',
  'Panel area': 'مساحة الباكية',
  'Covering kN/m²': 'التشطيبات kN/m²',
  'Live load kN/m²': 'الحمل الحي kN/m²',
  'Grid length m': 'طول كمرات الشبكة m',
  'Which method, and why': 'أنهي طريقة وليه',
  'Reset the view': 'رجع المنظر',
  // The key's beam line, in two parts: the word, and the sentence under it.
  'you drew it · the Beams screen designs it':
      'إنت رسمتها · شاشة الكمرات هي اللي بتصممها',
  // Two strings the plan screen asked for and the dictionary did not have, so
  // they printed in English on an Arabic screen.
  'the project could not be created: the drawing is still only here':
      'المشروع ما اتعملش: الرسمة لسه هنا بس',
  'More': 'المزيد',
  'Designing the column groups...': 'بنجهز مجموعات الأعمدة...',
  'Qup from the chain': '\u2068Qup\u2069 من السلسلة',
  'Qup is below the chain': '\u2068Qup\u2069 أقل من السلسلة',
  'Bar lengths carry the anchorage of cl. 4-2-5-3-a (p.4-54): Ld + 0.30 d at each end that terminates, with Ld from eqs [4-66] and [4-67] (p.4-50, p.4-51) and the As(required)/As(provided) reduction of p.4-51 item z. No lap is added: this beam is carried in one length, and a lap in a member in axial tension is not offered at all, because p.4-58 item e forbids it.': 'أطوال الأسياخ بتحمل تماسك البند 4-2-5-3-أ (ص.4-54): ⁦Ld⁩ + 0٫⁦30d⁩ عند كل طرف بيتوقف، و⁦Ld⁩ من المعادلتين [4-66] و[4-67] (ص.4-50، ص.4-51) مع تخفيض نسبة ⁦As⁩ المطلوبة إلى ⁦As⁩ المقدمة في ص.4-51 بند ز. مفيش تراكب مضاف: الكمرة دي متحملة في طول واحد، والتراكب في عنصر معرض لشد محوري مش مطروح خالص، لأن ص.4-58 بند ه بيمنعه.',
  'Table (8-2-b) p.119 prints more than one zone for this governorate, and the choice inside it is the site\'s. The calculation here is on the a_g typed from the map (figure 8-1 p.118).': 'الجدول \u2066⁦(8-2-b)⁩\u2069 ص.119 بيطبع أكتر من منطقة للمحافظة دي، والاختيار جواها للموقع نفسه. والحساب هنا على a_g المكتوبة من الخريطة — شكل 8-1 ص.118 —.',
  'The a_g typed in governs, and table (8-2-a) p.116 prints a different value for this governorate. Both are shown because the difference is the engineer\'s decision: the typed number is the site reading, the table is the governorate value.': 'a_g المكتوبة هي اللي بتحكم، والجدول \u2066⁦(8-2-a)⁩\u2069 ص.116 بيطبع قيمة تانية للمحافظة دي. والاتنين معروضين لأن الفرق قرار المهندس: الرقم المكتوب قراءة الموقع، والجدول قيمة المحافظة.',
  'The a_g typed matches table (8-2-a) p.116 for this governorate.':
      'a_g المكتوبة مطابقة لجدول \u2066⁦(8-2-a)⁩\u2069 ص.116 للمحافظة دي.',
  'table (7-1) p.7-86 prints no row for {0}, so the app has no speed for it: set the speed yourself by picking the printed site it is nearest to (clause 7-4-2), and the row will say it was your reading': 'جدول (7-1) ص.7-86 مافيهوش سطر ل{0}، فالتطبيق ماعندوش سرعة ليها: حدد السرعة بنفسك باختيار الموقع المطبوع اللي المكان أقرب له — بند 7-4-2 —، والسطر هيقول إنها قراءتك',
  'The design temperature range, concrete': 'مدى حرارة التصميم للخرسانة',
  'A range you enter instead': 'مدى تكتبه بدله',
  'The page prints one range for the whole country and carries no map and no governorate, so this number is the same in every place: the governorate does not move it. Steel and composite structures take ±{0} K on the same item, and a concrete column ±{1} K between opposite faces.': 'الصفحة بتطبع مدى واحد للبلد كله ومفيهاش خريطة ولا محافظة، فالرقم ده واحد في كل مكان: المحافظة مابتحركهوش. المنشآت المعدنية والمركبة بتاخد ±{0} K في نفس البند، والعمود الخرساني ±{1} K بين الوشين المتقابلين.',
  'clause 5-10 p.53 prints ±{0} K for concrete. The number you typed stands in its place on every page that reads this project.': 'بند 5-10 ص.53 بيطبع ±{0} K للخرسانة. الرقم اللي كتبته هو اللي بيتقرا في كل شاشة بتقرا المشروع.',
  'C_t, the topography coefficient': '⁦C_t⁩، معامل الطبوغرافيا',
  'Exposure, table (7-3) p.7-88': 'التعرض، جدول (7-3) ص.7-88',
  'Governorate': 'المحافظة',
  'NOT ENTERED YET': 'لسه مدخلتش',
  'Pick a governorate and the tables answer': 'اختار محافظة والجداول تجاوب',
  'Pick the printed site the site is nearest to':
      'اختار الموقع المطبوع اللي المكان أقرب له',
  'READ FROM THE TABLES': 'مقروء من الجداول',
  'THE PLACE': 'الموقع',
  'Tables (7-2) and (7-3) key the topography and the exposure by the ground around the site, not by the governorate: one governorate holds a city centre and open desert both. So they are chosen here, beside the place, and the screen does not read them from its name.': 'جدول (7-2) وجدول (7-3) بيحددوا الطبوغرافيا والتعرض باللي حوالين الموقع، مش باسم المحافظة: المحافظة الواحدة فيها وسط مدينة وصحرا مفتوحة. عشان كده بيتختاروا هنا جنب المنطقة، والشاشة مابتقراهمش من اسمها.',
  'The basic wind speed': 'سرعة الرياح الأساسية',
  'The copies this app has read print no design temperature range against a governorate, so the screen does not fill one: a number filled here would be a number no page says. What is entered is used as the design range, and the row says it is entered.': 'النسخ اللي التطبيق قراها ماطبعتش مدى حرارة تصميم مقابل محافظة، فالشاشة مابتعبيش رقم: أي رقم يتحط هنا يبقى رقم مفيش صفحة بتقوله. اللي تكتبه هو اللي بيدخل كمدى تصميم، والسطر بيقول إنه مكتوب.',
  'The design temperature range': 'مدى حرارة التصميم',
  'The governorates, table (8-2-b) p.119': 'المحافظات، جدول \u2066⁦(8-2-b)⁩\u2069 ص.119',
  'The height k is read at': 'الارتفاع اللي k بيتقرا عنده',
  'The place': 'الموقع',
  'The seismic zone': 'المنطقة الزلزالية',
  'The table names no row for this governorate, so the app prints no zone. Figure (8-1) p.118 is the map that covers a place the table misses, and it is not digitised here.': 'الجدول ماطبعش سطر للمحافظة دي، فالتطبيق مابيطبعش منطقة. شكل (8-1) ص.118 هو الخريطة اللي بتغطي مكان الجدول سايبه، ومش مرقمة هنا.',
  'Topography, table (7-2) p.7-87': 'الطبوغرافيا، جدول (7-2) ص.7-87',
  'V you enter instead': 'V اللي تكتبه بدله',
  'What the design uses': 'اللي التصميم بيمشي عليه',
  'Which row of {0}': 'أنهي سطر في {0}',
  'Which site in {0}': 'أنهي موقع في {0}',
  'a_g you enter instead': '⁦a_g⁩ اللي تكتبه بدله',
  'a_g, the design ground acceleration': '⁦a_g⁩، عجلة الأرض التصميمية',
  'clause 7-4-2: a location the table does not list takes the value of the nearest site it does list. Which site is nearest is a fact about the map, and this app does not carry one, so it does not choose for you: pick the printed site the site is nearest to, and the row will say it was your reading.': 'بند 7-4-2: المكان اللي الجدول ماذكرهوش بياخد قيمة أقرب موقع مذكور. وأقرب موقع ده حقيقة في الخريطة، والتطبيق مامعاهوش خريطة، فمابيختارش عنك: اختار الموقع المطبوع اللي المكان أقرب له، والسطر هيقول إنه قراءتك.',
  'k, the exposure coefficient': 'k، معامل التعرض',
  'manual, not from the code': 'مكتوب بإيدك، مش من الكود',
  'no row for {0}': 'مفيش سطر ل{0}',
  'no row in table (7-1)': 'مفيش سطر في جدول (7-1)',
  'outside the table': 'برا الجدول',
  'pick a governorate first': 'اختار محافظة الأول',
  'table (7-1) prints {0} m/s for {1}. The number you typed stands in its place on every page that reads this project, and this line is on the report so the difference is not silent.': 'جدول (7-1) بيطبع {0} م/ث ل{1}. الرقم اللي كتبته هو اللي بيتقرا في كل شاشة بتقرا المشروع، والسطر ده في التقرير عشان الفرق مايبقاش ساكت.',
  'table (7-3) stops at {0} m': 'جدول (7-3) بيقف عند {0} م',
  'table (8-2-a) prints {0} g for zone {1}. The number you typed stands in its place on every page that reads this project.': 'جدول \u2066⁦(8-2-a)⁩\u2069 بيطبع {0} g للمنطقة {1}. الرقم اللي كتبته هو اللي بيتقرا في كل شاشة بتقرا المشروع.',
  'table (8-2-b) p.119 prints the governorates':
      'جدول \u2066⁦(8-2-b)⁩\u2069 ص.119 بيطبع المحافظات',
  'table (8-2-b) prints {0} rows for this governorate, so the zone depends on the site inside it': 'جدول \u2066⁦(8-2-b)⁩\u2069 بيطبع {0} سطور للمحافظة دي، فالمنطقة بتتوقف على الموقع جواها',
  'the table prints {0} for this row and leaves the choice inside the governorate to the site; the governing one - the higher - is taken, which is what clause 8-4-1-4 asks for': 'الجدول بيطبع {0} للسطر ده وبيسيب الاختيار جوه المحافظة للموقع؛ وبيتاخد الحاكم — الأعلى — وده اللي بند 8-4-1-4 بيطلبه',
  'this governorate holds {0} printed rows, so the table does not say which one is the site':
      'المحافظة دي فيها {0} سطر مطبوع، فالجدول مابيقولش أنهي واحد الموقع',
  'It does not compute a wind pressure. The wind page reads the site from this record and does the chapter-7 arithmetic on its own page.': 'مابيحسبش ضغط رياح. شاشة الرياح بتقرا الموقع من السجل ده وتعمل حساب الباب السابع في صفحتها.',
  'It does not design for the earthquake. The seismic page reads the place from this record and designs; the zone and a_g here are the table rows it starts from.': 'مابيصممش للزلزال. شاشة الزلازل بتقرا المنطقة من السجل ده وتصمم؛ والمنطقة و⁦a_g⁩ هنا هما سطور الجدول اللي بتبدأ منها.',
  'It does not interpolate a governorate the tables do not print, and it does not read the seismic map (figure 8-1) that covers them.': 'مابيعملش استيفاء لمحافظة الجداول ماطبعتهاش، ومابيقراش خريطة الزلازل — شكل 8-1 — اللي بتغطيها.',
  'Table (8-2-b) p.119 prints more than one zone for this governorate, and the engine takes the governing (higher) of the named zones, which is what clause 8-4-1-4 p.117 asks: design on the maximum design ground acceleration. If the site is in the lower zone, type its a_g from the map and it governs.': 'الجدول (8-2-ب) ص.119 بيطبع أكتر من منطقة للمحافظة دي، والمحرك بياخد الحاكم — الأعلى — من المناطق المذكورة، وده اللي بيطلبه البند 8-4-1-4 ص.117 — التصميم على القيمة القصوى للعجلة الأرضية التصميمية —. ولو الموقع في المنطقة الأقل، اكتب ⁦a_g⁩ بتاعته من الخريطة وهي اللي تحكم.',
  'NOT READ YET': 'لسه ما اتقريتش',
  'NAMED, WITH ITS PAGE': 'بالاسم وبصفحته',
  'CHECKS AND TESTS': 'الاختبارات والتحقق',
  'VERIFICATION': 'التحقق',
  'WHAT THE ENGINE CHECKED': 'اللي المحرك فحصه',
  'SITE TESTS': 'اختبارات الموقع',
  'OPEN, TAP TO CLOSE': 'مفتوح، اضغط للقفل',
  '{0} TESTS, TAP TO OPEN': '{0} اختبار، اضغط للفتح',
  'WHAT THE CODE REQUIRES': 'اللي الكود بيطلبه',
  'VALUE': 'القيمة',
  'LIMIT': 'الحد',
  'Joint {0}: {1} kN in tension': 'العقدة {0}: {1} ⁦kN⁩ شد',
  'Support {0}: {1} kNm': 'الركيزة {0}: {1} ⁦kNm⁩',
  'Restore the symmetric beam': 'رجع الكمرة المتماثلة',
  '{0} tools. Every other screen in the app keeps the way in it already had from the home page.': '{0} أدوات. وأي شاشة تانية في التطبيق سايبالها طريقها اللي كان ليها من الرئيسية.',
  'direct stiffness': 'الصلابة المباشرة',
  'Joints and members, loads on both, N, Q, M and a member line':
      'عقد وأعضاء وأحمال على الاتنين، وN وQ وM وخط تأثير لعضو',
  'Frame': 'إطار',
  'Direct stiffness on the plane frame: the reactions and N, Q and M are arithmetic, checked against closed solutions and equilibrium in the automated test. No clause of the code decides them.': 'حل الإطار بالصلابة المباشرة: ردود الأفعال وN وQ وM حسابية، متحققة مقابل حلول مغلقة والتوازن في التست الآلي. ولا بند من الكود بيحددها.',
  'Simple beam - {0} m, {1} supports': 'كمرة بسيطة — {0} م، {1} ركيزة',
  'Continuous beam - {0} spans x {1} m, {2} supports':
      'كمرة مستمرة — {0} بحور × {1} م، {2} ركيزة',
  'Frame - draw joints and members': 'إطار — ارسم عقد وأعضاء',
  '{0} joints · {1} members': '{0} عقدة · {1} عضو',
  'Tap the empty space to add a joint, tap a joint and then another to make a member, drag a joint to move it, tap a member to select it.': 'دوس في الفراغ تضيف عقدة، دوس على عقدة وبعدين على عقدة تانية تعمل عضو، اسحب عقدة تحركها، دوس على عضو تختاره.',
  'Frame example': 'مثال إطار',
  'Delete the member': 'امسح العضو',
  'Delete the joint': 'امسح العقدة',
  'The frame is not stable.': 'الإطار مش مستقر.',
  'Equilibrium of the frame: {0} kN': 'اتزان الإطار: {0} ⁦kN⁩',
  'Joint {0}': 'العقدة {0}',
  'no support': 'بدون ركيزة',
  'Load {0} kN': 'حمل {0} ⁦kN⁩',
  'Member {0}-{1}': 'العضو {0}-{1}',
  'Member length': 'طول العضو',
  'Angle': 'الزاوية',
  'Type the number or drag the joint - the two keep each other right.':
      'اكتب الرقم أو اسحب العقدة — الاتنين بيحدثوا بعض.',
  'Width b': 'عرض b',
  'Depth h': 'عمق h',
  'The change goes into the analysis itself: A = {0} m² and I = {1} m⁴.':
      'التغيير يدخل التحليل نفسه: A = {0} m² و I = {1} m⁴.',
  'no load': 'مفيش حمل',
  'distributed -10': 'موزع −10',
  'distributed -20': 'موزع −20',
  'point -20': 'مركز −20',
  'Tap the member where you want the support':
      'دوس على العضو في المكان اللي عايز الركيزة فيه',
  'Add a support at a point': 'ضيف ركيزة عند نقطة',
  'Member {0}-{1} - N, Q and M': 'العضو {0}-{1} — N و Q و M',
  'Influence line - a unit load travelling member {0}-{1}':
      'خط تأثير — حمل وحدة بيتحرك على العضو {0}-{1}',
  'Section at': 'المقطع عند',
  'Trolley position': 'موضع العربة',
  'Value at this position: {0} kNm': 'القيمة عند الموضع ده: {0} ⁦kNm⁩',
  'Support {0} = {1} kN in tension': 'الركيزة {0} = {1} ⁦kN⁩ شد',
  'Support {0} is fixed and takes {1} kN in tension':
      'الركيزة {0} مثبتة وبتتحمل شد {1} ⁦kN⁩',
  'Frames resisting sideways': 'عدد الإطارات المقاومة في الاتجاه ده',
  'Not checked against seismic actions: no seismic case reaches this calculation. This design carries gravity and the other loads alone; carry the seismic case in yourself until the two are joined.': 'مش متحقق من أحمال الزلازل: مفيش حالة زلزالية وصلت للحساب ده. التصميم ده شايل الجاذبية وباقي الأحمال لوحدها؛ احسب حالة الزلازل بنفسك لحد ما الاتنين يتوصلوا.',
  'Seismic case: {0} kN horizontal at the beam, base shear {1} kN, column utilisation {2}. The whole storey force is on this frame - change the frame count if more than one frame resists this direction.': 'حالة زلازل: {0} ⁦kN⁩ أفقي على الكمرة، دفع القاعدة {1} ⁦kN⁩، إجهاد العمود {2}. القوة كلها على الإطار ده — عدل عدد الإطارات لو فيه أكتر من واحد مقاوم في الاتجاه ده.',
  'Seismic case: {3} kN on the building, of which {0} kN on this frame (frames resisting sideways: {4}); base shear {1} kN, column utilisation {2}.': 'حالة زلازل: {3} ⁦kN⁩ على المبنى، منها {0} ⁦kN⁩ للإطار ده (عدد الإطارات المقاومة: {4})؛ دفع القاعدة {1} ⁦kN⁩، إجهاد العمود {2}.',
  'M - bending moment (kNm)': 'M — عزم الانحناء \u2066(kNm)\u2069',
  'Q - shear force (kN)': 'Q — قوة القص \u2066(kN)\u2069',
  'Influence lines - a unit load travelling the span':
      'خطوط التأثير — حمل وحدة بيتحرك على البحر',
  'Reactions (R)': 'ردود الأفعال \u2066(R)\u2069',
  'Free truss - joints and members': 'جمالون حر — العقد والأعضاء',
  'Unit load path (the influence line)': 'مسار حمل الوحدة — خط التأثير —',
  'Pick a member - its influence line': 'اختر العضو — خط تأثير العضو',
  'Supports - largest and smallest reaction, with the case':
      'الركائز — أقصى وأقل رد فعل مع الحالة',
  'Reactions - the closed solution beside the engine':
      'ردود الأفعال — الحل المغلق جنب المحرك',
  'Load cases and the envelope': 'حالات التحميل والمغلف',
  'Uplift at a support - the truss will lift':
      'شد عند الركيزة — الجمالون هيرتفع',
  'A pinned or roller support does not hold tension. The end needs a hold-down or a weight.':
      'الركيزة المفصلية والبعجل مش بتمسك شد. لازم تثبيت أو وزن.',
  'Uplift at a support - the beam will lift': 'شد عند الركيزة — الكمرة هترتفع',
  'Pinned and roller supports carry compression only, not tension. The end needs a hold-down or a weight, or make the support fixed.': 'المفصلية والبعجل بيشيلوا ضغط بس، مش شد. لازم تثبيت \u2066(hold-down)\u2069 أو وزن يمسك الطرف، أو خلي الركيزة مثبتة.',
  'Negative moment over an internal support - the top fibre is in tension':
      'عزم سالب فوق ركيزة داخلية — القمة بتاخد شد',
  'The beam is continuous over the support, so the moment is negative and the top surface is in tension. Top steel over the support, wide enough, is what carries it - and this number is for that design, not a positive moment.': 'الكمرة مستمرة فوق الركيزة، فالعزم سالب والسطح العلوي بيتشد. لازم سليح علوي فوق الركيزة بعرض كاف — والرقم ده للتصميم، مش عزم موجب.',
  'Internal force actions and influence lines':
      'أفعال القوى الداخلية وخطوط التأثير',
  'Internal force actions / influence lines':
      'أفعال القوى الداخلية / خطوط التأثير',
  'Influence lines / beams · trusses · frames':
      'خطوط التأثير / كمرات · جمالونات · إطارات',
  'simple beam': 'كمرة بسيطة',
  'cantilever': 'كابولي',
  'two spans, one internal support': 'بحرين بركيزة داخلية',
  'three spans': '3 بحور',
  'four spans': '4 بحور',
  'fixed at both ends': 'مثبتة من الطرفين',
  'Support type': 'نوع الركيزة',
  'Load type': 'نوع الحمل',
  'Distributed shape': 'شكل الموزع',
  'uniform': 'منتظم',
  'triangular': 'مثلث',
  'trapezoidal': 'شبه منحرف',
  'Reading section': 'مقطع القراءة',
  'Number of panels': 'عدد البحور',
  'No numbers': 'مفيش أرقام',
  'Clear the selection': 'إلغاء التحديد',
  'Clear the added loads': 'امسح الأحمال المضافة',
  'selected': 'محدد',
  'joint': 'عقدة',
  'member': 'عضو',
  'beams': 'كمرات',
  'trusses': 'جمالونات',
  'frame': 'إطار',
  'building frame': 'إطار مبنى',
  'hall frame': 'إطار قاعة',
  'pin joint': 'عقدة المفصل',
  'roller joint': 'عقدة الرولر',
  'from joint': 'من عقدة',
  'to joint': 'إلى عقدة',
  'Slab length': 'طول البلاطة',
  'Truss height': 'ارتفاع الجمالون',
  'Load value P': 'قيمة الحمل P',
  'Number of axles': 'عدد المحاور',
  'Axle spacing': 'المسافة بين المحاور',
  'Axle load': 'حمل المحور',
  'Largest positive moment': 'أقصى عزم موجب',
  'Largest negative moment': 'أقصى عزم سالب',
  'Load length': 'طول الحمل',
  'Intensity at the other end': 'الشدة عند الطرف التاني',
  'Load position': 'مكان الحمل',
  'Position of the selected load': 'مكان الحمل المحدد',
  'dead': 'دائم',
  'Largest positive M': 'أقصى M موجب',
  'Largest negative M': 'أقصى M سالب',
  'Member': 'العضو',
  'Largest tension': 'أقصى شد',
  'Largest compression': 'أقصى ضغط',
  'Closed solution for a simple beam': 'حل مغلق لكمرة بسيطة',
  'Trolley': 'العربة',
  'Span length': 'طول البحر',
  'Moment value M': 'قيمة العزم M',
  'Load intensity w': 'شدة الحمل w',
  'Trolley length': 'طول العربية',
  'pinned': 'مفصلية',
  'on rollers': 'بعجل',
  'fixed': 'مثبتة',
  'free support': 'مسند حر',
  'No layer at the founding level': 'مفيش طبقة عند منسوب التأسيس',
  'You chose {0} instead of the soil\'s recommendation ({1}) - say why, because this is what is read later.':
      'اخترت {0} بدل توصية التربة ({1}) — اكتب ليه، لأن ده اللي هيتقرا بعدين.',
  'the depth': 'العمق',
  // The slab's own reading of its two routes. It was English on an Arabic
  // page: the sentence is the design's reasoning and the reader of the page is
  // the man who has to sign it.
  'CODE-VERIFIED: plate coefficients ECP 203-2025 Table 6-1, cl 6-3-1-2 (pp 6-8), divisors Eq 6-7a/b/c, closed forms Eq 6-8; his alpha and beta pairs match the table. The clause limits the live load to 5 kN/m2 and this model is at 2. The code route, Eq 4-82 and Eq 6-8, gives {0} and {1} sagging; the table gives {2} and {3}. The design takes the larger, so the sagging steel is {4} and {5} mm²/m, and the hogging steel comes from the table route alone, because the code route gives no support moment of its own.': 'متحقق من الكود: معاملات البلاطة من جدول 6-1 بالكود ⁦ECP⁩ 203-2025، بند 6-3-1-2، ص.6-8، والمقامات من المعادلة ⁦6-7a/b/c⁩، والصيغ المغلقة من المعادلة 6-8؛ وألفا وبيتا بتوعك مطابقين للجدول. والبند بيحدد الحمل الحي ب5 kN/m² والموديل هنا على 2. وطريق الكود، معادلة 4-82 ومعادلة 6-8، بيدي {0} و{1} عزم موجب؛ والجدول بيدي {2} و{3}. والتصميم بياخد الأكبر، فحديد البحر {4} و{5} مم²/م، وحديد الركيزة جاي من الجدول لوحده، لأن طريق الكود مش بيدي عزم ركيزة أصلا.',
  'Allowable bearing pressure from the report': 'قدرة التحمل المسموحة',
  'Pile base': 'قاعدة الخازوق',
  'Down from the footing\'s level': 'من منسوب القاعدة لأسفل',
  'From your design - the type\'s practical range is written above':
      'من تصميمك — المدى العملي للنوع مكتوب فوق',
  'Optional: it governs the footing\'s share of the load':
      'اختياري: بيحكم نصيب القاعدة من الحمل',
  'The recommendation\'s basis': 'أساس التوصية',
  '+ Borehole': 'جسة إضافية',
  '+ Layer': 'طبقة إضافية',
  'A practice check: a unit base above {0} is marked review - no clause sets the ceiling, so the number is not capped.': 'فحص ممارسة: ارتكاز الوحدة فوق {0} بيتعلم مراجعة — ومفيش بند بيحدد السقف، فالرقم مش بيتسقف.',
  'A practice estimate, not an approved design: the count and the length are computed with the same capacity equations above, and the Egyptian code 203 has no pile clause.': 'تقدير ممارسة — مش تصميم معتمد: العدد والطول بيتحسبوا بنفس معادلات القدرة اللي فوق، والكود المصري 203 مالوش بند خوازيق.',
  'A sanity check': 'فحص معقولية',
  'Allowable': 'المسموح',
  'Area A': 'المساحة A',
  'Boreholes': 'الجسات',
  'Clear the sample': 'امسح العينة',
  'Column count': 'عدد الأعمدة',
  'Coordinate x (m)': 'إحداثي x (م)',
  'Coordinate y (m)': 'إحداثي y (م)',
  'Design pressure': 'ضغط التصميم',
  'Engineering origin: 2.5 by default': 'أصل هندسي: 2.5 افتراضي',
  'Engineering origin: 30 by default': 'أصل هندسي: 30 افتراضي',
  'Engineering origin: {0} for the type': 'أصل هندسي: {0} للنوع',
  'Engineering origin: {0} for the type, replaced by the report\'s value':
      'أصل هندسي: {0} للنوع، وتستبدل بقيمة التقرير',
  'Factor of safety': 'معامل الأمان',
  'Footprint (m2)': 'مسقط المنشأ (م²)',
  'Founding depth (m)': 'عمق التأسيس (م)',
  'From': 'من',
  'From the building analysis - zero means the count is not computed':
      'من تحليل المبنى — صفر يعني العدد مش محسوب',
  'From the load to the count and the length': 'من الحمل للعدد والطول',
  'From the soil report': 'من تقرير الجسات',
  'From the soil report - the borehole on the plan':
      'من تقرير الجسات — موقع الجسة على المسقط',
  'From the soil report - the levels below are measured from it':
      'من تقرير الجسات — المناسيب تحت محسوبة منه',
  'From the soil report or a load test - not computed here':
      'من تقرير الجسات أو اختبار تحميل — مش محسوبة هنا',
  'Geotech and foundations': 'الجسات والأساسات',
  'Ground level (m)': 'منسوب سطح الأرض (م)',
  'Groundwater level (m)': 'منسوب المياه الجوفية (م)',
  'K (sand) - zero means the type factor': 'K — رمل — — صفر يعني معامل النوع',
  'Kept with the project': 'محفوظ مع المشروع',
  'Layer level (m)': 'منسوب الطبقة (م)',
  'Layer level: the ground level is not entered':
      'منسوب الطبقة: سطح الأرض مش مدخل',
  'Nearest span between two columns (m)': 'أقرب بحر بين عمودين (م)',
  'No boreholes - add yours': 'مفيش جسات — ضيف جستك',
  'No boreholes - no recommendation': 'مفيش جسات — مفيش توصية',
  'No pile data is saved for this project. The diameter and the length below are defaults (600 mm / 15 m) - not from your design, and the moment you change them they are saved with the geotech.': 'مفيش بيانات خوازيق محفوظة للمشروع ده. القطر والطول اللي تحت افتراضيين (600 مم / 15 م) — مش من تصميمك، وأول ما تعدلهم بيتحفظوا مع الجسات.',
  'No recommendation': 'مفيش توصية',
  'No recommendation and no pile capacity without a borehole: add one and write its layers from the soil report, and only then does the design start.': 'مفيش توصية ولا قدرة خازوق من غير جسة: ضيف جسة واكتب طبقاتها من تقرير الجسات، وساعتها بس يبدأ التصميم.',
  'Not entered - the levels will not be computed, and the depth alone is what is shown':
      'مش مدخل — المناسيب مش هتتحسب، والعمق لوحده هو اللي بيتعرض',
  'Not entered - the recommendation waits on it':
      'مش مدخل — التوصية متوقفة عليه',
  'Nq for the base in sand': '⁦Nq⁩ للارتكاز في الرمل',
  'Optional: it governs the combined footings':
      'اختياري: بيحكم القواعد المشتركة',
  'Optional: the area fraction is computed from it':
      'اختياري: بيه بنحسب نسبة المساحة',
  'Perimeter': 'المحيط',
  'Pile diameter (mm)': 'قطر الخازوق، مم',
  'Pile length (m)': 'طول الخازوق (م)',
  'Piles': 'الخوازيق',
  'Pile count': 'عدد الخوازيق',
  'Service load on the cap · kN': 'حمل الخدمة على الهامة · ⁦kN⁩',
  'Diameter': 'القطر',
  'Required area': 'المساحة المطلوبة',
  'Sample': 'عينة',
  'Sample - no recommendation': 'عينة — مفيش توصية',
  'Skin': 'الاحتكاك',
  'The founding level is not entered': 'منسوب التأسيس مش مدخل',
  'The layers are still the sample - edit a layer or add your borehole':
      'الطبقات لسه عينة — عدل بيانات طبقة أو ضيف جستك',
  'The layers the capacity is computed on are the layers of borehole {0} (the same layers above, with their levels and SPT), at the size you change below.': 'الطبقات اللي القدرة محسوبة عليها هي طبقات جسة {0} \u2066(نفس الطبقات فوق، بمناسيبها وSPT)\u2069، ومقاسها اللي بتعدله تحت.',
  'The pile capacity is computed from stated engineering origins, not from an Egyptian code clause - review it against the soil report.': 'قدرة الخازوق محسوبة بأصول هندسية معلنة، مش ببند كود مصري — راجعها مع تقرير الجسات.',
  'The pile tip is inside no layer': 'قاعدة الخازوق مش جوه أي طبقة',
  'The reason for the disagreement': 'سبب الخلاف',
  'The recommendation': 'التوصية',
  'The skin down the layers': 'توزيع الاحتكاك على الطبقات',
  'The sum of the column loads - optional': 'مجموع أحمال الأعمدة — اختياري',
  'The tip is in': 'القاعدة جوه',
  'There are no boreholes on this project - add one and write its layers from the soil report. Until they are in, there is no recommendation and no design.': 'مفيش جسات على المشروع — ضيف جسة واكتب طبقاتها من تقرير الجسات. لحد ما تدخلها مفيش توصية ولا تصميم.',
  'This capacity is short: a sand layer has no phi, so its skin was counted as zero. Enter phi from the report - the number is not ready to be relied on.': 'القدرة دي ناقصة: فيه طبقة رملية بلا φ، فاحتكاكها اتحسب صفر. إدخل φ من التقرير — الرقم مش جاهز للاعتماد.',
  'To': 'إلى',
  'Total load on the piles': 'الحمل الكلي على الخوازيق',
  'Total service load': 'الحمل الكلي للخدمة',
  'Ultimate': 'الأقصى',
  'Unit base': 'ارتكاز الوحدة',
  'Who gave q_all': 'مين اللي أعطى ⁦q_all⁩',
  'Your choice, and above the water level': 'من اختيارك، وفوق منسوب المياه',
  'alpha (clay) - zero means the type factor':
      'α — طفلة — — صفر يعني معامل النوع',
  'assumed - not from a report': 'افتراض — مش من تقرير',
  'entered by the engineer': 'مدخلة بإيد المهندس',
  'from': 'من',
  'from the soil report': 'من تقرير الجسات',
  'm2': 'م\u200E²',
  'no layer at the tip': 'مفيش طبقة عند القاعدة',
  'of the footprint': 'من المسقط',
  'recommended': 'موصى به',
  'the longest in the borehole': 'أقصى طول في الجسة',
  'thickness': 'سمك',
  'to': 'إلى',
  'Allowable bearing pressure': 'قدرة التحمل المسموحة',
  'Footings screen': 'شاشة القواعد',
  'Combined footing haunch thickness': 'سمك شطفة القاعدة المشتركة',
  'Footings screen, beside the single footing haunch':
      'شاشة القواعد، جنب شطفة القاعدة المنفصلة',
  'Concrete and steel grades': 'رتبة الخرسانة والحديد',
  'Concrete mix screen': 'شاشة الخلطة',
  'Concrete grade f_cu': 'رتبة الخرسانة',
  'Steel grade f_y': 'رتبة الحديد',
  'Slab screen': 'شاشة البلاطة',
  'resultant inside the middle third': 'المحصلة داخل الثلث الأوسط',
  'resultant outside the middle third': 'المحصلة خارج الثلث الأوسط',
  'The footing to scale': 'القاعدة بمقياس رسم',
  'Haunch mm, combined': 'سمك الشطفة، قاعدة مشتركة',
  'No combined footing is designed: {0} missing.':
      'مفيش قاعدة مشتركة متصممة: ناقص {0}.',
  'A footing sized on an assumed pressure is an assumption a man builds from, so nothing is drawn until these are entered.': 'قاعدة متصممة على ضغط مفترض هي افتراض بيتبني عليه، فمفيش رسمة قبل ما الأرقام دي تتكتب.',
  'THE HOOPS IN THE JOINT': 'الكانات في الوصلة',
  'THE JOINT AND ITS STEEL': 'الوصلة وحديدها',
  'A section through the joint at one scale: the column\'s bars running on into the beam, the beam\'s top bars crossing it, the hoops the clause puts inside it, and the cover every one of them is held at. The lengths on it are the engine\'s.': 'مقطع في الوصلة بمقياس واحد: سيخ العمود مكمل جوه الكمرة، وحديد الكمرة العلوي عابر الوصلة، والكانات اللي البند بيحطها جواها، والغطاء اللي كل واحد فيهم متثبت بيه. والأطوال اللي عليها أرقام المحرك.',
  'a face': 'في الوش',
  'The column bar is anchored straight through the joint: L_d {0} mm against {1} mm offered.':
      'سيخ العمود متمكن مستقيم في الوصلة: ⁦Ld⁩ {0} مم مقابل {1} مم متاحة.',
  'The column bar is not anchored straight: L_d {0} mm against {1} mm offered, so it is short by {2} mm. What would work: a column {3} mm deep, or a bar no larger than {4} mm, or a hook.': 'سيخ العمود مش متمكن مستقيم: ⁦Ld⁩ {0} مم مقابل {1} مم متاحة، يعني ناقص {2} مم. اللي ينفع: عمود بعمق {3} مم، أو سيخ مش أكبر من {4} مم، أو سنارة عند الطرف.',
  'in the joint': 'في الوصلة',
  'Longitudinal bars': 'حديد طولي',
  'Hoops and stirrups': 'كانات وأساور',
  'Dimensions and cover': 'الأبعاد والغطاء',
  '6-8-2-2-3 · THE COLUMN AT THE JOINT':
      '\u20666-8-2-2-3\u2069 · العمود عند الوصلة',
  // The heading alone: the clauses in front of it are read off the rows the
  // card holds, so a frame that shows 6-8-2-1 rows under it is titled 6-8-2-1.
  'THE COLUMN AT THE JOINT': 'العمود عند الوصلة',
  'CODE, p.6-66': 'الكود، ص. \u20666-66\u2069',
  'CODE, p.6-84': 'الكود، ص. \u20666-84\u2069',
  'CODE, p.6-87': 'الكود، ص. \u20666-87\u2069',
  'GEOMETRY ONLY': 'هندسة بس، مفيش حساب',
  'AXES ONLY': 'محاور بس، مفيش حساب',
  'Hoop diameter': 'قطر الكانة',
  'Hoop spacing': 'تباعد الكانات',
  'Legs per hoop': 'أرجل الكانة',
  'Hoops across the joint': 'عدد الكانات على عمق الوصلة',
  'Joint depth tied': 'عمق الوصلة المربوط',
  'Confinement, 0.75 of the joint face': 'الإحاطة، 0.75 من وش الوصلة',
  'Eq [6-58] fails: the clause\'s answer is to enlarge the joint, not to add steel.':
      'معادلة [⁦6-58⁩] مش متحققة: حل البند هو توسيع الوصلة، مش زيادة حديد.',
  'It needs A_j = {0} mm2, so b_j = {1} mm, which at this column depth is a beam {2} mm wide or a column {3} mm deep.': 'محتاجة A_j = {0} مم²، يعني b_j = {1} مم، واللي عند عمق العمود ده معناه كمرة بعرض {2} مم أو عمود بعمق {3} مم.',
  'The joint is the part of the column inside the beam\'s depth, 6-6 on printed 6-64.':
      'الوصلة هي الجزء من العمود اللي جوه عمق الكمرة، بند ⁦6-6⁩ في ص.⁦6-64⁩.',
  'INFLUENCE LINES': 'خطوط التأثير',
  'LOAD DISTRIBUTION': 'توزيع الأحمال',
  'A unit load walks the bay and the frame is solved at every position. The line is the answer per kN of live load at that place: its peak says where to put the live load, and its sign says whether that place helps or hurts.': 'حمل وحدة بيتحرك على البحر والإطار بيتحل عند كل موضع. الخط هو النتيجة لكل كيلونيوتن حي عند المكان ده: أعلى قيمة بتقول حط الحي فين، وإشارتها بتقول المكان ده بيساعد ولا بيضر.',
  'The same frame with the dead load on the whole bay and the live load on the whole bay, on the left half, and on the right half. The full-span case splits the load in half and hides the case that does not.': 'نفس الإطار والحمل الدائم على البحر كله، والحي على البحر كله، وعلى النصف الشمال، وعلى النصف اليمين. حالة البحر الكامل بتقسم الحمل نصين وبتخفي الحالة اللي مش نصين.',
  'Unit load at': 'حمل الوحدة عند',
  'The line there': 'قيمة الخط عند النقطة دي',
  'The ordinate is per kN of unit load, not scaled to 1.00: at midspan this line reads {0} kN·m/kN, against 0.75 for a beam fixed at both ends and 1.50 for a simple beam. The frame sits between the two because its joints rotate.': 'الرسمة بقيم لكل ⁦kN⁩ من حمل الوحدة، مش معايرة على 1.00: عند منتصف البحر الخط بيقرا {0} ⁦kN·m/kN⁩، مقابل 0.75 لكمرة مثبتة من الطرفين و1.50 لكمرة بسيطة. الإطار بين الاتنين لأن وصلاته بتلف.',
  'Peak': 'أعلى قيمة',
  'Peak at': 'أعلى قيمة عند',
  'Lowest': 'أقل قيمة',
  'Governing column axial': 'الحمل المحوري الحاكم للعمود',
  '(left / right)': '— شمال / يمين —',
  'left': 'شمال',
  'right': 'يمين',
  'Dead + live over the whole bay': 'دائم + حي على البحر كله',
  'Dead everywhere, live on the left half':
      'دائم على البحر كله، وحي على النصف الشمال',
  'Dead everywhere, live on the right half':
      'دائم على البحر كله، وحي على النصف اليمين',
  'Live on one half puts {0} of the load on the loaded column, against {1} on the full span.': 'الحي على نصف واحد بيحمل عموده {0} من الحمل، مقابل {1} لما يكون على البحر كله.',
  'M midspan': 'عزم منتصف البحر',
  'M joint': 'عزم الوصلة',
  'M column': 'عزم العمود',
  'Q column': 'قص العمود',
  'R left': 'رد الفعل الشمالي',
  'R right': 'رد الفعل اليميني',
  'this project has no design load: {0} is not entered. The loads screen takes it, and this row fills itself from the load that results': 'هذا المشروع ليس له حمل تصميم: {0} غير مدخل. شاشة الأحمال تأخذه، وهذا الصف يمتلئ من الحمل الناتج',
  'The clause asks for these five. The code cannot check any of them from the model, so each is yours to confirm, and the wording is ': 'البند يطلب هذه الخمسة. الكود لا يستطيع التحقق من أي منها من الموديل، فكل واحدة عليك تأكيدها، والصياغة هي ',
  'The plan placed {0} off the grid: {1}. They are in the model and drawn in the 3D, and they are not designed on this sheet: no frame carries them. The frames are one plane per grid line, and the beams run on the grid, so no beam reaches these.': 'المسقط وضع {0} خارج الشبكة: {1}. هم في الموديل ومرسومون في ثلاثي الأبعاد، وليسوا مصممين في هذا الجدول: لا إطار يحملهم. الإطارات مستوى واحد لكل خط شبكة، والكمرات تسير على الشبكة، فلا كمرة تصل إليهم.',
  'Factored / service ratio: {0} — this is the ceiling of Tables!C101, not the ratio of this project\'s loads.': 'نسبة التصميم إلى الخدمة: {0} — هذه سقف \u2068Tables!C101\u2069، وليست نسبة أحمال هذا المشروع.',
  'Factored / service ratio: {0} — from this project\'s own loads (ultimate floor load / service floor load).': 'نسبة التصميم إلى الخدمة: {0} — من أحمال هذا المشروع نفسه — حمل الدور النهائي ÷ حمل الدور الخدمي —.',
  'NOT VERIFIED - DO NOT USE FOR FINAL DESIGN\nwu is not known: the Loads screen has a box empty, so no panel is designed here': 'غير متحقق — لا يستخدم للتصميم النهائي\⁦nwu⁩ غير معروف: في شاشة الأحمال خانة فارغة، فلا تصمم بلاطة هنا',
  'NOT VERIFIED - DO NOT USE FOR FINAL DESIGN\nwu = {0} kN/m², the project\'s own design load': 'غير متحقق — لا يستخدم للتصميم النهائي\n\u2068wu\u2069 = {0} kN/m²، حمل التصميم الخاص بالمشروع',
  'Q max at the service load against Q allowable. The allowable is a geotechnical input and the service load is an input, so nothing here is converted.': 'أقصى Q عند حمل الخدمة مقابل Q المسموح. المسموح مدخل جيوتقني وحمل الخدمة مدخل، فلا شيء هنا محول.',
  'No {0} ({1}): the allowable capacity is a service value and the ultimate load is not one. Q max is {2} kN at the ultimate load. Enter it on the cap screen; converting P_u is a guessed service load.': 'مفيش {0} ({1}): القدرة المسموحة قيمة خدمة والحمل النهائي مش قيمة خدمة. أقصى Q هو {2} ⁦kN⁩ عند الحمل النهائي. أدخله على شاشة الهامة؛ تحويل ⁦P_u⁩ حمل خدمة مخمن.',
  'No {0} ({1}), so uplift cannot be read. The ultimate load does not settle it either: uplift is a service phenomenon.': 'مفيش {0} ({1})، فمش ممكن قراءة الرفع. الحمل النهائي كمان مابيحسمهاش: الرفع ظاهرة خدمة.',
  'A pile is in uplift by {0} kN. cl. 6-7-5-1-3 requires top steel for the tension moment, and this engine does not design it: the cap is not checked until that steel is designed or the uplift is removed.': 'خازوق تحت رفع مقداره {0} ⁦kN.⁩ البند 6-7-5-1-3 يطلب حديدا علويا لعزم الشد، وهذا المحرك لا يصممه: القاعدة لا تفحص حتى يصمم ذلك الحديد أو يزال الرفع.',
  'the member {0} ends at ({1}, {2}) with no column there: nothing carries that end':
      'العضو {0} ينتهي عند ({1}, {2}) ولا عمود هناك: لا شيء يحمل هذه النهاية',
  'not decided: {0} walls meet at ({1}, {2}). Draw the outline through two of them and this line says which.': 'غير محسوم: {0} حوائط تلتقي عند ({1}, {2}). ارسم الحد الخارجي عبر اثنين منها وهذا الخط يقول أيهما.',
  'not closed: a gap of {0} m between ({1}, {2}) and ({3}, {4})':
      'غير مغلق: فجوة {0} م بين ({1}, {2}) و ({3}, {4})',
  'columns from the grid: {0}; the {1} placed on the plan are on grid points, so none was added': 'أعمدة من الشبكة: {0}؛ ال{1} الموضوعة على المسقط على نقاط الشبكة، فلم يضف أي منها',
  '{0} of {1} walls are placed on the plan: the rest have no place yet':
      '{0} من {1} حيطة متحطة على المسقط: الباقي لسه ملهوش مكان',
  'the grid places the columns: a drawn column is not stored yet':
      'الشبكة بتحط الأعمدة: العمود المرسوم لسه مش متخزن',
  'the grid was taken from the drawing: edit it on the grid screen':
      'الشبكة اتاخدت من الرسمة: عدّلها من شاشة الشبكة',
  'the beams run between the columns: a drawn beam is not stored yet':
      'الكمرات بتمشي بين الأعمدة: الكمرة المرسومة لسه مش متخزنة',
  'No footing is designed yet. The depth, the steel and the pressure all come from the values listed above. Enter them and the design appears; the haunch thickness is on the INPUTS tab.': 'مفيش قاعدة متصممة لسه. العمق والحديد والضغط كله جاي من القيم اللي فوق. اكتبها والتصميم يظهر؛ وسمك الهامة في تاب ⁦INPUTS.⁩',
  'Not set. 400 mm is the engine suggestion, not this project number: the footing depth is designed on it and the strip at the top says so until you enter one.': 'مش مكتوب. 400 مم اقتراح المحرك، مش رقم المشروع ده: عمق القاعدة بيتصمم عليه والشريط اللي فوق بيقول كده لحد ما تكتبه.',
  'The footing depth is never less than this, and the thickness that governs is printed with the row that won.':
      'عمق القاعدة مش بيقل عن ده أبدا، والسمك الحاكم مطبوع مع السطر اللي كسب.',
  'No panel is designed yet. The project has not set the values listed above. Enter them on the INPUTS tab.': 'مفيش بلاطة متصممة لسه. المشروع مش كاتب القيم اللي فوق. اكتبها في تاب ⁦INPUTS.⁩',
  'table (6-2-a): below one on every printed row. The note in the code on where the remainder goes is not read in this app, so this screen does not say.': 'جدول \u2066(6-2-a)\u2069: أقل من واحد في كل سطر مطبوع. الملاحظة اللي في الكود عن مصير الباقي مش متقرأة في التطبيق ده، فالشاشة مش بتقول حاجة عنها.',
  'table (6-2-b): exactly one, the whole load on the two directions':
      'جدول \u2066(6-2-b)\u2069: واحد بالظبط، الحمل كله على الاتجاهين',
  'A complete flange with a live load above 5 kN/m² has no printed alpha and beta: the code sends it to table (6-3), which is the flat slab thickness table. That panel is refused rather than distributed with (6-2-a).': 'الشفة الكاملة مع حمل حي أعلى من 5 كN/م² ملهاش ألفا وبيتا مطبوعة: الكود بيحولها لجدول (6-3)، اللي هو جدول سمك البلاطة المسطحة. البلاطة دي بتترفض ومش بتتوزع بجدول \u2066(6-2-a)\u2069.',
  'not a design: the review above says why, and the spacing this row would print is the minimum fallback': 'مش تصميم: المراجعة اللي فوق بتقول السبب، والمسافة اللي السطر ده بيطبعها هي أقصى مسافة يسمح بها الحد الأدنى للحديد، مش مسافة مصممة.',
  // The bar schedule's refusal: the one page whose output is cut from, and the
  // names of the inputs it refuses to print without.
  'This page is not printed yet. The project has not set:':
      'الصفحة دي لسه مش هتتطبع. المشروع مش كاتب:',
  'The bars are cut from this page, so nothing is printed until these are entered.':
      'الحديد بيتقطع من الصفحة دي، فمفيش طباعة لحد ما دي تتكتب.',
  'Crack width': 'عرض الشرخ',
  // The card's source line, tagged here because the value is printed and a tag
  // in a value prints with it.
  // cl. 4-3-2 p.4-66 [[tag:page-from-register:4-66]]
  // eq [4-83] p.4-67 [[tag:page-from-register:4-67]]
  'clause 4-3-2, eq [4-83], printed p.4-67':
      'البند \u20684-3-2\u2069، معادلة \u2068[4-83]\u2069، في الصفحة المطبوعة \u20684-67\u2069',
  // The project's carbonation exposure class, named for what it is. It sat
  // beside the crack width's «فئة التعرض لجدول 4-11» as a bare «فئة التعرض»,
  // and two different classifications of the code with one name is a reader
  // guessing which one the list means.
  'exposure class': 'فئة التعرض للكربنة',
  'the beam width': 'عرض الكمرة',
  'the column dimension': 'مقاس العمود',
  'aggregate type': 'نوع الركام',
  'slab cover': 'غطاء البلاطة',
  'beam cover': 'غطاء الكمرة',
  'column cover': 'غطاء العمود',
  'footing cover': 'غطاء القاعدة',
  'fire period': 'زمن مقاومة الحريق',
  'slab thickness': 'سمك البلاطة',
  // The portal frame's joint note.
  "The joint is the part of the column inside the beam's depth, 6-6 on printed 6-64. k_j is table (6-15) on printed 6-67, read on continuity and on the faces the beams surround - two separate questions, and the type (1) or (2) of 6-6-2 is a third: it sets lambda to 1.0 or 1.25 in Eqs [6-57a] and [6-57b], never 1.5, which belongs to the shear walls of 6-8-3.": "الوصلة هي الجزء من العمود اللي جوه عمق الكمرة، بند ⁦6-6⁩ على المطبوع ⁦6-64⁩. و\u2068k_j\u2069 جدول (⁦6-15⁩) على المطبوع ⁦6-67⁩، بيتقري على الاستمرارية وعلى الأوش اللي الكمرات بتحيطها، سؤالين منفصلين، ونوع (1) أو (2) بتاع ⁦6-6-2⁩ سؤال تالت: بيحدد \u2068lambda\u2069 ب1.0 أو 1.25 في المعادلتين [6-57a] و[6-57b]، ومش 1.5 اللي بتاعة حوائط القص في ⁦6-8-3⁩.",
  // The portal frame's joint note.
  "The cover is his workbook's 50 mm and the depth to the steel is one and a half bar diameters, so every thickness here is the thickness his own sheet prints. The corrected rule - Table 4-13 and one bar diameter - is the second chip, and it comes out thinner.": 'الغطاء 50 مم زي ورقته، والعمق للحديد سيخ ونصف، فكل سمك هنا هو السمك اللي ورقته بتطبعه. القاعدة المصححة، جدول 4-13 وسيخ واحد، هي الشريحة التانية، وبتطلع أنحف.',
  // Footings: the cover the screen prints, with its table and its page.
  'The cover is exposure class {0}: {1} mm from Table 4-13 p 4-72, the general column for beams, columns and footings, and never less than the largest bar. {2} governs.': 'الغطاء لقسم التعرض \u2068{0}\u2069: \u2068{1}\u2069 مم من جدول ⁦4-13⁩ ص ⁦4-72⁩، العمود العام للكمرات والأعمدة والقواعد، ومش أقل من أكبر سيخ. \u2068{2}\u2069 هو الحاكم.',
  'The cover this stair is built to is {0} mm: raised to Table 4-13 p.4-72 in the walls-and-solid-slabs column for exposure section {1} of Table 4-11, and never below the fire cover at {2} hours. It is measured to the outside of the links.': 'الغطا اللي السلم ده بيتبني عليه ⁨{0}⁩ مم: مرفوع لجدول ⁦4-13⁩ ص ⁦4-72⁩، عمود الحوائط والبلاطات المصمتة، لقطاع التعرض ⁨{1}⁩ من جدول ⁦4-11⁩، ومش أقل من غطا الحريق عند ⁨{2}⁩ ساعة، ومقاس من برة الكانات.',
  'The cover this stair is built to is {0} mm, and no exposure section of Table 4-11 is stated for this project: Table 4-13 was not read, and the number is the greater of what was typed and the fire cover at {1} hours. It is measured to the outside of the links.': 'الغطا اللي السلم ده بيتبني عليه ⁨{0}⁩ مم، ومفيش قطاع تعرض من جدول ⁦4-11⁩ مسجل للمشروع ده: جدول ⁦4-13⁩ ماتقراش، والرقم هو الأكبر بين المسجل وغطا الحريق عند ⁨{1}⁩ ساعة، ومقاس من برة الكانات.',
  'the stair cannot be counted because this project has not typed a slab cover: the cover is the number the stair is detailed to, and Table 4-13 raises a typed number, it does not replace one nobody entered': 'السلم مش هيتحسب لأن المشروع مافيهوش غطا مسجل للبلاطة: الغطا هو الرقم اللي السلم بيتفصل عليه، وجدول ⁦4-13⁩ بيرفع رقم مسجل، مش بيحل محل رقم محدش دخله',
  // Stairs
  'The other tabs are empty because there is no stair: the space refused this one, and a schedule drawn for it would be a schedule for a stair the opening cannot hold. Change the opening or the floor height and the tabs fill in.': 'التلات تابات التانية فاضية لأنه مفيش سلم: المساحة رفضته، وجدول مرسوم له يبقى جدول لسلم الفتحة مش شايلاه. غير الفتحة أو منسوب الدور والتابات تتملي.',
  'A cantilever puts every main bar at the top face, over the beam it hangs from. The other three put them at the bottom with a crank at the kink.': 'الكابولي بيحط كل الأسياخ الرئيسية في الوش العلوي، فوق الكمرة اللي معلق منها. والتلاتة التانيين بيحطوها في الوش السفلي بمقص عند الكسر.',
  "A cantilever's whole moment arrives at the beam it hangs from, so that depth is what its top bars are anchored into. Take it from the beam in the model; 0 means the app does not know it, and the anchorage check then asks instead of guessing.": 'عزم الكابولي كله بيوصل للكمرة اللي معلق منها، فعمقها هو اللي بيتثبت فيه الأسياخ العلوية. خده من الكمرة في الموديل؛ والصفر معناه إن التطبيق مش عارفه، وساعتها فحص التثبيت بيسأل بدل ما يخمن.',
  // The stair engine's own sentences.
  //
  // The engine prints these, not only the screen: the sheet is built from the
  // engine's words, so a translation wrapped around the screen would leave the
  // paper in English. Every one is a template with slots, filled after the
  // translation is chosen, so the numbers land where the Arabic sentence wants
  // them and each number is isolated so a right-to-left line cannot reorder it.
  'Stair width {0} is under the {1} the building code asks at {2} units on the floor.': 'عرض السلم \u2068{0}\u2069 أقل من \u2068{1}\u2069 اللي بيطلبها كود البناء عند \u2068{2}\u2069 وحدة في الدور.',
  // The saw-tooth's own section, in the words the screen says it in.
  'A saw-tooth\'s soffit falls to t2 at every riser and returns to t1 at every nose, so its section is not one thickness: the section, the minimum steel and the weight are computed on t_av = (t1 + t2) / 2, and the drawing prints all three.': 'وش السلم المسنن بينزل ل t2 عند كل ناهض ويرجع ل t1 عند كل أنف، فمقطعه مش سماكة واحدة: المقطع وأقل حديد والوزن بيتحسبوا على t_av = \u2066(t1 + t2)\u2069 / 2، والرسم بيطبع التلاتة.',
  't1 at the nose': '⁦t1⁩ عند الأنف',
  't2 at the riser': '⁦t2⁩ عند الناهض',
  'No riser and going in the band fits a {0} rise: the closest is {1} riser with a {2} going.': 'مفيش قائمة ونائمة جوه المدى بيستوعبوا ارتفاع \u2068{0}\u2069: الأقرب \u2068{1}\u2069 قائمة مع \u2068{2}\u2069 نائمة.',
  'A {0} rise needs {1} risers, which is more than three flights of {2} can carry.': 'ارتفاع \u2068{0}\u2069 محتاج \u2068{1}\u2069 قائمة، وده أكتر من تلات قلبات ب\u2068{2}\u2069.',
  'Clear height over the flight is {0}, under the {1} the building code asks.': 'الارتفاع الصافي فوق القلبة \u2068{0}\u2069، أقل من \u2068{1}\u2069 اللي بيطلبها كود البناء.',
  'The opening gives {0} of run and the closest compliant stair needs {1}, {2} short.': 'الفتحة بتدي \u2068{0}\u2069 جري، وأقرب سلم مطابق محتاج \u2068{1}\u2069، أي ناقص \u2068{2}\u2069.',
  'The opening gives {0} of width and the closest compliant stair needs {1}, {2} short.': 'الفتحة بتدي \u2068{0}\u2069 عرض، وأقرب سلم مطابق محتاج \u2068{1}\u2069، أي ناقص \u2068{2}\u2069.',
  '{0} risers of {1} with a {2} going, 2R + T = {3}':
      '\u2068{0}\u2069 قائمة ب\u2068{1}\u2069 ونائمة \u2068{2}\u2069، و\u20662R + T = {3}\u2069',
  'Fits: {0}, {1}, inside {2} × {3} of the {4} × {5} opening.':
      'يدخل: {0}، {1}، جوه \u2068{2}\u2069 × \u2068{3}\u2069 من فتحة \u2068{4}\u2069 × \u2068{5}\u2069.',
  '{0} risers of {1} with a {2} going, {3}':
      '\u2068{0}\u2069 قائمة ب\u2068{1}\u2069 ونائمة \u2068{2}\u2069، {3}',
  'one straight flight': 'قلبة واحدة مستقيمة',
  'two flights of {0} and {1} with a {2} half landing':
      'قلبتين \u2068{0}\u2069 و\u2068{1}\u2069 وبسطة وسطية \u2068{2}\u2069',
  'three flights of {0} with a {1} landing':
      'تلات قلبات \u2068{0}\u2069 وبسطة وسطية \u2068{1}\u2069',
  'an arrangement this app does not model': 'ترتيب التطبيق مش بيحسبه',
  'Fits: {0}, {1}, inside {2} of the {3} opening.':
      'يدخل: {0}، {1}، جوه {2} من فتحة {3}.',
  'Does not fit: {0}. {1}': 'مش بيدخل: {0}. {1}',
  'Not computed: the storey height is not entered.':
      'مش محسوب: ارتفاع الدور مش مدخل.',
  'The storey height is not entered in the building model.':
      'ارتفاع الدور مش مدخل في موديل المبنى.',
  'Does not fit: {0} needs more room than the opening gives.':
      'مش بيدخل: {0} محتاج مساحة أكتر من اللي الفتحة بتديها.',
  // A stair the space refused: the detailing says so instead of indexing an
  // empty list of flights.
  'This stair is not detailed: it does not fit the space available. {0}':
      'السلم ده مش مفصل: مش بيدخل في المساحة المتاحة. {0}',
  'THE 2025 PRINT HAS NO DESIGN CLAUSE FOR STAIRS. The flight is designed as a one-way solid slab under 6-2-1-1-1, 6-2-1-2 and 6-2-1-3. Nothing here is a code check for a stair, and no clause is cited that those slab clauses do not say.': 'مطبوع \u20682025\u2069 ليس فيه بند تصميم للسلم. والقلبة تصمم كبلاطة مصمتة باتجاه واحد تحت \u20686-2-1-1-1\u2069 و\u20686-2-1-2\u2069 و\u20686-2-1-3\u2069. ولا شيء هنا فحص كودي لسلم، ولا يستشهد ببند لا تقوله بنود البلاطات دي.',
  'The live load is taken on the plan projection, as the code states it. The reference applies cos to the inclined surface, which is 13.6 percent lower at 30 degrees; that is a different reading and it is not applied here.': 'الحمل الحي مأخوذ على المسقط الأفقي، كما ينص الكود. والمرجع يضرب في جيب تمام الزاوية على السطح المائل، وهذا أقل ب\u206813.6\u2069٪ عند \u206830\u2069 درجة؛ وهو قراءة مختلفة ولا يطبق هنا.',
  'Where the numbers come from: the executive regulations of the Egyptian unified building law 119/2008, article 104, read from a free published copy of the regulation, not from an official print. The numbers agree with what engineers work to; formal verification needs the paper edition. They are building regulations, not a design code: the design clauses are ECP 203 below, and the two are kept apart on this screen and on the sheet.': 'من أين جاءت الأرقام: اللائحة التنفيذية لقانون البناء الموحد المصري رقم \u2068119\u2069 لسنة \u20682008\u2069، المادة \u2068104\u2069، مقروءة من نسخة منشورة مجانية للائحة لا من مطبوع رسمي. والأرقام متسقة مع ما يعمل به المهندسون؛ والتحقق الرسمي يحتاج نسخة ورقية. وهي اشتراطات بنائية لا كود تصميم: بنود التصميم هي \u2068203\u2069 أدناه، والاثنان مفصولان على هذه الشاشة وعلى اللوحة.',
  'The building code is the executive regulations of the Egyptian unified building law 119/2008, article 104: the going not less than 270 mm, the riser not more than 170 mm, not more than 14 risers before a landing of at least four goings, 2.10 m of clear height over any step, and the stair width by the number of units on the floor. The comfort relation 2R + T is practice: no clause of the code states it, and it is labelled practice wherever it is printed.': 'كود البناء هو اللائحة التنفيذية لقانون البناء الموحد المصري رقم \u2068119\u2069 لسنة \u20682008\u2069، المادة \u2068104\u2069: النائمة لا تقل عن \u2068270\u2069 مم، والقائمة لا تزيد عن \u2068170\u2069 مم، ولا يزيد عدد الدرجات المتوالية عن \u206814\u2069 درجة تليها صدفة لا يقل عرضها عن أربع نوائم، والارتفاع الصافي فوق أي درجة \u20682.10\u2069 م، وعرض السلم بحسب عدد الوحدات في الدور. وعلاقة الراحة \u20682R + T\u2069 أصل تفصيل: لا بند في الكود ينص عليها، وتكتب «أصل تفصيل» حيث تطبع.',
  'The 2025 print has no design clause for stairs. The flight is designed as a one-way solid slab under 6-2-1-1-1, 6-2-1-2 and 6-2-1-3, which is what his own sheet does and what this screen does. No clause is cited here that the sheet does not cite.': 'مطبوع \u20682025\u2069 ليس فيه بند تصميم للسلم. والقلبة تصمم كبلاطة مصمتة باتجاه واحد تحت \u20686-2-1-1-1\u2069 و\u20686-2-1-2\u2069 و\u20686-2-1-3\u2069، وهو ما يفعله شيتك وما تفعله هذه الشاشة. ولا يستشهد هنا ببند لا يستشهد به الشيت.',
  'The views disagree about the direction of travel, so this drawing is wrong.':
      'اللوحات مختلفة في اتجاه الصعود، فالرسمة غلط.',
  'The plan arrow, the side view slope and the elevation flights are drawn from one geometry, so the three cannot disagree: a test reads the direction out of all three and fails when they differ.': 'سهم المسقط وميل السايد فيو وقلبات الإليفيشن مرسومة من هندسة واحدة، فلا يمكن أن تختلف الثلاثة: فيه تست بيقرأ الاتجاه من التلاتة ويفشل لو اختلفوا.',
  'The stair is laid out from the space, not from a waist typed first: change the opening or the storey height and the riser, the going, the flights and the landing all follow.': 'السلم بيتحدد من المساحة، مش من سماكة مكتوبة الأول: غير الفتحة أو ارتفاع الدور، وتتبعه القائمة والنائمة والقلبات والبسطة.',
  // Charts — the interaction room
  'Charts': 'الرسومات البيانية',
  'Interaction, live': 'تفاعل حي مع التصميم',
  'CHARTS / INTERACTION': 'الرسومات البيانية / التفاعل',
  // The eyebrow of a sheet names the module and the tab under it. These are
  // the ones the screens that moved to the shared bar needed: an eyebrow with
  // no entry here reads as English inside an Arabic app.
  'ANALYSIS / ONE FRAME PER GRID LINE': 'التحليل / إطار واحد لكل محور',
  'BUILDING / THE MODEL IN THREE DIMENSIONS': 'المبنى / الموديل ثلاثي الأبعاد',
  'GEOTECH / BOREHOLES AND FOUNDATION RECOMMENDATION':
      'الجسات / التوصية وتوصية الأساس',
  'INPUTS / THE PROJECT NUMBERS': 'المدخلات / أرقام المشروع',
  'NEW PROJECT / A NAME AND A PLACE': 'مشروع جديد / اسم ومكان',
  'PANEL TABLE / BY PANEL': 'جدول البلاطات / بلاطة ببلاطة',
  'ABOUT / OWNERSHIP AND LICENCE': 'عن التطبيق / الملكية والترخيص',
  'BEAM LINE / NOT DESIGNED': 'كمرة / مش مصممة',
  'LIVE': 'حي',
  'COLUMN M–N': 'العمود ⁦M–N⁩',
  'BIAXIAL': 'ثنائي الاتجاه',
  'INSIDE': 'جوه',
  'OUTSIDE': 'بره',
  'OUTSIDE BY': 'بره بنسبة',
  'The section carries at this axial': 'المقطع بيشيل عند الحمل ده',
  'axial capacity': 'قدرة الحمل المحوري',
  'The axial alone is over the capacity': 'الحمل المحوري لوحده أعلى من القدرة',
  'against': 'مقابل',
  'Raw demand': 'الطلب الخام',
  'shown, not used for the verdict': 'معروض، ومش بيحكم',
  'THE SECTION THE CURVE IS DRAWN FOR': 'المقطع اللي المنحنى مرسوم عليه',
  'b (mm)': 'b، مم',
  'h (mm)': 'h، مم',
  'bars': 'عدد الأسياخ',
  'ring': 'التسليح',
  'steel': 'الحديد',
  'Back to the row': 'ارجع لسطر الجدول',
  'More steel': 'زيادة التسليح',
  'A bigger section': 'مقطع أكبر',
  'carries': 'بيشيل',
  'utilisation': 'الاستغلال',
  'row utilisation': 'استغلال السطر',
  'governed by': 'بيحكم فيه',
  'the axial': 'الحمل المحوري',
  'the biaxial chord': 'الخط الثنائي',
  'biaxial chord': 'الخط الثنائي',
  'demand': 'الطلب',
  'over': 'زيادة',
  'the curve is drawn for': 'المنحنى مرسوم على',
  'the row is': 'والسطر',
  'is over the code maximum': 'أعلى من حد الكود',
  'the steel ceiling': 'حد الحديد',
  'ceiling': 'الحد',
  'UNBUILDABLE': 'مش قابل للتنفيذ',
  'UNDER-MINIMUM': 'أقل من الحد الأدنى',
  'The moment is printed once, as the diagram\'s own read at this axial: the closed form at the solved depth comes to a different last digit, and two numbers for one state on one screen is worse than one number read off the drawing.': 'العزم مطبوع مرة واحدة، كقراءة الرسمة عند نفس المحور: الصيغة المقفولة عند العمق المحلول بتطلع رقم مختلف في آخر خانة، ورقمين لحالة واحدة على شاشة واحدة أسوأ من رقم واحد مقروء من الرسمة.',
  'AT CAPACITY': 'على القدرة بالظبط',
  'SAGGING': 'ساج',
  'HOGGING': 'هوج',
  'at': 'عند',
  'under': 'أقل من',
  'maximum, not a solution': 'الحد الأقصى — مش حل',
  'BEAMS': 'الكمرات',
  "No walls in this project yet: the diagram is the wall's, so there is nothing to draw.":
      'مفيش حوائط في المشروع ده لسه: المنحنى منحنى الحائط، فمفيش حاجة تترسم.',
  "The wall's moment route is the column section (cl. 6-4-2 to 6-4-6). Shear is not on this diagram: section 6-5 has one clause for it and no screen computes it.": 'مسار العزم للحائط هو مقطع العمود (⁦6-4-2⁩ ل⁦6-4-6⁩). والقص مش على الرسم ده: القسم ⁦6-5⁩ فيه بند واحد له، ومفيش شاشة بتحسبه.',
  'the section carries at this axial': 'المقطع بيشيل عند الحمل ده',
  'sagging': 'ساج',
  'hogging': 'هوج',
  'spacing': 'المسافة',
  'As,min': 'أقل حديد',
  'the section is full at': 'المقطع بيتملي عند',
  'steel outside the minimum and maximum': 'الحديد بره الحد الأدنى والأقصى',
  'concrete alone': 'الخرسانة لوحدها',
  'ceiling (Eq 4-27)': 'الحد الأعلى (⁦4-27⁩)',
  'No beam lines in this project yet.': 'مفيش خطوط كمرات في المشروع ده لسه.',
  "the ring is the engine's, from this section and this load":
      'التسليح من المحرك، من المقطع والحمل دول',
  'raised for slenderness and the minimum eccentricity, which is what the row checks':
      'مرفوع للنحافة وللانحراف الأدنى، وده اللي السطر بيفحصه',
  'the axial alone is': 'الحمل المحوري لوحده',
  'the axial is': 'الحمل المحوري',
  'its capacity': 'من قدرته',
  'the chord is the biaxial check; the row is governed by':
      'الخط هو فحص الاتجاهين؛ والسطر بيحكم فيه',
  'this chord': 'الخط ده',
  'inside at': 'جوه عند',
  'still outside at': 'لسه بره عند',
  'margin': 'هامش',
  'group': 'مجموعة',
  'section': 'مقطع',
  'inside': 'جوه',
  'still outside': 'لسه بره',
  'Nothing on the grid tried brings it inside: the axial itself is over.': 'مفيش حاجة في المدى اللي جربته بترجعه جوه: الحمل المحوري نفسه أعلى من القدرة.',
  'the chord is the check the row runs': 'الخط ده هو الفحص اللي السطر بيعمله',
  'M': 'عزم',
  'N': 'محوري',
  // Walls
  'No walls in this project yet: these four are the demo set, and they are not his building.': 'لا حوائط في هذا المشروع بعد: الأربعة الظاهرة هي مجموعة تجريبية، وليست مبناه.',
  'The list opens on the wall that needs attention first. A wall can clear its capacity by Eq 6-56 and still fail the moment route, and the row shows both rather than one summary.': 'القائمة تفتح على الحائط الذي يحتاج الانتباه أولا. والحائط قد يجتاز فحص قدرته بمعادلة \u20686-56\u2069 ويظل راسبا في مسار العزم، والسطر يعرض الاثنين لا خلاصة واحدة.',
  'In-plane shear is not computed. Section 6-5 has one shear clause, 6-5-3-6 (p 6-64), and it is for walls treated as plain concrete, waived when the horizontal shear is under 0.25 of the axial or the working shear stress is under 0.40 N/mm2. Nothing on this screen is a shear pass for a reinforced wall.': 'القص في المستوى غير محسوب. البند \u20686-5\u2069 فيه بند قص واحد، \u20686-5-3-6\u2069 (ص \u20686-64\u2069)، وهو لحائط يعامل كخرسانة عادية، ويعفى منه إذا كان القص الأفقي أقل من \u20680.25\u2069 من المحوري أو إجهاد القص العامل أقل من \u20680.40\u2069 نيوتن/مم². ولا شيء في هذه الشاشة يمثل نجاحا في القص لحائط مسلح.',
  'The design alternates between two sizes on {0}: the moments solved on the smaller size ask for the larger, and on the larger they ask for the smaller. Each is held at the larger of its pair, which carries its own demand.': 'التصميم يتراوح بين مقاسين عند {0}: العزوم المحلولة على المقاس الأصغر تطلب الأكبر، وعلى الأكبر تطلب الأصغر. وكل منها مثبت على الأكبر من الزوجين، وهو الذي يحمل طلبه.',
  'the share of W_av the beams spanning the short way take':
      'نصيب الكمرات اللي شغالة في الاتجاه القصير من ⁦W_av⁩',
  'alpha + beta = 1 by the formula, not by the code':
      'ألفا + بيتا = 1 بالمعادلة، مش بالكود',
  'q_u': 'q_u',
  'q_umax': 'q_umax',
  'Every group is REVIEW for one reason, and it is the cover, not the section: {0} mm provided against the {1} mm \u2068جدول ⁦2-28⁩\u2069 asks at {2} h. The arithmetic of each section passes; the cover is short.': 'كل مجموعة مراجعة لسبب واحد، وهو الغطاء لا المقطع: {0} مم مقدمة مقابل {1} مم يطلبها جدول ⁦2-28⁩ عند {2} ساعة. وحساب كل مقطع سليم؛ والغطاء أقل.',
  'Every group is REVIEW for one reason, and it is the cover, not the section: {0} mm provided against the {1} mm \u2068جدول 2-28\u2069 asks at {2} h. The arithmetic of each section passes; the cover is short.': 'كل مجموعة مراجعة لسبب واحد، وهو الغطاء لا المقطع: {0} مم مقدمة مقابل {1} مم يطلبها جدول 2-28 عند {2} ساعة. وحساب كل مقطع سليم؛ والغطاء أقل.',
  // The wall's place in the plan
  'WHERE IT STANDS': 'مكانه في المسقط',
  'From one point to the other, in metres on the plan. A wall runs along one grid line, so the two x values match or the two y values do. A wall with no place here is designed as before and not drawn in the 3D.': 'من نقطة إلى النقطة التانية، بالأمتار على المسقط. والحائط يمشي على خط شبكة واحد، فقيمتا x متساويتان أو قيمتا y متساويتان. والحائط اللي مفيش له مكان هنا بيتصمم زي الأول ومش بيترسم في المجسم.',
  'from x': 'من x',
  'from y': 'من y',
  'to x': 'إلى x',
  'to y': 'إلى y',
  'Place it on the grid': 'حطه على الشبكة',
  'a suggestion from the grid, not a measurement': 'اقتراح من الشبكة، مش قياس',
  'place': 'المكان',
  'Not drawn in the 3D: this wall has no place in the plan yet. Give it where it stands, and the model draws it there.': 'مش مرسوم في المجسم: الحائط ده لسه مفيش له مكان في المسقط. حدد مكانه، والمجسم هيرسمه هناك.',
  // The 3D view
  "This cap is the app's own, designed from the numbers the cap screen holds, not from his sheet: his file's cap sheet has C7 length, C8 width, C9 depth and C24 pile count, and nothing here reads them. Change the cap on its own screen and these bars follow; they do not follow his file.": 'هذه الهامة من التطبيق نفسه، مصممة من الأرقام التي تحتفظ بها شاشة الهامة، وليس من شيته: ورقة الهامة في ملفه فيها \u2068C7\u2069 الطول و\u2068C8\u2069 العرض و\u2068C9\u2069 العمق و\u2068C24\u2069 عدد الخوازيق، ولا شيء هنا يقرأها. غير الهامة في شاشته تتبع هذه الأسياخ؛ ولا تتبع ملفه.',
  "This is the app's default combined-footing input, not a footing in the building: no file is open, so nothing here is his. His file does carry a combined-footing sheet, and opening it makes these bars his footing.": 'هذا مدخل القاعدة المشتركة الافتراضي داخل التطبيق، وليس قاعدة في المبنى: لا ملف مفتوح، فلا شيء هنا له. وملفه فيه ورقة قاعدة مشتركة، وفتحها يجعل هذه الأسياخ قاعدته.',
  'Nothing is removed from the model and nothing is added to it: every column, beam and floor you entered is drawn where you put it, with the opening in the bay you marked for the stair.': 'لا شيء محذوف من المجسم ولا شيء مضاف إليه: كل عمود وكمرة وبلاطة أدخلتها مرسومة في مكانها، مع الفتحة في البيارة اللي علمتها للسلم.',
  'Nothing is removed from the model and nothing is added to it: every column, beam and floor you entered is drawn where you put it. No bay is marked for the stair, so no opening is drawn.': 'لا شيء محذوف من المجسم ولا شيء مضاف إليه: كل عمود وكمرة وبلاطة أدخلتها مرسومة في مكانها. مفيش بيارة معلمة للسلم، فمفيش فتحة مرسومة.',
  'nothing in the app or in his sheet checks the section where a bar stops: clause 4-2-5-3 item b, Eq[4-68], printed 4-54, requires q_u <= (2/3)(q_cu cracked + q_su) at that section, stirrups there of at least A_st = 0.40 b s / f_y, and extra stirrups at d/(8 beta) over three-quarters of the depth beyond the stop. None of it is computed, so no cut-off in this set is verified against it': 'لا شيء في التطبيق ولا في شيمته يفحص القطاع الذي يتوقف عنده السيخ: البند \u20684-2-5-3\u2069 فقرة ب، معادلة \u20684-68\u2069، في الصفحة المطبوعة \u20684-54\u2069، يشترط \u2068q_u ≤ (2/3)(q_cu cracked + q_su)\u2069 عند ذلك القطاع، وكانات هناك لا تقل عن \u2068A_st = 0.40 b s / fy\u2069، وكانات إضافية بمسافة \u2068d/(8 beta)\u2069 على ثلاثة أرباع العمق بعد التوقف. ولا شيء من ذلك محسوب، فلا توقف في هذه المجموعة متحقق منه أمامه.',
  '4-2-5-4-1, item e, printed 4-58, forbids lap splices entirely in a member under axial tension: those bars must be welded or mechanically coupled, staggered at least 750 mm apart. It is a prohibition, not a length, so no lap in this set can satisfy it by being longer': 'الفقرة ه من \u20684-2-5-4-1\u2069 في الصفحة المطبوعة \u20684-58\u2069 تمنع وصلات التراكب منعا تاما في عضو تحت شد محوري: تلك الأسياخ تلحم أو توصل ميكانيكيا، ومتدرجة بفاصل لا يقل عن \u2068750\u2069 مم. وهو منع لا طول، فلا وصلة تراكب في هذه المجموعة تفي به بأن تطول.',
  'Every bond length here is above the floor the same chapter sets for a deformed bar in 4-2-5-1, printed 4-51, the greater of 40 phi and 300 mm, so the floor governs no row on this page. The same page allows a bond length in a flexural member to be shortened in the ratio of steel required to steel provided, and no such credit is taken on any row.': 'كل طول تماسك هنا أعلى من الحد الأدنى الذي يضعه الفصل نفسه للسيخ المضلع في الصفحة المطبوعة \u20684-51\u2069، وهو الأكبر من \u206840 phi\u2069 و\u2068300\u2069 مم، فلا يحكم هذا الحد أي سطر في هذه الصفحة. والصفحة نفسها تسمح بتقصير طول التماسك في عضو معرض للانحناء بنسبة الحديد المطلوب إلى الحديد المقدم، ولا يؤخذ أي خصم من هذا النوع في أي سطر.',
  'no column lap is computed anywhere: the sheet\'s Lap column (J on Schedules) is a dash in all twelve column rows, and the app has only a quantity expression that adds 1040 mm a bar. The code asks a tension splice of 1.3 L_d = 1040 mm at φ16 (4-2-5-4-1, item c on printed 4-58), and a column cast in stages needs one. Nothing in either product provides it, so it is recorded here rather than added silently': 'لا وصلة عمود محسوبة في أي مكان: عمود «طول التراكب» في الشيت \u2066(العمود J في Schedules)\u2069 شرطة في صفوف الأعمدة الاثني عشر كلها، والتطبيق عنده تعبير كميات فقط يضيف \u20681040\u2069 مم لكل سيخ. والكود يطلب وصلة شد \u20681.3 L_d\u2069 = \u20681040\u2069 مم عند φ\u206816\u2069 (البند \u20684-2-5-4-1\u2069 فقرة ج في الصفحة المطبوعة \u20684-58\u2069)، والعمود المصبوب على مراحل يحتاجها. ولا أحد من المنتجين يوفرها، فتسجل هنا بدل أن تضاف صامتة.',
  'The steel above is the schedule\'s: the column height with no splice. His sheet\'s own cached cell for this row reads {0} kg of main steel, because its quantity expression carries a {1} mm a bar term that its Lap column leaves blank.': 'الحديد أعلاه هو حديد جدول التسليح: ارتفاع العمود بلا وصلة. أما الخلية المخزنة في شيته لهذا الصف فتقرأ \u2068{0}\u2069 كجم حديد رئيسي، لأن تعبير الكميات عنده يحمل حدا \u2068{1}\u2069 مم لكل سيخ تركه عمود «طول التراكب» فارغا.',
  'Link length: two sides each way inside a {0} mm cover, plus a 10 d hook at each end, the same rule the column engine uses for its stirrups, plus the quarter turn of each hook at the bend diameter the hook table on printed 4-52 gives for the bar: 6 phi under 25 mm, 8 phi at 25 mm and above.': 'طول الكانة: ضلعان في كل اتجاه داخل غطاء \u2068{0}\u2069 مم، زائد جنش \u206810 d\u2069 في كل طرف، وهي نفس القاعدة التي يستخدمها محرك الأعمدة لكاناته، زائد ربع لفة في كل جنش بقطر الانحناء الذي يعطيه جدول الجنشات في الصفحة المطبوعة \u20684-52\u2069 للسيخ: \u20686 phi\u2069 تحت \u206825\u2069 مم، و\u20688 phi\u2069 عند \u206825\u2069 مم وأكثر.',
  'Column splice  proposed': 'وصلة العمود: مقترحة',
  "This cap is the app's sample input, not a cap in the building. His file does carry a cap sheet, and the pile-cap screen reads its length, width, depth and pile count from C7, C8, C9 and C24; this schedule does not read those cells yet, so these bars are the engine's answer for the sample and do not pass for his cap.": 'هذه الهامة هي مدخل العينة داخل التطبيق، وليست هامة في المبنى. ملفه فيه ورقة هامة بالفعل، وشاشة الهامة تقرأ طولها وعرضها وسماكتها وعدد الخوازيق من \u2068C7\u2069 و\u2068C8\u2069 و\u2068C9\u2069 و\u2068C24\u2069؛ وهذا الجدول لا يقرأ تلك الخلايا بعد، فالأسياخ هنا جواب المحرك على العينة ولا تصلح لهامته.',
  "This is the app's default combined-footing input, not a footing in the building. His file carries a combined-footing sheet, and the footing screen reads its stored cells from C7 to C45; this schedule does not read them yet, so these bars are the engine's answer for the default and do not pass for his footing.": 'هذا مدخل القاعدة المشتركة الافتراضي داخل التطبيق، وليس قاعدة في المبنى. ملفه فيه ورقة قاعدة مشتركة، وشاشة القاعدة تقرأ خلاياها المخزنة من \u2068C7\u2069 إلى \u2068C45\u2069؛ وهذا الجدول لا يقرأها بعد، فالأسياخ هنا جواب المحرك على الافتراضي ولا تصلح لقاعدته.',
  'The rows are rounded; the total is computed from the unrounded values.':
      'الصفوف مقربة، والإجمالي محسوب من القيم غير المقربة.',
  "The steel above is the schedule's: the column height, with the splice carried on its own line. His sheet's own cached cell for this row reads {0} kg of main steel.": 'الحديد أعلاه هو حديد جدول التسليح: ارتفاع العمود، والوصلة على سطرها المستقل. أما الخلية المخزنة في شيته لهذا الصف فتقرأ \u2068{0}\u2069 كجم حديد رئيسي.',
  'the allowance in his sheet, as a row of its own':
      'سماح الهدر في شيته، كسطر مستقل',
  'The percentages are his, from the Tables sheet, and they are shown rather than applied: no cut length above is inflated by them.': 'النسبتان من عنده، من ورقة «جداول ⁦Tables⁩»، وتعرضان ولا تطبقان: لا طول قص أعلاه مرفوع بهما.',
  'With his 8% waste': 'بالهدر 8٪ عنده',
  'his allowance on steel, {0}% of the steel in these rows: {1} kg. The percentage is cell Tables!C81, and it is not folded into any element row above': 'سماح الهدر عنده على الحديد، \u2068{0}\u2069٪ من الحديد في هذه الصفوف: \u2068{1}\u2069 كجم. النسبة في الخلية \u2068Tables!C81\u2069، ولا تدمج في أي صف عنصر أعلاه.',
  'his allowance on concrete, {0}%, is cell Tables!C82. No row in this set carries a concrete volume, so there is nothing here for the percentage to act on': 'سماح الهدر عنده على الخرسانة، \u2068{0}\u2069٪، في الخلية \u2068Tables!C82\u2069. ولا صف في هذه المجموعة يحمل حجم خرسانة، فلا شيء هنا تعمل عليه النسبة.',
  'NOT IN THIS BUILDING - SAMPLE INPUT, NOT COUNTED':
      'خارج هذا المبنى — مدخلات عينة، غير محسوبة',
  'total excludes': 'الإجمالي لا يشمل',
  'sample elements': 'عناصر عينة',
  '{0} sample elements, {1} kg - not in the figure above': '\u2068{0}\u2069 عناصر عينة، \u2068{1}\u2069 كجم — غير داخلة في الرقم أعلاه',
  "These are the app's sample or default inputs, not elements of this building. His file carries their sheets and their screens read them; this schedule does not read those cells yet, so these bars are the engine's answer for the sample and are not priced against this building.": 'هذه مدخلات عينة أو قيم افتراضية داخل التطبيق، وليست عناصر في هذا المبنى. ملفه فيه أوراقها وشاشاتها تقرأها؛ وهذا الجدول لا يقرأ تلك الخلايا بعد، فالأسياخ هنا جواب المحرك على العينة ولا تسعر على هذا المبنى.',
  "the chooser's call from the engine's steel each face, {0} mm² in all, {6} mm² a metre over the {4} m length: phi {1} at {2} mm, {3} bars a face over the {4} m length, both faces. The area the call puts in is {5} mm², which is what the engine asked for or more": 'نداء المختار من حديد المحرك في كل وجه، \u2068{0}\u2069 مم² إجمالا، و\u2068{6}\u2069 مم² للمتر على طول \u2068{4}\u2069 م: φ\u2068{1}\u2069 بمسافة \u2068{2}\u2069 مم، و\u2068{3}\u2069 أسياخ في الوجه على طول \u2068{4}\u2069 م، في الوجهين. والمساحة التي يضعها النداء \u2068{5}\u2069 مم²، وهي ما طلبه المحرك أو أكثر.',
  'total excludes {0} sample elements: their {1} kg is printed in the block under the list, not counted here': 'الإجمالي لا يشمل \u2068{0}\u2069 عناصر عينة: \u2068{1}\u2069 كجم مطبوعة في البلوك أسفل القائمة، غير محسوبة هنا',
  'Counted': 'محسوبة',
  'Counted so far': 'المحسوب حتى الآن',
  "This is the steel that has been counted, not the building's steel: {0} of {1} elements carry no count yet ({2})": 'هذا هو الحديد الذي حسب، لا حديد المبنى: \u2068{0}\u2069 من \u2068{1}\u2069 عناصر ليس لها عدد بعد (\u2068{2}\u2069)',
  "the stair engine's own mark: {0}": 'علامة محرك السلم نفسه: \u2068{0}\u2069',
  "the stair engine's own note: {0}": 'ملاحظة محرك السلم نفسه: \u2068{0}\u2069',
  'per stair, {0} flights, {1} m floor to floor, {2} mm riser and {3} mm going': 'للسلم الواحد، \u2068{0}\u2069 قلبة، \u2068{1}\u2069 م من بلاطة لبلاطة، قائمة \u2068{2}\u2069 mm ونائمة \u2068{3}\u2069 mm',
  'REVIEW: {0} - {1}': 'مراجعة: \u2068{0}\u2069 - \u2068{1}\u2069',
  "The stair is the app's own stair input: {0} m floor to floor, a {1} m opening, {2} mm riser and {3} mm going, fcu {4} and fy {5}, phi {6} at {7} mm cover. It is not read from the project file yet, so these are the module's own numbers and not a stair typed from this building.": 'السلم على مدخلات التطبيق نفسه: \u2068{0}\u2069 م من بلاطة لبلاطة، فتحة \u2068{1}\u2069 م، قائمة \u2068{2}\u2069 مم ونائمة \u2068{3}\u2069 مم، \u2068fcu {4}\u2069 و\u2068fy {5}\u2069، φ\u2068{6}\u2069 بغطاء \u2068{7}\u2069 مم. وهو لا يقرأ من ملف المشروع بعد، فهذه أرقام الموديول نفسه وليست سلما مكتوبا من هذا المبنى.',
  'The cover is {0} mm, the greater of the fire requirement {1} mm at {2} hours ({3}) and the durability one {4} mm, from the cover module the columns and footings read. Cover is measured to the outside of the links.': 'الغطاء \u2068{0}\u2069 مم، وهو الأكبر بين طلب الحريق \u2068{1}\u2069 مم عند \u2068{2}\u2069 ساعة (\u2068{3}\u2069) والغطاء المطلوب من الظروف البيئية \u2068{4}\u2069 مم، من موديول الغطاء الذي تقرأ منه الأعمدة والقواعد. والغطاء يقاس إلى خارج الكانات.',
  "fcu {0} and fy {1} are the app's own values for every element in this set: no fcu is read from the project file yet, and the stair was carrying the engine's own 25 until it was given the same concrete as the rest.": '\u2068fcu {0}\u2069 و\u2068fy {1}\u2069 هما قيم التطبيق لكل عنصر في هذه المجموعة: لا يقرأ \u2068fcu\u2069 من ملف المشروع بعد، والسلم كان على \u206825\u2069 الخاصة بالمحرك حتى أعطي نفس خرسانة الباقي.',
  'The cover is {0} mm: the greater of the fire requirement {1} mm at {2} hours ({3}) and the durability one {4} mm, from the cover module the columns and footings read. Durability governs here. Cover is measured to the outside of the links.': 'الغطاء \u2068{0}\u2069 مم: الأكبر بين طلب الحريق \u2068{1}\u2069 مم عند \u2068{2}\u2069 ساعة (\u2068{3}\u2069) والغطاء المطلوب من الظروف البيئية \u2068{4}\u2069 مم، من موديول الغطاء الذي تقرأ منه الأعمدة والقواعد. والظروف البيئية هي الحاكمة هنا. والغطاء يقاس إلى خارج الكانات.',
  "The cover is {0} mm, and fire governs it: fire asks {1} mm at {2} hours ({3}). The durability value is not set, so no durability requirement is claimed and none competes with the fire one. The cover is the cover module's, the same module the columns and footings read, and it is measured to the outside of the links.": 'الغطاء \u2068{0}\u2069 مم، والحريق هو الحاكم: الحريق يطلب \u2068{1}\u2069 مم عند \u2068{2}\u2069 ساعة (\u2068{3}\u2069). وقيمة الظروف البيئية غير مسجلة، فلا يدعى غطاء من جدولها ولا ينافس طلب الحريق. والغطاء من موديول الغطاء، نفس الموديول الذي تقرأ منه الأعمدة والقواعد، ويقاس إلى خارج الكانات.',
  "The cover this stair would be built to is {0} mm, set by fire at {1} hours ({2}); the durability value is not set, so fire governs. It is the cover module's slab field, the same module the columns and footings read.": 'الغطاء الذي سيبنى عليه هذا السلم \u2068{0}\u2069 مم، حدد بالحريق عند \u2068{1}\u2069 ساعة (\u2068{2}\u2069)؛ وقيمة الظروف البيئية غير مسجلة، فالحريق هو الحاكم. وهو حقل البلاطة في موديول الغطاء، نفس الموديول الذي تقرأ منه الأعمدة والقواعد.',
  "the stair has no design to count because its space refuses it: {0}. The floor to floor is this building's own {1} m; the opening is the stair module's own {2} m, and no stair opening is read from the project yet, so the missing input is the opening, not the steel": 'السلم ليس له تصميم يحسب لأن فضاؤه يرفضه: \u2068{0}\u2069. ومنسوب الدور هو منسوب هذا المبنى \u2068{1}\u2069 م؛ والفتحة هي فتحة موديول السلم \u2068{2}\u2069 م، ولا تقرأ فتحة سلم من المشروع بعد، فالمدخل الناقص هو الفتحة لا الحديد.',
  "fcu {0} and fy {1} are the app's own values for every element in this set: no fcu is read from the project file yet.": '\u2068fcu {0}\u2069 و\u2068fy {1}\u2069 هما قيم التطبيق لكل عنصر في هذه المجموعة: ولا يقرأ \u2068fcu\u2069 من ملف المشروع بعد.',
  'the waste allowance, as a row of its own': 'سماح الهدر، كسطر مستقل',
  "the steel waste allowance, {0}% of the steel in these rows: {1} kg. The percentage is the app's own input - practice, not a code value - and it is not folded into any element row above": 'سماح هدر الحديد، \u2068{0}\u2069٪ من الحديد في هذه الصفوف: \u2068{1}\u2069 كجم. والنسبة مدخل التطبيق نفسه — ممارسة لا قيمة كود — ولا تدمج في أي صف عنصر أعلاه.',
  "the concrete waste allowance, {0}%, is the app's own input - practice, not a code value. No row in this set carries a concrete volume, so there is nothing here for the percentage to act on": 'سماح هدر الخرسانة، \u2068{0}\u2069٪، مدخل التطبيق نفسه — ممارسة لا قيمة كود. ولا صف في هذه المجموعة يحمل حجم خرسانة، فلا شيء هنا تعمل عليه النسبة.',
  'The percentages are practice, stated as practice, and they are shown rather than applied: no cut length above is inflated by them.': 'النسبتان ممارسة، مذكورتان كممارسة، وتعرضان ولا تطبقان: لا طول قص أعلاه مرفوع بهما.',
  "a LAP splice at each casting joint, two laps a bar: 1.3 L_d from 4-2-5-4-1 item ج on printed 4-58, computed at this group's own φ{0}. L_d at φ{0}, fcu 30 and fy 400 is {1} mm, so the splice is {2} mm and the two laps are {3} mm of bar. The sheet carries one 1040 mm for every diameter, which is this same rule at φ16 only": 'وصلة تراكب عند كل فاصل صب، وصلتان لكل سيخ: \u20681.3 L_d\u2069 من البند \u20684-2-5-4-1\u2069 فقرة ج في الصفحة المطبوعة \u20684-58\u2069، محسوبة عند φ\u2068{0}\u2069 الخاص بهذه المجموعة. و\u2068L_d\u2069 عند φ\u2068{0}\u2069 و\u2068fcu 30\u2069 و\u2068fy 400\u2069 هو \u2068{1}\u2069 مم، فالوصلة \u2068{2}\u2069 مم والوصلتان \u2068{3}\u2069 مم من السيخ.',
  'NO MATERIALS': 'لا مواد',
  'the project carries no concrete grade or no steel grade, so no steel is printed for that element':
      'المشروع لا يحمل رتبة خرسانة ولا رتبة حديد، فلا يطبع حديد لذلك العنصر',
  'the project is missing {0}, so no bar of this element can be designed from it and none is printed. Set the grade in the project, and this schedule fills itself from that one value': 'المشروع يفتقد \u2068{0}\u2069، فلا يمكن تصميم أي سيخ لهذا العنصر منه ولا يطبع شيء. اضبط الرتبة في المشروع، وهذا الجدول يمتلئ من تلك القيمة وحدها',
  'the concrete grade (fcu)': 'رتبة الخرسانة \u2066(fcu)\u2069',
  'the steel grade (fy)': 'رتبة الحديد \u2066(fy)\u2069',
  'Not entered: {0}. No footing is scheduled, because a footing is sized on a number the project does not hold: {1}. The bearing pressure comes from the soil report and the grades from the project, and both are entered on the footings screen. A pad printed on a value nobody entered is a pad for another building, so none is printed.': 'مش مدخلة: \u2068{0}\u2069. القاعدة مش هتتجدول، لأن القاعدة بتتقاس على رقم المشروع مش حامله: \u2068{1}\u2069. قدرة التحمل بتيجي من تقرير الجسات والرتب من المشروع، والاتنين بيتدخلوا من شاشة القواعد. قاعدة مطبوعة على قيمة محدش دخلها هي قاعدة لمبنى تاني، فمفيش قاعدة بتتطبع.',
  'Not entered: {0}. No cap is scheduled: the capacity is q_cup ~ sqrt(fcu / gamma_c) and the steel is As ~ 1/fy, so a cap without its grades has no bars to count. Enter them on the pile cap screen.': 'مش مدخلة: \u2068{0}\u2069. الهامة مش هيتجدول: قدرته بتعتمد على \u2068q_cup ~ sqrt(fcu / gamma_c)\u2069 وحديده على \u2068As ~ 1/fy\u2069، فهامة من غير رتب مفيش حديد يتعد. تدخلها من شاشة الهامة.',
  'Not entered: {0}. No combined footing is scheduled: its size comes from the soil report\'s bearing pressure and its steel from the two grades, and the project holds none of them for it yet.': 'مش مدخلة: \u2068{0}\u2069. القاعدة المشتركة مش هتتجدول: مقاسها بيجي من قدرة التحمل في تقرير الجسات وحديدها من الرتبتين، والمشروع مش حامل ولا واحدة منهم لسه.',
  'Not entered: {0}. No footing is designed while anything here is missing: the depth, the steel and the pressure all come from these values. Enter them on the {1} tab.': 'مش مدخلة: \u2068{0}\u2069. القاعدة مش هتتصمم وهي ناقصة: العمق والحديد والضغط كلهم خارجين من القيم دي. تدخلها من تبويب \u2068{1}\u2069.',
  'the bearing pressure from the soil report': 'قدرة التحمل من تقرير الجسات',
  'The storey height is entered as {0} m: it has to be a number above zero for the stair to be laid out':
      'ارتفاع الدور مكتوب ⁦{0}⁩ م: لازم يكون رقم أكبر من صفر عشان السلم يتوزّع',
  'the concrete grade f_cu': 'رتبة الخرسانة ⁦fcu⁩',
  'the steel grade f_y': 'رتبة الحديد ⁦fy⁩',
  'the dead to live load ratio, from the loads screen':
      'نسبة الأحمال الميتة إلى الحية، من صفحة الأحمال',
  'the footing haunch thickness': 'شطفة القاعدة',
  'The concrete grade is the project\'s, entered once and read by every element: it is on the slab screen with f_y. The cover is the cover module\'s, on the inputs screen. Enter the grade and the flight is designed; nothing here is designed on a default.': 'رتبة الخرسانة هي رتبة المشروع، تدخل مرة ويقرأها كل عنصر: هي على شاشة البلاطة مع ⁦fy⁩، والغطاء غطاء وحدة الغطاء على شاشة المدخلات. أدخل الرتبة فيصمم القلبة؛ ولا شيء هنا يصمم على قيمة افتراضية.',
  'No footing is designed yet: the depth, the steel and the pressure all come from these values. Enter them and the design appears; the haunch thickness is on the INPUTS tab.': 'مش مدخلة: \u2068{0}\u2069.\nلا تصمم قاعدة بعد: العمق والحديد والضغط كلها تأتي من هذه القيم. أدخلها فيظهر التصميم؛ وسمك الحوش على تبويب المدخلات.',
  'This stair is not detailed: {0} is not entered. The grade is the project\'s and the cover is the cover module\'s, so the stair waits for them rather than designing on a number of its own.': 'هذا السلم غير مفصل: \u2068{0}\u2069 غير مدخل. الرتبة رتبة المشروع والغطاء من وحدة الغطاء، فالسلم ينتظرهما بدل أن يصمم على رقم من عنده.',
  'No footing is scheduled, because a footing is sized on a number the project does not hold: {1}. The bearing pressure comes from the soil report and the grades from the project, and both are entered on the footings screen. A pad printed on a value nobody entered is a pad for another building, so none is printed.': 'مش مدخلة: \u2068{0}\u2069. لا تجدول قاعدة، لأن القاعدة تقدر على رقم لا يحمله المشروع: \u2068{1}\u2069. ضغط التحمل من تقرير التربة والرتب من المشروع، وكلاهما يدخل على شاشة القواعد. قاعدة تطبع على قيمة لم يدخلها أحد هي قاعدة لمبنى آخر، فلا تطبع.',
  'fcu {0} and fy {1} are this project\'s grades, the same two the beams and columns of this set are designed on.': 'fcu \u2068{0}\u2069 و fy \u2068{1}\u2069 هما رتبتا هذا المشروع، وهما نفس الرتبتين اللتين صممت عليهما كمرات وأعمدة هذا الجدول.',
  'fcu {0} and fy {1} are this project\'s grades: the same two the beams, columns and slabs of this set are designed on, not a stair default.': 'fcu \u2068{0}\u2069 و fy \u2068{1}\u2069 هما رتبتا هذا المشروع: نفس الرتبتين اللتين صممت عليهما كمرات وأعمدة وبلاطات هذا الجدول، لا قيمة افتراضية للسلم.',
  'elements counted': 'عناصر محسوبة',
  'of': 'من',
  'This is one schedule for {0} elements that are the same element: {1}. Their marks differ because their positions do, not because the bar does, so the count below is the count for one of them multiplied by {0}': 'هذا جدول واحد ل\u2068{0}\u2069 عناصر هي العنصر نفسه: \u2068{1}\u2069. علاماتهم مختلفة لأن مواضعهم مختلفة، لا لأن السيخ مختلف، فالعدد أدناه هو عدد واحد منهم مضروبا في \u2068{0}\u2069.',
  "the stair bars are chosen by the app's own stair engine; this row carries no length and no weight yet, because the stair's marks and their cut lengths are not wired into this schedule. That is a wiring gap, not a missing design; his workbook designs stairs on tab 29 «السلالم Stairs», a real design sheet that cites 6-2-1-1-1, 6-2-1-2 and 6-2-1-3 (pages 6-3 to 6-7) and returns a verdict, so this is a gap in the app, not a feature the product never had": 'أسياخ السلم يختارها محرك السلم داخل التطبيق؛ وهذا السطر لا يحمل طولا ولا وزنا بعد، لأن علامات السلم وأطوال قصها غير موصولة بهذا الجدول. وهذه فجوة توصيل، لا تصميم ناقص.',
  'the wall design produced no steel area, so there is nothing to choose a bar from':
      'تصميم الحائط لم ينتج مساحة حديد، فلا شيء يختار منه سيخ.',
  'The wall facing you is drawn open, and the flights are drawn through the structure so they can be seen. Nothing else is removed from the model.': 'الحائط المواجه لك مرسوم مفتوحا، والقلبات مرسومة عبر المنشأ حتى ترى. ولا شيء آخر محذوف من المجسم.',
  // Schedules
  'Bar lengths here carry no anchorage and no lap: his Ld table is not transcribed, so a length stops at the support and says so. Weights use his own d squared over 162.2. The row total counts the main bars only; the stirrups are printed with their spacing and their weight is not in the total.': 'أطوال الأسياخ هنا بلا تثبيت وبلا تراكب: جدول \u2068Ld\u2069 لم ينقل بعد، فالطول يتوقف عند الركيزة ويقول ذلك. والأوزان بمعادلة الشيت نفسه، مربع القطر على \u2068162.2\u2069. وإجمالي السطر يحسب الأسياخ الرئيسية فقط؛ الكانات مطبوعة بتباعدها ووزنها ليس في الإجمالي.',
  'The published size does not carry its own demand: at {0} × {1} mm the demand asks for {2} × {3} mm, and the capacity at the published size is {4} kN against a demand of {5} kN at that same size. The row below is a decision, not a result.': 'المقاس المنشور لا يحمل طلبه: عند {0} × {1} مم يطلب الحمل مقاسا {2} × {3} مم، وسعة المقاس المنشور {4} ⁦kN⁩ مقابل طلب {5} ⁦kN⁩ عند المقاس نفسه. والسطر التالي قرار، لا نتيجة.',
  'The size settled one grid step up: the damped step came to rest on a size whose own demand asked for the next step, and the loop took that step rather than publishing the size it rested on. What is printed is the size its demand asks for at that size.': 'استقر المقاس درجة شبكة واحدة أعلى: توقفت الخطوة المخمدة على مقاس يطلب طلبه الدرجة التالية، فأخذت الحلقة تلك الدرجة بدل أن تنشر المقاس الذي توقفت عنده. والمطبوع هو المقاس الذي يطلبه الحمل عنده.',
  // Slabs
  'bottom, short': 'سفلي، القصير',
  'Mark': 'العلامة',
  'Bar': 'السيخ',
  'Shape': 'الشكل',
  'Cut': 'طول القص',
  'No.': 'العدد',
  'Weight': 'الوزن',
  'Total': 'الإجمالي',
  'Cut lengths: a bottom bar is the span plus 0.75 Ld at each end, hooked (his Bars!I46); a top bar is span/4 plus 0.15 m past the support axis (his Bars!I42). Ld is his ladder, Bars!L39 and L40: 50 d at fcu 30, 1.3 on a top bar. The plan prints the total of each top mark, which is two strips, one at each support. Total {0} kg over {1} m² is {2} kg/m².': 'أطوال القص: السيخ السفلي يساوي البحر زائد \u20660.75 Ld\u2069 عند كل طرف مع خطاف \u2066(شيت الحديد I46)\u2069؛ والسيخ العلوي يساوي ربع البحر زائد \u20660.15\u2069 م بعد محور الركيزة \u2066(شيت الحديد I42)\u2069. و\u2066Ld\u2069 من سلم الشيت نفسه، L39 وL40: \u206650 d\u2069 عند \u2066fcu 30\u2069، ومضروب في \u20661.3\u2069 للسيخ العلوي. والمسقط يطبع إجمالي كل علامة علوية، وهي شريحتان، واحدة عند كل ركيزة. الإجمالي {0} كجم على {1} م² أي {2} كجم/م².',

  'top, short': 'علوي، القصير',
  'bottom, long': 'سفلي، الطويل',
  'top, long': 'علوي، الطويل',
  'Every bay here is at most {0} by {1} m, so L/S is {2} at the widest and all {3} panels are two-way. Each one is designed now: thickness from his own solid-slab expression, moments in both directions, steel in both directions, flexure and shear checked. Two routes are shown because they disagree, and the reason is stated on the panel: the code route of Eq 4-82 and Eq 6-8, and the plate coefficient table the workbook itself designs from, which is Table 6-1 of the 2025 print, clause 6-3-1-2, and applies here because the live load is {4} kN/m2 against the 5 kN/m2 limit the clause sets.': 'كل باكية هنا {0} في {1} م على الأكثر، أي L/S = {2} عند الأوسع، وعدد البلاطات {3} كلها باتجاهين. كل بلاطة مصممة الآن: السمك من تعبير الشيت نفسه للبلاطة المصمتة، والعزوم في الاتجاهين، والحديد في الاتجاهين، مع فحص الانحناء والقص. وتعرض طريقتان لأنهما تختلفان، والسبب مكتوب على البلاطة: طريقة الكود بمعادلتي \u20664-82\u2069 و\u20666-8\u2069، وجدول معاملات اللوحة الذي يصمم به الشيت نفسه، وهو جدول \u20686-1\u2069 من مطبوع \u2068203-2025\u2069، بند \u20686-3-1-2-6\u2069، وينطبق هنا لأن الحمل الحي {4} kN/m² مقابل \u20685\u2069 في البند.',
  'load {0} kN/m2, from the Loads screen':
      'الحمل {0} kN/m² من شاشة الأحمال',
  'A panel is designed as a one-way solid slab when its long span is at least twice its short span, which is his workbook\'s own rule, and as a two-way solid slab below it. Ribbed and flat slabs are still named as that type and left undesigned, with the reason, rather than given a number from an engine that does not cover them yet.': 'تصمم البلاطة كبلاطة مصمتة باتجاه واحد عندما يكون بحرها الطويل ضعف بحرها القصير على الأقل، وهي قاعدة الشيت نفسه، وباتجاهين لما دون ذلك. أما البلاطات المعصبة والمسطحة فتسمى بنوعها وتترك بلا تصميم مع ذكر السبب، بدل إعطائها رقما من محرك لا يغطيها بعد.',
  'CODE-VERIFIED: the plate coefficient table is ECP 203-2025 Table 6-1, clause 6-3-1-2, printed page 6-8; the divisors are Eq 6-7a/b/c and the closed forms Eq 6-8. His eleven alpha and beta pairs match the printed table and the divisors match the equations. The clause\'s limit is on the live load, not the factored load: 5 kN/m2 against this model\'s {6}, so every panel is inside it. The code equations give {0} and {1} sagging, the table gives {2} and {3}; the design takes the larger of the two in each direction, so the sagging steel is {4} and {5} mm2/m. The hogging steel comes from the table route alone, because the code route gives no support moment of its own.': 'متحقق من الكود: جدول معاملات اللوحة هو جدول \u20686-1\u2069 من \u2068203-2025 ECP\u2069، بند \u20686-3-1-2-6\u2069، صفحة \u20686-8\u2069 المطبوعة؛ والقواسم هي معادلات \u20686-7a/b/c\u2069 والصيغ المغلقة \u20686-8\u2069. أزواج ألفا وبيتا الأحد عشر في الشيت مطابقة للجدول المطبوع، والقواسم مطابقة للمعادلات. وحد البند على الحمل الحي لا على الحمل المصمم: \u20685\u2069 kN/m² مقابل {6} في هذا الموديل، فكل بلاطة داخلة فيه. معادلات الكود تعطي {0} و{1} سفلي، والجدول يعطي {2} و{3}؛ والتصميم يأخذ الأكبر منهما في كل اتجاه، فيكون حديد السفلي {4} و{5} مم²/م. أما حديد العلوي فيأتي من مسار الجدول وحده، لأن مسار الكود لا يعطي عزما للركيزة من عنده.',
  'one thickness': 'سمك واحد',
  'tap one for its checks': 'اضغط واحدة لعرض فحوصها',
  'Span, short': 'البحر القصير',
  'Span, long': 'البحر الطويل',
  'Thickness required / adopted': 'السمك المطلوب / المستخدم',
  'the share of w the short direction is designed for':
      'نصيب الحمل اللي الاتجاه القصير متصمم عليه',
  'the share of w the long direction is designed for':
      'نصيب الحمل اللي الاتجاه الطويل متصمم عليه',
  'Block sub-slab': 'البلاطة الفرعية للبلوك',
  'Bottom bars': 'أسياخ العصب السفلية',
  'every bar runs the whole span': 'كل الأسياخ بتمشي البحر كله',
  'Support state': 'حالة الاستناد',
  'Top steel at the support': 'الحديد العلوي عند الركيزة',
  'no support moment is designed without it': 'مفيش عزم ركيزة يتصمم من غيرها',
  'a simply supported panel has no support moment':
      'البلاطة المفصلة مالهاش عزم ركيزة',
  'moment coefficient, short direction': 'معامل عزم، الاتجاه القصير',
  'moment coefficient, long direction': 'معامل عزم، الاتجاه الطويل',
  'below one on every printed row': 'أقل من واحد في كل صف مطبوع',
  'exactly one: the whole load on the two directions':
      'بالظبط واحد: الحمل كله على الاتجاهين',
  'beta_p, Eq 4-82': 'βp، Eq 4-82',
  'alpha, beta, Eq 6-8': 'α و β، Eq 6-8',
  'M+ code route, short / long': '⁦M+⁩ بطريقة الكود، القصير / الطويل',
  'M+ table route, short / long': '⁦M+⁩ بالجدول، القصير / الطويل',
  'M+ design, short / long': '⁦M+⁩ للتصميم، القصير / الطويل',
  'M- design, short / long': '⁦M-⁩ للتصميم، القصير / الطويل',
  'Steel, short direction': 'حديد الاتجاه القصير',
  'Steel, long direction': 'حديد الاتجاه الطويل',
  'Bars, short direction': 'الأسياخ، الاتجاه القصير',
  'Bars, long direction': 'الأسياخ، الاتجاه الطويل',
  'Steel weight, provided': 'وزن الحديد المورد',
  'Deflection, L/t rule': 'الترخيم، قاعدة البحر/العمق',
  'Steel weight, required': 'وزن الحديد المطلوب',
  'Type': 'النوع',
  'two-way solid': 'مصمتة باتجاهين',
  'one-way solid': 'مصمتة باتجاه واحد',
  // Shell
  'Home': 'الرئيسية',
  'Projects': 'المشاريع',
  'Modules page': 'صفحة الموديولات',
  'Every screen this build has, in the order the sidebar offers them': 'كل شاشة في النسخة دي، بالترتيب اللي القايمة بتعرضه',
  'not wired yet': 'لسه مش موصولة',
  'Tools': 'الأدوات',
  'Settings': 'الإعدادات',
  'About': 'عن التطبيق',
  'Inputs': 'المدخلات',
  // The phone bill's steel block: the families, and the members folded under
  // each one. 'Family' is the head over the family column.
  // The beam comparison line: the same lines measured at the depth below the
  // slab, which is the method difference the sheet's number carries.
  'Beams, the depth below the slab only': 'الكمرات، العمق اللي تحت البلاطة بس',
  'the same lines at the depth below the slab: the strip over the beam counted once, in the slab': 'نفس الخطوط بالعمق اللي تحت البلاطة: الشريط اللي فوق الكمرة محسوب مرة واحدة، في البلاطة',
  // The slab's check row: the thickness the man entered, the thickness the
  // deflection route asks for, and the panel the two are compared on. Two
  // numbers from two sources was the defect; the row prints both so they can
  // be seen as one.
  'entered {0} mm · the clause asks {1} mm · the thinnest panel {2}': 'مدخل {0} مم · المطلوب بالبند {1} مم · أرفع بلاطة {2}',
  // The footings page's sliding and overturning card: which book the clause is
  // in, not only which year. The loads clauses are ECP 201/2012 and the
  // concrete ones are ECP 203-2025, and a reader told only the year looks for
  // the rest of the page in the wrong print.
  // Each Latin run is isolated: inside an Arabic line 'ECP 201/2012' reads as
  // '2012/ECP' and the clause number loses its dashes, so the card names the
  // wrong book in the wrong order.
  'The loads code ECP 201/2012 · cl 8-8-2-4 · p.151': 'كود الأحمال \u2066ECP 201/2012\u2069 · بند \u20668-8-2-4\u2069 · ص.\u2066151\u2069',
  'ECP 201, the loads code, has no 2025 print in the references this app reads: the clause is cited from the 2012 print, p.151': 'كود الأحمال \u2066ECP 201\u2069 مفيش منه طبعة \u20682025\u2069 في المراجع اللي التطبيق بيقرا منها: البند مستشهد بيه من طبعة \u20682012\u2069، ص.\u2066151\u2069',
  'Steel, by family': 'الحديد، بالعائلات',
  'Family': 'العائلة',
  'Columns': 'الأعمدة',
  'Beams': 'الكمرات',
  'Slabs': 'البلاطات',
  'Model': 'المجسم',
  'The building in 3D': 'المجسم ثلاثي الأبعاد',
  'Who made it': 'عن التطبيق ومن صنعه',
  'Units and the workbook': 'الوحدات وملف الإكسل',
  'The projects on this phone': 'المشاريع على الموبايل',
  'Every element in one place': 'كل العناصر مجمعة في مكان واحد',
  'N, Q, M and influence lines': 'قوى داخلية وخطوط تأثير',
  'Actions in the frame': 'الأفعال الداخلية في الإطار',
  'Frame loads, per member': 'أحمال الإطار لكل عضو',
  'Benchmark and the survey': 'الروبير والمساحة',
  'The grid from the plot': 'الشبكة من قطعة الأرض',
  'The drawing, on the grid': 'الرسم على الشبكة',
  'Area loads, computed': 'أحمال المساحات، محسوبة',
  'Hollow block, one way': 'بلوك مفرغ، اتجاه واحد',
  'One flight, one-way slab': 'قلبة واحدة، بلاطة باتجاه واحد',
  'Two columns on one base': 'عمودان على قاعدة واحدة',
  'Add project': 'ضيف مشروع',
  '{0} modules · {1} verified': '{0} موديول · {1} متحقق',
  '{0} modules': '{0} موديول',
  'Open': 'افتح',
  'Last edited {0}': 'آخر تعديل {0}',
  'Stairs': 'السلالم',
  'The building': 'المبنى',
  // The layout module is named after its own screen, 'Site layout' ->
  // 'توزيع الموقع'. 'المسقط' is already the Plan module's name, and two
  // modules reading the same word in the drawer is a list that cannot be
  // navigated by reading it.
  'Layout': 'توزيع الموقع',
  'drag to turn, pinch to zoom, and the plane cuts the building':
      'اسحب للدوران، وقرب بإصبعين، والمستوى يقطع المبنى',
  'whole': 'كامل',
  'All floors': 'كل الطوابق',
  'no column fails in this model': 'لا يوجد عمود راسب في هذا المجسم',
  '{0} columns fail and carry their number in the model':
      'الأعمدة الراسبة {0} وتحمل رقمها في المجسم',

  'Loads': 'الأحمال',
  'New project': 'مشروع جديد',
  // The reference building: a project that is designed the moment it opens, so
  // the page names it as a ready building and not as one he made.
  'Reference building - 15x12 m, 5 storeys': 'مشروع مرجعي — مبنى 15×12، 5 أدوار',
  'Reference building 15x12, 5 storeys': 'مشروع مرجعي — مبنى 15×12، 5 أدوار',

  // Home
  'CURRENT PROJECT': 'المشروع الحالي',
  // The long sentences five screens translate. They were left in English and the
  // audit caught them: every long sentence a screen translates is in here.
  'The moments are the elastic solution for this line: three-moment equation over its own spans, end supports pinned. The section is chosen here by the app from those moments, using his workbook\'s own flexure and shear formulas.': 'العزوم من الحل المرن للخط ده: معادلة العزوم الثلاثة على بحوره، والركائز الطرفية مفصلية. القطاع بيتختار هنا من التطبيق من العزوم دي، بقوانين الانحناء والقص اللي في الشيت بتاعه.',
  'Leave a field as it is and the engine\'s own value stands. Type one and it replaces the engine\'s for this row: the capacities, the steel and the utilisation are recomputed on yours.': 'سيب الخانة زي ما هي والقيمة بتاعة المحرك هي اللي تتحسب. اكتب فيها، وقيمتك تحل مكانها في الصف ده: المقاومة والحديد ونسبة الاستغلال بتتحسب على اللي كتبته.',
  'NOT VERIFIED - DO NOT USE FOR FINAL DESIGN\nwu = {0} kN/m², carried from Loads!C34 and not computed here': 'غير متحقق منه، ما تستخدمهوش في تصميم نهائي\⁦nwu⁩ = {0} kN/m²، منقول من ⁦Loads⁩!⁦C34⁩ ومش محسوب هنا',
  'The coefficients from the tables: positive 8/10/12, negative 10/12, K_lim = 0.223232 (Loads!C17).': 'المعاملات من الجداول: موجب 8/10/12، سالب 10/12، حد المرونة \u2068K_lim\u2069 = 0.223232 (\u2068Loads!C17\u2069).',
  'Drawn as concrete: a box for every column, a box for every beam, a plate for every floor, all placed by the model\'s own coordinates and levels. The beams are {0} x {1} mm, the deepest section the beam engine sized, line by line, from this model\'s own spans and loads{2}. The columns at {3} mm and the slabs at {4} mm are the sections he set on this screen, and the beam width is his too; only the depth is the engine\'s. Turning the model changes nothing in it.': 'مرسوم كخرسانة: مربع لكل عمود، ومربع لكل كمرة، وبلاطة لكل دور، وكلهم متحطين بإحداثيات الموديل ومناسيبه. الكمرات {0} × {1} مم، أعمق قطاع طلعه محرك الكمرات سطر سطر من بحور الموديل وأحماله{2}. الأعمدة {3} مم والبلاطات {4} مم هي المقاسات اللي حددها على الشاشة، وعرض الكمرة كمان بتاعه؛ العمق وحده هو اللي بيحسبه المحرك. لف الموديل مش بيغير حاجة فيه.',
  'The language and the theme': 'اللغة والمظهر',
  'No project yet': 'لا يوجد مشروع بعد',
  'Untitled project': 'مشروع بدون اسم',
  'This project was started when you opened this screen, with the same numbers the New project form opens on. Rename it in Projects.': 'المشروع ده اتفتح لما فتحت الشاشة دي، بنفس الأرقام اللي شاشة «مشروع جديد» بتفتح عليها. غير اسمه من «المشاريع».',
  'No section is drawn until every input is a positive number: the thickness, fcu, fy and the bar diameter.': 'مفيش قطاع بيترسم غير لما كل قيمة تكون رقم أكبر من صفر: السمك، و⁦fcu⁩، و⁦fy⁩، وقطر السيخ.',
  'NO RESULTS YET': 'لا نتائج بعد',
  'Computed by the app, in the app': 'محسوب داخل التطبيق',
  'Create a project': 'أنشئ مشروعا',
  'MODULES': 'الوحدات',
  'Modules': 'الوحدات',
  'planned': 'مخطط',
  'Dashboard': 'اللوحة',
  // The assistant: one question over the app's own check rows.
  'Assistant': 'المساعد',
  'Answers from the app\'s own checks, bars and clauses':
      'إجابات من فحوص التطبيق وحديده وبنوده',
  'Ask about a check, a bar row or a clause': 'اسأل عن فحص أو صف حديد أو بند',
  'Ask': 'اسأل',
  '{0} checks · {1} bar rows · {2} clauses cited':
      '{0} فحص · {1} صف حديد · {2} بند مستشهد به',
  'The app is waiting for: {0}': 'التطبيق مستني: {0}',
  'Answer': 'الإجابة',
  'Not in the app': 'مش في بيانات التطبيق',
  'Missing': 'ناقص',
  '{0} rows': '{0} صف',
  'slab mark {0}': 'علامة بلاطة {0}',
  'no bar was chosen for this panel': 'مفيش سيخ مختار للبلاطة دي',
  'Design': 'التصميم',
  'Quantities': 'الكميات',
  'SETTINGS': 'الإعدادات',
  'units, optional workbook comparison': 'الوحدات، ومقارنة اختيارية بملف إكسل',
  'Drag anywhere to turn it in any direction, including from below and from straight above; pinch or use the wheel to zoom, two fingers to slide it, and Reset puts the camera back': 'اسحب في أي مكان تلفه في أي اتجاه، حتى من تحت ومن فوق بالظبط؛ قرب بإصبعين أو بعجلة الماوس، وحركه بإصبعين، وزرار ⁦Reset⁩ بيرجع الكاميرا لمكانها',
  'Maximum aggregate size': 'أقصى مقاس للركام',
  'Cover and fire': 'الغطاء والحريق',
  'Areal loads, computed': 'أحمال المساحات، محسوبة',
  'Panel by panel': 'بلاطة ببلاطة',
  'Grid, columns, floors': 'الشبكة والأعمدة والأدوار',
  'Flexure, shear, stirrups': 'انحناء وقص وكانات',
  'Solid, flat, panel tables': 'بلاطات مصمتة ومسطحة وجداول البانل',
  'Axial and biaxial': 'محوري وثنائي المحور',
  'Isolated footings': 'قواعد منفصلة',
  'Caps and anchorage': 'قواعد خازوقية وتثبيت',
  'Steel structures': 'منشآت معدنية',
  'Frames and load cases': 'إطارات وحالات تحميل',
  'PDF and BOQ': 'تقرير وحصر',
  'PDF report for this group': 'تقرير ⁦PDF⁩ لهذه المجموعة',
  'PDF report for this panel': 'تقرير ⁦PDF⁩ لهذه البلاطة',
  'PDF report for this panel ({0})': 'تقرير ⁦PDF⁩ لهذه البلاطة ({0})',
  'PDF report for this beam': 'تقرير ⁦PDF⁩ لهذه الكمرة',
  'PDF report for the whole floor': 'تقرير ⁦PDF⁩ للدور كامل',
  'Saved: {0}': 'تم الحفظ: {0}',
  'Could not make the file: {0}': 'تعذر إنشاء الملف: {0}',
  'OWN ENGINE': 'من حساب المحرك',
  'NOT AVAILABLE': 'غير متاح',

  // Settings
  'LANGUAGE AND THEME': 'اللغة والمظهر',
  'What needs attention': 'اللي محتاج انتباه',
  'Nothing needs attention.': 'مفيش حاجة محتاجة انتباه.',
  '{0} things need attention.': '{0} حاجة محتاجة انتباه.',
  'Needs attention': 'محتاج انتباه',
  '{0} checks over their limit': '{0} فحص فوق الحد',
  'nothing on this screen needs attention':
      'مفيش حاجة على الشاشة دي محتاجة انتباه',
  'Language': 'اللغة',
  'Theme': 'المظهر',
  'Dark': 'غامق',
  'Light': 'فاتح',
  'System': 'حسب النظام',
  'COMPARE AGAINST A WORKBOOK': 'المقارنة مع ملف إكسل',
  'ABOUT': 'عن التطبيق',
  'Ownership and authorship': 'حقوق الملكية والتطوير',
  'WORKBOOK': 'ملف إكسل',
  'NONE OPEN': 'لا يوجد ملف',
  'YOUR FILE': 'ملفك',
  'No workbook open': 'لا يوجد ملف إكسل مفتوح',
  'OPEN WORKBOOK': 'افتح ملف إكسل',
  'OPEN A DIFFERENT FILE': 'افتح ملفا آخر',
  'READING THE FILE...': 'جار قراءة الملف...',

  // Projects
  'the inputs you keep, by name': 'المدخلات التي تحفظها، بالاسم',
  'CREATE A PROJECT': 'أنشئ مشروعا',
  'none yet': 'لسه مفيش',
  'NEW PROJECT': 'مشروع جديد',
  'OPEN': 'افتح',
  'RENAME': 'إعادة تسمية',
  'COPY': 'نسخ',
  'DELETE': 'حذف',
  'PROJECTS': 'المشاريع',
  'WHAT IS SAVED': 'ما تم حفظه',
  'SAVE': 'حفظ',
  'KEEP': 'إبقاء',
  'New project name': 'اسم المشروع',

  // New project form
  'A project with no file behind it': 'مشروع بلا ملف خلفه',
  'Project name': 'اسم المشروع',
  'Bays along X, metres': 'البحور في اتجاه X، بالمتر',
  'Bays along Y, metres': 'البحور في اتجاه Y، بالمتر',
  'Floors': 'عدد الأدوار',
  'Storey height, metres': 'ارتفاع الدور، بالمتر',
  'Design load, kN/m²': 'حمل التصميم، kN/m²',
  'Create the project': 'إنشاء المشروع',
  'Saving…': 'جار الحفظ…',

  // The grid editor: the card that writes the bays and the floors on a project
  // that already exists. Every word on it, because a card whose buttons stay
  // English in an Arabic page is a card the engineer has to translate himself.
  'Grid and floors': 'الشبكة والأدوار',
  'the bays and the storeys every element is designed on':
      'البحور والأدوار اللي كل عنصر بيتصمم عليها',
  'Bays in X, metres': 'البحور في اتجاه X، بالمتر',
  'Bays in Y, metres': 'البحور في اتجاه Y، بالمتر',
  'Write the grid': 'اكتب الشبكة',
  'the grid is written to the project': 'الشبكة اتكتبت في المشروع',
  'No project open: there is no grid to change':
      'مفيش مشروع مفتوح: مفيش شبكة تتغير',
  'the bays are numbers greater than zero, and the floors at least one':
      'البحور أرقام أكبر من صفر، والأدوار دور واحد على الأقل',
  'This change leaves work outside the building':
      'التغيير ده بيطلع شغل بره المبنى',
  'Change the grid': 'غير الشبكة',
  'wall {0} stands outside the new grid': 'الحائط {0} واقف بره الشبكة الجديدة',
  'floor {0} is removed': 'الدور {0} بيتشال',
  '{0} on floor {1} leaves the plan': '{0} في الدور {1} بيخرج من المسقط',
  'and {0} more': 'و{0} كمان',
  // Where a missing number is entered: the pill that names the cause is a tap
  // away from the field, and these are the words it carries.
  'Set the column ends': 'حدد نهايات الأعمدة',
  '{0} of {1} measured, the rest not designed: {2}':
      '{0} من {1} متقاسين، والباقي مش متصمم: {2}',
  'Enter the bearing pressure': 'اكتب قدرة التحمل',
  'Open the tie beams': 'افتح كمرات الربط',
  'Open the pile cap': 'افتح القاعدة الخازوقية',
  'Open the beams': 'افتح الكمرات',
  'floor {0} carries a seismic load: {1} kN dead and {2} kN live':
      'الدور {0} شايل حمل زلزالي: {1} كيلونيوتن ميت و{2} كيلونيوتن حي',

  // The wall's two schedule rows: the ties and the concentrated end steel. The
  // clause numbers and the symbols stay as the code prints them.
  '{0} phi {1} at each of the two ends, {2} bars in all, a splice 1.3 L_d = {3} mm at the casting joints; 6-8-3-3-3 items a to c, printed p.6-91, and the ties of item d per 6-8-2-3-2':
      '{0} ϕ{1} عند الطرفين، {2} سيخ في الكل، ووصلة 1.3 ⁦L_d⁩ = {3} مم عند فواصل الصب؛ 6-8-3-3-3 (أ) إلى (ج) ص.6-91، وكانات (د) حسب 6-8-2-3-2',
  'phi {0} closed ties at {1} mm both ways, {2} up the {3} m height, both faces: 8 mm or 0.25 d_b whichever is larger, four points a square metre - 6-8-3-3-2 item c, printed p.6-91':
      'كانات ϕ{0} مغلقة كل {1} مم في الاتجاهين، {2} على ارتفاع {3} م، على الوشين: 8 مم أو 0.25 ⁦d_b⁩ الأكبر، وأربع نقاط في المتر المربع - 6-8-3-3-2 (ج) ص.6-91',

  // Inputs
  'Concrete cover': 'الغطاء الخرساني',
  'FIRE PERIOD': 'مدة مقاومة الحريق',
  'hours': 'ساعة',
  'Prestressed member': 'عنصر سابق الإجهاد',
  'DURABILITY': 'الظروف البيئية',
  'Durability cover': 'غطاء الظروف البيئية (جدول ٢-١)',
  'Slab cover': 'غطاء البلاطة',
  'Beam cover': 'غطاء الكمرة',
  'Column cover': 'غطاء العمود',
  'Footing cover': 'غطاء القاعدة',
  'Plaster': 'المحارة',
  'no plaster': 'بدون محارة',
  'cement mortar': 'مونة أسمنتية',
  'lightweight insulating': 'عازل خفيف',
  'WHAT THE TABLES ALSO REQUIRE': 'ما تشترطه الجداول أيضا',
  'Beam continuity': 'استمرارية الكمرة',
  'Beam width': 'عرض الكمرة',
  'Clear spacing between bars': 'المسافة الصافية بين الأسياخ',
  'the gap the detailing leaves between the bars':
      'المسافة اللي التفصيل بيسيبها بين الأسياخ',
  'Column aggregate': 'ركام العمود',
  'Column least dimension': 'أصغر بعد للعمود',
  'FIRE VERDICT': 'نتيجة فحص الحريق',
  'Fire verdict': 'نتيجة فحص الحريق',
  'Fire period': 'مدة مقاومة الحريق',
  'Fire period (hours)': 'مدة الحريق بالساعات',
  'clause 2-4-4-3-2, tables 2-25, 2-26 and 2-28': 'بند \u20682-4-4-3-2\u2069، وجداول \u20682-25\u2069 و\u20682-26\u2069 و\u20682-28\u2069',
  'Durability': 'التحمل مع الزمن',
  'per element': 'لكل عنصر',
  'simply supported': 'بسيطة',
  'carbonation': 'كربنة',
  'chlorides': 'كلوريدات',
  'seawater': 'مياه بحر',
  'sulphates': 'كبريتات',
  'carbonate': 'جيري',
  'siliceous': 'سيليسي',
  'medium weight': 'متوسط الوزن',

  // Columns
  '{0} × {1}   ·   {2}   ·   {3}': '{0} × {1}   ·   {2}   ·   {3}',
  '{0} bars': '{0} سيخ',
  '{0} spans · {1} storeys': '{0} بحور · {1} أدوار',
  'wu per span: {0}': '⁦wu⁩ لكل بحر: {0}',
  'one line per beam': 'خط لكل كمرة',
  'THE BALANCE': 'الموازنة',
  'Actions': 'الأفعال',
  'Straining actions': 'الأفعال الداخلية في الإطار',
  'FRAME ANALYSIS / ENVELOPE OVER THE LIVE PATTERNS':
      'تحليل إطار / مغلف على حالات التحميل الحي',
  'DIAGRAMS': 'الرسومات',
  'Bending moment': 'عزم الانحناء',
  'Axial force': 'القوة المحورية',
  'max': 'أقصى',
  'The four material cards are computed from these. They start on the values your workbook holds, so nothing has to be entered before they print; change one and this project keeps your number.': 'كروت المواد الأربعة بتتحسب من القيم دي. بتبدأ بالقيم اللي في الشيت بتاعك، فمش محتاج تدخل حاجة قبل ما تطلع؛ وغير أي واحدة وهيتحفظ رقمك في المشروع ده.',
  'min': 'أدنى',
  'EXPORT THE WHOLE SET  ({0} SHEETS)': 'تصدير الطقم كله  ({0} لوحة)',
  '{0} spans · {1} storeys · envelope over {2} runs':
      '{0} بحور · {1} أدوار · مغلف على {2} حالة',
  'The envelope is taken across the frame runs: the dead load on every span, then every live pattern on top of it, solved separately each time, because a pattern changes the joint equilibrium itself and not only one member. A diagram drawn from a single pattern would put no moment in the interior columns.': 'المغلف مأخوذ على حالات الإطار: الحمل الدائم على كل بحر، ثم كل حالة تحميل حي فوقه، ويحل الإطار منفصلا في كل مرة، لأن حالة التحميل تغير اتزان العقدة نفسها وليس كمرة واحدة. والرسم من حالة واحدة لا يضع عزما في الأعمدة الداخلية.',
  'Mx by storey, bottom first: {0} kN·m': '⁦Mx⁩ لكل دور، من الأسفل: {0} ⁦kN·m⁩',
  'My by storey, bottom first: {0} kN·m': '⁦My⁩ لكل دور، من الأسفل: {0} ⁦kN·m⁩',
  '{0} m² at {1} kN/m²': '{0} م² عند {1} kN/m²',
  'Slab on the frame': 'البلاطة على الإطار',
  '{0} of {1}': '{0} من {1}',
  '{0} vs {1}': '{0} مقابل {1}',
  'The lines add up to the floor exactly: on these panels the trapezoid branch of his Beams!Q is the larger of its two, and that branch divides a panel out exactly.': 'الخطوط تجمع حمل الدور بالضبط: على هذه البلاطات فرع شبه المنحرف في ⁦Beams⁩!Q هو الأكبر من الاثنين، وهذا الفرع يقسم البلاطة قسمة تامة.',
  'The lines add up to {0} times the floor, and that is his rule rather than a leak: Beams!Q is the larger of the trapezoid and the r^4 branch, and the r^4 branch is the larger whenever a panel is more than about 1.06 times as long as it is wide. So a panel\'s four edges carry {1} kN against its {2} kN, and the surplus is in the sheet.': 'الخطوط تجمع {0} ضعف حمل الدور، وهذا حكم شيته لا تسريب: ⁦Beams⁩!Q هو الأكبر من شبه المنحرف وفرع r^4، وفرع r^4 هو الأكبر كلما زاد طول البلاطة على عرضها عن 1.06 مرة تقريبا. فأضلاع البلاطة الأربعة تحمل {1} ⁦kN⁩ مقابل {2} ⁦kN⁩ لها، والزيادة في الشيت.',
  'The floor has {0} kN of factored slab load; the lines apply {1} kN. The difference must be zero, or the slab is not being shared out correctly.': 'الدور فيه {0} ⁦kN⁩ حمل بلاطة مضروب؛ والخطوط تحمل {1} ⁦kN.⁩ والفرق يجب أن يكون صفرا، وإلا فالبلاطة لا توزع توزيعا صحيحا.',
  'm': 'م',
  'along X, on grid line {0} m': 'على X، على خط {0} م',
  'along Y, on grid line {0} m': 'على Y، على خط {0} م',
  'slab {0} · self {1} · wall {2} · live {3} kN/m':
      'بلاطة {0} · ذاتي {1} · حائط {2} · حي {3} ⁦kN/m⁩',
  'slab {0} (his Q {1}) · self {2} · wall {3} · live {4} kN/m':
      'بلاطة {0} \u2066(Q عنده {1})\u2069 · ذاتي {2} · حائط {3} · حي {4} kN/m',
  'Every beam line in the model, designed by the app':
      'كل خط كمرات في الموديل، وتصميمه داخل التطبيق',
  'No file is needed for this list. The load is the panel reduction for the slab plus the wall and the beam\'s own weight, both factored; the analysis is a continuous beam over each line\'s own spans. Tap a line for its shear, moment and steel.': 'هذه القائمة لا تحتاج أي ملف. الحمل هو تحميل البلاطة على الكمرة زائد الحائط والوزن الذاتي للكمرة، وكلاهما مضروب في معامله؛ والتحليل كمرة مستمرة على بحور الخط نفسه. اضغط على أي خط لترى القص والعزم والتسليح.',
  'Design load': 'حمل التصميم',
  'The sheet halves it for a group that is not the last: Mx {0}, My {1} kN·m - the design uses the whole moment.': 'الشيت بينصف العزم لمجموعة مش الأخيرة: ⁦Mx⁩ {0}، ⁦My⁩ {1} كيلو نيوتن.متر — والتصميم بياخد العزم كامل.',
  'spans {0} m · load {1} kN/m · As {2} bottom, {3} top mm²':
      'بحور {0} م  ·  حمل {1} ⁦kN/m⁩  ·  ⁦As⁩ {2} سفلي، {3} علوي مم²',
  'no section fits the {0} m headroom: the shallowest section that works still leaves {1} m, and the card says so':
      'لا قطاع يناسب ارتفاع {0} م: أقل قطاع يعمل يترك {1} م، والكارت يقول ذلك',
  'shear and the buildable stirrup spacing: flexure alone would have allowed {0} mm':
      'القص وتباعد الكانات القابل للتنفيذ: العزم وحده كان يسمح ب {0} مم',
  'shear: the web was widened from 250 mm to {0} mm rather than making the beam deeper':
      'القص: وسع الجانب من 250 مم إلى {0} مم بدل تعميق الكمرة',
  'shear: carried by {0} legs of T{1} at {2} mm, so the depth did not have to grow for it':
      'القص: يحمله {0} أفرع من T{1} على {2} مم، فلم يحتج العمق أن يزيد له',
  'flexure; the concrete alone carries the shear':
      'العزم؛ والخرسانة وحدها تحمل القص',
  'flexure, with stirrups carrying the excess shear':
      'العزم، والكانات تحمل القص الزائد',
  'X frame, grid {0} m': 'إطار X، خط {0} م',
  // Verdict chips: the words an engineer reads first, kept short.
  'REVIEW': 'مراجعة',
  'DEFINITION': 'تعريف',
  'NUMERIC': 'رقمي',
  'The panel opened out: the top face with its strips above, the bottom mesh below, {0} mm apart. The gap is drawn wider than it is so it can be seen; {0} mm is the real distance. Panel {1} x {2} m, {0} mm thick.': 'البلاطة مفتوحة: الوجه العلوي بشرائحه فوق، وشبكة الحديد السفلي تحت، والمسافة بينهما \u2068{0}\u2069 مم. والفاصل مرسوم أوسع من حقيقته حتى يرى، و\u2068{0}\u2069 مم هي المسافة الحقيقية. البلاطة \u2068{1}\u2069 × \u2068{2}\u2069 م، وسمكها \u2068{0}\u2069 مم.',
  '{0} kg/m², top steel at 0.4': '\u2068{0}\u2069 كجم/م²، والحديد العلوي بنسبة \u20680.4\u2069 من مساحة البلاطة.',
  'REVIEW: his workbook has no rule for a slab top strip. The length used is his own extra-top-bar rule, Bars!I42 (span/4 plus 0.15 m past the support axis); the code clause for how far a slab top bar runs is not stated here.': 'مراجعة: لا توجد في الشيت قاعدة لشريحة الحديد العلوي في البلاطة. والطول المستخدم هو قاعدة الشيت نفسها للسيخ العلوي الإضافي في الكمرات \u2066(Bars!I42)\u2069: ربع البحر زائد \u20660.15\u2069 م بعد محور الركيزة. أما بند الكود الذي يحدد امتداد سيخ البلاطة العلوي فغير مذكور هنا.',
  'Steel weight, his formula': 'وزن الحديد بمعادلة الشيت',
  'Steel to order, from the schedule': 'الحديد المطلوب حسب جدول التفريد',
  'kg/m², top steel at 0.4': 'كجم/م²، والحديد العلوي ب 0.4',
  'INVALID': 'غير صالح',
  'OK': 'سليم',
  'FAIL': 'راسب',
  'BLOCKED': 'موقوف',
  'READY': 'جاهز',
  'NOT VERIFIED': 'غير متحقق',
  'group {0}   ·   {1} m': 'مجموعة {0}   ·   {1} م',
  "The design moment comes from the app's frame analysis: the joint moment the plane frame shares with the column, then the second-order term. His sheet has no such cell, so there is no clause to cite. It takes the edge column as wL squared over 8 and gives an interior column none.": 'عزم التصميم من تحليل الإطار داخل التطبيق: عزم العقدة الذي يقاسمه الإطار المستوي للعمود، ثم حد الرتبة الثانية. ولا توجد هذه الخانة في شيمته، فلا بند يستشهد به. وهي تأخذ عمود الحافة بعزم wL²/8 وتعطي العمود الداخلي لا شيء.',
  'His sheet, comparison only: Mx {0}, My {1} kN·m':
      'شيمته، للمقارنة فقط: ⁦Mx⁩ {0}، ⁦My⁩ {1} ⁦kN·m⁩',
  'COLUMNS / STOREY GROUPS': 'الأعمدة / مجموعات الأدوار',
  'NOT VERIFIED - DO NOT USE FOR FINAL DESIGN':
      'غير متحقق منه، لا يستخدم في تصميم نهائي',
  'GROUPS': 'المجموعات',
  'DETAIL': 'التفصيل',
  'GOVERNING CHECK': 'الحاكم',
  'HIS SHEET, BUILD374, FROZEN': 'شيت المهندس، ⁦build374⁩، نسخة مجمدة',
  'not current': 'غير ساري',
  'Could not save the project: {0}': 'تعذر حفظ المشروع: {0}',
  'His current file, build399': 'ملفه الحالي ⁦build399⁩',
  'Cover, our own check: {0} mm against {1} mm required for {2} h ({4}). {3}': 'الغطاء، فحصنا نحن: \u2068{0}\u2069 مم مقابل \u2068{1}\u2069 مم مطلوبة ل \u2068{2}\u2069 ساعة ({4}). {3}',
  'Passes.': 'مطابق.',
  'Fails.': 'غير مطابق.',
  'Status, his own words': 'الحالة بكلامه هو',
  'HIS REFERENCE': 'مرجعه',
  'WHAT IT DECIDED': 'ما قرره',
  'YOUR SECTION AND LOAD': 'قطاعك وحملك',
  'THE DETAIL': 'التفصيل',
  'the width b': 'العرض b',
  'the depth h': 'العمق h',
  'Axial  Pu': 'المحوري ⁦Pu⁩',
  'Fire': 'الحريق',

  // Beams
  'PANELS': 'البلاطات',
  'PANELS, THEN THE ONE-WAY DESIGN': 'البلاطات، ثم تصميم الاتجاه الواحد',
  "written to the sheet's cells on run": 'تكتب في خلايا الشيت عند التشغيل',
  'FIXED BY THE SHEET': 'مثبت من الشيت',
  'not an input here': 'ليس مدخلا هنا',
  'saved with the project': 'محفوظة مع المشروع',
  'each with its own cell': 'كل منها بخليته',
  'GEOMETRY': 'الأبعاد',
  'MATERIALS': 'المواد',
  'RESULTS': 'النتائج',
  'SECTION': 'القطاع',
  'Sections': 'القطاعات',
  'Steel provided As': 'الحديد المقدم ⁦As⁩',
  'Steel minimum As,min': 'أقل حديد ⁦As,min⁩',
  'Steel ratio': 'نسبة الحديد',
  'Stirrup spacing, middle': 'تباعد الكانات، الوسط',
  'Stirrup spacing, ends': 'تباعد الكانات، الأطراف',
  'Confinement length': 'طول الإحاطة',
  'Stirrup count': 'عدد الكانات',
  'Main steel': 'الحديد الرئيسي',
  'Stirrup steel': 'حديد الكانات',
  'Tie cut length, one': 'طول الكانة الواحدة',
  'THE TIE': 'الكانة',
  'LAP': 'تراكب',
  'The first tie sits half an end spacing off the face - {0} mm here - so it is not on the beam soffit where the beam\'s own bars run. The 2025 print we hold gives no explicit dimension for this, so it is a detailing principle (a detailing principle), not a cited clause; it changes no quantity, because the zone takes the same number of ties.': 'أول كانة على نصف تباعد الطرف من الوجه — {0} مم هنا — عشان ما تبقاش على وش الكمرة اللي بيعدي فيه حديد الكمرة نفسه. والنسخة المطبوعة اللي عندنا من 2025 مش بتحدد البعد ده صريح، فهو أصل تفصيل مش بند كود، ومش بيغير أي كمية لأن المنطقة بتاخد نفس عدد الكانات.',
  'tie {0} @ {1}/{2}   ·   {3} no.   ·   {4} m':
      'كانة {0} بتباعد {1}/{2}   ·   عدد {3}   ·   {4} م',
  'square': 'مربعة',
  'rectangle': 'مستطيلة',
  'circular': 'دائرية',
  '{0} closed tie, {1} x {2} mm outside, {3} mm cover, hooked on the corner bar.': 'كانة مقفولة {0}، {1} × {2} مم من الخارج، غطاء {3} مم، والقفل ملفوف على سيخ الركن.',
  'closed tie, {0}, hook {1}°': 'كانة مقفولة {0}، الخطاف {1}°',
  '{0} at {1} centres in the middle of the storey and {2} over the confinement length at each end, {3} ties in all, which is the lap zone at the bottom of every storey. The hooks change corner from one tie to the next, so the column is not tied on one face all the way up (a detailing principle).': '{0} بتباعد {1} في وسط الدور و{2} على طول الإحاطة عند كل طرف، و{3} كانة في العمود كله، وهو منطقة وصل الحديد في أسفل كل دور. والقفل بيتنقل ركن من كانة للتانية، فمافيش وش عمود مربوط على طول (أصل تفصيل).',
  'Per storey: {0} ties in each end zone at {1} mm, {2} in the middle at {3} mm, so {4} ties a storey; {5} storeys plus the closing tie is {6}, the count above.': 'في الدور الواحد: {0} كانة في كل منطقة تكثيف بتباعد {1} مم، و{2} في الوسط بتباعد {3} مم، أي {4} كانة للدور؛ و{5} أدوار زائد كانة الغلق تساوي {6}، وهو العدد في الجدول فوق.',
  'inner tie, weight only': 'كانة داخلية، وزن فقط',
  'inner ties, {0} per set at 0.6 of the outer':
      'كانات داخلية، {0} في كل طقم، 0.6 من وزن الخارجية',
  'The hook: a closed tie with a 135° bend and a 10Ø straight return, ECP 203-2025 fig. 4-24, page 4-54. His workbook keeps a 75 mm floor on the return as well; it does not bind at the Ø8 tie these columns use, and it is carried so the cut length is his cell\'s number.': 'القفل: كانة مقفولة بزاوية \u2068135°\u2069 وطول رجوع \u206810Ø\u2069، الكود المصري \u2068203-2025\u2069 شكل \u20684-24\u2069 صفحة \u20684-54\u2069. وشيت المهندس يحتفظ بحد أدنى \u206875\u2069 مم للرجوع أيضا، وهو لا يحكم عند كانة \u2068Ø8\u2069 المستخدمة في هذه الأعمدة، ومحمول هنا حتى يكون طول القص هو رقم خانته هو لا رقما آخر.',
  'The net width and depth are the section less two covers, measured on the outside face of the tie. That is a detailing convention (a detailing principle), not a code clause: measured on the bar centreline the cut would be 4Ø shorter. Measured outside, a cut length comes out long rather than short, which is the safe direction for a tie that has to close.': 'العرض والعمق الصافي هو القطاع ناقص غطاءين، مقاسا على الوجه الخارجي للكانة. وهذا أصل تفصيل وليس بندا في الكود: لو قيس على محور السيخ لكان القص أقصر بمقدار \u20684Ø\u2069. والمقاس من الخارج يجعل طول القص أطول لا أقصر، وهو الاتجاه الآمن لكانة لازم تقفل.',
  'The spacings and the count are the column engine\'s, from the code\'s spacing limits; this detail does not re-derive them. The cover is the cover cell above, and the fire check against Table 2-28 is the one on this card.': 'التباعدات والعدد من محرك الأعمدة، من حدود التباعد في الكود؛ وهذا التفصيل لا يعيد اشتقاقها. والغطاء هو خانة الغطاء أعلاه، وفحص الحريق على جدول \u20682-28\u2069 هو المكتوب على هذا الكارت.',
  'The inner ties carry no printed length: his workbook counts each one as 0.6 of the outer tie\'s weight rather than as a length of bar, and this table reproduces his number instead of inventing a length that would disagree with his steel total.': 'الكانات الداخلية بلا طول مطبوع: شيت المهندس يحسب كل واحدة \u20680.6\u2069 من وزن الكانة الخارجية، لا كطول سيخ، وهذا الجدول ينقل رقمه بدل اختراع طول يخالف إجمالي حديده.',
  'Concrete': 'الخرسانة',
  'Axial capacity  P cap': 'قدرة المحوري P ⁦cap⁩',
  'Bending utilisation  max of the two axes': 'استغلال الانحناء',
  'Analysis and design settled in {0} passes; the moments come from the sections the design adopted, so they are FRESH.': 'التحليل والتصميم استقرا في \u2068{0}\u2069 دورة، والعزوم محسوبة على القطاعات التي اعتمدها التصميم، فهي حديثة.',
  'NOT CONVERGED after {0} passes: the design moved {1} columns in the last pass, so its moments come from sections it no longer uses and the design is refused, not shown with a caveat.': 'لم يستقر بعد \u2068{0}\u2069 دورة: التصميم غير \u2068{1}\u2069 عمودا في الدورة الأخيرة، فعزومه محسوبة على قطاعات لم يعد يستخدمها، ولذلك يرفض التصميم ولا يعرض بملاحظة.',
  'Two methods, two numbers. Neither is the answer to the other.':
      'طريقتان ورقمان، وليس أحدهما جوابا عن الآخر.',
  'This app, frame joint moment: Mx {0}, My {1} kN·m.':
      'هذا التطبيق، عزم الوصلة من الإطار: \u2066Mx {0}, My {1} kN·m.\u2069',
  'His sheet, beam-end moment: Mx {0}, My {1} kN·m.':
      'شيت المهندس، عزم طرف الكمرة: \u2066Mx {0}, My {1} kN·m.\u2069',
  'Difference: Mx {0}, My {1} kN·m. Frame equilibrium designs this app; the beam-end moment is shown as the other method.': 'الفرق: \u2066Mx {0}, My {1} kN·m.\u2069 التطبيق يصمم على اتزان الإطار، وعزم طرف الكمرة معروض كطريقة أخرى.',
  '{0} at {1}': '{0} بمقاس {1}',
  '{0} groups from {1} columns. Sizes over the {2} groups: {3}. Highest bending utilisation {4}. {5} of {6} groups STALE.': '\u2068{0}\u2069 مجموعة من \u2068{1}\u2069 عمودا. المقاسات على \u2068{2}\u2069 مجموعة: {3}. وأعلى استغلال للانحناء \u2068{4}\u2069. و\u2068{5}\u2069 من \u2068{6}\u2069 مجموعة قديمة.',
  'FRESH': 'حديث',
  'STALE': 'قديم',
  'Frame basis: a 2-D frame in the plane of each grid line, gross EI, fixed base, envelope over pattern loading. Interior supports are the soft end of what a 3-D frame would give.': 'أساس الحل: إطار ثنائي الأبعاد في مستوى كل محور، بعزم قصور إجمالي، وقاعدة مثبتة، ومظروف على تحميل متبادل. والدعامات الداخلية هي الطرف الأكثر مرونة مما يعطيه إطار ثلاثي الأبعاد.',
  'Slenderness  lambda': 'النحافة ⁦lambda⁩',
  'Joint moment  Mx': 'عزم الوصلة ⁦Mx⁩',
  'Joint moment  My': 'عزم الوصلة ⁦My⁩',
  'Design moment  Md x': 'عزم التصميم ⁦Md⁩ x',
  'Design moment  Md y': 'عزم التصميم ⁦Md⁩ y',
  'Utilisation sc': 'استغلال ⁦sc⁩',
  'Thickness': 'السمك',
  'Main bar  db': 'السيخ الرئيسي ⁦db⁩',
  'Clear cover': 'الغطاء الصافي',
  'Concrete  fcu': 'الخرسانة ⁦fcu⁩',
  'Steel  fy': 'الحديد ⁦fy⁩',
  'Depth': 'العمق',
  'Span': 'البحر',
  'Load': 'الحمل',
  'Shear': 'القص',
  'Moment': 'العزم',
  'Deflection': 'الترخيم',
  'Rebar': 'التسليح',
  'Section': 'القطاع',
  'Section of the column': 'المقطع',
  'Bracing, and what it could not read':
      'التقييد: اللي مسجل، واللي التطبيق مش قادر يحدده',
  'Cut at level': 'القطع عند منسوب',
  'Cuts across the plan, from one side.':
      'بيقطع في المسقط الأفقي، من ناحية واحدة.',
  'Takes everything above this level away.': 'بيشيل كل اللي فوق المنسوب ده.',
  'not drawn': 'مش مرسوم',
  'roof off': 'السقف مخفي',
  'cut at': 'قطع على',
  'section at': 'قطاع على',
  'floor {0}': 'دور {0}',
  'The numbers on this screen are the values his file stored, shown with the cell they came from. The bar schedule below is not his: it is the app\'s combined-footing engine\'s, the same design the PDF exports, and every count in it comes from that engine.': 'الأرقام على الشاشة دي هي القيم اللي ملفه خزنها، معروضة بالخلية اللي جت منها. وجدول التسليح اللي تحت مش بتاعه: هو بتاع محرك القواعد المشتركة في التطبيق، نفس التصميم اللي ال ⁦PDF⁩ بيصدره، وكل عدد فيه جاي من المحرك ده.',
  'Top': 'من أعلى',
  'Front': 'من الأمام',
  'Side': 'من الجانب',
  'Under': 'من أسفل',
  'Reset': 'إعادة',
  'Ground on': 'الأرضية ظاهرة',
  'Ground off': 'الأرضية مخفية',

  // Inputs, the sentences
  'A slab needs 100 mm of thickness up to 2 h and 150 mm at 3 and 4 h ({0}). A period with no transcribed cover row claims no value': 'البلاطة تحتاج سماكة 100 مم حتى ساعتين و150 مم عند 3 و4 ساعات ({0}). والفترة التي لا يوجد لها صف غطاء منقول لا تطالب بقيمة',
  'Prestressed members have their own rows, the lower block of {0} and {1}. Neither is transcribed, so a prestressed member claims no fire verdict here rather than borrowing the reinforced rows': 'العناصر المسبقة الإجهاد لها صفوفها الخاصة، الكتلة السفلى من {0} و{1}. وكلاهما غير منقول، فلا يطالب العنصر المسبق الإجهاد بحكم حريق هنا بدلا من استعارة صفوف المسلحة',
  'Not set. The tables print a range, so the value is the one you read off them; until then no durability verdict is claimed and the fire value is the only requirement shown': 'غير محدد. الجداول تطبع نطاقا، فالقيمة هي ما تقرأه منها؛ وإلى حين ذلك لا يطالب بحكم ديمومة وقيمة الحريق هي الاشتراط الوحيد المعروض',
  'The requirement is the greater of this and the fire value. {0}':
      'الاشتراط هو الأكبر بين هذا وقيمة الحريق. {0}',
  'Code requires {0} mm at {1} h  ·  {2}':
      'الكود يشترط {0} مم عند {1} ساعة  ·  {2}',
  'No fire requirement applies  ·  {0}': 'لا يسري اشتراط حريق  ·  {0}',
  'Plaster adds {0} mm equivalent, so {1} mm against the {2} mm required':
      'المحارة تضيف {0} مم مكافئة، فيصبح {1} مم مقابل {2} مم المطلوبة',
  'Below the required {0} mm, and plaster does not close it. {0} mm is what the code asks for; {1} mm is what you entered.': 'أقل من {0} مم المطلوبة، والمحارة لا تسد الفرق. الكود يطلب {0} مم؛ وأنت أدخلت {1} مم.',
  'Below the {0} mm floor for bond and durability.':
      'أقل من الحد الأدنى {0} مم للتماسك والظروف البيئية.',
  '{0} durability: not set. {1} to {2} print {3} {4}. Until the value is read off the table no durability verdict is claimed': 'التحمل مع الزمن {0}: غير محددة. {1} إلى {2} تطبع {3} {4}. وإلى أن تقرأ القيمة من الجدول لا يطالب بحكم ديمومة',
  'computed for this row · the sheet\'s own numbers cover {0} of {1} rows':
      'محسوب للصف ده · أرقام الشيت نفسها بتغطي {0} من {1} صف',
  // The footing's moment, and where it came from: the frame's first-storey
  // moment for that column, printed beside the field he types in.
  'REVIEW · the frame gives this column Mx {0} / My {1} kNm at the first storey. The moment in use is below it: {2} (in use / frame).': 'مراجعة · الإطار بيدي العمود ده عزم ⁦Mx⁩ {0} / ⁦My⁩ {1} كيلو نيوتن.متر عند الدور الأول. والعزم المستخدم أقل منه: {2} (المستخدم / الإطار).',
  'the frame gives this column Mx {0} / My {1} kNm at the first storey, and that is the moment in use.': 'الإطار بيدي العمود ده عزم ⁦Mx⁩ {0} / ⁦My⁩ {1} كيلو نيوتن.متر عند الدور الأول، وهو العزم المستخدم.',
  'No beam line can be designed yet, so there is no check to show. The list tab says what each line is missing.': 'مفيش خط كمرة يمكن تصميمه لسه، فمفيش فحص يتعرض. تبويب القائمة بيقول كل خط ناقصه إيه.',
  'The governing line is the one that opens': 'الخط الحاكم هو اللي بيفتح',
  'The screens that work a number out. The design of each member is on its own module.':
      'الشاشات اللي بتطلع رقم. تصميم كل عنصر في وحدته.',
  '{0} tools. Nothing else moved: every screen is still one tap from the home page.': '{0} أداة. ومفيش حاجة تانية اتغيرت: كل شاشة لسه بعيدة ضغطة واحدة من الصفحة الرئيسية.',
  // The space frame's refusal for a model that carries no gravity load. Key is
  // the engine's constant kFrameNoLoadRefusal, character for character.
  'The frame has no gravity load: the project holds no design load for its lines, so there is nothing to analyse. A frame solved without it answers a question nobody asked.': 'الإطار مفيهوش حمل جاذبية: المشروع مفيهوش حمل تصميم لخطوطه، فمفيش حاجة تتحلل. إطار بيتحل من غير الحمل ده بيجاوب على سؤال محدش سأله.',
  // The column engine's refusal for a seismic project with no seismic case.
  // The key is the engine's constant kSeismicCaseRefusal, character for
  // character: a key that drifts is a sentence that prints in English on an
  // Arabic screen and nobody notices until a user does.
  'The project is seismic and the seismic case has not been computed for the frame, so the column is not designed on gravity alone: the seismic moment is what a column in a swaying building is designed for.': 'المشروع زلزالي وحالة الزلازل مش محسوبة للإطار، فالعمود مش هيتصمم على الجاذبية وحدها: عزم الزلازل هو اللي بيتصمم عليه العمود في مبنى بيتحرك أفقيا.',
  // The column engine's refusals for an effective length the paper does not
  // give: table 6-1 and table 6-2 on p.6-45 read H0/H from the pair of end
  // cases, and three cells of table 6-2 are printed as a dash. Keys are the
  // engine's constants in effective_length.dart, character for character.
  'The end condition at the top and at the bottom of the column are not declared, so the effective length H0 has no ratio to take: table 6-1 (braced) and table 6-2 (unbraced) on p.6-45 both read it from that pair, and no column is designed until the project states both.': 'حالة الطرف العلوي وحالة الطرف السفلي للعمود مش معلنة، فطول الانبعاج ⁦H0⁩ مالوش نسبة ياخدها: الجدول (6-1) للمباني المقيدة والجدول (6-2) للمباني غير المقيدة في ص.6-45 بيقروا النسبة من الحالتين دول، ومفيش عمود بيتصمم قبل ما المشروع يعلن الاتنين.',
  'Table 6-2 prints a dash for top end case {0} with bottom end case {1}: the paper gives no H0/H for that pair, so the column is refused rather than designed on a ratio it does not print.': 'الجدول (6-2) فيه شرطة لحالة الطرف العلوي {0} مع حالة الطرف السفلي {1}: الورق مبيحطش نسبة ⁦H0/H⁩ للحالة دي، فالعمود بيترفض بدل ما يتصمم على نسبة مش مطبوعة.',
  'Table 6-10-1-a (braced buildings) prints end cases 1 to 3 only, and this column states case 4 at its top end: the ratio is not in that table, so no H0 is taken from it.': 'جدول ⁦6-10-1-a⁩ (المباني المقيدة) مطبوع فيه حالات الطرف من 1 إلى 3 بس، والعمود ده حالته 4 عند طرفه العلوي: النسبة مش في الجدول ده، فمفيش ⁦H0⁩ بيتاخد منه.',
  'Tables 6-10-1-a and 6-10-1-b both print the bottom end case as 1 to 3 only, and this column states case 4 at its bottom end: the ratio is not in either table, so no H0 is taken from it.': 'الجدولين ⁦6-10-1-a⁩ و⁦6-10-1-b⁩ مطبوع فيهم الطرف السفلي من 1 إلى 3 بس، والعمود ده حالته 4 عند طرفه السفلي: النسبة مش في أي منهم، فمفيش ⁦H0⁩ بيتاخد منها.',
  'table 6-10-1-a, p.6-45 (braced)': 'جدول 6-1 (مقيد)',
  'table 6-10-1-b, p.6-45 (unbraced)': 'جدول 6-2 (غير مقيد)',
  // The column engine's slenderness verdict, tables 6-7/6-8/6-9-a, p.6-43.
  // Keys are the engine's constants in column_engine.dart, character for
  // character.
  'Table 6-9-a lifts the cap to {0}: e/t is {1} against 0.05 and Pu,applied/Pu is {2} against 0.50, so the column is designed as slender.': 'جدول 6-9-أ يرفع السقف إلى {0}: نسبة ⁦e/t⁩ هي {1} مقابل 0.05 ونسبة ⁦Pu,applied/Pu⁩ هي {2} مقابل 0.50، فالعمود بيتصمم كعمود نحيف.',
  'The slenderness ratio {0} is over the cap of {1} in table 6-8 (p.6-43) and the column is refused: e/t is {2} against 0.05 and Pu,applied/Pu is {3} against 0.50, so the exception of table 6-9-a does not reach it.': 'نسبة النحافة {0} أعلى من السقف {1} في جدول 6-8 (ص.6-43) والعمود مرفوض: نسبة ⁦e/t⁩ هي {2} مقابل 0.05 ونسبة ⁦Pu,applied/Pu⁩ هي {3} مقابل 0.50، فاستثناء جدول 6-9-أ لا يشمله.',
  'table 6-9-a prints a third row (30 at 0.30) with its column-case cell empty; it is not applied, and the tighter cap stands': 'جدول 6-9-أ فيه صف تالت (30 عند 0٫30) وخانة حالة العمود فيه فاضية؛ الصف ده مش مطبق والسقف الأضيق هو اللي شغال',
  'fire period {0} h': 'مدة مقاومة الحريق {0} ساعة',
  'width at least {0} mm': 'عرض لا يقل عن {0} مم',

  // Inputs, remaining
  'yes': 'نعم',
  'no': 'لا',
  'continuous': 'مستمرة',
  'his entry, {0}': 'مدخله، {0}',
  'tables 2-1 to 2-3': 'جداول ⁦2-1⁩ إلى ⁦2-3⁩',
  'no fire table applies to a footing': 'لا يسري جدول حريق على القاعدة',
  '{0} aggregate asks for at least {1} mm at 2 h':
      'ركام {0} يشترط أصغر بعد لا يقل عن {1} مم عند ساعتين',
  'No {0} thickness row is transcribed for this period':
      'لا يوجد صف سماكة منقول من {0} لهذه الفترة',
  '{0} mm is the least thickness at {1} h ({2})':
      '{0} مم هي أقل سماكة عند {1} ساعة ({2})',
  'Your number stays your number. Under each field is the cover the code asks for at {0} hours, from the table named beside it, measured to the outside of the links. A plaster layer counts as additional equivalent cover at 0.6 of its thickness for cement mortar, capped at 25 mm for lightweight insulating plaster, which is the note on p 2-41 to 2-42. The app never raises a cover for you: a check that would only pass at a higher cover is reported, not repaired.': 'رقمك يبقى رقمك. تحت كل حقل الغطاء الذي يطلبه الكود عند {0} ساعة، من الجدول المسمى بجانبه، مقيسا إلى الخارج من الكانات. وتحسب طبقة المحارة غطاء مكافئا إضافيا بمقدار 0.6 من سمكها لمونة الأسمنت، بحد أقصى 25 مم لطبقة العزل الخفيفة، وهي الملاحظة في ص 2-41 إلى 2-42. والتطبيق لا يرفع غطاء عنك أبدا: الفحص الذي لا ينجح إلا بغطاء أعلى يبلغ عنه ولا يصلح.',

  'What the tables also require': 'ما تشترطه الجداول أيضا',
  'durability': 'التحمل مع الزمن',
  'Stair crack width': 'عرض شرخ السلم',
  'no stair is detailed, or the stair holds no cover':
      'مفيش سلم متفصل، أو السلم مامسكش غطا',
  'the waist, on a one-metre strip: the limit {0} mm from the exposure section':
      'الصاري، على شريحة متر: الحد {0} مم من قسم التعرض',
  'Durability condition': 'شرط الظروف البيئية',
  'the crack needs a depth of {0} mm: the same bars in a deeper section':
      'الشرخ محتاج عمق {0} مم: نفس الحديد في مقطع أعمق',
  'no depth inside the search brings this beam inside its crack limit':
      'مفيش عمق داخل البحث بيوصل الكمرة دي لحد الشرخ المسموح',
  'Cover (mm) · assumed 75': 'الغطا (مم) · افتراضي 75',
  'fire': 'الحريق',
  '{0}: prestressed member. The reinforced rows do not apply: its fire rows are the lower block of {1} and {2}, neither of which is transcribed, so no fire verdict is claimed': '{0}: عنصر مسبق الإجهاد. صفوف المسلحة لا تسري: صفوف حريقه هي الكتلة السفلى من {1} و{2}، وكلاهما غير منقول، فلا يطالب بحكم حريق',
  '{0} {1} mm: no fire row is transcribed at {2} h, so no fire verdict is claimed ({3})': '{0} {1} مم: لا يوجد صف حريق منقول عند {2} ساعة، فلا يطالب بحكم حريق ({3})',
  '{0} {1} mm: no fire requirement applies, and no fire verdict is claimed':
      '{0} {1} مم: لا يسري اشتراط حريق، ولا يطالب بحكم حريق',
  '{0} {1} mm meets the {2} mm required at 2 h on plain cover ({3})':
      '{0} {1} مم يفي ب{2} مم المطلوبة عند ساعتين بغطاء عادي ({3})',
  '{0} {1} mm is below the {2} mm required at 2 h, and closes only through plaster: {3} mm of {4} adds {5} mm, so {6} mm equivalent against {2} mm ({7})': '{0} {1} مم أقل من {2} مم المطلوبة عند ساعتين، ولا تسد إلا بالمحارة: {3} مم من {4} تضيف {5} مم، فيصبح {6} مم مكافئة مقابل {2} مم ({7})',
  '{0} {1} mm is below the {2} mm required at 2 h, and plaster does not close it: {3} mm equivalent against {2} mm ({4})': '{0} {1} مم أقل من {2} مم المطلوبة عند ساعتين، والمحارة لا تسد الفرق: {3} مم مكافئة مقابل {2} مم ({4})',

  // Columns
  'tap a row': 'اضغط صفا',
  '{0} GROUPS': 'المجموعات: {0}',
  'The list opens on the governing row: the group with the higher of its two utilisations.':
      'القائمة تبدأ بالصف الحاكم: المجموعة الأعلى في أحد استغلاليها.',
  'WHAT DROVE IT': 'ما حكم عليه',
  'his row, cell by cell': 'صفه، خانة بخانة',
  'build374, printed': '⁦build374⁩، كما هو مطبوع',
  'As provided': 'الحديد المقدم',
  'Governing (derived)': 'الحاكم، مشتق',
  'Axial utilisation  Pd / P cap': 'استغلال المحوري  ⁦Pd⁩ / P ⁦cap⁩',
  'Status, as printed: {0}': 'الحالة كما هي مطبوعة: {0}',
  "Moments, his M'x then the app's Mx: Mx {0} then {1}, My {2} then {3} kN·m":
      "العزوم، M'x عنده ثم ⁦Mx⁩ عند التطبيق: ⁦Mx⁩ {0} ثم {1}، ⁦My⁩ {2} ثم {3} ⁦kN·m⁩",
  'His row for the same column and group, as his file prints it. The codes line up because both number the grid the same way, so this is the same column and the difference is the method. His sheet has no frame in it: on the solid-slab system it takes the edge column moment as the beam\'s simple-span wL squared over 8 straight through, and gives an interior column none at all, so this interior column\'s design moment is its minimum-eccentricity floor. This card takes the joint moment the plane frame shares with the column. Two methods, not two frames disagreeing.': 'صفه لنفس العمود والمجموعة، كما يطبعه ملفه. الأكواد تتطابق لأن كليهما يرقم الشبكة بالطريقة نفسها، فهذا هو العمود نفسه والفرق في الطريقة. ولا يوجد في شيمته إطار: في نظام البلاطات المصمتة يأخذ عزم عمود الحافة كعزم بحر بسيط wL²/8 مباشرة، ولا يعطي العمود الداخلي شيئا، فعزم التصميم لهذا العمود الداخلي هو حد اللامركزية الأدنى. وهذه البطاقة تأخذ عزم العقدة الذي يقاسمه الإطار المستوي للعمود. طريقتان، لا إطاران متناقضان.',
  'OVER 1.0': 'أعلى من 1.0',
  'UNDER 1.0': 'أقل من 1.0',
  'the steel provided As': 'الحديد المقدم  ⁦As⁩',
  'the least steel As,min': 'الحديد الأدنى  ⁦As,min⁩',
  'Section did not settle: the sizing iteration oscillated between two sizes on this group, and the larger of the two was taken. That is a guard, not a converged answer, and it is said here rather than hidden.': 'القطاع لم يستقر: تكرار التحجيم تذبذب بين مقاسين في هذه المجموعة، وأخذ الأكبر منهما. هذا تحوط لا جواب متقارب، ويقال هنا بدلا من إخفائه.',
  'Section raised to the group above: this group sized smaller on its own load and was lifted to the size of the group above it, because a column is not detailed smaller than the one over it.': 'رفع القطاع إلى المجموعة الأعلى: هذه المجموعة حجمت أصغر على حملها وحدها فرفعت إلى مقاس المجموعة التي فوقها، لأن العمود لا يفصل أصغر من الذي فوقه.',
  'Axial is the magnified load Pd over the axial capacity, which is the ratio his sheet prints; Pd carries the slenderness amplification, so Pu over the capacity would read lower and wrong. Bending is the larger of Mx over Mcap x and My over Mcap y, not a biaxial interaction surface, and it is not presented as one.': 'المحوري هو الحمل المضخم ⁦Pd⁩ على قدرة المحوري، وهو النسبة التي تطبعها شيمته؛ و⁦Pd⁩ يحمل تضخيم النحافة، فلو قسم ⁦Pu⁩ على القدرة لقرأ أقل وخطأ. والانحناء هو الأكبر بين ⁦Mx⁩ على ⁦Mcap⁩ x و⁦My⁩ على ⁦Mcap⁩ y، وليس سطح تفاعل ثنائي المحاور، ولا يعرض كذلك.',
  '{0} · group {1}': '{0} · مجموعة {1}',
  "Pu is the beam line's own support reaction at this column, the largest any load pattern puts there, times the beam's reaction correction factor. The joint moments below are the 3D frame's - one space frame for the whole building - and it is what says how each joint shares.": 'Pu هو رد فعل إسناد خط الكمرة عند هذا العمود، أكبر ما يضعه أي نمط أحمال هناك، مضروبا في معامل تصحيح رد الفعل للكمرة. وعزوم العقدة أدناه من الإطار ثلاثي الأبعاد، إطار فراغي واحد للمبنى كله، وهو ما يحدد كيف تتقاسم كل عقدة.',
  'The design moment is the larger of the minimum-eccentricity floor, max(max(0.05 b, 20) x Pd / 1000), and the joint moment plus the second-order term. The steel and the capacity checks use it, not the joint moment above.': 'عزم التصميم هو الأكبر بين حد اللامركزية الأدنى، max(⁨max(0.05 b, 20⁩) x Pd / 1000)، وعزم العقدة مضافا إليه حد الرتبة الثانية. والحديد وفحوص القدرة تستخدمه، لا عزم العقدة أعلاه.',

  // Home and slabs words
  'Analysis': 'التحليل',
  // Bar schedules: one table for every element.
  'Bar schedules': 'جدول تسليح',
  'Every element the app designs has its own schedule here, in the same six columns: mark, bar, shape, cut length, number, weight. Every count comes from that element\'s own engine, and every length from the rule printed under its table.': 'لكل عنصر يصممه التطبيق جدول تسليح هنا، بنفس الأعمدة الستة: العلامة، والسيخ، والشكل، وطول القص، والعدد، والوزن. كل عدد من محرك العنصر نفسه، وكل طول من القاعدة المكتوبة تحت جدوله.',
  'A row that prints no number is a row the app cannot count yet, and it says why where the number would be. None of these lengths carries an anchorage or a lap that the app has not transcribed, and no count is typed in anywhere: each one is the element\'s own engine\'s.': 'الصف الذي لا يطبع رقما هو صف لا يستطيع التطبيق حصره بعد، ويقول السبب في موضع الرقم. ولا طول من هذه الأطوال يحمل ربطا أو تراكبا لم ينقله التطبيق، ولا عدد مكتوب يدويا: كل عدد من محرك العنصر نفسه.',

  'Schedules': 'جداول التسليح',
  'Bars': 'الحديد',
  'A schedule per element': 'جدول لكل عنصر',
  'Bars, every element': 'حديد كل عنصر',
  'Counting the bars of every element...': 'جاري حصر حديد كل عنصر...',
  'Elements': 'العناصر',
  'Bars counted': 'أسياخ محسوبة',
  'Not counted': 'غير محسوبة',
  'Steel in these rows': 'وزن الحديد في هذه الصفوف',
  'per panel, {0} × {1} m, {2} mm thick': 'لكل بلاطة، {0} × {1} م، سمك {2} مم',
  'per span, {0} m, on line {1}': 'لكل بحر، {0} م، على محور {1}',
  'per column, {0} × {1} mm, {2} m of height':
      'لكل عمود، {0} × {1} مم، ارتفاع {2} م',
  'per footing, {0} × {1} × {2} m': 'لكل قاعدة، {0} × {1} × {2} م',
  'per cap, {0} × {1} × {2} m, {3} piles':
      'لكل قاعدة خوازيق، {0} × {1} × {2} م، {3} خوازيق',
  'Slab': 'بلاطة',
  'Beam': 'كمرة',
  'Column': 'عمود',
  'Footing': 'قاعدة',
  'Combined footing': 'قاعدة مشتركة',
  'wall': 'حائط',
  'one-way slab panel': 'بلاطة باتجاه واحد',
  'main': 'الحديد الرئيسي',
  'links': 'كانات',
  'dowels': 'أسياخ الربط',
  'bottom': 'سفلي',
  'Scale in the report': 'المقياس في التقرير',
  'top over the support': 'علوي عند الركيزة',
  'bottom, B direction': 'سفلي، اتجاه B',
  'bottom, L direction': 'سفلي، اتجاه L',
  'bottom, across the cap': 'سفلي، عرض القاعدة',
  'top mesh': 'شبكة علوية',
  'all bars': 'كل الأسياخ',
  'Total {0} kg over {1} m² is {2} kg/m².':
      'الإجمالي {0} كجم على {1} م² أي {2} كجم/م².',
  'Footings': 'القواعد',
  'Not built yet': 'لم يبن بعد',
  'Not in either': 'ليس في أي منهما',
  'Not designed': 'غير مصمم',
  'NOT BUILT YET': 'لم يبن بعد',
  'NOT IN EITHER': 'ليس في أي منهما',
  'No bar call': 'لا يوجد تسليح محدد',
  'Sample input': 'مدخلات عينة',
  'NOT DESIGNED': 'غير مصمم',
  'NO BAR CALL': 'لا يوجد تسليح محدد',
  'SAMPLE INPUT': 'مدخلات عينة',
  'At the code L_d the same bar needs {0} mm at eta 1.30 and has {1}: short {2} mm, so it needs a hook the app has not detailed: REVIEW.': 'بطول التماسك في الكود يحتاج نفس السيخ \u2068{0}\u2069 مم عند \u2068η 1.30\u2069 والمتاح \u2068{1}\u2069: ناقص \u2068{2}\u2069 مم، فهو يحتاج خطافا لم يفصله التطبيق: مراجعة.',
  'At the code L_d the same bar needs {0} mm at eta 1.30 and has {1}, so it clears it.': 'بطول التماسك في الكود يحتاج نفس السيخ \u2068{0}\u2069 مم عند \u2068η 1.30\u2069 والمتاح \u2068{1}\u2069، فهو يجتازه.',
  'the app has no stair design, so there is no bar to count; his workbook designs stairs on tab 29, a real design sheet that cites 6-2-1-1-1, 6-2-1-2 and 6-2-1-3 (pages 6-3 to 6-7) and returns a verdict, so this is a gap in the app, not a feature the product never had': 'التطبيق ليس عنده تصميم سلالم، فلا يوجد سيخ يعد؛ وشيته يصمم السلالم على تبويب \u206829\u2069 «السلالم Stairs»، ورقة تصميم حقيقية تستشهد ب \u20686-2-1-1-1\u2069 و\u20686-2-1-2\u2069 و\u20686-2-1-3\u2069 (ص \u20686-3\u2069 إلى \u20686-7\u2069) وتخرج حكما، فهذه ثغرة في التطبيق لا خاصية لم تكن في المنتج',
  'A stair module would need four things the app does not have: the flight geometry, the loads, the design itself, and the bar layout rules.': 'موديول السلالم يحتاج أربعة أشياء ليست في التطبيق: هندسة القلبة، والأحمال، والتصميم نفسه، وقواعد توزيع الحديد.',
  'A row that prints no number says which of these it is, in the label it carries:': 'السطر الذي لا يطبع رقما يقول أي واحد من هؤلاء هو، في العلامة التي يحملها:',
  'the app has no design for that element yet, and the row names the workbook tab where his does design it': 'التطبيق ليس عنده تصميم لهذا العنصر بعد، والسطر يسمي ورقة الشيت التي يصممها عليها هو',
  'neither product designs it, so there is no gap to close':
      'لا أحد من المنتجين يصممه، فلا توجد ثغرة تغلق',
  'the element is designed, but its engine chooses no bar for that steel':
      'العنصر مصمم، لكن محركه لا يختار حديدا لهذا التسليح',
  'the element is designed from a sample or a default input, not from this building':
      'العنصر مصمم من مدخل عينة أو مدخل افتراضي، لا من هذا المبنى',
  'None of these lengths carries an anchorage or a lap the app has not transcribed, and no count is typed in anywhere: each one comes from the element\'s own engine.': 'ولا طول من هذه الأطوال يحمل تثبيتا أو تراكبا لم ينقله التطبيق، ولا عدد مكتوب بيد في أي مكان: كل واحد منها يأتي من محرك العنصر نفسه.',
  'Link length: two sides each way inside a {0} mm cover, plus a 10 d hook at each end, the same rule the column engine uses for its stirrups.': 'طول الكانة: ضلعان في كل اتجاه داخل غطاء \u2068{0}\u2069 مم، زائد خطاف \u206810 d\u2069 في كل نهاية، وهي القاعدة نفسها التي يستخدمها محرك الأعمدة لكاناته.',
  'The count is one column of this group: {0} bars on one face and {1} on the other, {2} in all.': 'العدد لعمود واحد من هذه المجموعة: \u2068{0}\u2069 سيخ على وجه و\u2068{1}\u2069 على الوجه الآخر، \u2068{2}\u2069 إجمالا.',
  'the engine sizes the top mesh by area only, {0} mm²/m, and chooses no bar and no spacing for it, so there is no count here': 'المحرك بيصمم الشبكة العلوية بالمساحة بس، {0} mm²/m، ومش بيختار سيخ ولا تباعد ليها، فمفيش عدد هنا',
  'the wall engine\'s own call: phi {0} at {1} mm, {2} bars a face over the {3} m {4}, both faces; {5}': 'نداء محرك الحوائط نفسه: قطر \u2068{0}\u2069 على مسافة \u2068{1}\u2069 مم، \u2068{2}\u2069 سيخا في الوجه على طول \u2068{3}\u2069 م من \u2064{4}\u2064، في الوجهين؛ \u2068{5}\u2069',
  'the bearing capacity from the soil report': 'قدرة التحمل من تقرير الجسات',
  'the dead-to-live load ratio': 'نسبة الأحمال الميتة إلى الحية',
  'the engine sizes the transverse steel by area only, {0} mm²/m, and chooses no bar and no spacing, so there is no count here': 'المحرك يقدر الحديد العرضي بالمساحة فقط، \u2068{0}\u2069 مم²/م، ولا يختار سيخا ولا مسافة، فلا يوجد عدد هنا',
  'blocked on the wall chooser: it is being changed to a 125 mm floor with the diameter chosen from the area, so a bar call printed here today would change under it. The engine gives the steel each face ({0} mm²) and chooses no diameter and no spacing.': 'موقوف على منتقي الحوائط: يجري تغييره إلى حد أدنى \u2068125\u2069 مم مع اختيار القطر من المساحة، فأي نداء حديد يطبع هنا اليوم سيتغير تحته. والمحرك يعطي الحديد لكل وجه (\u2068{0}\u2069 مم²) ولا يختار قطرا ولا مسافة.',
  'The cap\'s bottom bars are counted in one direction only: the engine sizes one direction, and a second direction would be a number this file invented.': 'حديد القاع محسوب في اتجاه واحد فقط: المحرك يصمم اتجاها واحدا، واتجاه ثان سيكون رقما من تأليف هذا الملف.',
  'The top marks are two strips, one at each support the bars serve, so the count of a top row is the strip count times two.': 'حديد العلو شريحتان، واحدة عند كل ركيزة يخدمها الحديد، فعدد سطر العلو ضعف عدد الشرائح.',
  'This cap is the app\'s sample input, not a cap in the building: the app has no pile-cap geometry from the model yet, so these bars are the engine\'s answer for that sample and do not pass for the building\'s own.': 'هذه القاعدة مدخل عينة داخل التطبيق، لا قاعدة في المبنى: التطبيق ليس عنده هندسة قاعدة خازوقية من الموديل بعد، فهذا الحديد جواب المحرك عن تلك العينة ولا يصلح أن يمر كأنه حديد المبنى.',
  'neither product designs a tank: his workbook has no tank design sheet at all, only an isolated calculator inside tab 23 whose own header says it reads from and feeds nothing (tab 26 displays it and tab 16 draws it). There is nothing to schedule in either product, and no number is invented for it': 'لا أحد من المنتجين يصمم خزانا: شيت المستخدم ليس فيه ورقة تصميم خزان أصلا، بل حاسبة منفصلة داخل تبويب \u206823\u2069 «\u2068\u2068Engineering Formula Library\u2069\u2069» ورأسها نفسه يقول إنها تقرأ من غيرها ولا تغذي شيئا (تبويب \u206826\u2069 «\u2068Chart\u2069» يعرضها وتبويب \u206816\u2069 «القطاعات \u2068Sections\u2069» يرسمها). فلا شيء يجدول في أي من المنتجين، ولا يؤلف له رقم.',
  'the wall design produced no steel area, so there is nothing to count; the row is blocked on the wall chooser as well': 'تصميم الحافة لم ينتج مساحة حديد، فلا يوجد ما يعد؛ والسطر موقوف على منتقي الحوائط كذلك',
  'the app has no hollow-block slab design yet, so there is nothing to count; his workbook designs it on tab 6, one of the four slab systems it branches on, so this is a gap in the app, not a feature the product never had': 'التطبيق ليس عنده تصميم بلاطة هولوك بلوك بعد، فلا يوجد ما يعد؛ وشيته يصممها على تبويب \u20686\u2069 «البلاطات \u2068Slabs\u2069»، وهي واحدة من أربعة أنظمة بلاطات يتفرع عليها، فهذه ثغرة في التطبيق لا خاصية لم تكن في المنتج',
  'the app has no waffle slab design yet, so there is nothing to count; his workbook designs it on tab 6, one of the four slab systems it branches on, so this is a gap in the app, not a feature the product never had': 'التطبيق ليس عنده تصميم بلاطة وافل بعد، فلا يوجد ما يعد؛ وشيته يصممها على تبويب \u20686\u2069 «البلاطات \u2068Slabs\u2069»، وهي واحدة من أربعة أنظمة بلاطات يتفرع عليها، فهذه ثغرة في التطبيق لا خاصية لم تكن في المنتج',
  'the app has no slab panel design yet for this panel, so there is nothing to count; his workbook designs slab systems on {0}, so this is a gap in the app': 'التطبيق ليس عنده تصميم بلاطة لهذه اللوحة بعد، فلا يوجد ما يعد؛ وشيته يصمم أنظمة البلاطات على {0}، فهذه ثغرة في التطبيق',
  'Pile cap': 'قاعدة خازوقية',
  'Deflection, total': 'الترخيم، الكلي',
  'Deflection, after the finishes': 'الترخيم، بعد التشطيبات',
  'Deflection, instantaneous (dead + live)': 'الترخيم، اللحظي (ميت + حي)',
  'Thickness route': 'طريق السماكة',
  'Pu not computed: the loads are not entered': '⁦Pu⁩ مش محسوب: الأحمال مش مدخلة',
  'Two methods: the beam\'s end moment at this support is not computed, so only the frame solve is shown':
      'طريقتين: عزم نهاية الكمرة عند الركيزة دي مش محسوب، فمعروض حل الفريم بس',
  'No column of this suggestion can be shown yet: the model carries no column at that position':
      'مفيش عمود من الاقتراح ده يظهر لسه: الموديل مافيهوش عمود في الموضع ده',
  'Eq 4-82, its five conditions standing':
      'معادلة 4-82 وشروطها الخمسة كلها متحققة',
  'the span/depth ratio of 6-2-1-3-2, because a condition of Eq 4-82 does not hold':
      'نسبة البحر/العمق في 6-2-1-3-2، لأن شرط من شروط معادلة 4-82 مش متحقق',
  'The other route': 'الطريق التاني',
  'the span/depth ratio would have given {0} mm, and Eq 4-82 governs here':
      'نسبة البحر/العمق كانت هتدي {0} مم، ومعادلة 4-82 هي الحاكمة هنا',
  'Eq 4-82 would have given {0} mm, and it cannot stand here; the ratio governs':
      'معادلة 4-82 كانت هتدي {0} مم، ومش قادرة تقف هنا؛ فالنسبة هي الحاكمة',
  'not computed: the sustained share of the live load is the designer\'s, and it is not entered':
      'مش محسوب: الجزء الدائم من الحمل الحي بيحدده المصمم، ومش مدخل',
  'PARTIAL · deflection not computed': 'جزئي · الترخيم مش محسوب',
  'Deflection, live instantaneous': 'الترخيم، الحي اللحظي',
  'not computed: a value the calculation needs is not entered':
      'مش محسوب: قيمة محتاجها الحساب مش مدخلة',
  'the cap this design stands on': 'القاعدة اللي التصميم واقف عليها',
  'Length × width × depth': 'الطول × العرض × العمق',
  'Pile capacity': 'قدرة الخازوق',
  'Bottom bar': 'سيخ القاع',
  'the cap, its steel and its loads': 'القاعدة، حديدها وأحمالها',
  'Bottom steel, both directions': 'حديد القاع في الاتجاهين',
  'Steel provided per metre': 'الحديد المقدم لكل متر',
  'Pile load, ultimate': 'حمل الخازوق، الأقصى',
  'Anchorage': 'التماسك',
  // The flat slab page's own labels, carried from the branch dictionary that
  // built the page. Two had no Arabic there and are marked for review.
  '6-19 gives the moment and not the length: the length is yours': 'البند 6-19 بيدي العزم مش الطول: الطول قرارك',
  'DROP PANEL': 'بلاطة السقوط',
  'Flat slab': 'بلاطة مسطحة',
  'PUNCHING': 'اختراق القص',
  'SPAN-MIDDLE TOP BARS': 'حديد علوي في منتصف البحر',
  'STEEL IN EACH STRIP': 'الحديد في كل شريحة',
  'THE EMPIRICAL METHOD, 6-2-5-5': 'الطريقة التقريبية 6-2-5-5',
  'THE METHOD\'S CONDITIONS': 'شروط الطريقة',
  'detailing not computed': 'التفصيل مش محسوب',
  'each with its own clause': 'كل رقم ببنده',
  'every row the engine makes, with its key and its source': 'كل صفوف المحرك بمعرفها ومصدرها',
  'interior (default)': 'داخلي، افتراضي',
  'leave both empty when there is none': 'سيبهما فاضيين لو مفيش سقوط',
  'per square metre, before the app\'s own factors': 'للمتر المربع، قبل معاملات التطبيق',
  'provides': 'يوفي',
  'short': 'ناقص',
  'six rows of panels each way, and their spans': 'صفوف البواكي في الاتجاهين وبحورها',
  'the check that governs a flat slab, at the top of the page': 'الفحص اللي بيحكم البلاطة المسطحة، في أول الصفحة',
  'the engine made no punching row for this panel': 'المحرك ماعملش صف اختراق للبلاطة دي',
  'the four kinds, each on its own line': 'الأنواع الأربعة، كل نوع في سطر',
  'the panel, its columns and its drop panel': 'الباكية وأعمدتها وسقوطها',
  // NEEDS ARABIC REVIEW: written here so an Arabic screen does not print English.
  'the panel\'s edge': 'حرف البلاطة',
  'the two groups of top steel are drawn apart on purpose': 'الحديد العلوي في الاتجاهين مرسوم منفصل عن قصد',

  // The flat slab's own fields: the words he types into, in the order the page
  // asks them. Engineering terms, not a literal translation of the English.
  'Span L1': 'البحر ⁦L1⁩',
  'Span L2': 'البحر ⁦L2⁩',
  'Column across L1': 'عرض العمود على ⁦L1⁩',
  'Column across L2': 'عرض العمود على ⁦L2⁩',
  'Rows of panels each way, L1': 'عدد البلاطات في اتجاه ⁦L1⁩',
  'Rows of panels each way, L2': 'عدد البلاطات في اتجاه ⁦L2⁩',
  'Bays next to each other, largest difference': 'أكبر فرق بين بحرين متجاورين',
  'Bays that are not adjacent, largest difference': 'أكبر فرق بين بحرين مش متجاورين',
  'Edge bay span': 'بحر الطرف',
  'Interior bay span': 'بحر داخلي',
  'Drop panel width': 'عرض البلاطة الساقطة',
  'Drop panel depth': 'عمق البلاطة الساقطة',

  // The words inside the flat slab's section. The clause address is not among
  // them: an address is a field printed into a sentence, never typed into a
  // translated string, where the reversal acts on it.
  'at the face': 'عند الوش',
  'section, vertical scale x6': 'مقطع، المقياس الرأسي ×6',
  'span-middle top bars': 'حديد علوي في منتصف البحر',
  'span-middle top bars: length - the clause gives the moment, not the length':
      'حديد علوي في منتصف البحر، الطول — البند بيدي العزم مش الطول',
  'the bars at the column face and the bars at the middle of the span are two groups - not one continuous bar':
      'شبكتين منفصلتين، مش سيخ متصل',
  // NEEDS ARABIC REVIEW: written here so an Arabic screen does not print English.
  '{0} fields still hold the app\'s default values': '{0} خانة لسه فيها القيم الافتراضية بتاعة التطبيق',
  'Flat slabs': 'البلاطات المسطحة',
  // The cap and the flat slab print these under their check rows. The English
  // is the key the engine hands to tr/trf; the Arabic is the same sentence in
  // the app's voice. specs/arabic-notes-batch.md is the batch they came in.
  'cl 4-2-4-1 with the factor of 2.': 'البند 4-2-4-1 بمعامل 2.',
  'L_d against the length from the column face to the cap edge less the cover.': '⁦L_d⁩ مقابل الطول من وش العمود لحرف الهامة ناقص الغطاء.',
  'The straight length available is {0} mm and L_d is {1} mm: the bar cannot be straight, it is bent. The tail the detail has to state is {2} mm.': 'الطول المستقيم المتاح {0} مم والمطلوب ⁦L_d⁩ = {1} مم: السيخ مش ممكن يبقى مستقيم، بيتعمل بعكفة. طول الذيل اللي الديتيل لازم يقوله {2} مم.',
  '3 φ = {0} mm between pile centres; {1} mm available.':
      '3 φ = {0} مم بين مراكز الخوازيق؛ والمتاح {1} مم.',
  // The cap page's own lines. Each one was printing English on the Arabic
  // page because no key existed: a sentence the app generates needs a key
  // whether or not anyone has written it down yet.
  'Every field is the engineer\'s, except the one marked assumed':
      'كل خانة من المهندس، إلا اللي مكتوب جنبه «افتراضي»',
  'Every field is the engineer\'s; a field left empty says so':
      'كل خانة من المهندس، واللي مش مدخل بيقول إنه مش مدخل',
  'FAIL: a check is over its limit': 'فشل: فيه فحص فوق حده',
  'FAIL: {0} check(s) over the limit': 'فشل: {0} فحص فوق حده',
  // Short enough to stay on one line: the long sentence wrapped and left one
  // word («مدخل») alone on a second line, which reads as a mistake.
  'FAIL {0}': 'فشل {0}',
  'MISSING AN INPUT {0}': 'ناقص مدخل {0}',
  'NOT COMPUTED: {0} check(s) missing an input': 'مش محسوب: {0} فحص ناقص مدخل',
  'REVIEW: {0} check(s) not computed, so the cap is not closed':
      'مراجعة: {0} فحص غير محسوب، فالهامة مش مقفولة',
  'PASS: every check computed and within limit':
      'سليم: كل الفحوص محسوبة وداخل الحد',
  'Length L (mm)': 'الطول L، مم',
  'Width B (mm)': 'العرض B، مم',
  'Thickness (mm)': 'السمك، مم',
  'Cover (mm)': 'الغطاء، مم',
  'Column (mm)': 'مقاس العمود، مم',
  'Axial load Pu (kN)': 'الحمل الرأسي Pu \u2066(kN)\u2069',
  'Bottom bar (mm)': 'السيخ السفلي، مم',
  'Pile capacity (kN)': 'قدرة الخازوق \u2066(kN)\u2069',
  'fcu (MPa)': '⁦fcu⁩، ميجا باسكال',
  'fy (MPa)': '⁦fy⁩، ميجا باسكال',
  'Aggregate (mm)': 'أقصى مقاس ركام، مم',
  'Exposure section': 'قسم التعرض',
  // The durability condition of tables (2-21) to (2-23): the environment the
  // concrete has to survive, and the third of the three covers a member
  // answers to. The keys are the ids the project stores and the tsv names
  // (docs/references/durability-cover.tsv, column condition_id), so the row on
  // the screen and the row in the reference are the same row. The Arabic is
  // the print's own condition column, with its brackets opened out: a bracketed
  // group inside an Arabic value is what the bidi guards exist to stop.
  'Durability condition, tables 2-21 to 2-23':
      'شرط الدوام — جداول 2-21..2-23',
  'carbonation_severe_dry': 'بيئة شديدة الجفاف، رطوبة نسبية أقل من 30٪',
  'carbonation_dry_or_permanently_wet':
      'جفاف رطوبة نسبية من 30 إلى 50٪، أو بلل دائم',
  'carbonation_near_continuous_wet': 'بلل شبه مستمر ونادر الجفاف',
  'carbonation_moderate_humidity': 'رطوبة معتدلة، رطوبة نسبية من 50 إلى 70٪',
  'carbonation_wet_dry_cycles': 'دورات من البلل والجفاف',
  'chlorides_moderate_humidity': 'أجواء رطوبة معتدلة محملة بالكلوريدات',
  'chlorides_pools_industrial_waste':
      'أحواض سباحة وعناصر معرضة لمخلفات صناعية بها كلوريدات',
  'chlorides_wet_dry_cycles':
      'دورات بلل وجفاف مع كلوريدات، كباري ورصف طرق وممرات طائرات ومواقف',
  'seawater_salt_laden_air': 'أجواء محملة بالأملاح',
  'seawater_continuous_immersion_precast':
      'غمر مستمر بماء البحر، خرسانة سابقة الصب',
  'seawater_continuous_immersion_in_situ': 'غمر مستمر بماء البحر، صب في الموقع',
  'seawater_tidal_and_splash': 'مناطق المد والجزر وتلاطم الأمواج',
  'table 6-3, p.6-18: Ln/{0} for f_y {1}, {2} {3}, on the clear span {4} mm': 'جدول 6-3، ص.6-18: ⁦Ln/⁩‎{0}‎ ل⁦f_y⁩ ‎{1}‎، {2} {3}، على البحر الصافي ‎{4}‎ مم',
  '6-2-5-2-b, p.6-18: the larger of a twentieth of the panel, a fifteenth of the storey height and 200 mm': '6-2-5-2-ب، ص.6-18: الأكبر من عشر البحر، وسدس ارتفاع الدور، و200 مم',
  '6-2-5-6, p.6-24: three rows of panels at least in both directions': '6-2-5-6، ص.6-24: تلات صفوف بلاطات على الأقل في الاتجاهين',
  '6-2-5-6, p.6-24: the longer side over the shorter, 1.3 at most': '6-2-5-6، ص.6-24: الضلع الأطول على الأقصر، 1٫3 كحد أقصى',
  '6-2-5-6, p.6-24: neighbouring panels within a tenth, and the group within a fifth': '6-2-5-6، ص.6-24: البلاطات المتجاورة في حدود العشر، والمجموعة في حدود الخمس',
  '6-2-5-6, p.6-24: the bays that are not next to each other within a fifth of the larger, on top of the tenth between neighbours': '6-2-5-6، ص.6-24: البحور اللي مش جنب بعض في حدود خمس الأكبر، فوق العشر بين المتجاورين',
  '6-2-5-6, p.6-24: an edge bay may be shorter than an interior one and may not be longer, so a longer edge bay is outside the method': '6-2-5-6، ص.6-24: البحر الطرفي ممكن يبقى أقصر من الداخلي ومينفعش يبقى أطول، فبحر طرفي أطول بيخرج برة الطريقة',
  '6-2-5-6, p.6-24: the live load not over twice the dead load': '6-2-5-6، ص.6-24: الحمل الحي مش أكتر من ضعف الميت',
  '6-2-5-5-6, p.6-31: an edge beam three slab thicknesses deep, or a slab reaching a quarter of the panel past the columns': '6-2-5-5-6، ص.6-31: كمرة طرفية بعمق تلات سماكات بلاطة، أو بلاطة بتعدي ربع البحر بعد الأعمدة',
  'eq 6-18, p.6-24: W L2/8 times [L1 - 2D/3] squared, on W = {0} kN/m2. D is the column\'s dimension along L1: the page defines L1, L2 and W and leaves D, so that is the app\'s reading of an undefined symbol, not a printed definition. It is a computed value, not a check: the check on it is the steel below': 'معادلة 6-18، ص.6-24: W L2/8 في \u2066[L1 - 2D/3]\u2069 تربيع، على W = ‎{0}‎ كN/م². وD هو بعد العمود في اتجاه L1: الصفحة بتعرف L1 وL2 وW وبتسيب D، فده قراية التطبيق لرمز غير معرف، مش تعريف مطبوع. وهو رقم محسوب مش فحص: الفحص عليه هو الحديد اللي تحت',
  'table 6-5, p.6-24: {0} moments from the static moment, for a {1} with edge support type {2}. The type is read off the page\'s own definition on p.6-25: a is no edge beams, b is edge beams at least three slab thicknesses deep': 'جدول 6-5، ص.6-24: {0} عزوم من العزم الساكن، ل{1} بنوع سند طرفي {2}. والنوع مقروء من تعريف الصفحة نفسها على ص.6-25: أ يعني مفيش كمرات طرفية، وب يعني كمرات طرفية بعمق تلات سماكات على الأقل',
  '6-19, p.6-25 gives the moment at the middle of the span and not the length of the bar: no length is entered, so the drawing shows none rather than a number the app made up': '6-19، ص.6-25 بيدي العزم عند منتصف البحر ومش طول السيخ: ومفيش طول مدخل، فالرسمة بتبين من غير طول بدل رقم التطبيق يختلقه',
  'the tightest row: {0}, {1} in {2} ({3} kNm/m), φ{4} @ {5} mm gives {6} mm2/m against {7} asked for': 'أضيق صف: {0}، {1} في {2} \u2066(‎{3}‎ كN.م/م)\u2069، φ‎{4}‎ @ ‎{5}‎ مم بيدي ‎{6}‎ مم²/م مقابل ‎{7}‎ مطلوبة',
  '6-2-5-2-e, p.6-19: with no drop panel the column strip is half the smaller panel dimension and the middle strip is the rest': '6-2-5-2-ه، ص.6-19: من غير بلاطة ساقطة، شريط العمود نص أصغر بعد في البحر والشريط الأوسط الباقي',
  'the column reaction against the punching capacity of the round perimeter pi (D + d) = {0} mm at d = {1} mm, through the punching engine the Punching screen uses': 'رد فعل العمود مقابل سعة الثقب للمحيط الدائري pi \u2066(D + d)\u2069 = ‎{0}‎ مم عند d = ‎{1}‎ مم، من محرك الثقب اللي شاشة الثقب بتستخدمه',
  'the column reaction against the punching capacity of the perimeter at d = {0} mm, through the punching engine the Punching screen uses': 'رد فعل العمود مقابل سعة الثقب للمحيط عند d = ‎{0}‎ مم، من محرك الثقب اللي شاشة الثقب بتستخدمه',
  'condition 2: bays that are not adjacent': 'الشرط 2: بحور مش متجاورة',
  'condition 2: the edge bay is not longer': 'الشرط 2: البحر الطرفي مش أطول',
  'edge support: not a 6-2-5-6 condition (6-2-5-5-6, p.6-31, solid slabs)': 'السند الطرفي: مش شرط من 6-2-5-6 (6-2-5-5-6، ص.6-31، بلاطات صلدة)',
  'The cap screen, its card and its checks': 'شاشة القاعدة، كرتها وفحوصاتها',
  'Pile caps designed': 'قواعد خازوقية مصممة',
  'STRUT AND TIE': 'الشديلة',
  'PILE SPACING': 'تباعد الخوازيق',
  'MINIMUM TENSILE STEEL': 'الحد الأدنى لتسليح الشد',
  'MINIMUM THICKNESS': 'الحد الأدنى للسماكة',
  'Axial capacity': 'مقاومة الحمل المحوري',
  'Moment in X after the biaxial factor': 'العزم في الاتجاه X بعد معامل β',
  'Moment in Y after the biaxial factor': 'العزم في الاتجاه Y بعد معامل β',
  'Longitudinal steel against the minimum': 'التسليح الطولي مقابل الحد الأدنى',
  'Longitudinal steel ratio, ceiling': 'الحد الأقصى لنسبة التسليح الطولي',
  'Slenderness': 'النحافة',
  'P_u against the section capacity, at {0} % utilisation.': '⁦P_u⁩ مقابل مقاومة القطاع، بنسبة استغلال {0}٪.',
  "The equivalent moment after beta against that direction's capacity.": 'العزم المكافئ بعد β مقابل قدرة الاتجاه.',
  'The same comparison in the other direction.': 'نفس المقارنة في الاتجاه التاني.',
  'Provided {0} mm2 against a minimum of {1} mm2. The minimum is the '
      'greater of:\n'
      '• the floor on the actual section, {2} mm2 ({7} % of the {8} mm2 built)\n'
      '• the strength limb at mu = {3} % on P_d = {4} kN, {5} mm2 ({9} % of the {10} mm2 required)\n'
      'Governing: {6}.': 'المسلح \u2066{0}\u2069 مم² مقابل حد أدنى \u2066{1}\u2069 مم².\n'
      'الحد الأدنى هو الأعلى من:\n'
      '• أرضية على القطاع الفعلي \u2066{2}\u2069 مم² · \u2066{7}\u2069٪ من \u2066{8}\u2069 مم² المنفذة\n'
      '• حد المقاومة عند \u2066μ = {3}\u2069٪ على \u2066P_d = {4} kN\u2069 = \u2066{5}\u2069 مم² · \u2066{9}\u2069٪ من \u2066{10}\u2069 مم² المطلوبة\n'
      'الحاكم: {6}.',
  "The ceiling by the column's position, with the ratio taken on the actual section. This is the ceiling; the row above is the floor, and they are not the same check.{0}": 'الحد الأقصى حسب موضع العمود، والنسبة محسوبة على القطاع الفعلي. ده السقف، والصف اللي فوقه هو الأرضية، والاتنين مش نفس الفحص.{0}',
  'Past the table the code raises the minimum steel by Eq 6-48 or 6-49, and the column then takes an additional moment, so the state is a review.': 'لو النحافة عدت الجدول، الكود بيرفع الحد الأدنى للتسليح بمعادلة 6-48 أو 6-49، والعمود بياخد عزم إضافي بعد كده، فالحالة مراجعة.',
  'the 0.60 % floor on the actual section': 'أرضية 0.60٪ على القطاع الفعلي',
  'the strength limb': 'حد المقاومة',
  'The least tensile steel of cl 6-7-1 item 2 (printed p.6-69) against the bottom steel this cap carries: {0} percent of Ac governs here, and the five 12 mm bars per metre floor {1}. {2} set the bars: the flexure asked for {3} mm2/m against the minimum {4} mm2/m.': 'أقل تسليح شد في البند 6-7-1 بند 2 (ص.6-69) مقابل حديد القاع اللي الهامة شايله: نسبة {0} في المية من ⁦Ac⁩ هي الحاكمة هنا، وحد الخمس أسياخ 12 مم في المتر {1}. {2} هو اللي حدد الأسياخ: الانحناء طلب {3} مم²/م مقابل الحد الأدنى {4} مم²/م.',
  'the minimum': 'الحد الأدنى',
  'the flexure': 'الانحناء',
  'is under it': 'أقل من النسبة دي',
  'is the larger of the two': 'هو الأكبر من النسبة',
  'cl 6-7-1 item 5 (printed p.6-69): 400 mm or the smaller column dimension, whichever is larger, against the thickness designed.': 'البند 6-7-1 بند 5 (ص.6-69): 400 مم أو أصغر بعد للعمود، أيهما أكبر، مقابل السماكة المصممة.',
  'ANCHORAGE': 'الربط',
  'the cap is not designed: f_cu and f_y are the project\'s grades and neither is entered':
      'القاعدة مش متصممة: ⁦f_cu⁩ و⁦f_y⁩ هما درجات المشروع ومفيش ولا واحد منهم مدخل',
  'the cap: its plan and its bars': 'القاعدة: مسقطها وحديدها',
  'Punching: {0} governs, {1} N/mm² against 4-46-a {2} and 4-46-b {3}.': 'الاختراق: \u2068{0}\u2069 هو الحاكم، \u2068{1}\u2069 نيوتن/مم² مقابل \u20684-46-a\u2069 \u2068{2}\u2069 و\u20684-46-b\u2069 \u2068{3}\u2069.',
  '{0} mm, set by {1}; punching would have needed {2}, one-way shear {3} and flexure {4}.': 'السماكة \u2068{0}\u2069 مم، حددها {1}؛ والاختراق كان يحتاج \u2068{2}\u2069، والقص باتجاه واحد \u2068{3}\u2069، والانحناء \u2068{4}\u2069.',
  'The steel is the minimum, {0} mm² each way; bending asked for less.': 'الحديد هو الحد الأدنى، \u2068{0}\u2069 مم² في كل اتجاه؛ والانحناء طلب أقل.',
  'The steel comes from bending: {0} mm² in B and {1} in L, against the minimum {2}.': 'الحديد من الانحناء: \u2068{0}\u2069 مم² في اتجاه \u2068B\u2069 و\u2068{1}\u2069 في اتجاه \u2068L\u2069، مقابل الحد الأدنى \u2068{2}\u2069.',
  'Anchorage: the engine needs {0} mm and has {1} mm, so the bottom bars are straight.': 'التثبيت: المحرك يحتاج \u2068{0}\u2069 مم والمتاح \u2068{1}\u2069 مم، فحديد القاع مستقيم.',
  'Clear spacing {0} mm between the bottom bars; crack width {1} against {2}.': 'الفراغ الصافي \u2068{0}\u2069 مم بين حديد القاع؛ وعرض الشرخ \u2068{1}\u2069 مقابل \u2068{2}\u2069.',
  'A row that prints no number says why where the number would be, and which of three things it is: NOT DESIGNED means the app has no design for that element yet (the row names the workbook tab where his does design it, unless neither product does); NO BAR CALL means the element is designed but its engine chooses no bar for that steel; SAMPLE INPUT means the element is designed from a sample or a default input rather than from this building. None of these lengths carries an anchorage or a lap the app has not transcribed, and no count is typed in anywhere: each one is the element\'s own engine\'s.': 'السطر الذي لا يطبع رقما يقول السبب مكان الرقم، ويقول أي واحد من ثلاثة هو: «غير مصمم» يعني أن التطبيق ليس عنده تصميم لهذا العنصر بعد (والسطر يسمي ورقة الشيت التي يصممها عليها هو، إلا إذا لم يكن أي من المنتجين يصممها)؛ «لا نداء حديد» يعني أن العنصر مصمم لكن محركه لا يختار حديدا لهذا التسليح؛ «مدخلات عينة» يعني أن العنصر مصمم من مدخل عينة أو مدخل افتراضي لا من هذا المبنى. ولا طول من هذه الأطوال يحمل تثبيتا أو تراكبا لم ينقله التطبيق، ولا عدد مكتوب بيد في أي مكان: كل واحد منها من محرك العنصر نفسه.',
  'Reports': 'التقارير',
  'Steel': 'الحديد',
  'Thickness  t': 'السمك  t',

  // Frame loads
  'Frame loads': 'أحمال الإطار',
  'LOAD CALCULATION / THE FRAME IS FED BY THIS':
      'حساب الأحمال / الإطار يغذى من هنا',
  'Heaviest joint': 'أثقل عقدة',
  'factored': 'مضروب في معاملات',
  'Total factored on the grid': 'إجمالي الأحمال المضروبة على الشبكة',
  'beam lines': 'خط كمرة',
  'WHAT THE LOADS ARE': 'ما هي الأحمال',
  'dead and live apart, then combined': 'الدائم والحي منفصلين ثم مجتمعين',
  'THE COMBINATION': 'التركيبة',
  'as shown': 'كما هي معروضة',
  'Dead': 'الدائم',
  'Live': 'الحي',
  'wu = {0} × dead + {1} × live': '⁦wu⁩ = {0} × ميت + {1} × حي',
  'THE LINES': 'الخطوط',
  'each load on its own line': 'كل حمل في سطر',
  'THE FRAME': 'الإطار',
  'X frame on grid line {0} m': 'إطار X على خط {0} م',
  'loads drawn on the beams': 'الأحمال مرسومة على الكمرات',
  'Slab self weight': 'وزن البلاطة الذاتي',
  'Finishes and services': 'التشطيبات والخدمات',
  'Live load': 'الحمل الحي',
  'Wall on an exterior line': 'الحائط على خط خارجي',
  'Dead factor': 'معامل الدائم',
  'Live factor': 'معامل الحي',
  'The frame analysis is fed by these numbers: every beam line carries its slab by its own tributary width, its own weight and the wall where there is one, and the live load separately. Each field above is editable and every edit re-runs the calculation and the frame with it.': 'تحليل الإطار يغذى من هذه الأرقام: كل خط كمرة يحمل بلاطته بعرض تجميعه الخاص، ووزنه الذاتي، والحائط حيث يوجد، والحمل الحي منفصلا. وكل حقل أعلاه قابل للتعديل وكل تعديل يعيد حساب الأحمال والإطار معها.',

  // Punching
  'Punching': 'الاختراق',
  'SHEAR': 'القص',
  'EXACT': 'الدقيق',
  'his sheet, C270 to C274': 'الشيت، من ⁦C270⁩ إلى ⁦C274⁩',
  'interior': 'داخلي',
  'edge': 'طرفي',
  'corner': 'ركني',
  'CRITICAL PERIMETER AND CAPACITY, EQ 4-46':
      'المحيط الحرج والسعة، معادلة \u20684-46\u2069',
  'MOMENT TRANSFER, SIMPLIFIED, EQ 6-25':
      'نقل العزم، المبسطة، معادلة \u20686-25\u2069',
  'EXACT METHOD, EQS 6-20 TO 6-23':
      'الطريقة الدقيقة، المعادلات \u20686-20\u2069 إلى \u20686-23\u2069',
  'interior only': 'داخلي فقط',
  'The exact method of 6-2-5-6 has its own tab, and it is the one that decides on an interior column.': 'الطريقة الدقيقة للبند \u20686-2-5-6\u2069 لها تبويبها، وهي التي تحكم في العمود الداخلي.',
  'The pairing of Eq 6-25 with the Eq 4-46 capacity is a REVIEW on his own page, not a pass here. Nothing on this screen transfers a moment for an edge or corner column.': 'ربط معادلة \u20686-25\u2069 بسعة \u20684-46\u2069 مراجعة على صفحة الشيت نفسه، لا نجاح هنا. ولا شيء في هذه الشاشة ينقل عزما لعمود طرفي أو ركني.',
  'The block stays blank on an edge or corner column, which is where his sheet leaves it.':
      'الكتلة تبقى فارغة في العمود الطرفي أو الركني، وهكذا يتركها الشيت.',
  'M is blank, so there is nothing to compare: the sheet refuses to pass this row.':
      'العزم \u2068M\u2069 فارغ، فلا شيء يقارن: الشيت يرفض تمرير هذا السطر.',

  // Wall editor
  'Add a wall': 'أضف حائطا',
  'Add your first wall': 'أضف أول حائط',
  'Edit the wall': 'عدل الحائط',
  'Save the wall': 'احفظ الحائط',
  'Delete': 'احذف',
  'Edit': 'عدل',
  'Add': 'أضف',
  'NO WALLS': 'لا حوائط',
  'bracing': 'التدعيم',
  'rho': 'نسبة التسليح',
  'A blank field stays blank. The engine prints REVIEW for it, and never reads it as a zero.':
      'الحقل الفارغ يبقى فارغا. المحرك يطبع عليه مراجعة، ولا يقرأه صفرا أبدا.',
  'Field': 'الحقل',
  'Unit': 'الوحدة',
  'Cell': 'الخلية',
  'This project holds no walls. Add one, and it is designed by the same engine the demo rows used.': 'هذا المشروع بلا حوائط. أضف حائطا، وسيصممه المحرك نفسه الذي صمم به السطور التجريبية.',

  // Language sweep: the strings these screens already asked tr() for and the
  // dictionary did not yet carry. A missing key falls back to English, so an
  // untranslated line was visible on a render but invisible in the diff.
  'Frame analysis': 'تحليل الإطار',
  'column moment at a joint, top {0} kNm, base {1} kNm':
      'عزم العمود عند العقدة، أعلى {0} ⁦kN.m⁩، وأسفل {1} ⁦kN.m⁩',
  'beam end moment, worst {0} kNm': 'عزم نهاية الكمرة، الأقصى {0} ⁦kN·⁩م',
  'column axial, worst {0} kN': 'المحوري في العمود، الأقصى {0} ⁦kN⁩',
  'the same joint in the 3D frame: top {0} kNm, base {1} kNm, against the plane frame\'s {2} kNm': 'نفس الوصلة في الإطار ثلاثي الأبعاد: أعلى {0} ⁦kN.m⁩، أسفل {1} ⁦kN.m⁩، مقابل {2} ⁦kN.m⁩ في الإطار المستوي',
  'The shear and side-steel checks, as his sheet states them':
      'فحوص القص وحديد الجانب كما يذكرها الشيت',
  'DESIGN': 'التصميم',
  'BARS': 'الأسياخ',
  'The name was not changed: {0}': 'الاسم ما اتغيرش: {0}',
  'another project already uses this name': 'في مشروع تاني بنفس الاسم',
  'The cap is designed here, from these numbers. No workbook is opened: '
          'the engine is the calculation and this table is the input.':
      'الهامة بتتحسب هنا، من الأرقام دي. مفيش ملف بيتفتح: المحرك هو الحساب والجدول ده هو المدخل.',
  'The footing is designed here, from these numbers. No workbook is opened: '
          'the engine is the calculation and this table is the input.':
      'القاعدة بتتحسب هنا، من الأرقام دي. مفيش ملف بيتفتح: المحرك هو الحساب والجدول ده هو المدخل.',
  'Same numbers as {0}. That is one project saved twice, from '
          'a rename that wrote a second file. Keep the one you went '
          'on editing and delete the other.':
      'نفس أرقام {0}. يعني مشروع واحد محفوظ مرتين، من إعادة تسمية كتبت ملفا تانيا. سيب اللي كنت شغال عليه وامسح التاني.',
  'Q max against Q allowable. The allowable is a geotechnical input.':
      'أقصى حمل على الخازوق مقابل الحمل المسموح. المسموح مدخل جيوتقني.',
  'Section at {0} mm from the cap edge; the cap is square so both axes give the same figure.': 'القطاع على {0} مم من حرف الهامة؛ الهامة مربعة فال اتجاهين بيدوا نفس الرقم.',
  'cl 7-3-3-1 floor against the clear spacing provided, and the spacing clears it. No code maximum applies; the crack check holds the upper side.': 'حد ⁦7-3-3-1⁩ للتباعد الصافي، والتباعد عداه. مفيش حد أقصى في الكود؛ فحص الشروخ هو اللي بيمسك الناحية التانية.',
  'The tightest number on this cap, and what decides the bar size. The margin to the limit is what is left above it.': 'أضيق رقم في الهامة، وهو اللي بيحدد قطر السيخ. الهامش فوق الحد هو اللي فاضل.',
  'Bar lengths stop at the support: anchorage and lap are not added, because his Ld table is not transcribed yet. They are not guessed.': 'أطوال الأسياخ تتوقف عند الركيزة: التثبيت والتراكب غير مضافين، لأن جدول ⁦Ld⁩ لم ينقل بعد. وليست مخمنة.',
  'Bar lengths stop at the support. The anchorage the code asks is checked on every row against 4-2-5-3 item a on printed 4-54, and a row that falls short says how far the bar must run past the face. The cut length itself is not lengthened here.': 'أطوال الأسياخ تتوقف عند الركيزة. والتثبيت الذي يطلبه الكود متحقق منه في كل سطر أمام البند \u20684-2-5-3\u2069 فقرة أ في الصفحة المطبوعة \u20684-54\u2069، والسطر الذي يقصر يقول كم يجب أن يمتد السيخ بعد الوجه. أما طول القص نفسه فلا يطول هنا.',
  'The moments are the elastic solution for this line: three-moment equation over its own spans, end supports pinned. The section is chosen here by the app from those moments, using his workbook\\\'s own flexure and shear formulas.': 'العزوم هي الحل المرن لهذا الخط: معادلة الثلاث عزوم على بحوره، والركائز الطرفية مفصلية. والمقطع يختاره التطبيق من هذه العزوم بمعادلات الشيت نفسه للانحناء والق⁦p.⁩',
  'No file is needed for this list. The load is the panel reduction for the slab plus the ': 'هذه القائمة لا تحتاج ملفا. الحمل هو تخفيض البلاطة للبلاطة زائد ما يضيفه كل خط كمرة من وزنه وحمله.',
  'Every group is REVIEW for one reason, and it is the cover, not the section: ': 'كل مجموعة مراجعة لسبب واحد، وهو الغطاء لا المقطع: {0} مم مقدمة مقابل {1} مم يطلبها جدول ⁦2-28⁩ عند {2} ساعة. وحساب كل مقطع سليم؛ والغطاء أقل.',
  '{0} groups': 'المجموعات {0}',
  'Published size  b × h': 'المقاس المنشور  b × h',
  'Demand at that size  Pd': 'الطلب عند هذا المقاس  ⁦Pd⁩',
  'Capacity at that size  P cap': 'القدرة عند هذا المقاس  P ⁦cap⁩',
  'Leave a field as it is and the engine\\\'s own value stands. Type one and it replaces the engine\\\'s for this row: the capacities, the steel and the utilisation are recomputed on yours.': 'اترك الحقل كما هو فيسري رقم المحرك. وإذا كتبت فيه حلا محله في هذا السطر: السعات والحديد والاستغلال تحسب على رقمك.',
  'STRAIN-COMPATIBILITY CROSS-CHECK  NOT VERIFIED':
      'تحقق توافق الانفعالات: غير متحقق منه',
  'The app has no combined-footing calculation of its own. Every number on this screen is a value his file stored, shown with the cell it came from, and nothing here was worked out by the app.': 'التطبيق لا يملك حساب قاعدة مشتركة خاصا به. كل رقم في هذه الشاشة قيمة خزنها ملفه، معروضة مع الخلية التي جاءت منها، ولا شيء هنا حسبه التطبيق.',
  'C4 his status, B5 his verdict line, exactly as his sheet writes them':
      'C4 حالته، و⁦B5⁩ سطر حكمه، كما يكتبهما الشيت حرفيا',
  'The list opens on the footing with the highest utilisation of its bearing pressure against the allowable.':
      'القائمة تفتح على القاعدة الأعلى استغلالا لضغط التربة مقابل المسموح.',
  'LOADS': 'الأحمال',
  'The floor has {0} kN of factored slab load; the lines apply {1} kN. The difference must be zero, ': 'حمل البلاطة المضروب على الدور {0} ⁦kN⁩، والخطوط تطبق {1} ⁦kN.⁩ والفرق يجب أن يكون صفرا، فهو إما حساب خاطئ أو حمل غير موزع.',
  'The frame analysis is fed by these numbers: every beam line carries its slab by its own ': 'تحليل الإطار يغذى من هذه الأرقام: كل خط كمرة يحمل بلاطته بعرض تجميعه الخاص، ووزنه الذاتي، والحائط حيث يوجد، والحمل الحي منفصلا. وكل حقل أعلاه قابل للتعديل، وكل تعديل يعيد حساب الأحمال والإطار معها.',
  'Reset to the values his file used': 'أعد القيم التي استخدمها ملفه',
  'These are his building\\\'s own numbers: three bays of 5 m one way and two of 6 m the other, five floors, 3.1 m storeys, and the areal load the Loads screen computes. They are a starting point, not a claim about your building. Change any of them.': 'هذه أرقام مبناه هو: ثلاث بواكي 5 م في اتجاه وباكيتين 6 م في الآخر، وخمسة أدوار، وارتفاع دور 3.1 م، والحمل المساحي الذي تحسبه شاشة الأحمال. وهي نقطة بداية لا حكم على مبناك. غير أي منها.',
  'Nothing here is sent anywhere and no workbook is read. The project is a JSON file in the app\\\'s own folder, named after the project.': 'لا شيء هنا يرسل إلى أي مكان ولا يقرأ أي ملف إكسل. المشروع ملف ⁦JSON⁩ في مجلد التطبيق نفسه، باسم المشروع.',
  'Tap an intersection to take a column off, tap it again to put it back.':
      'اضغط تقاطعا لتزيل عمودا، واضغطه مرة أخرى لتعيده.',
  'Storey height': 'ارتفاع الدور',
  'NEW': 'جديد',
  'No projects yet': 'لا مشاريع بعد',
  'A project keeps the numbers you type for each module. Make one, then every screen you edit is saved into it.': 'المشروع يحفظ الأرقام التي تكتبها لكل وحدة. أنشئ مشروعا، فكل شاشة تعدلها تحفظ فيه.',
  'saved on an older model: its numbers came from an engine that has changed':
      'محفوظ على نموذج أقدم: أرقامه من محرك تغير',
  'A design changes. If a project kept the numbers that came out of an older run, the screen would show a result the current inputs no longer produce. Keeping only the inputs means what you see is always what the engines say now.': 'التصميم يتغير. ولو احتفظ المشروع بأرقام خرجت من تشغيل أقدم، لعرضت الشاشة نتيجة لا تنتجها المدخلات الحالية. والاحتفاظ بالمدخلات وحدها يعني أن ما تراه هو ما يقوله المحرك الآن.',
  'INPUTS': 'المدخلات',
  'The set is saved, but the share sheet did not open':
      'تم حفظ المجموعة، لكن نافذة المشاركة لم تفتح',
  'Close': 'إغلاق',
  'The set could not be made': 'تعذر إنشاء المجموعة',
  '{0} LINES': 'الخطوط {0}',
  'one row per member': 'سطر لكل عضو',
  'top': 'علوي',
  'stirrups end / max': 'الكانات الطرفية / الأقصى',
  'steel kg': 'الحديد كجم',
  'Ld bottom / top': '⁦Ld⁩ سفلي / علوي',
  'ld, code': '⁦ld⁩ من الكود',
  'needs ld + 0.30d': 'يحتاج ⁦ld⁩ + ⁦0.30d⁩',
  'has alpha(Mu/Qu)+la': 'لديه alpha\u2066(Mu/Qu)\u2069+la',
  'cl 4-2-5-3-1': 'cl 4-2-5-3-1',
  'TOTALS': 'الإجماليات',
  'Main bars': 'الأسياخ الرئيسية',
  'Stirrups': 'الكانات',
  'not in the total': 'ليس في الإجمالي',
  'printed with their spacing on each row': 'مطبوعة بتباعدها في كل سطر',
  'Slab marks': 'علامات البلاطات',
  '{0} marks on the schedule page, one line each':
      '{0} علامة في صفحة الجدول، سطر لكل واحدة',
  'The app designs on its own and needs no file. Opening a workbook here is optional and is for checking only: his sheet\\\'s stored values are shown beside the app\\\'s numbers so a difference can be seen. Nothing on any design screen reads from it.': 'التطبيق يصمم بنفسه ولا يحتاج ملفا. وفتح ملف إكسل هنا اختياري وللمراجعة فقط: القيم المخزنة في شيت الشيت تعرض بجانب أرقام التطبيق حتى يرى الفرق. ولا شيء في أي شاشة تصميم يقرأ منه.',
  'REVIEW: his workbook has no rule for a slab top strip. The length used is his own ':
      'مراجعة: لا قاعدة في شيت الشيت لشريط علوي للبلاطة. والطول المستخدم هو',
  'The panel opened out: the top face with its strips above, the bottom mesh below, {0} mm ':
      'البلاطة مفتوحة: الوجه العلوي وشرائطه أعلاه، وشبكة السفلية أسفله، {0} مم',
  'Spacing is not calculated on this screen, so the drawing shows the bars without one.':
      'التباعد غير محسوب في هذه الشاشة، فالرسم يظهر الأسياخ بلا تباعد.',
  'written to the sheet\\\'s cells on run': 'مكتوب في خلايا الشيت عند التشغيل',
  'These three drive the cover table and are carried from the workbook as they stand, not chosen on this screen.': 'هذه الثلاثة تحكم جدول الغطاء ومنقولة من الشيت كما هي، ولا تختار في هذه الشاشة.',
  'Panel table': 'جدول البلاطات',
  'Name': 'الاسم',
  'Walls': 'الحوائط',
  'a wall takes a share of the storey force only when the project declares it part of the resisting system, and then by its own stiffness - bending and shear - beside the columns\'. The model carries no material for a wall, so a wall that is not declared is in the building and not in the analysis, and the frame carries the whole force':
      'الحايطة ما تاخدش نصيب من قوة الدور غير لما المشروع يعلنها جزء من نظام المقاومة، وساعتها بتاخده بجساءتها هي — انحناء وقص — جنب الأعمدة. الموديل مش شايل مادة لأي حايطة، فالحايطة اللي مش معلَّنة موجودة في المبنى ومش في التحليل، والإطار بياخد القوة كلها',
  'no wall is declared as part of the resisting system, so the storey force is distributed over the frame alone. A wall on the plan that is meant to resist has to be declared, and it then takes its share by its stiffness':
      'مفيش حوائط مقاومة معلَّمة — التوزيع على الإطار بس. أي حايطة على المسقط المفروض تقاوم لازم تتعلَّم، وساعتها بتاخد نصيبها بجساءتها',
  'qU': 'قوة القص',
  'Exposure class': 'فئة التعرض',
  'Fire rating': 'مقاومة الحريق',
  '1 to 4, table 4-13 p.4-72': 'من 1 إلى 4، جدول ⁦4-13⁩ p.4-72',
  'minutes, table 2-29 p.2-41': 'بالدقائق، جدول ⁦2-29⁩ ص.2-41',
  'Support case': 'حالة الاستناد',
  'More than one horizontal support': 'أكثر من دعامة أفقية',
  'A single support wall': 'حائط بدعامة واحدة',
  'Lf1': 'Lf1',
  'Lf2': 'Lf2',
  'the clear distance from the single support to the free edge of the wall':
      'المسافة الصافية من الدعامة الواحدة إلى الحافة الحرة للحائط',
  'the clear distance between horizontal supports':
      'المسافة الصافية بين الدعامات الأفقية',
  'choose the support case first: the distance means a different thing in each':
      'اختر حالة الاستناد الأول: المسافة معناها مختلف في كل حالة',

  'Design guide: the fifteen wall steps, each with its clause and its page':
      'دليل التصميم: خطوات الحائط الخمسة عشر، كل خطوة ببندها وصفحتها',
  '{0} WALLS': 'الحوائط {0}',
  '{0} walls': '{0} حوائط',
  'no state': 'بلا حالة',
  'WALL {0}': 'حائط {0}',
  'CAPACITY, EQ 6-56': 'القدرة، معادلة \u20686-56\u2069',
  'MOMENT ROUTE, 6-4-2 TO 6-4-6':
      'مسار العزم، من \u20686-4-2\u2069 إلى \u20686-4-6\u2069',
  'clears, nothing to print': 'يجتاز، فلا شيء يطبع',
  '{0} BUILT / {1}': '{0} مبني / {1}',
  'This file has changed since the app last read it. Open it again to read the new version.': 'تغير هذا الملف منذ آخر قراءة للتطبيق. افتحه مرة أخرى لقراءة النسخة الجديدة.',
  'The file is saved, but the share sheet did not open':
      'تم حفظ الملف، لكن نافذة المشاركة لم تفتح',
  'The report could not be made': 'تعذر إنشاء التقرير',
  'PDF report for this page': 'تقرير ⁦PDF⁩ لهذه الصفحة',

  // Language sweep, second batch: the headers, tab words and field labels the
  // screens pass to widgets that now translate at the point they draw.
  'AREAL LOADS / ECP 203': 'أحمال المساحات / الكود 203',
  'AS HIS FILE': 'كما في ملفه',
  'EDITED': 'معدل',
  'DESIGN LOAD, AS HIS FILE HAS IT': 'حمل التصميم كما في ملفه',
  'DESIGN LOAD, WITH YOUR EDITS': 'حمل التصميم بتعديلاتك',
  'your edits': 'تعديلاتك',
  'his file\'s values': 'قيم ملفه',
  'PUNCHING / ECP 203-2025': 'الاختراق / الكود 203-2025',
  'PILE CAP / THE SHEET SAMPLE CAP': 'قاعدة خازوقية / نموذج الشيت',
  'CHECKS': 'الفحوص',
  'DRAWING': 'الرسم',
  'the width is enlarged ×{0}': 'العرض مكبر ×{0}',
  'The footing is designed in both directions, and the pressure is the same at its two ends':
      'القاعدة متصممة في الاتجاهين، والضغط واحد عند طرفيها',
  'The two columns and the distance between them. The footing is drawn when the soil report and the grades are entered':
      'العمودين والمسافة بينهم. القاعدة بتترسم لما تقرير التربة والرتبة يدخلوا',
  'Cracked stiffness': 'الجساءة المشققة',
  'Cracked': 'مشققة',
  'Uncracked': 'غير مشققة',
  'the analysis takes cracking into account, and a building being designed is cracked under service load':
      'التحليل بياخد التشقق في الحسبان، والمبنى اللي بيتصمم مشقق تحت حمل الخدمة',
  'The line is the frame solved at every position of a unit load, on the grade and the sections entered so far. The loads do not enter it: that is what an influence line is for.': 'الخط ده الإطار محلول عند كل موضع لحمل وحدة، على الرتبة والقطاعات اللي اتكتبت لحد دلوقتي. والأحمال مش داخلة فيه: ده معنى خط التأثير.',
  'The line is the frame solved at every position of a unit load, so the axes are drawn and the ordinates are em dashes until the concrete grade fcu is entered - the grade is what gives the frame its stiffness. The loads do not enter it.': 'الخط ده الإطار محلول عند كل موضع لحمل وحدة، فالمحاور مرسومة والرتب شرطات لحد ما رتبة الخرسانة ⁦fcu⁩ تتكتب — الرتبة هي اللي بتدي الإطار جساءته. والأحمال مش داخلة فيه.',
  'This number is what {0} compares, and what the schedule counts the column stirrups from: leave it empty and that row has no number.': 'الرقم ده هو اللي \u2068{0}\u2069 بيقارن بيه، وهو اللي الجدول بيعد بيه كانات العمود: لو سيبته فاضي، الصف هناك يبقى من غير عدد.',
  'the column stirrup spacing is not entered: it is the «Column stirrup spacing» field on the inputs stage, and 6-8-2-2-3 (a) is the clause that compares it': 'تباعد كانات العمود مش مدخل: هو حقل «تباعد كانات العمود» في شاشة المدخلات، والبند \u20686-8-2-2-3\u2069 (أ) هو اللي بيقارن بيه.',
  'FR-B1 is cut straight, and a straight end through this joint does not develop L_d: the joint offers {0} mm against {1} mm. A hook would add its own tail and bend to this cut, and this page does not compute that addition rather than guess it.': '⁦FR-B1⁩ مقصوص مستقيم. والنهاية المستقيمة في الوصلة دي مش بتطور الطول المطلوب ⁦Ld.⁩ الوصلة بتدي {0} مم مقابل {1} مم. والسنارة بتضيف ذيلها وانحناءها على الطول ده، والصفحة دي مش بتحسب الإضافة دي بدل ما تخمنها.',
  'How each cut is built: the beam runs over the span and into both joints, so its length is the span plus the column depth less two covers. The column runs from the base cover to the beam soffit and on through the joint to the underside of the top bars. A link is the perimeter inside the cover, plus two hook tails of 10 d - never under 75 mm - plus the two bends the table on printed 4-52 gives at that diameter. The terms under the marks are in metres, the same unit as the cut column, in the order they are added.': 'من أين جاء كل طول: الكمرة ماشية على البحر وداخلة الوصلتين، فطولها البحر زائد عمق العمود ناقص غطاءين. والعمود من غطاء القاعدة لوش الكمرة السفلي وبيكمل في الوصلة لحد تحت حديد الكمرة العلوي. والكانة محيطها من جوه الغطاء، زائد ذيلين 10Ø — مش أقل من 75 مم — زائد الانحناءتين اللي جدول 4-52 بيديهم عند القطر ده. والحدود اللي تحت العلامة بالمتر، نفس وحدة عمود القص، بترتيب جمعها.',
  'THE BARS, CUT AND COUNTED': 'الحديد، مقصوص ومعدود',
  'Portal frame': 'إطار جاسئ',
  'one bay, one storey, both joints': 'باكية واحدة، دور واحد، الوصلتان',
  'beam top, over the span and through both joints':
      'الكمرة علوي، على البحر وداخل الوصلتين',
  'beam bottom, over the span and through both joints':
      'الكمرة سفلي، على البحر وداخل الوصلتين',
  'beam stirrups, at the end spacing': 'كانات الكمرة، على تباعد الطرف',
  'beam stirrups': 'كانات الكمرة',
  'column main, base to the underside of the beam top bars':
      'العمود رئيسي، من القاعدة لتحت حديد الكمرة العلوي',
  'column stirrups, over the storey': 'كانات العمود، على ارتفاع الدور',
  'column stirrups': 'كانات العمود',
  'joint hoops, inside the beam depth': 'كانات الوصلة، داخل عمق الكمرة',
  'the engine returns no stirrup spacing for this beam, so there is no count to print':
      'المحرك مبيرجعش تباعد كانات للكمرة دي، فمفيش عدد يتطبع',
  'the column stirrup spacing is not entered on this screen, so the column is tied at no spacing this page can cut to': 'تباعد كانات العمود مش مدخل على الشاشة، فالعمود متمربوطش بتباعد الصفحة دي تقدر تقص عليه',
  'Anchorage is not added to a length here: a bar ends where its joint ends, and the drawing above says whether that length develops L_d.': 'التثبيت مش مضاف على أي طول هنا: السيخ بينتهي عند نهاية وصلته، والرسمة فوق بتقول الطول ده بيطور ⁦Ld⁩ ولا لأ.',
  'One row per call the engine made. The cut lengths are written out term by term under the table: a length a man cannot check is a length he cuts wrong forty times.': 'صف لكل قرار خده المحرك. وأطوال القص مكتوبة تحت الجدول بحدودها واحد واحد: الطول اللي الراجل مش قادر يراجعه هو الطول اللي بيقصه غلط أربعين مرة.',
  'THE FRAME, SOLVED': 'حل الإطار',
  'Anchorage the joint offers': 'طول التثبيت المتاح في الوصلة',
  'CAP': 'القاعدة',
  'REINFORCEMENT': 'التسليح',
  'CHECKS PASS': 'الفحوص ناجحة',
  'WITHIN LIMIT': 'داخل الحد',
  'OVER LIMIT': 'تجاوز الحد',
  'NOT COMPUTED': 'غير محسوب',
  'NOT APPLICABLE': 'لا يسري',
  'STRUT': 'العضادة',
  'NODE AT COLUMN': 'العقدة عند العمود',
  'NODE AT PILE': 'العقدة عند الخازوق',
  'No strut on this cap: the pile stands under the column, so there is no arm between the column face and the pile for a strut to run down, and the load goes into the pile in bearing.': 'مفيش عضادة في الهامة دي: الخازوق واقف تحت العمود، فمفيش ذراع بين وش العمود والخازوق تنزل عليه عضادة، والحمل بينزل للخازوق مباشرة بالارتكاز.',
  'cl 6-11-3-4 on printed p.6-107, Eq [6-69] and [6-71]: \u2066F_c = f_cd × A_c\u2069 with \u2066f_cd = 0.67 beta_s f_cu / gamma_c\u2069, \u2066beta_s = {0}\u2069 for a bottle-shaped strut at an angle to the cracks, and \u2066A_c = {1} mm²\u2069, the pile diameter by the cap width. The model is this app\'s, and it is named here so it can be argued with.': 'بند 6-11-3-4، ص.6-107، معادلة [6-69] و[6-71]: \u2066F_c = f_cd × A_c\u2069، و\u2066f_cd = 0.67 × beta_s × f_cu / gamma_c\u2069، و\u2066beta_s = {0}\u2069 لعضادة على شكل زجاجة مايلة على الشروخ، و\u2066A_c = {1} مم²\u2069، أي قطر الخازوق في عرض الهامة. والموديل ده اختيار التطبيق، ومكتوب هنا عشان يتناقش.',
  'cl 6-11-4-2 on printed p.6-110, Eq [6-73] and [6-74]: \u2066F_cn = A_cn × f_cd\u2069 with \u2066beta_n = {0}\u2069 for a C-C-T node, over the column\'s own area of {1} mm².': 'بند 6-11-4-2، ص.6-110، معادلة [6-73] و[6-74]: \u2066F_cn = A_cn × f_cd\u2069، و\u2066beta_n = {0}\u2069 لعقدة C-C-T، على مساحة العمود نفسها {1} مم².',
  'cl 6-11-4-2 on printed p.6-110: the same node clause over the pile\'s area of {0} mm², with the most loaded pile of the group as its demand.': 'بند 6-11-4-2، ص.6-110: نفس بند العقدة على مساحة الخازوق {0} مم²، والحمل هو أكبر خازوق في المجموعة.',
  'The node is over on the column\'s own section, not the cap\'s: A_cn is the column area, so a longer or thicker cap does not change this number. The column is what needs re-designing, or the node checking at its own section, before the cap is called sound.': 'العقدة تجاوزت على قطاع العمود نفسه، مش على الهامة: \u2066A_cn\u2069 هي مساحة العمود، فمش هيتغير الرقم لو زاد طول الهامة أو سماكتها. العمود هو اللي محتاج إعادة تصميم، أو العقدة تتحسب على قطاعها، قبل ما الهامة تتسمى سليمة.',
  'THE CODE DOES NOT COVER THIS CASE': 'الكود لا يغطي الحالة',
  'THE CODE DOES NOT COVER {0} CHECK(S) ON THIS CAP':
      'الكود لا يغطي {0} فحصا على هذه الهامة',
  // The CheckVerdict enum carries its own Arabic pair, but the screens that
  // print a verdict through tr() read the English side, and this entry was
  // missing while the enum's Arabic sat unused. A reader on the Arabic sheet
  // saw "NOT CHECKED BY THE ENGINE" in English on a row that is the app's
  // own gap, which is the one row that must not be hard to read.
  'NOT CHECKED BY THE ENGINE': 'المحرك مابيفحصه',
  'CODE SILENT': 'الكود ساكت',
  // CheckEvidence carries the same three words the verification rows print,
  // and none of them had a dictionary entry: the row's evidence column read
  // CODE / CALCULATION / LABORATORY in English on the Arabic sheet.
  'CODE': 'كود',
  // The schedule page prints its notes as values, so a note is a key like
  // any other: the slab panel's refusal was the one sentence the Arabic
  // page could still print in English.
  'REVIEW | slab panel: crack width not checked. Exposure section is not set (Table 4-11 of cl. 4-3-2-2); the mildest section is not assumed': 'مراجعة | بلاطة: عرض الشرخ مش متحقق. قطاع التعرض مش متحدد (جدول 4-11 من بند 4-3-2-2)؛ وأخف قطاع مش مفترض.',
  'CALCULATION': 'حساب',
  'LABORATORY': 'معمل',
  'SCHEDULES / BARS': 'الجداول / الأسياخ',
  'SCHEDULE': 'الجدول',
  'PLAN': 'المسقط',
  'ELEVATION': 'الواجهة',
  // The schedule column's own words. The roles (bottom, links, main, dowels…)
  // are already in this file for the walls' rows; these are the four headers,
  // the word for a row with no number, and the steel line.
  'MARK': 'العلامة',
  // The views' labels: the element's name with its mark, as a pair on an
  // Arabic plate.
  'WALL W1': 'حيطة ⁦W1⁩',
  'STAIR ST1': 'قلبة ⁦ST1⁩',
  'COMBINED FOOTING CF1': 'قاعدة مشتركة ⁦CF1⁩',
  'PILE CAP PC1': 'قاعدة خازوق ⁦PC1⁩',
  'Piles are not drawn on this sheet: the pile layout is {0}.':
      'الخوازيق مش مرسومة على اللوحة دي: تخطيط الخوازيق في اللوحة {0}.',
  // The slab's drawing.
  'BOTTOM Ø{0} @ {1} c/c': 'سفلي Ø{0} كل {1}',
  'TOP Ø{0} @ {1} c/c': 'علوي Ø{0} كل {1}',
  'TOP: none required': 'علوي: مفيش مطلوب',
  'COVER {0} mm · As+ {1} mm2/m · As- {2} mm2/m':
      'الغطاء {0} mm · As+ {1} mm2/m · As- {2} mm2/m',
  'DETAIL: {0} mm of {1} mm shown · scale 1:{2} · dimensions in mm':
      'تفصيلة: {0} ⁦mm⁩ من {1} ⁦mm⁩ مرسومة · مقياس 1:{2} · الأبعاد بالمليمتر',
  'ECP 203-2025 · t = {0} mm · fcu {1} MPa · fy {2} MPa':
      'ECP 203-2025 · t = {0} mm · fcu {1} MPa · fy {2} MPa',
  // The pile cap's rows.
  'PILES: {0} Ø{1}': 'الخوازيق: {0} Ø{1}',
  'Ø{0} PILES': 'خوازيق Ø{0}',
  'PILE Ø{0} - length per the pile schedule':
      'خازوق Ø{0} — الطول من جدول الخوازيق',
  'BARS: {0} Ø{1} @ {2}   ({3} of {4} bars drawn for clarity)':
      'الأسياخ: {0} Ø{1} كل {2}   ({3} من {4} سيخ مرسوم للوضوح)',
  'As provided = {0} mm2/m': 'المتاح = {0} ⁦mm2/m⁩',
  'FOUNDATION PLAN': 'مخطط الأساسات',
  // Two sentences the foundation plan's own `language.say` reaches for and the
  // dictionary did not answer, so an Arabic sheet printed them in English. The
  // sheet guard counts a label the dictionary answers as translated where it is
  // printed, and counted this one as debt.
  'the design placed no footing and gave no reason':
      'التصميم مطلعش ولا قاعدة ولا قال السبب',
  'NO FOOTINGS ARE DRAWN ON THIS PLAN': 'مفيش قواعد مرسومة على المخطط ده',
  'COLUMN PLAN': 'مخطط الأعمدة',
  'All columns are square to the axes: the model states no rotation':
      'كل الأعمدة موازية للمحاور: الموديل مبيقولش أي دوران',
  'NOT FOR CONSTRUCTION - the seismic case is not in this design':
      'مش للتنفيذ — حمل الزلازل مش داخل في التصميم ده',
  'COVER: {0} mm': 'الغطاء: {0} ⁦mm⁩',
  'the cover to the reinforcement': 'الغطا لحديد التسليح',
  'the cover is not stated, so the effective depth is not known and the shear is not calculated.':
      'الغطا مش مذكور، فالعمق الفعال مش معروف والقص مش محسوب.',
  'NOT CALCULATED  the cover is not stated': 'مش محسوب — الغطا مش مذكور',
  'COVER NOT ENTERED - the section is not drawn':
      'الغطا مش مدخل — القطاع مش مرسوم',
  'The column bars run down to the bottom mat - longer than the anchorage required':
      'أشاير العمود نازلة لحد الشبكة السفلية — أطول من طول التثبيت المطلوب',
  'COLUMN: {0} x {1}': 'العمود: {0} × {1}',
  'PILE CAP {0}   PLAN AND SECTION   (mm)':
      'قاعدة خازوق {0}   مسقط وقطاع   \u2066(mm)\u2069',
  'The two columns are set out from the grid on {0}.':
      'العمودين متحددين من الشبكة على اللوحة {0}.',
  'This design carries the vertical loads alone because the seismic module is built but not yet connected to the calculation, so the seismic case has to be checked separately until it is.':
      'التصميم ده شايل الأحمال الرأسية بس، لأن وحدة الزلازل مبنية بس لسه مش موصولة بالحساب، فحالة الزلازل لازم تتشيك لوحدها لحد ما توصل.',
  'a1 = {0}   a2 = {1}   centres = {2}   e = {3}':
      'a1 = {0}   ⁦a2⁩ = {1}   المسافات = {2}   e = {3}',
  'q avg = {0}   q max = {1}   q min = {2} kN/m2   utilisation = {3}':
      'متوسط الإجهاد \u2066{0}\u2069   أقصى \u2066{1}\u2069   أدنى \u2066{2}\u2069 kN/m2   الاستغلال \u2066{3}\u2069',
  // The combined footing's rows.
  '{0}   COMBINED FOOTING   {1} x {2} x {3}': '{0}   قاعدة مشتركة   {1} × {2} × {3}',
  'COMBINED FOOTING {0}   PLAN AND SECTION   (mm)':
      'قاعدة مشتركة {0}   مسقط وقطاع   \u2066(mm)\u2069',
  'BOTTOM {0}   COVER {1}': 'سفلي {0}   الغطاء {1}',
  'LONGITUDINAL: {0} Ø{1} @ {2} c/c   ({3} provided, {4} required)':
      'طولي: {0} Ø{1} كل {2}   ({3} موجود، {4} مطلوب)',
  'TRANSVERSE: Ø{0} @ {1} c/c   ({2} provided, {3} required)':
      'عرضي: Ø{0} كل {1}   ({2} موجود، {3} مطلوب)',
  'TOP: {0} Ø{1} @ {2} c/c   ({3} provided, {4} required)':
      'علوي: {0} Ø{1} كل {2}   ({3} موجود، {4} مطلوب)',
  'TOP: none': 'علوي: لا يوجد',
  'Punching ratio {0}   shear {1}   rigid: {2}':
      'نسبة الثقب {0}   القص {1}   جامد: {2}',
  'Strap: {0}{1}': 'شداد: {0}{1}',
  'Strap section adequate: {0}': 'قطاع الشداد كاف: {0}',
  'required': 'مطلوب',
  'not required': 'غير مطلوب',
  'main bottom, cranked up at the bottom kink, horizontal in the top landing':
      'رئيسي سفلي، مرفوع عند كسر القاع، أفقي في البسطة العلوية',
  'THETA {0} deg': 'زاوية الميل {0} ⁦deg⁩',
  'WAIST t = {0}': 'سمك الشاحط t = {0}',
  'THETA {0} deg   RISE {1}   RUN {2}   GOING {3}   RISER {4}':
      'زاوية الميل {0} ⁦deg⁩   ارتفاع القلبة {1}   النائم {2}   النائمة {3}   القائمة {4}',
  'going': 'النائمة',
  'main bottom, cranked up at the bottom':
      'رئيسي سفلي، مرفوع عند القاع',
  'nosing': 'نائمة',
  // The stair's rows: where each bar sits, in the drawing's own words.
  'distribution, across the flight': 'توزيع، بعرض القلبة',
  'hanger at each riser, two per step': 'معلق عند كل قائمة، اتنين لكل درجة',
  'landing bottom, both ways': 'بسطة سفلية، في الاتجاهين',
  // The two landing roles the port brought and the dictionary did not: an
  // English role on the Arabic stair plate is a line the steel fixer reads in
  // a language he did not ask for.
  'landing bottom, across the flights': 'بسطة سفلية، بعرض القلبات',
  'landing bottom, along the flight, L_d past the kink':
      'بسطة سفلية، على طول القلبة، ⁦L_d⁩ بعد الكسرة',
  'landing top over the flight edge': 'بسطة علوية على حرف القلبة',
  'main bars, two per step, along the slope, into both landings':
      'أسياخ رئيسية، اتنين لكل درجة، على الميل، وداخلة في البسطتين',
  'main top over the support, turned down at the free end':
      'رئيسي علوي على الركيزة، متنزل عند الطرف الحر',
  'nominal bottom mesh, no sagging moment in a cantilever':
      'شبكة سفلية اسمية، مفيش عزم موجب في الكابولي',
  'nosing bar, one per step, practice — no clause':
      'سيخ نائمة، واحد لكل درجة، عرف — مفيش بند',
  'top distribution, across the flight': 'توزيع علوي، بعرض القلبة',
  'top over the support, both ends': 'علوي على الركيزة، الطرفين',
  'upper landing bottom, straight into the flight':
      'بسطة علوية سفلية، داخلة في القلبة على استقامتها',
  'BAR': 'السيخ',
  'CUT': 'طول القص',
  'not counted': 'غير معدود',
  'steel {0} kg': 'الحديد {0} كجم',
  'horizontal, each face': 'أفقي، كل وش',
  'The 2025 print has no design clause for stairs: the flight is a one-way solid slab':
      'طبعة 2025 مالهاش بند تصميم للسلالم: القلبة بلاطة صلبة باتجاه واحد',
  'under 6-2-1-1-1, 6-2-1-2 and 6-2-1-3.':
      'تحت البنود 6-2-1-1-1 و6-2-1-2 و6-2-1-3.',
  'BOTTOM OVER SUPPORTS': 'شبكة سفلية على الركائز',
  'FLIGHT {0} x {1}': 'قلبة {0} × {1}',
  '{0}   FLIGHT {1} x {2}   WAIST {3}   WIDTH {4}':
      '{0}   قلبة {1} × {2}   سمك {3}   عرض {4}',
  'SECTION A-A': 'قطاع ⁦A-A⁩',
  'SECTION B-B': 'قطاع ⁦B-B⁩',
  'STAIR {0}   SECTIONS   (mm)': 'قلبة {0}   قطاعات   \u2066(mm)\u2069',
  'MAIN: {0}': 'رئيسي: {0}',
  'DIST: {0}': 'توزيع: {0}',
  'TOP MESH {0}': 'شبكة علوية {0}',
  'TOP MESH: {0}': 'شبكة علوية: {0}',
  'TOP MESH: none (waist {0} <= 160)': 'شبكة علوية: لا يوجد (\u2066السمك {0} ≤ 160\u2069)',
  'Required: DIST {0} mm2/m, over supports {1} mm2/m':
      'المطلوب: توزيع {0} ⁦mm2/m⁩، على الركائز {1} ⁦mm2/m⁩',
  'ELEVATION AND PLAN': 'واجهة ومسقط',
  'WALL {0}   {1}   (mm)': 'حيطة {0}   {1}   \u2066(mm)\u2069',
  'Project: {0}': 'المشروع: {0}',
  'Rev {0}   {1}': 'الإصدار {0}   {1}',
  'LAP {0} - {1} item c - joint level set on site':
      'التراكب \u2066{0}\u2069 - البند \u2066{1}\u2069 ج - منسوب الصب عند الوصلة',
  'As per face: {0} mm2 total over {1} m = {2}':
      'لكل وجه: \u2066{0} mm2\u2069 إجمالي على \u2066{1} m\u2069 = \u2066{2}\u2069',
  'As per face: not computed': 'لكل وجه: لم يحسب',
  'As rho states: {0} mm2 total ({1} % of Ac {2} mm2)':
      'حسب نسبة التسليح: \u2066{0} mm2\u2069 إجمالي (\u2066{1} %\u2069 من \u2066Ac {2} mm2\u2069)',
  'As rho states: none entered': 'حسب نسبة التسليح: لا يوجد مدخل',
  'As the bars give: {0} mm2 a face = {1}':
      'حسب الأسياخ: \u2066{0} mm2\u2069 للوجه = \u2066{1}\u2069',
  'As min: {0} mm2 = 0.5 % of A_creq {1} mm2':
      'الحد الأدنى: \u2066{0} mm2\u2069 = \u20660.5 %\u2069 من \u2066A_creq {1} mm2\u2069',
  'As min: not computed': 'الحد الأدنى: لم يحسب',
  'Slenderness: {0}': 'النحافة: {0}',
  'VERTICAL: phi {0} @ {1} c/c, both faces':
      'رأسي: \u2066Ø{0}\u2069 كل \u2066{1} mm\u2069 في الوجهين',
  'HORIZONTAL: phi {0} @ {1} c/c, both faces':
      'أفقي: \u2066Ø{0}\u2069 كل \u2066{1} mm\u2069 في الوجهين',
  'REINFORCEMENT: none selected': 'التسليح: لم يختر',
  'the engine states an area per face and no diameter or spacing,':
      'المحرك يعطي مساحة لكل وجه ولا يعطي قطرا ولا مسافة،',
  'so no bar is drawn on this sheet until it does.':
      'فلا يرسم سيخ على هذه اللوحة حتى يعطيها.',
  'WALL {0}   NOT DRAWN': 'حيطة {0}   غير مرسومة',
  'The drawing is waiting for:': 'الرسم ينتظر:',
  'A wall drawn at a size nobody entered is a wall for another building,':
      'حيطة بمقاس لم يدخله أحد هي حيطة لمبنى آخر،',
  'so none is drawn.': 'فلا ترسم.',
  'ELEMENTS': 'العناصر',
  '3D': 'ثلاثي الأبعاد',
  'GRID / COLUMNS / TRIBUTARY': 'الشبكة / الأعمدة / المساحة المحملة',
  'THE RECTANGLE': 'المستطيل',
  'THE GRID': 'الشبكة',
  'spans in metres': 'البحور بالمتر',
  'X spans': 'بحور X',
  'Y spans': 'بحور Y',
  'MARK THE STAIR': 'علم السلم',
  'TAP A BAY FOR THE STAIR': 'اضغط باكية للسلم',
  'LOCAL': 'محلي',
  '{0} COLUMNS': 'الأعمدة {0}',
  '{0} FOOTINGS': 'القواعد {0}',
  '{0} CHECKS': 'الفحوص {0}',
  '{0} storeys': '{0} أدوار',
  'Pu {0} kN   ·   q {1} / {2} kPa': 'Pu {0} kN   ·   q {1} / {2} ك.ب',
  'load {0} kN   ·   reactions {1} kN   ·   out of balance {2} kN':
      'الحمل {0} ⁦kN⁩   ·   ردود الفعل {1} ⁦kN⁩   ·   الفرق {2} ⁦kN⁩',
  'Concrete unit weight': 'وزن المتر المكعب للخرسانة',
  'Floor finishes': 'تشطيبات الأرضيات',
  'Soffit plaster': 'محارة السقف',
  'Partitions': 'قواطيع',
  'Extra dead': 'دائم إضافي',
  'Roof finishes': 'تشطيبات السطح',
  'Live load, floor': 'الحمل الحي، الأدوار',
  'Live load, roof': 'الحمل الحي، السطح',
  'Dead load factor': 'معامل الحمل الدائم',
  'Live load factor': 'معامل الحمل الحي',
  'Bars, counts, weights': 'أسياخ وأعداد وأوزان',
  'Critical perimeter, both methods': 'المحيط الحرج، الطريقتان',
  'Shear walls, both routes': 'حوائط القص، المساران',
  'The frame, line by line': 'الإطار، عضوا بعضو',
  'The set, as one PDF': 'المجموعة في ملف واحد',
  'FOOTINGS': 'القواعد',
  'FOOTINGS / ISOLATED': 'القواعد / المنفصلة',
  'FOOTINGS / COMBINED': 'القواعد / المشتركة',
  'VERDICT': 'الحكم',
  'cell C4, as the sheet writes it': 'الخلية ⁦C4⁩ كما يكتبها الشيت',
  'The sheet returned no verdict for this design.':
      'لم يرجع الشيت حكما على هذا التصميم.',
  'WALLS / ECP 203-2025': 'الحوائط / الكود 203-2025',
  'PASS on both routes; wall code/model not otherwise verified':
      'ناجح في المسارين؛ ونموذج الكود للحائط غير متحقق منه بغير ذلك',
  'MAKE THE FULL SET': 'أنشئ المجموعة كاملة',
  'Making the set…': 'جار إنشاء المجموعة…',
  'PILE CAPACITY': 'قدرة الخازوق',
  'ONE-WAY SHEAR': 'قص باتجاه واحد',
  'Critical region floor (l_conf)': 'حد المنطقة الحرجة \u2066(l_conf)\u2069',
  'the seismic clause fixes 500; an ordinary column is yours':
      'بند الزلازل يثبت 500؛ العمود العادي رقمك أنت',
  'No prices are entered, so the card has no money to show. The quantities are the design\'s own; enter a price for each material and the cost follows.':
      'مفيش أسعار مدخلة، فالكارت مفيهوش فلوس يعرضها. الكميات من التصميم نفسه؛ تدخل سعر لكل مادة والتكلفة تتبعها.',
  'ONE-WAY SHEAR X': 'قص باتجاه واحد X',
  'ONE-WAY SHEAR Y': 'قص باتجاه واحد Y',
  'Section at {0} mm from the column face in X, carrying {1} kN of pile on a width of {2} mm; the capacity is the concrete shear of cl 4-2-2-2.': 'مقطع على {0} مم من وش العمود في الاتجاه X، شايل {1} ⁦kN⁩ من الخوازيق على عرض {2} مم؛ والمقاومة هي قص الخرسانة في البند 4-2-2-2.',
  'Section at {0} mm from the column face in Y, carrying {1} kN of pile on a length of {2} mm; the same clause, the other direction.': 'مقطع على {0} مم من وش العمود في الاتجاه Y، شايل {1} ⁦kN⁩ من الخوازيق على طول {2} مم؛ نفس البند في الاتجاه التاني.',
  'Section at {0} mm from the cap edge.': 'المقطع على {0} مم من حرف الهامة.',
  'Section at {0} mm from the cap edge, the other direction.':
      'المقطع على {0} مم من حرف الهامة، الاتجاه التاني.',
  'CLEAR SPACING X': 'الخلوص الصافي X',
  'CLEAR SPACING Y': 'الخلوص الصافي Y',
  'cl 7-3-3-1 floor against the clear spacing provided. No code maximum applies; the crack check holds the upper side.':
      'أرضية البند 7-3-3-1 مقابل الخلوص الصافي المتاح. مفيش حد أقصى في الكود؛ فحص الشرخ هو اللي بيمسك الناحية العليا.',
  'cl 7-3-3-1 floor, the other direction.':
      'أرضية البند 7-3-3-1، الاتجاه التاني.',
  'Not computed: the service moment or the exposure section is not set, so there is no width to compare. Enter both; a zero here is an absent check, not a passing one.':
      'مش محسوب: عزم الخدمة أو قطاع التعرض مش مدخلين، فمفيش عرض يتقارن. تدخل الاتنين؛ الصفر هنا فحص غايب مش فحص ناجح.',
  'FLEXURE X': 'انحناء x',
  'FLEXURE Y': 'انحناء y',
  'PUNCHING AT PILE': 'اختراق عند الخازوق',
  'PUNCHING AT COLUMN': 'اختراق عند العمود',
  'CLEAR SPACING': 'التباعد الصافي',
  'CRACK WIDTH': 'اتساع الشرخ',
  'demand against capacity': 'الطلب مقابل القدرة',
  'beam end moment': 'عزم نهاية الكمرة',
  'Six storeys': 'ستة أدوار',
  'PASS': 'ناجح',
  'CLEAN': 'سليم',
  'EMPTY': 'فارغ',

  // Language sweep, third batch: sentences that were built by interpolation
  // or carried a quoted word, keyed by the string as it comes out at runtime.
  'One plane frame per grid line, solved storey by storey for that line\'s own load. The column moment at a joint is the share the frame gives it, not the beam\'s full hogging. The frames are in-plane and carry gravity only: no lateral load, no diaphragm and no bracing between parallel lines, so a column moment here is a gravity moment and nothing else.': 'إطار مستو لكل خط شبكة، يحل دورا بدور لحمل ذلك الخط وحده. وعزم العمود عند العقدة هو نصيب الإطار منه، لا عزم الكمرة السالب كاملا. والإطارات في المستوى وتحمل رأسيا فقط: لا حمل جانبي ولا بلاطة تعمل كحجاب ولا تقييد بين الخطوط المتوازية، فعزم العمود هنا عزم رأسي ولا شيء غيره.',
  'Q max against Q allowable, his C71. The allowable is a geotechnical input.':
      'Q ⁦max⁩ مقابل Q المسموح، خليته ⁦C71.⁩ والمسموح مدخل جيوتقني.',
  'Section at {0} mm from the cap edge, his C112 against C120; the cap is square so both axes give the same figure.': 'المقطع على {0} مم من حافة الهامة، خليته ⁦C112⁩ مقابل ⁦C120⁩؛ والهامة مربع فالاتجاهان يعطيان الرقم نفسه.',
  'The tightest number on the sheet, his C189. This is what decides the bar size.':
      'أضيق رقم في الشيت، خليته ⁦C189.⁩ وهو الذي يحدد قطر السيخ.',
  'cl 7-3-3-1 floor against the clear spacing provided, his C270. No code maximum applies; the crack check holds the upper side.': 'حد البند 7-3-3-1 مقابل التباعد الصافي المنفذ، خليته ⁦C270.⁩ ولا حد أقصى من الكود يسري؛ وفحص الشرخ يحكم الحد الأعلى.',
  'b_o {0} mm, {1} piles deducted, his C81 against C88.':
      'b_o {0} مم، مخصوما منها {1} خازوق، خليته ⁦C81⁩ مقابل ⁦C88.⁩',
  'b_o π(φ + d) = {0} mm, his C96 against C100.':
      'b_o π\u2066(φ + d)\u2069 = {0} مم، خليته C96 مقابل C100.',
  'As {0} mm², his C137, against Mu,max of Table 4-1.':
      'As {0} مم²، خليته ⁦C137⁩، مقابل ⁦Mu,max⁩ من جدول 4-1.',
  'As {0} mm², his C138.': 'As {0} مم²، خليته ⁦C138.⁩',
  'Nothing here is sent anywhere and no workbook is read. The project is a JSON file in the app\'s own folder, named after the project.': 'لا شيء هنا يرسل إلى أي مكان ولا يقرأ أي ملف إكسل. المشروع ملف ⁦JSON⁩ في مجلد التطبيق نفسه، باسم المشروع.',
  'These are his building\'s own numbers: three bays of 5 m one way and two of 6 m the other, five floors, 3.1 m storeys, and the areal load the Loads screen computes. They are a starting point, not a claim about your building. Change any of them.': 'هذه أرقام مبناه هو: ثلاث بواكي 5 م في اتجاه وباكيتين 6 م في الآخر، وخمسة أدوار، وارتفاع دور 3.1 م، والحمل المساحي الذي تحسبه شاشة الأحمال. وهي نقطة بداية لا حكم على مبناك. غير أي منها.',
  'The app designs on its own and needs no file. Opening a workbook here is optional and is for checking only: his sheet\'s stored values are shown beside the app\'s numbers so a difference can be seen. Nothing on any design screen reads from it.': 'التطبيق يصمم بنفسه ولا يحتاج ملفا. وفتح ملف إكسل هنا اختياري وللمراجعة فقط: القيم المخزنة في الشيت تعرض بجانب أرقام التطبيق حتى يرى الفرق. ولا شيء في أي شاشة تصميم يقرأ منه.',
  'Derived from the grid below: {0} bays across {1} = {2} m, and {3} deep {4} = {5} m. Change the grid to change the building; this line follows it.': 'مشتق من الشبكة أدناه: {0} باكية في اتجاه {1} = {2} م، و{3} في الآخر {4} = {5} م. غير الشبكة يتغير المبنى؛ وهذا السطر يتبعها.',
  'Beam {0}, {1} spans': 'الكمرة {0}، عدد البحور {1}',
  '{0} saved': '{0} محفوظ',
  'inputs: {0}': 'المدخلات: {0}',
  'last saved {0}': 'آخر حفظ {0}',
  'no inputs yet': 'مفيش مدخلات بعد',
  'the diagram is bounded by': 'الحد اللي بيحكم الرسمة',
  'the maximum steel': 'الحد الأقصى للحديد',
  'the minimum steel': 'الحد الأدنى للحديد',
  'balanced bending': 'الانحناء المتوازن',
  'the point is above the balanced axial': 'النقطة فوق الحمل المحوري المتوازن',
  'the point is below the balanced axial': 'النقطة تحت الحمل المحوري المتوازن',
  'the concrete crushes before the steel yields':
      'الخرسانة بتنهار قبل ما الحديد يخضع',
  'the steel yields before the concrete crushes':
      'الحديد بيخضع قبل ما الخرسانة تنهار',
  'the curve': 'المنحنى',
  'points': 'نقطة',
  'units: kN·m across, kN up': 'الوحدات: ⁦kN·⁩م أفقي، ⁦kN⁩ رأسي',
  'axial': 'محوري',
  'moment': 'عزم',
  'used': 'مستخدم',
  'probe': 'قراءة',
  'the section carries': 'المقطع بيشيل',
  'above the axial capacity': 'فوق قدرة المحوري',
  'on the curve': 'على المنحنى',
  'tap the diagram to read it, long-press to clear':
      'المس الرسمة تقراها، واضغط مطول تمسحها',
  'The point is the demand from the frame: it does not move when the steel changes. What moves with the steel is the curve, the capacity at that axial, the margin and the verdict.': 'النقطة هي الطلب اللي جاي من الإطار: مش بتتحرك لما الحديد يتغير. اللي بيتحرك مع الحديد هو المنحنى، والسعة عند نفس المحور، والهامش، والحكم.',
  'WHAT-IF is not a design: the engine sizes the steel from the section and the load. This ring shows what a different ring would do, and nothing here is written into the design.': '⁦WHAT-IF⁩ مش تصميم: المحرك هو اللي بيحدد الحديد من المقطع والحمل. الحلقة دي بتوريك إيه اللي هيحصل لو الحديد اتغير، ومفيش حاجة هنا بتتكتب في التصميم.',
  'COLUMN': 'العمود',
  'STRUCTURAL DESIGN': 'التصميم الإنشائي',
  'Get started': 'ابدأ',
  'WALLS': 'الحوائط',
  'THE EQUATIONS BEHIND THIS CHART': 'المعادلات اللي وراء الرسمة',
  "That axial capacity is the column section's line, not the wall's own capacity: eq 6-56, which the walls screen runs, is the number to hold a wall to for axial load.": 'قدرة الحمل المحوري دي خط مقطع العمود، مش قدرة الحائط نفسه: معادلة ⁦6-56⁩ اللي شاشة الحوائط بتشغلها هي الرقم اللي الحائط بيتحاكم عليه في الحمل المحوري.',
  'Open your own .xlsx. Nothing is bundled with the app.':
      'افتح ملف ⁦.xlsx⁩ من عندك. ولا ملف مرفق مع التطبيق.',

  'changed by you': 'معدل منك',
  '{0} cont': '{0} مستمر',
  '{0} cont + {1} extra{2}': '{0} مستمر + {1} إضافي{2}',
  ', {0} layers': ', {0} طبقة',
  'REVIEW: enter Pu, M2 and M1': 'مراجعة: أدخل ⁦Pu⁩ و ⁦M2⁩ و ⁦M1⁩',
  'REVIEW: enter ρ %': 'مراجعة: أدخل ρ %',
  'REVIEW: capacity undefined': 'مراجعة: القدرة غير محددة',

  'cl 4-2-5-3-1: 1.00 x (Mu/Qu) + la = {0} mm against ld + 0.30d = {1} mm, {2}; the third-of-steel rule and the 150 mm minimum are not checkable from a cut length': 'بند \u20684-2-5-3-1\u2069: \u20681.00\u2069 × \u2066(Mu/Qu)\u2069 + la = {0} مم مقابل ld + \u20680.30d\u2069 = {1} مم، {2}؛ وقاعدة ثلث الحديد وحد \u2068150\u2069 مم لا يمكن فحصهما من طول قص',
  'met': 'مستوفى',
  'his ladder': 'سلمه',
  'below': 'أقل',
  'capacity': 'القدرة',

  'This device did not give the app a folder it can write to, so nothing you type now will be kept when the app closes. You can carry on working; the numbers are still computed.': 'هذا الجهاز لم يعط التطبيق مجلدا يكتب فيه، فلن يحفظ ما تكتبه الآن بعد إغلاق التطبيق. ويمكنك أن تعمل؛ فالأرقام تحسب كما هي.',
  'What exactly failed': 'ما الذي فشل بالضبط',
  'Hide the details': 'أخف التفاصيل',
  'The grid and the floors': 'الشبكة والأدوار',
  'The areal loads': 'أحمال المساحات',
  'The slab': 'البلاطة',
  'The beam line': 'خط الكمرة',
  'The column groups': 'مجموعات الأعمدة',
  'The footings': 'القواعد',
  'The pile cap': 'القاعدة الخازوقية',
  'The punching checks': 'فحوص الاختراق',
  'The walls': 'الحوائط',
  'The cover inputs': 'مدخلات الغطاء',
  'The frame loads': 'أحمال الإطار',
  'there are no footings in the project yet, so there is nothing to schedule':
      'مفيش قواعد في المشروع لسه، فمفيش حاجة تتجدول.',
  'there is no pile cap in the project yet, so there is nothing to schedule':
      'مفيش قاعدة خازوقية في المشروع لسه، فمفيش حاجة تتجدول.',
  'there is no combined footing in the project yet, so there is nothing to schedule':
      'مفيش قاعدة مشتركة في المشروع لسه، فمفيش حاجة تتجدول.',
  'there are no walls in the project yet, so there is nothing to schedule':
      'مفيش حوائط في المشروع لسه، فمفيش حاجة تتجدول.',
  '{0} columns have no designed section for every storey, so the storeys without one are drawn on the section you entered.': '{0} عمود من غير مقطع مصمم لكل دور، فالأدوار اللي مفيهاش مقطع مرسومة على المقطع اللي إنت دخلته.',
  'No project is open, so there is nothing to report. Open a project, or make one, and the page is made from its own numbers.': 'مفيش مشروع مفتوح، فمفيش حاجة تتطبع. افتح مشروع أو اعمل واحد، والورقة تتعمل من أرقامه هو.',
  // Internal forces and influence lines
  'Internal forces': 'أفعال القوى الداخلية',
  'N · Q · M AND INFLUENCE LINES': 'N و Q و M وخطوط التأثير',
  'Simple': 'بسيطة',
  'Cantilever': 'كابولي',
  'Propped': 'مشنبة',
  'Fixed ends': 'مثبتة الطرفين',
  'Overhanging': 'بأطراف خارجية',
  '2 spans': 'بحرين',
  '3 spans': 'تلاتة بحور',
  'Truss': 'جمالون',
  'Point': 'مركز',
  'Uniform': 'منتظم',
  'Partial': 'منتظم جزئي',
  '{0} · {1} kN · at {2} m': '{0} · {1} ⁦kN⁩ · عند {2} م',
  'NO RESULT': 'لا نتيجة',
  'A truss carries its load at a joint, not between two joints. Move the load to a joint.':
      'الجمالون يحمل حمله عند العقدة، مش بين عقدتين. حرك الحمل على عقدة.',
  'Unstable: {0}': 'غير مستقر: {0}',
  'A missing value is not zero: the structure is not solved, so nothing is drawn.':
      'القيمة الناقصة مش صفر: الشكل مش محلول، فمفيش حاجة ترسم.',
  'Axial force N': 'قوة محورية N',
  'Shear Q': 'قص Q',
  'Bending moment M': 'عزم انحناء M',
  'The three diagrams come from one solve of the line as it is drawn: the loads in their positions, the supports as they are set, and the values written at every point where the diagram changes and at every extreme.': 'الرسمات التلاتة من حل واحد للخط زي ما هو مرسوم: الأحمال في مكانها، والركائز زي ما هي مضبوطة، والقيم مكتوبة عند كل نقطة يتغير عندها الرسم وعند كل حد أقصى.',
  'ARITHMETIC ONLY': 'حسابي فقط',
  'Section at {0} m on member {1}': 'المقطع عند {0} م على العضو {1}',
  'Influence line · {0}': 'خط التأثير · {0}',
  'Reaction A': 'رد الفعل A',
  'Reaction B': 'رد الفعل B',
  'Shear at section': 'قص عند المقطع',
  'Moment at section': 'عزم عند المقطع',
  'Axial at section': 'محوري عند المقطع',
  'AT THE LIVE LOAD': 'عند الحمل الحي',
  'Ordinate under the load': 'الترتيبة تحت الحمل',
  'Extreme over the line': 'الحد الأقصى على الخط',
  'Extreme at': 'الحد الأقصى عند',
  'The ordinate is the response per unit of moving load: multiply it by a load in that position to get that load\'s share of the section response. The extreme over the line is the worst position a single load can take.': 'الترتيبة هي الاستجابة لكل وحدة حمل متحرك: اضربها في حمل واقف في المكان ده تطلع نصيب الحمل من استجابة المقطع. والحد الأقصى على الخط هو أوحش مكان يقف فيه حمل واحد.',
  'N, Q, M, influence lines': 'N و Q و M وخطوط التأثير',

  'VERIFIED AGAINST': 'متحقق ضد',
  'Three equal spans of {0} m, one point load of {1} kN at 0.6L in the first span. The three-moment equation worked by hand gives M at the second support {2} kN·m, at the third {3}, and reactions {4} / {5} / {6} / {7} kN. This engine returns the same numbers to 1e-6, and the moment under the load is {8} kN·m, not the simple beam\'s {9}.': 'تلات بحور متساوية {0} م، وحمل نقطي واحد {1} كيلونيوتن عند ⁦0.6L⁩ في البحر الأول. معادلة العزوم التلاتة محلولة باليد بتعطي عزم عند الركيزة التانية {2} ⁦kN.⁩م، وعند التالتة {3}، وتفاعلات {4} / {5} / {6} / {7} ⁦kN.⁩ والمحرك بيرجع نفس الأرقام بفرق أقل من ⁦1e-6⁩، والعزم تحت الحمل {8} ⁦kN.⁩م مش {9} بتاعة الكمرة البسيطة.',
  'A negative reaction is not a mistake: a continuous beam lifts at the far support when one span is loaded, and nothing in this model holds it down. A support that cannot hold down would need the beam re-solved without it.': 'التفاعل السالب مش غلط: الكمرة المتصلة بترتفع عند الركيزة البعيدة لما بحر واحد يتحمل، ومفيش حاجة في الموديل ده ماسكاها لتحت. والركيزة اللي مش بتقدر تمسك لتحت لازم الكمرة تتحل تاني من غيرها.',

  'AGREES TO 1e-6': 'مطابق ل ⁦1e-6⁩',
  'DISAGREES BY {0}': 'مختلف بمقدار {0}',
  'No closed form on this screen covers this shape with this load, so nothing is claimed here. The engine is held by its own reference tests: the simple beam, the cantilever, the fixed-ended beam, two and three equal spans, and the reference triangle of an influence line.': 'مفيش حل مغلق على الشاشة دي يغطي الشكل ده بالحمل ده، فمفيش حاجة متحققة هنا. والمحرك متمسك بتستاته المرجعية: الكمرة البسيطة، الكابولي، المثبتة الطرفين، البحرين والتلاتة، ومثلث خط التأثير.',
  '{0} · {1} kN · at {2} m ({3}L)': '{0} · {1} kN · عند {2} م \u2066({3}L)\u2069',
  'Quantity': 'الكمية',
  'Closed form': 'الحل المغلق',
  'This engine': 'المحرك',
  'Simple beam, point load': 'كمرة بسيطة، حمل مركز',
  'Simple beam, uniform load': 'كمرة بسيطة، حمل منتظم',
  'Cantilever, point load': 'كابولي، حمل مركز',
  'Cantilever, uniform load': 'كابولي، حمل منتظم',
  'Fixed-ended beam, point load at midspan': 'مثبتة الطرفين، حمل في النص',
  'Fixed-ended beam, uniform load': 'مثبتة الطرفين، حمل منتظم',
  'Two equal spans, point load in the first': 'بحرين متساويين، حمل في الأول',
  'Two equal spans, uniform load on both':
      'بحرين متساويين، حمل منتظم على الاتنين',
  'Three equal spans, point load in the first':
      'تلات بحور متساوية، حمل في الأول',
  'Three equal spans, uniform load on all':
      'تلات بحور متساوية، حمل منتظم على الكل',
  'M under the load': 'العزم تحت الحمل',
  'Reaction C': 'رد الفعل C',
  'Reaction D': 'رد الفعل D',
  'M at the root': 'العزم عند التثبيت',
  'Reaction': 'رد الفعل',
  'M at the left end': 'العزم عند الطرف الشمالي',
  'M at the right end': 'العزم عند الطرف اليميني',
  'M at midspan': 'العزم عند منتصف البحر',
  'M at the middle support': 'العزم عند الركيزة الوسطى',
  'M at the second support': 'العزم عند الركيزة التانية',
  'M at the third support': 'العزم عند الركيزة التالتة',

  // About
  'RC Design Suite · ECP 203 / 2025':
      'RC ⁦Design⁩ ⁦Suite⁩ · الكود المصري 203 / 2025',
  // The update notice. It is the one screen the app puts in front of
  // everything else, so it says which build is on the phone, which one it
  // wants, and what the phone is doing about it right now.
  'Update available': 'يوجد تحديث',
  'Update ready': 'التحديث جاهز',
  'Installed': 'المثبت عندك',
  'Newest release': 'أحدث إصدار',
  'A newer release is published. The app downloads it and opens the install screen; Android needs one tap from you there, because no app installs itself.': 'نزل إصدار أحدث من التطبيق. التطبيق ينزله ويفتح شاشة التثبيت، وأندرويد محتاج ضغطة منك هناك، لأن مفيش تطبيق بيثبت نفسه.',
  'Downloading the update…': 'بيتنزل التحديث…',
  'The update is downloaded. Install it to finish.':
      'التحديث اتنزل. ثبته عشان يخلص.',
  'Android needs your permission once: allow this app to install apps, then come back and press Install. The file comes from the same place the app was installed from, so it replaces the old copy and keeps your projects.': 'أندرويد محتاج إذن منك مرة واحدة: اسمح للتطبيق إنه يثبت تطبيقات، وبعدين ارجع واضغط تثبيت. والملف من نفس المكان اللي اتثبت منه التطبيق، فبيتثبت فوق القديم وبيحتفظ بمشاريعك.',
  'The update did not finish.': 'التحديث ما كملش.',
  'Download update': 'تحميل التحديث',
  'Downloading…': 'بيتنزل…',
  'Install': 'تثبيت',
  'Open settings': 'فتح الإعدادات',
  'Retry': 'إعادة المحاولة',
  'Could not check for updates: {0} · you are on {1}':
      'مش قادر أتأكد من التحديث: {0} · إنت على {1}',
  'no connection': 'مفيش اتصال',
  'the server did not answer in time': 'السيرفر ماردش في الوقت',
  'the releases page is not there': 'صفحة الإصدارات مش موجودة',
  'the server answered with an error': 'السيرفر رد بخطأ',
  'the answer was not one the app can read': 'الرد مش حاجة التطبيق يفهمها',
  'the release is published without its file': 'الإصدار منشور من غير ملف',
  'this build cannot ask': 'النسخة دي مابتسألش',
  'the app could not read its own version': 'التطبيق مش عارف نسخته',
  'the reason is not known': 'السبب مش معروف',
  'Later': 'لاحقا',
  'Starting the download…': 'بيبدأ التنزيل…',
  'Got it': 'تمام',
  'axial only, moment not entered': 'محوري بس — العزم لسه مش مدخل',
  'Axial load only: the frame\'s moments are not entered, so this size is smaller than the real one.':
      'الحمل المحوري بس: عزوم الإطار مش مدخلة، فالمقاس ده أصغر من الحقيقي.',
  'The download did not finish.': 'التنزيل ما كملش.',
  'This release was published without a usable hash, so it will not be downloaded or installed.':
      'الإصدار ده نزل من غير بصمة صالحة، فمش هينزل ومش هيتثبت.',
  'Notifications are off: the app will tell you here when there is an update.':
      'الإشعارات مقفولة: هنقولك جوه التطبيق لما يبقى فيه تحديث.',
  'The update is downloaded, but the phone did not open the install screen.':
      'التحديث اتنزل، بس الموبايل مافتحش شاشة التثبيت.',
  'No connection.': 'مفيش اتصال بالنت.',
  'The file arrived incomplete. Try again.': 'الملف وصل ناقص، جرب تاني.',
  'You have {0} · New {1}': 'عندك {0} · الجديد {1}',
  'Open settings to allow install': 'فتح الإعدادات للسماح بالتثبيت',
  'Downloading… {0}': 'بيتنزل… {0}',
  'The app downloads it and opens the install screen. Android needs one tap from you there, because no app installs itself.': 'التطبيق ينزله ويفتح شاشة التثبيت، وأندرويد محتاج ضغطة واحدة منك هناك، لأن مفيش تطبيق بيثبت نفسه.',
  'Download from the page': 'نزل من الصفحة',
  'The release file is not there.': 'ملف الإصدار مش موجود.',
  'No room on the phone for it.': 'مفيش مساحة على الموبايل.',
  'The server answered with an error.': 'السيرفر رد بخطأ.',
  // The line in Settings, which is the state and not the log.
  'You are on the newest version · {0} · {1}':
      'أنت على أحدث إصدار · {0} · الساعة {1}',
  'A new version is published · {0} · {1}': 'فيه إصدار جديد · {0} · الساعة {1}',
  // The download's own line: the percentage first, then the sizes.
  '{0} · {1} of {2}': '{0} · {1} من {2}',
  // Site layout — the empty-model module. Keys are the English the screen
  // passes to tr(); a key that is missing prints its English, which is visible
  // in a render rather than silently blank.
  'Site': 'الموقع',
  'Columns from the plot': 'أعمدة من قطعة الأرض',
  'Site layout': 'توزيع الموقع',
  'BEAMS / BY LINE': 'الكمرات / خط بخط',
  // The bar schedule: the name of each element row, the role of each bar in it,
  // and the word a row carries when its input is missing. These are the labels
  // the schedule table prints; a role is a bar's job, not a word of prose.
  'hollow-block slab': 'بلاطة بلوك مفرغ',
  'Stair': 'سلم',
  'NO LOADS': 'مفيش أحمال',
  'the project carries no design load, so no steel is printed for that element until the loads are entered': 'المشروع مفيهوش حمل تصميم، فمفيش حديد مطبوع للعنصر ده لحد ما الأحمال تتكتب',
  'an input the element is designed from is not entered in the project, and the row names which one':
      'فيه مدخل العنصر متصمم عليه مش مكتوب في المشروع، والسطر بيسمي المدخل',
  'Not entered: the nominal maximum aggregate size (Inputs → Cover → aggregate size). cl. 7-3-3-1 item b asks for a clear gap of at least one and a half times the aggregate, and the aggregate is this project\'s own, so no bar is printed until it is entered. A row checked against a 20 mm default would be a row about another building.': 'مش مدخل: أكبر مقاس اسمي للركام (المدخلات → الغطاء → مقاس الركام). وبند 7-3-3-1 فقرة ب بيطلب مسافة صافية لا تقل عن مرة ونصف الركام، والركام بتاع المشروع ده نفسه، فمفيش سيخ مطبوع لحد ما يتكتب. والسطر اللي بيتفحص على افتراضي 20 مم يبقى سطر عن مبنى تاني.',
  'the shear design produced no link spacing, so there is no link count':
      'تصميم القص مطلعش تباعد كانات، فمفيش عدد كانات',
  'the model has no column locations for footings yet, so there is nothing to schedule':
      'الموديل لسه مفيهوش مواضع أعمدة للقواعد، فمفيش حاجة تتفرد',
  'the one-way engine gives no hogging steel for this panel, so there is no top bar call to schedule':
      'محرك الاتجاه الواحد مابيديش حديد سالب للبلاطة دي، فمفيش سيخ علوي يتفرد',
  'the engine produced no bottom bar count for this footing, so there is no layout to schedule':
      'المحرك مطلعش عدد أسياخ سفلي للقاعدة دي، فمفيش توزيع يتفرد',
  'the engine produced no top bar count for this footing, so there is no layout to schedule':
      'المحرك مطلعش عدد أسياخ علوي للقاعدة دي، فمفيش توزيع يتفرد',
  'waffle slab': 'بلاطة معصبة',
  'bar cut-off check': 'فحص قطع الأسياخ',
  'lap in axial tension': 'التراكب في الشد المحوري',
  'tank': 'خزان',
  'Waste allowance': 'سماح الهدر',
  'concrete': 'الخرسانة',
  'NOT ENTERED': 'مش مدخلة',
  'all cap bars': 'كل أسياخ القاعدة الخازوقية',
  'all combined-footing bars': 'كل أسياخ القاعدة المشتركة',
  'all footing bars': 'كل أسياخ القاعدة',
  'all wall bars': 'كل أسياخ الحائط',
  'bottom, along the length': 'سفلي، على الطول',
  'bottom, the span direction': 'سفلي، اتجاه البحر',
  'central band, B direction': 'الشريط الأوسط، اتجاه B',
  'central band, L direction': 'الشريط الأوسط، اتجاه L',
  'clear spacing, cl. 7-3-3-1-b': 'المسافة الصافية، ⁦cl.⁩ 7-3-3-1 ب',
  'column splice': 'وصلة عمود',
  'crossties': 'كانات ربط',
  'link bend': 'انحناء الكانة',
  'top, along the length': 'علوي، على الطول',
  'top, over the supports': 'علوي، فوق الركائز',
  'torsion bars': 'أسياخ فتل',
  'torsion links': 'كانات فتل',
  'transverse': 'عرضي',
  'vertical, each face': 'رأسي، كل وش',

  'COLUMNS': 'الأعمدة',
  'WHY': 'السبب',
  'SUGGESTION': 'اقتراح',
  'THE PLOT': 'قطعة الأرض',
  'THE INPUTS': 'المدخلات',
  'WHY THIS GRID': 'ليه الشبكة دي',
  'WHAT DOES NOT HOLD': 'اللي مش متماسك',
  'WHAT THIS MODULE DOES NOT DO': 'اللي الموديول ده مش بيعمله',
  'Rectangle': 'مستطيل',
  'L shape': 'شكل L',
  'Triangle': 'مثلث',
  'Corners': 'الأركان',
  'Notch width': 'عرض القطع',
  'Notch depth': 'عمق القطع',
  'Base': 'القاعدة',
  'Height': 'الارتفاع',
  'Apex from the left end': 'الرأس من الطرف الشمالي',
  'Steel grade  fy': 'رتبة الحديد ⁦fy⁩',
  'Smallest bay, if you want one': 'أصغر باكية، لو عايزها',
  'Ground slope': 'ميل الأرض',
  'The ground falls towards': 'الميل ناحية',
  'Bays': 'البحور',
  'Bay length': 'طول البحر',
  "this element's design does not produce its checks in the shared model yet":
      'تصميم العنصر ده لسه مش بيرجع فحوصاته في الموديل المشترك',
  'the column design returns numbers, not checks':
      'تصميم العمود بيرجع أرقام، مش فحوصات',
  'Column end case': 'حالة نهاية العمود',
  'tables 6-10-1-a and 6-10-1-b, p.6-45: the ratio follows the two ends, the top end in the rows and the bottom end in the columns':
      'الجدولين ⁦6-10-1-a⁩ و⁦6-10-1-b⁩، ص.⁦6-45⁩: النسبة بتتبع الطرفين، الطرف العلوي في الصفوف والطرف السفلي في الأعمدة',
  'footing designed for moments?': 'الأساس مصمم للعزم؟',
  'the frame holds the base against rotation: the ground column takes a '
          'share of V h at the base, and the effective length reads the tables':
      'الإطار بيقيد دوران القاعدة: العمود الأرضي بياخد جزء من ⁦V·h⁩ عند القاعدة، والطول الفعال بيمشي على الجداول',
  'the frame leaves the base free to rotate: the ground column takes the '
          'whole V h at its top, and the effective length takes alpha 10 at '
          'the base':
      'الإطار بيسيب القاعدة تدور: العمود الأرضي بياخد ⁦V·h⁩ كله عند طرفه العلوي، والطول الفعال بياخد ⁦α = 10⁩ عند القاعدة',
  'not answered: the frame reads this as no, so the base is free to rotate '
          'and the ground column takes the whole V h, while the effective '
          'length reads the end case. Answer it so the two agree':
      'مش متجاوب: الإطار بيقراها «لا»، فالقاعدة بتدور والعمود بياخد ⁦V·h⁩ كله، والطول الفعال بيمشي على حالة النهاية. جاوب عشان الاتنين يتفقوا',
  'case 1: monolithic with beams or slabs at least the column side deep':
      'حالة ⁦1⁩: طرف العمود أو الحائط مصبوب مبيليثيا مع كمرات أو بلاطات عمقها لا يقل عن بعد العمود في اتجاه التحليل',
  'case 2: monolithic with beams or slabs shallower than the column':
      'حالة ⁦2⁩: طرف العمود أو الحائط مصبوب مبيليثيا مع كمرات أو بلاطات عمقها أقل من بعد قطاع العمود أو الحائط في اتجاه التحليل',
  'case 3: members not designed to prevent rotation but giving some resistance':
      'حالة ⁦3⁩: طرف العمود أو الحائط متصل بأعضاء غير مصممة لمنع الدوران ولكن لتعطي بعض المقاومة',
  'case 4: not restrained against sway or rotation, like a cantilever column':
      'حالة ⁦4⁩: العمود غير مقيد لمنع الحركة الأفقية أو الدوران مثل الأعمدة الكابولية',
  'case 1: base not designed for moment': 'حالة 1: القاعدة غير مصممة للعزم',
  'case 2: monolithic with beams or slabs of the column side': 'حالة 2: مونوليث مع كمرات أو بلاطات بعرض العمود',
  'case 1: base not designed to resist moments':
      'حالة 1: قاعدة غير مصممة لمقاومة العزوم',
  'case 2: monolithic with beams or slabs at least the column side deep; a '
      'footing designed for moments counts here':
      'حالة 2: مصبوب ميلليثيا مع كمرات أو بلاطات بعمق لا يقل عن بعد العمود',
  'case 1: monolithic with beams or slabs at least the column side deep; a footing designed for moments counts here':
      'حالة 1: متصلة مونوليثيا بكمرات أو بلاطات بعمق لا يقل عن بعد العمود؛ والقاعدة المصممة للعزوم تحسب هنا',
  'not computed: the general route needs alpha at the base and at the top, Eq 6-35':
      'مش محسوب: الطريق العام محتاج α عند القاعدة وعند الطرف العلوي — معادلة 6-35',
  'case 3: members not designed to prevent rotation': 'حالة 3: العناصر غير مصممة لمنع الدوران',
  'case 4: not restrained against sway or rotation': 'حالة 4: غير مقيدة ضد الانسياب أو الدوران',
  'the column ends are not stated, so there is no effective length and no column is designed':
      'حالات نهاية العمود مش محددة، فمفيش طول فعال ومفيش عمود بيتصمم',
  'the section is checked against the project, and no project is open':
      'المقطع بيتقارن بالمشروع، ومفيش مشروع مفتوح',
  'The section every element is sized from': 'القطاع اللي كل عنصر بيتصمم عليه',
  'The numbers every design below is built on': 'الأرقام اللي كل تصميم تحت بيتبني عليها',
  'Set when the project is made, and on the grid editor':
      'بيتحدد وقت إنشاء المشروع وفي محرر الشبكة',
  '0 columns': '0 أعمدة',
  'set by the element and the cover it needs':
      'بيتحدد من العنصر والغطاء اللي محتاجه',
  'Set when the project is made': 'بيتحدد وقت إنشاء المشروع',
  'Max bay': 'أكبر باكية',
  'EVERY COLUMN': 'كل عمود',
  'kind': 'النوع',
  'x, y': 'x, y',
  'live': 'حي',
  'Take this grid into the model': 'خد الشبكة دي في الموديل',
  'A suggestion, not a design. Nothing here is written into the model: this is a proposed grid for you to take, change or throw away.': 'اقتراح، مش تصميم. مفيش حاجة هنا بتتكتب في الموديل: دي شبكة مقترحة تاخدها أو تعدلها أو ترميها.',
  'Suggest a grid from the plot': 'اقترح شبكة من قطعة الأرض',
  'The plot is not a closed shape yet.': 'قطعة الأرض لسه مش شكل مقفول.',
  'No grid is suggested until these are in:':
      'مفيش اقتراح شبكة قبل ما دول يتحطوا:',
  'The plot needs at least three corners.':
      'قطعة الأرض محتاجة 3 زوايا على الأقل.',
  'The plot boundary crosses itself, so it has no area to lay out.':
      'حدود قطعة الأرض بتتقاطع مع نفسها، فمفيش مساحة تتوزع.',
  'The plot area is under 1 m2.': 'مساحة الأرض أقل من 1 م².',
  'Number of floors is missing.': 'عدد الأدوار ناقص.',
  'Live load is missing or not above zero.': 'الحمل الحي ناقص أو مش أكبر من صفر.',
  'Slab thickness is missing or not above zero.': 'سماكة البلاطة ناقصة أو مش أكبر من صفر.',
  'Steel grade fy is missing or not above zero.': 'رتبة الحديد ⁦fy⁩ ناقصة أو مش أكبر من صفر.',
  'Concrete grade fcu is missing or not above zero.': 'رتبة الخرسانة ⁦fcu⁩ ناقصة أو مش أكبر من صفر.',
  'Live load is missing.': 'الحمل الحي ناقص.',
  'Slab thickness is missing.': 'سمك البلاطة ناقص.',
  'Steel grade fy is missing.': 'رتبة الحديد ⁦fy⁩ ناقصة.',
  'Concrete grade fcu is missing.': 'رتبة الخرسانة ⁦fcu⁩ ناقصة.',
  'The minimum bay you set is not a length.': 'أصغر باكية حطيتها مش طول.',
  'A slope was entered without the direction it falls in.':
      'الميل اتكتب من غير الاتجاه اللي بينزل فيه.',
  'the loads screen holds the project value': 'شاشة الأحمال هي مصدر القيمة',
  'what the bay is measured against': 'الباكية اللي بيتقاس عليها',
  'left blank: no lower limit is applied': 'فاضية: مفيش حد أدنى',
  'blank: the plot is taken as level': 'فاضية: الأرض بتتحسب مستوية',
  '0 is +x, 90 is +y; used only when a slope is entered':
      '0 يعني +س، و90 يعني +ص؛ بتتحسب لما الميل يتكتب بس',
  // Site layout — the labels on the empty-model screen. A missing key
  // prints its English, which is visible in a render rather than blank.
  'Every bay here is 5.0 by 6.0 m, so L/S is 1.20 and all {0} panels are two-way. Each one is designed now: thickness from his own solid-slab expression, moments in both directions, steel in both directions, flexure and shear checked. Two routes are shown because they disagree, and the reason is stated on the panel: the code route of Eq 4-82 and Eq 6-8, and the plate coefficient table the workbook itself designs from, whose coefficients have no identified source in the code.': 'كل باكية هنا 5.0 في 6.0 م، أي L/S = 1.20، وعدد البلاطات {0} كلها باتجاهين. كل بلاطة مصممة الآن: السمك من تعبير الشيت نفسه للبلاطة المصمتة، والعزوم في الاتجاهين، والحديد في الاتجاهين، مع فحص الانحناء والقص. وتعرض طريقتان لأنهما تختلفان، والسبب مكتوب على البلاطة: طريقة الكود بمعادلتي \u20664-82\u2069 و\u20666-8\u2069، وجدول معاملات اللوحة الذي يصمم به الشيت نفسه ومعاملاته بلا مصدر محدد في الكود.',
  'REVIEW: the source of the plate coefficient table is not identified in ECP 203-2025 (the workbook records this at Tables!A251). The code equations give {0} and {1} sagging, the table gives {2} and {3}; the design takes the larger of the two in each direction, so the sagging steel is {4} and {5} mm²/m. The hogging steel comes from the table route alone.': 'مراجعة: مصدر جدول معاملات البلاطة غير محدد في الكود المصري \u2066203-2025\u2069 \u2066(والشيت نفسه يسجل ذلك في جداول!A251)\u2069. معادلات الكود تعطي {0} و{1} عزم موجب، والجدول يعطي {2} و{3}، والتصميم يأخذ الأكبر من الطريقتين في كل اتجاه، فيكون حديد العزم الموجب {4} و{5} مم²/م. وحديد العزم السالب من الجدول وحده لأن معادلات الكود لا تعطي عزما عند الركيزة.',
  'not his current file': 'ليس ملفه الحالي',
  'Bay limit': 'حد الباكية',
  'Slab min': 'أقل سمك للبلاطة',
  'slab engine': 'محرك البلاطات',
  'static loads': 'أحمال إستاتيكية',

  // The site layout screen: the long sentences it prints, in Arabic. A
  // number keeps its placeholders and its engineering symbol.
  '{0} columns on {1} bays by {2} bays. Bays {3} m by {4} m, centre to centre. Tap a column for what it carries. The effective span is shorter by half a beam at each end, and this project has no beam widths yet, so the slab is held to the larger of the two spans.': '{0} عمود على {1} باكية × {2} باكية. البواكي {3} م × {4} م، من المركز للمركز. اضغط على عمود تشوف بيحمل إيه. الباكية الفعلي أقل بنص كمرة من كل ناحية، والمشروع ده لسه مفيهوش عرض كمرات، فالبلاطة ماسكة على البحر الأكبر من الاتنين.',
  'Closest two columns: {0} m apart ({1}). Smallest allowed: {2} m - a {3} m column, its footing projection on both sides, and the clear space two footings need (office rule, computed in minColumnSpacingM). Anything closer is merged into one column.': 'أقرب عمودين: {0} م بينهم ({1}). أقل مسافة مسموحة: {2} م — عمود {3} م، وبروز القاعدة على الناحيتين، والفراغ الصافي اللي لازم بين قاعدتين (أصل تفصيل، محسوب في \u2068minColumnSpacingM\u2069). أي حاجة أقرب بتتدمج في عمود واحد.',
  'A second limit, for a different reason: under {0} m the two footings touch, because each is at least {1} m wide ({2} m column + 2 x {3} m projection) before it carries any load, and once each is sized for its own column there is no soil left between them. The {4} m limit above is about the columns merging; this one is about the footings touching.': 'حد تاني لسبب مختلف: تحت {0} م القاعدتين بيتلامسوا، لأن عرض كل واحدة {1} م على الأقل ({2} م عمود + 2 × {3} م بروز) قبل ما تشيل أي حمل، ولما كل واحدة تتقدر لعمودها ميفضلش تراب بينهم. حد {4} م اللي فوق عن اندماج الأعمدة؛ وده عن تلامس القواعد.',
  'Written to the project as layout.combinedPairs. The footings module does not read it yet: that wiring is the next step, and until it is done this list is what it has to be given.': 'بيتكتب في المشروع باسم ⁦layout.combinedPairs.⁩ موديول القواعد لسه مبيقراهوش: التوصيلة دي هي الخطوة الجاية، ولحد ما تتعمل، الليستة دي هي اللي لازم تتبعتله.',
  'at {0}, {1} m  ·  carries {2} m²  ·  live load {3} kN over {4} floors  ·  base {5} m below the highest ground point': 'عند {0}، {1} م · بيحمل {2} م² · حمل حي {3} ⁦kN⁩ على {4} أدوار · القاعدة {5} م تحت أعلى نقطة في الأرض',
  'Areas are the Voronoi cell of each column clipped to the plot, so they add up to the plot area rather than being assumed from the bay. The live load is the only load this module has; the dead load belongs to the loads screen.': 'المساحات هي خلية فورونوي لكل عمود مقصوصة على الأرض، فمجموعها بيساوي مساحة الأرض بدل ما تفترض من الباكية. الحمل الحي هو الحمل الوحيد في الموديول ده؛ الحمل الدائم بتاع شاشة الأحمال.',
  kWaiverFyCorrectionNote: 'بند 4-3-1-3-1 (ب)، مطبوع ص. 4-65: قيم الجدول تقسم على المعادلة [4-81]. الجدول مقرر عند ⁦fy⁩ = 420 ميجا باسكال والمشروع ده عند {0}، فنسب ⁦L/d⁩ مقسومة على 0.40 + ⁦fy/700⁩ = {1}: فوق 420 النسبة بتصغر والبلاطة بتتخن، وتحتها النسبة بتكبر والبلاطة بترق',
  'A panel sits at exactly 6.00 m, where the clause is not consistent: para (a) says under 6 m, para (d) says over 6 m, and the table title says up to 6 m. It is on the limit - check the deflection calculation.': 'فيه لوح على 6.00 م بالظبط، والبند مش متسق: فقرة (أ) بتقول أقل من 6 م، و(د) بتقول أكثر من 6 م، وعنوان الجدول بيقول لحد 6 م. ده على الحد — راجع حساب الترخيم.',
  'The grid direction is the one that needs the fewest columns after the spacing limit is applied, among the directions of the plot\'s own edges. Every direction tried is listed with what it would cost, so the choice can be argued with.': 'اتجاه الشبكة هو اللي بيحتاج أقل عدد أعمدة بعد تطبيق حد المسافات، من بين اتجاهات حواف الأرض نفسها. كل اتجاه اتجرب مكتوب بتكلفته، فالاختيار يبقى قابل للنقاش.',
  'It does not design a column, a beam, a footing or a slab, and it does not claim the layout is safe: it proposes where the supports go and checks each bay against the slab thickness you entered. Column sizes, reinforcement, punching and settlement belong to their own modules. Live loads come from the load code, which this app does not carry, so the live load is your number, not ours.': 'مش بيصمم عمود ولا كمرة ولا قاعدة ولا بلاطة، ومش بيقول إن التوزيع آمن: بيقترح مكان الركائز وبيراجع كل باكية على سمك البلاطة اللي إنت دخلته. مقاسات الأعمدة والتسليح والاختراق والهبوط بتاعة موديولاتها. الأحمال الحية بتيجي من كود الأحمال، والتطبيق ده مش شايله، فالحمل الحي رقمك إنت مش رقمنا.',
  '{0} mm carries it without a deflection calculation; at {1} mm the deflection is calculated':
      '{0} مم تكفي من غير حساب ترخيم؛ وعند {1} مم الترخيم بيتحسب',

  // The site layout's reasons: every sentence the engine prints under WHY,
  // and the source line under each one. A reason is a template with slots, so
  // the key is the template with its slots still in it and trf() fills them
  // after the Arabic is chosen. A clause, an equation, a page and a symbol
  // stay Latin as he asked; only the words around them are Arabic.
  'Largest short span {0} m for a {1} mm solid slab at L/S = {2} and beta_p = {3}: the span at which the slab meets both limits the code puts on it - Eq 4-82 (cl. 4-3-1-3-2, p. 4-66) and the a/divisor minimum of cl. 6-2-1-3-2 (p. 6-7, a/35 to a/45 by continuity) for a two-way panel, cl. 6-2-1-2-1 item 2 (p. 6-4, L/30 to L/40) for a one-way one, and never below the 80 mm of cl. 6-2-1-2-1 item 3. The conditions are spans under 6 m, a live load up to 5 kN/m2, non-structural elements that tolerate deflection, and stiff beams; this module reads the first two from your inputs, declares the third, and does not check the fourth. The span it is held to is the bay centre to centre, not the effective span: the project carries no beam widths yet, so the half beam at each end is not taken off, and the number is on the larger side.': 'أكبر بحر قصير {0} م لبلاطة مصمتة سمكها {1} مم عند L/S = {2} وbeta_p = {3}: وهو البحر اللي البلاطة عنده بتحقق الشرطين اللي الكود بيحطهم عليها، معادلة 4-82 (بند 4-3-1-3-2، ص. 4-66) وحد a/المقسوم عليه في بند 6-2-1-3-2 \u2066(ص. 6-7، من a/35 إلى a/45 حسب الاستمرارية)\u2069 للبلاطة باتجاهين، وبند 6-2-1-2-1 فقرة 2 \u2066(ص. 6-4، من L/30 إلى L/40)\u2069 للبلاطة باتجاه واحد، ومش أقل من 80 مم في بند 6-2-1-2-1 فقرة 3. والشروط هي بحور أقل من 6 م، وحمل حي لحد 5 kN/m²، وعناصر غير إنشائية بتتحمل الترخيم، وكمرات جاسئة؛ والموديول ده بيقرا أول شرطين من مدخلاتك، وبيعلن التالت، ومابيتحققش من الرابع. والبحر اللي بيتقاس عليه هو الباكية من المركز للمركز، مش البحر الفعلي: المشروع لسه مفيهوش عرض كمرات، فنص الكمرة عند كل طرف مش مطروح، والرقم على الجانب الأكبر.',
  'Bays {0} m by {1} m. {2} bays across {3} m and {4} bays across {5} m: one bay fewer in either direction would give a span above {6} m.': 'بواكي {0} م × {1} م. و{2} بواكي على {3} م و{4} بواكي على {5} م: باكية أقل في أي اتجاه تخلي البحر أكبر من {6} م.',
  'The grid runs with the plot axes, which is also parallel to the plot\'s longest edge: {0} columns. Every edge of this plot runs on the two axes, so there was no other direction to try. A grid parallel to the boundary puts the beams parallel to the walls.': 'الشبكة ماشية على محاور الأرض، وهي كمان موازية لأطول حافة فيها: {0} عمود. وكل حواف الأرض دي على المحورين، فمفيش اتجاه تاني يتجرب. والشبكة الموازية للحد بتخلي الكمرات موازية للحيطان.',
  '{0} columns: {1} at the plot corners, {2} on the boundary, {3} inside. A boundary corner is a support, not a place to span across; the boundary columns stand where the grid lines cross the edge, and where the spacing rule removed one, the gap it left is listed below.': '{0} عمود: {1} على زوايا قطعة الأرض، و{2} على الحدود، و{3} جوه. وركن الحد ركيزة، مش مكان يتعداه بحر؛ وأعمدة الحد واقفة حيث خطوط الشبكة بتقطع الحافة، وحيث قاعدة المسافات شالت عمود، الفراغ اللي سابته مكتوب تحت.',
  'No two columns are closer than {0} m. The closest pair is {1} at {2} m. The limit is {3} m = {4} m column + 2 x {5} m footing projection + {6} m clear between two footings: below that the pair is one column on a combined footing, so it is merged into one.': 'مفيش عمودين أقرب من {0} م. وأقرب عمودين {1} على {2} م. والحد {3} م = عمود {4} م + 2 × بروز القاعدة {5} م + {6} م صافي بين قاعدتين: وأقل من كده العمودين يبقوا عمود واحد على قاعدة مشتركة، فبيتدمج في عمود واحد.',
  'Each column carries the plot area nearest to it, its Voronoi cell clipped to the plot. They sum to {0} m2 against a plot of {1} m2.': 'كل عمود بيشيل مساحة الأرض الأقرب له، وهي خلية فورونوي مقصوصة على الأرض. ومجموعها {0} م² مقابل أرض {1} م².',
  'The most elongated panel is {0}:1, at or under {1}:1, so every panel is designed two-way - the route the slab engine covers.': 'أطول بلاطة نسبة أبعادها {0}:1، وهي على {1}:1 أو أقل، فكل البلاطات متصممة باتجاهين، وهي الطريقة اللي محرك البلاطات بيغطيها.',
  'No smallest bay was entered, so no lower limit is applied. A narrow bay is uneconomical, not unsafe, and this engine will not invent the limit.': 'مفيش أصغر باكية اتكتبت، فمفيش حد أدنى بيتطبق. والباكية الضيقة غير اقتصادية، مش غير آمنة، والمحرك ده مش هيخترع الحد.',
  'cl 4-3-1-3-1(b) prints "divide by Eq (4-81)", and the table is divided by it here. The table is stated for fy = 420 and this project is at fy = {0} MPa, so the L/t ratios here are divided by 0.40 + fy/700 = {1}: above 420 the ratio shrinks and the slab is thicker, below 420 it grows and the slab is thinner.': 'بند 4-3-1-3-1(ب) مطبوع فيه «يقسم على المعادلة (4-81)»، والجدول هنا مقسوم عليها. والجدول مقرر عند ⁦fy⁩ = 420 والمشروع ده عند ⁦fy⁩ = {0} ⁦MPa⁩، فنسب ⁦L/t⁩ هنا مقسومة على 0.40 + ⁦fy/700⁩ = {1}: فوق 420 النسبة بتصغر والبلاطة بتتخن، وتحتها النسبة بتكبر والبلاطة بترق.',
  'The ground falls {0} m across the plot at {1} percent. The plan does not change: the bases step to follow the ground, from 0 at the highest corner to {2} m at the lowest.': 'الأرض بتنزل {0} م على قطعة الأرض بميل {1} بالمائة. والمسقط مابيتغيرش: القواعد بتتدرج تتبع الأرض، من 0 عند أعلى ركن ل {2} م عند أقل ركن.',
  'Ground fall {0} m: foundation levels, retaining and steps are not part of this module.': 'فرق منسوب الأرض {0} م: مناسيب الأساسات والحوائط الساندة والدرج مش جزء من الموديول ده.',
  'The grid runs with the plot axes, which is also parallel to the plot\'s longest edge: {0} columns. The next orientation tried ({1} deg) would need {2}. A grid parallel to the boundary puts the beams parallel to the walls.': 'الشبكة ماشية على محاور الأرض، وهي كمان موازية لأطول حافة فيها: {0} عمود. والاتجاه التالي اللي اتجرب ({1} درجة) كان هيتطلب {2}. والشبكة الموازية للحد بتخلي الكمرات موازية للحيطان.',
  'No bay is below {0} m, the smallest bay you set.':
      'مفيش باكية أقل من {0} م، وهي أصغر باكية حطيتها.',
  'The opening takes {0} m² of floor out of the plot, and {1} grid positions inside it are not columns. The floor it removes is not carried by the columns whose cells touch it.': 'الفتحة بتشيل {0} م² من بلاط الأرض، و{1} موضع شبكة جواها مش أعمدة. والبلاط اللي بتشيله مش محمول على الأعمدة اللي خلاياها بتلمسها.',
  '{0} candidate positions were within {1} m of a stronger one and became that column: two columns that close are one column.': '{0} موضع مرشح كان في حدود {1} م من موضع أقوى واتحول ليه: عمودين بالقرب ده يبقوا عمود واحد.',
  'Panel at bay {0}-{1} has a short span of {2} m, below the {3} m you set.': 'البلاطة عند الباكية {0}-{1} بحرها القصير {2} م، أقل من {3} م اللي حطيتها.',
  'Columns {0} and {1} are {2} m apart. The two footings cannot stand apart at that spacing - each is at least {3} m wide before it carries any load - so the pair is a combined footing, or the two columns are one column. The pair is carried to the footings module as a combined-footing pair.': 'العمودين {0} و{1} بينهم {2} م. والقاعدتين مش ممكن يبقوا منفصلين على المسافة دي، وعرض كل واحدة {3} م على الأقل قبل ما تشيل أي حمل، فالاتنين يبقوا قاعدة مشتركة، أو العمودين يبقوا عمود واحد. والاتنين بيتنقلوا لموديول القواعد كقاعدة مشتركة.',
  'No layout meets the {0} m smallest bay you set: the slab thickness does not carry a bay that wide. The limit was dropped, and the bays below are what the thickness allows.': 'مفيش توزيع يحقق أصغر باكية {0} م اللي حطيتها: سمك البلاطة مابيشيلش باكية بالعرض ده. والحد اتشال، والبواكي تحت هي اللي السمك بيسمح بيها.',
  'Panel at bay {0}-{1} is {2}:1, over {3}:1. It would be designed one-way, where ECP 203-2025 Table 4-10 (p.4-65) governs and the thickness rule used here does not apply.': 'البلاطة عند الباكية {0}-{1} نسبة أبعادها {2}:1، أكبر من {3}:1. ودي هتتصمم باتجاه واحد، وهناك الكود المصري 203-2025 جدول 4-10 (ص.4-65) هو الحاكم، وقاعدة السمك المستخدمة هنا مش بتنطبق.',
  'cl. 4-3-1-3-2, p. 4-66 (Eq 4-82) and cl. 6-2-1-3-2 (p.6-7), p. 6-7 (a/35..45)': 'بند 4-3-1-3-2، ص. 4-66 (معادلة 4-82) وبند 6-2-1-3-2 (ص.6-7)، ص. 6-7 \u2066(a/35..45)\u2069',
  'engineering origin (fewest supports among the edge directions of the plot)':
      'أصل هندسي (أقل عدد ركائز بين اتجاهات حواف الأرض)',
  'engineering origin (geometry)': 'أصل هندسي، الهندسة',
  'engineering origin (footing geometry), computed in minColumnSpacingM':
      'أصل هندسي (هندسة القواعد)، محسوب في \u2068minColumnSpacingM\u2069',
  'ECP 203-2025 Table 4-1 (one-way from 2:1) and lib/slab_two_way.dart': 'الكود المصري 203-2025 جدول 4-1 (اتجاه واحد من 2:1) و\u2068lib/slab_two_way.dart\u2069',
  'engineering origin': 'أصل هندسي',
  'computed from your slope': 'محسوب من الميل اللي دخلته',
  'your input': 'مدخلك',
  'computed from the opening you entered': 'محسوب من الفتحة اللي دخلتها',
  'engineering origin (merge tolerance)': 'أصل هندسي، سماحية الدمج',
  'The grid is turned {0} deg, parallel to one of the plot\'s own edges: {1} columns. Every edge of this plot runs on the two axes, so there was no other direction to try.': 'الشبكة مدورة {0} درجة، موازية لحافة من حواف قطعة الأرض نفسها: {1} عمود. وكل حواف الأرض دي على المحورين، فمفيش اتجاه تاني يتجرب.',
  'The grid is turned {0} deg, parallel to one of the plot\'s own edges: {1} columns. The next orientation tried ({2} deg) would need {3}.': 'الشبكة مدورة {0} درجة، موازية لحافة من حواف قطعة الأرض نفسها: {1} عمود. والاتجاه التالي اللي اتجرب ({2} درجة) كان هيتطلب {3}.',
  'One bay fewer across the {0} m direction would put the span at {1} m, and the {2} mm slab would carry that grid: its short span still fits the equation. It is not used because the clause behind the slab thickness covers spans under {3} m, so a {1} m bay would need a deflection calculation, and this module does not size panels outside that clause. The span is allowed by the code; it is this engine that stops there. That is why this grid has {4} bays across that direction and not {5}.': 'باكية أقل في اتجاه {0} م كانت هتخلي البحر {1} م، والبلاطة {2} مم كانت هتشيل الشبكة دي: بحرها القصير لسه مطابق للمعادلة. ومش مستخدمة لأن البند اللي ورا سمك البلاطة بيغطي بحور أقل من {3} م، فباكية {1} م كانت هتحتاج حساب ترخيم، والموديول ده مابيحجمش بلاطات بره البند ده. والكود بيسمح بالبحر ده؛ والمحرك ده هو اللي بيوقف عنده. وعشان كده الشبكة دي فيها {4} باكية في الاتجاه ده ومش {5}.',
  '{0} column(s) were put back along the boundary after the merge, so no edge beam is left spanning more than a bay. Each one sits in the middle of a run that the spacing rule had emptied, and is clear of both ends by the {1} m limit.': 'اترجع {0} عمود على الحدود بعد الدمج، فمفيش كمرة حافة سايبة بحر أطول من باكية. وكل واحد منهم قاعد في نص مسافة قاعدة المسافات كانت فضتها، وبعيد عن الطرفين بحد {1} م.',
  'Along the boundary between {0} m and {1} m from the corner, the two columns left are {2} m apart, more than the {3} m bay: the column that stood between them was merged out by the spacing rule. That edge beam is longer than a bay and needs its own check.': 'على الحد بين {0} م و{1} م من الركن، العمودين اللي فاضلين بينهم {2} م، أكتر من الباكية {3} م: والعمود اللي كان واقف بينهم اتشال بالدمج في قاعدة المسافات. وكمرة الحافة دي أطول من باكية ومحتاجة فحصها.',
  'Column {0} carries {1} m2. It stands where the boundary needs a support, not to carry floor.': 'العمود {0} بيشيل {1} م². وهو واقف حيث الحد محتاج ركيزة، مش عشان يشيل بلاط.',
  'Two columns are {0} m apart, under the {1} m the footings need: {2}.':
      'فيه عمودين بينهم {0} م، أقل من {1} م اللي القواعد محتاجاها: {2}.',
  'Panel at bay {0}-{1} needs {2} mm of slab against the {3} mm entered.': 'البلاطة عند الباكية {0}-{1} محتاجة {2} مم بلاطة مقابل {3} مم اللي اتكتبت.',
  'engineering origin (edge beam within a bay)':
      'أصل هندسي (كمرة الحافة في حدود باكية)',

  // The labels the merged page prints: two source lines the engine builds at
  // the span limit and at the a/divisor floor, and the clause the floor names.
  'cl 6-2-1-2-1 item 3 (p.6-4)': 'بند 6-2-1-2-1 فقرة 3 (ص.6-4)',
  'cl. 4-3-1-3-2, p. 4-66: spans under 6 m':
      'بند 4-3-1-3-2، ص. 4-66: بحور أقل من 6 م',
  'cl. 4-3-1-3-2, p. 4-66 (Eq 4-82) and cl. 6-2-1-3-2 (p.6-6 and p.6-8, a/35..45)': 'بند 4-3-1-3-2، ص. 4-66 (معادلة 4-82) وبند 6-2-1-3-2 \u2066(ص.6-6 وص.6-8، a/35..45)\u2069',
  // The site screen: the labels an Arabic reader still saw in English.
  'COLUMN GRID FROM THE PLOT': 'شبكة أعمدة من قطعة الأرض',
  'AN OPENING, IF THERE IS ONE': 'فتحة، لو فيه',
  'optional': 'اختياري',
  'Opening from x': 'الفتحة من x',
  'Opening from y': 'الفتحة من y',
  'Opening width': 'عرض الفتحة',
  'Opening depth': 'عمق الفتحة',
  'Rigid frame': 'إطار جاسئ',
  'One bay, monolithic joint': 'باكية واحدة، وصلة صلبة',
  'Standalone rigid frame': 'الإطار الجاسئ المستقل',
  'ONE BAY / ONE STOREY / MONOLITHIC JOINT':
      'باكية واحدة / دور واحد / وصلة مونوليث',
  'FRAME': 'الإطار',
  'Bay L': 'البحر L',
  'Height h': 'الارتفاع h',
  'Beam b': 'عرض الكمرة b',
  'Beam h': 'عمق الكمرة h',
  'Column b': 'عرض العمود b',
  'Column c2': 'عمق العمود \u2066(c2)\u2069',
  'THE JOINT, 6-6': 'الوصلة، بند 6-6',
  'Confined faces': 'الأوجه المحيطة',
  'Four': 'أربعة',
  'Three': 'تلاتة',
  'Other': 'غير كده',
  'Column runs on': 'العمود مستمر',
  'Top storey': 'سطح نهائي',
  'Beam top bar': 'سيخ الكمرة العلوي',
  'Column bar': 'سيخ العمود',
  'THE FRAME IT SOLVES': 'الإطار اللي بيحله',
  'Beam hogging, at the face': 'عزم سالب في الكمرة، عند الوش',
  'Beam sagging, midspan': 'عزم موجب في الكمرة، عند المنتصف',
  'Column moment, top': 'عزم العمود، أعلى',
  'Column moment, base': 'عزم العمود، القاعدة',
  'Column shear, Q_uCol': 'قص العمود ⁦Q_uCol⁩',
  'Column axial': 'القوة المحورية في العمود',
  'Sway': 'الإزاحة الأفقية',
  'THE JOINT, EQ [6-58]': 'الوصلة، معادلة \u2066[6-58]\u2069',
  'b_j': 'b_j',
  'A_j = b_j c2': 'A_j = b_j·c2',
  'CODE, p.4-50 and 6-8-2-3-2 on p.6-87': 'الكود، ص. 4-50 والبند 6-8-2-3-2 ص. 6-87',
  'Column along the beam, 20 phi of the bar': 'بعد العمود في اتجاه الكمرة، 20 مثل قطر السيخ',
  'The rows below are the app\'s own demand, not a clause: no clause asks for the full L_d through the joint.': 'الصفوف اللي تحت دي طلب التطبيق نفسه، مش بند: مفيش بند بيطلب L_d كامل عبر الوصلة.',
  'k_j, table 6-15 on p.6-67': '⁦k_j⁩، جدول 6-15 ص. \u20666-67\u2069',
  'Demand over capacity': 'الطلب على القدرة',
  'THE CAGE, CONTINUOUS': 'الحديد المستمر',
  'Beam bar L_d, eta 1.30': 'طول التطوير ⁦L_d⁩، بمعامل 1.30',
  'After A_s req / A_s prov': 'بعد نسبة الحديد المطلوب/الموجود',
  'Offered through the joint': 'المتاح في الوصلة',
  'Column bar L_d': 'طول التطوير لسيخ العمود',
  'Offered into the beam': 'المتاح جوه الكمرة',
  'Column depth that would work': 'عمق العمود اللي يكفي',
  'Largest bar that works': 'أكبر قطر يشتغل',
  'WORKING': 'شغال',
  'fcu': 'fcu',
  'fy': 'fy',
  'Nothing on this sheet is a design until these are entered.':
      'مفيش حاجة على الشيت ده تعتبر تصميم قبل ما تدخل القيم دي.',
  'footing haunch thickness': 'شطفة القاعدة',
  'allowable bearing pressure (table 3-16 is refused)':
      'ضغط التحمل المسموح، وجدول ⁦3-16⁩ مرفوض',
  'Cover': 'الغطاء',
  // The wall drawing's call line.
  'Vertical': 'رأسي',
  'Horizontal': 'أفقي',
  'at each end': 'عند كل طرف',
  // The cap's empty fields and the engine's own list of what it is missing:
  // the page printed the engine's English sentence on an Arabic screen.
  // ('No design: ' is already in this map, from another patch.)
  'the allowable pile capacity in kN, from the soil report': 'قدرة الخازوق المسموحة بالكيلونيوتن، من تقرير التربة',
  'the pile count': 'عدد الخوازيق',
  // A bar call's spacing, when both directions are the same: written in
  // words because `Ø16@200/200` reads as 'two hundred in both directions'
  // and as 'two hundred in two layers', and a fixer does not stop to ask.
  'each way': 'في الاتجاهين',
  'Beam bottom bar': 'سيخ الكمرة السفلي',
  'Stirrup': 'الكانة',
  'Bars per face': 'أسياخ في الوش',
  'Bars per side': 'أسياخ في الجنب',
  'THE COLUMN': 'العمود',
  'Moment it carries at this axial': 'العزم اللي بيشيله عند الحمل ده',
  'Axial it carries at this moment': 'الحمل المحوري اللي بيشيله عند العزم ده',
  'One more bar a face gives': 'سيخ زيادة في كل وش بيدي',
  'Cover, 2 phi minimum': 'الغطاء: الحد الأدنى ضعف قطر السيخ (2φ)',
  'Met': 'مستوفي',
  'Short': 'أقل من المطلوب',
  'Inputs missing': 'مدخلات ناقصة',
  'Nothing below is computed until they are numbers above zero.':
      'مفيش حاجة تحت بتتحسب لحد ما تبقى أرقام أكبر من صفر.',
  'INVALID INPUT': 'مدخلات ناقصة',
  'INPUT BLOCKED': 'مدخلات ناقصة',
  // The other two states of the same pill: without these an Arabic app
  // printed PARTIAL and NO ELEMENTS in Latin beside an Arabic title.
  'PARTIAL': 'جزئي',
  'NO ELEMENTS': 'مفيش عناصر',
  'CURRENT': 'الحالي',
  'not entered: {0}. The panels are not designed until they are.':
      'مش متسجل: {0}. البلاطات مش هتتصمم غير لما تتكتب.',
  'Not computed: the project has not set {0}. Enter them on the cover and inputs card; nothing on this sheet is a design until you do.': 'مش محسوب: المشروع مش كاتب {0}. اكتبهم في كارت الغطاء والمدخلات؛ مفيش حاجة على الشيت ده تصميم قبل كده.',
  'today {0}': 'النهاردة {0}',
  'yesterday {0}': 'امبارح {0}',
  '{0} days ago': 'من {0} يوم',
  '{0}/{1}/{2}': '{0}/{1}/{2}',
  'am': 'ص',
  'pm': 'م',
  'PROJECTS · {0} saved': 'المشاريع · {0} محفوظ',
  'With a 90 degree hook': 'بركنة 90°',
  'Bend diameter, table 4-7': 'قطر الانحناء الداخلي، جدول 4-7',
  'Bar end, 150 mm from the axis': 'نهاية السيخ، 150 مم من المحور',
  'The chain now gives {0} a load of {1} kN, and this footing was designed on {2} kN. {3} of {4} rows are designed on less than the chain gives them.': 'السلسلة بقت بتدي {0} حمل {1} كN، والقاعدة دي متصممة على {2} ك⁦N.⁩ {3} من {4} صفوف متصممة على أقل من اللي السلسلة بتديه.',
  'That is {0} kN/m on every exterior beam line, and the beams, the frame and the load chain all read this one number.': 'ده {0} ك⁦N/⁩م على كل خط كمرة خارجي، والكمرات والإطار وسلسلة الأحمال كلهم بيقرأوا الرقم الواحد ده.',
  "On, the load chain carries every footing through this many piles at this capacity and shows each pile's share. Off, the footings bear on the soil directly.": 'لما يكون مفعل، سلسلة الأحمال بتعدي كل قاعدة على العدد ده من الخوازيق بالقدرة دي وبتعرض نصيب كل خازوق. ولما يكون مقفول، القواعد بتستند على التربة مباشرة.',
  'BRACED OR NOT - cl 6-4-2': 'مقيد ولا غير مقيد، بند ⁦6-4-2⁩',
  'braced': 'مقيد',
  'not braced': 'غير مقيد',
  "The clause asks for these five. The code cannot check any of them from the model, so each is yours to confirm, and the wording is the clause's own. Until all five are confirmed the column is designed on the unbraced limits (the longer of the two).":
      'البند بيطلب الخمسة دول. الكود مش قادر يتحقق من ولا واحد فيهم من الموديل، '
      'فكل واحد تأكيدك انت، والنص هو نص البند نفسه. ولحد ما الخمسة يتأكدوا، '
      'العمود بيتصمم على حدود غير المقيد (الأطول).',
  'no condition confirmed - unbraced limits': 'مفيش شرط متأكد، حدود غير المقيد',
  'still open: {0}': 'لسه مفتوح: {0}',
  'all five confirmed - braced limits': 'الخمسة متأكدين، حدود المقيد',
  'Seismic frame? cl 6-8-2-2-2': 'إطار زلزالي؟ بند ⁦6-8-2-2-2⁩',
  'Seismic frame? cl 6-8-2-2-3': 'إطار زلزالي؟ بند ⁦6-8-2-2-3⁩',
  'Stated as seismic, and the rows carry it: cl 6-8-2-2-3, p.6-84 '
          'asks s0 = {0} mm ({1}), the tightest of the list, on {2}, '
          'over a critical region reaching {3} mm from each beam face '
          '(cl 6-8-2, p.6-80: a sixth of the clear height, the largest '
          'section dimension, or 500, whichever is largest); elsewhere '
          '2 s0 = {4} mm capped at 200. The ordinary 15 phi / 100 mm at '
          'the ends is not used while this is set.':
      'متقال إنه زلزالي، والسطور بتحمل القاعدة دي: بند ⁦6-8-2-2-3⁩ ص.⁦6-84⁩ '
      'بيطلب s₀ = {0} مم ({1})، الأصغر في القائمة، على {2}، على منطقة '
      'حرجة بتمتد {3} مم من كل وجه كمرة (بند ⁦6-8-2⁩ ص.⁦6-80⁩: سدس الارتفاع '
      'الصافي، أو أكبر بعد للقطاع، أو 500 — الأكبر)، وباقي الارتفاع '
      '2s₀ = {4} مم بحد 200. القاعدة العادية (15 × القطر / 100 عند '
      'الأطراف) مش مستخدمة طول ما الحالة دي مضبوطة.',
  'Stated as seismic, and there is no column in the list to take s0 from: '
          'cl 6-8-2-2-3, p.6-84 sets s0 on a column\'s ties, and a list with '
          'no column has no tie to set it on. Nothing on this screen is '
          'designed, so nothing is claimed either way.':
      'متقال إنه زلزالي، ومفيش عمود في القائمة آخد منه s₀: بند ⁦6-8-2-2-3⁩ '
      'ص.⁦6-84⁩ بيحدد s₀ على كانات عمود، وقائمة مفيهاش عمود مفيهاش كانة '
      'يتحط عليها. مفيش حاجة على الشاشة دي متصممة، فمفيش حاجة بتدعى في '
      'الاتجاهين.',
  'Stated as not seismic: cl 6-8-2-2-3 does not apply, and the '
          'ordinary stirrup spacing on these rows is the rule. A column that '
          'later joins a seismic frame needs s0, which this app computes as '
          'soon as there is a column to compute it on.':
      'متقال إنه مش زلزالي: بند ⁦6-8-2-2-3⁩ مش واجب، والتباعد العادي المطبوع هو '
      'القاعدة. أي عمود يدخل إطار زلزالي بعد كده محتاج s₀، والتطبيق '
      'مابيحسبهاش.',
  'Seismic confinement is not implemented: cl 6-8-2-2-3, p.6-84 asks '
          'for s0 in the critical region, and the app has no way to say a '
          'column is in a seismic frame. The stirrup spacing on these rows is '
          'the ordinary rule, not that one.':
      'الكانات الزلزالية مش منفذة: بند ⁦6-8-2-2-3⁩ ص.⁦6-84⁩ بيطلب s₀ في المنطقة '
      'الحرجة، ومحدش قال إن الأعمدة دي في إطار زلزالي ولا لأ. التباعد '
      'المطبوع في السطور دي هو القاعدة العادية، مش القاعدة دي.',

  'SEISMIC DETAIL - cl 6-8-2': 'تفصيل الزلازل — بند ⁦6-8-2⁩',
  'GENERAL - cl 6-8-1-3': 'اشتراطات عامة — بند ⁦6-8-1-3⁩',
  'These hold every element of a seismic system, not this column alone. They are not what the ductility grade asks for, and they stand whether it is limited or adequate.':
      'الاشتراطات دي على كل عنصر في النظام المقاوم للزلازل، مش على العمود ده '
      'لوحده. وهي مش اللي درجة المطاولية بتطلبه، وواجبة سواء الدرجة محدودة '
      'ولا كافية.',
  'pass': 'مطابق',
  'fail': 'مخالف',
  'not read': 'مش مقروء',
  'preferred': 'مفضل',
  'NOT READ': 'مش مقروء',
  'NOT STATED': 'مش متقال',
  'Stated as seismic: the rows carry s0 of cl 6-8-2-2-3, p.6-84, and the frame ductility grade is not stated, so which clause they are held to is not decided. The seismic screen is where the grade is set.':
      'متقال إنه زلزالي: السطور بتحمل s₀ من بند ⁦6-8-2-2-3⁩ ص.⁦6-84⁩، ودرجة '
      'المطاولية للإطار مش متقالة، فال بند اللي بيتحاسبوا عليه مش محسوم. '
      'شاشة الزلازل هي اللي بتتحدد فيها الدرجة.',
  'Stated as seismic, grade limited: the rows carry s0 of cl 6-8-2-2-3, p.6-84, and the DETAIL tab carries one row per requirement of that clause.':
      'متقال إنه زلزالي، والدرجة محدودة: السطور بتحمل s₀ من بند ⁦6-8-2-2-3⁩ '
      'ص.⁦6-84⁩، وتبويب التفصيل فيه سطر لكل اشتراط في البند ده.',
  'Stated as seismic, grade adequate: the rows carry s0 of cl 6-8-2-2-3 as the tighter of the two, and the DETAIL tab holds the column to cl 6-8-2-3-2, p.6-87 - the clause the frame R = 7.0 is for.':
      'متقال إنه زلزالي، والدرجة كافية: السطور بتحمل s₀ من بند ⁦6-8-2-2-3⁩ '
      'كأشد الاثنين، وتبويب التفصيل بيحاسب العمود على بند ⁦6-8-2-3-2⁩ ص.⁦6-87⁩ — '
      'البند اللي معامل رد الفعل R = 7.0 للإطار بسببه.',
  'Stated as seismic, grade below limited: neither column clause applies, and cl 6-8-2-1, p.6-81 takes 85 per cent of the limited grade R. The DETAIL tab says so row by row.':
      'متقال إنه زلزالي، والدرجة أقل من المحدودة: ولا واحد من بندي الأعمدة '
      'واجب، وبند ⁦6-8-2-1⁩ ص.⁦6-81⁩ بياخد 85٪ من معامل R بتاع المطاولية '
      'المحدودة. تبويب التفصيل بيقول ده سطر سطر.',
  'Stated as not seismic: cl 6-8-2-2-3 does not apply, and the ordinary stirrup spacing on these rows is the rule.':
      'متقال إنه مش زلزالي: بند ⁦6-8-2-2-3⁩ مش واجب، والتباعد العادي للكانات '
      'في السطور دي هو القاعدة.',
  'Nobody has said whether these columns are in a seismic frame: the ordinary stirrup spacing is the rule on these rows, and neither column clause is claimed.':
      'محدش قال إن الأعمدة دي في إطار زلزالي ولا لأ: التباعد العادي للكانات هو '
      'القاعدة في السطور دي، ولا واحد من بندي الأعمدة مدعى.',
  'seismic': 'زلزالي',
  'not seismic': 'مش زلزالي',
  'not stated': 'غير مذكور',
  "Nobody said, so the critical-region spacing is not claimed. This is not the same as \"not seismic\".":
      'محدش قال، فالتباعد في المنطقة الحرجة مش مدعى. وده مش زي «مش زلزالي»: '
      'التانية إجابة والأولى سؤال محدش جاوبه.',
  "Stated as not seismic: the critical-region spacing does not apply, and the ordinary shear spacing is the one on the row.": 'متقال إنها مش زلزالية: تباعد المنطقة الحرجة مش واجب، وتباعد القص العادي هو اللي في الصف.',
  "Stated as seismic: the first link 50 mm from the support face, and the critical-region spacing is the least of h/4, 8 d_b, 24 d_s and 200 mm.":
      'متقال إنها زلزالية: أول كناة 50 مم من وجه الركيزة، وتباعد المنطقة الحرجة أقل من '
      'h/4 و⁦8d_b⁩ و⁦24d_s⁩ و200 مم.',
  'Seismic system': 'النظام الزلزالي',
  '1 seismic · 2 not · empty = not stated':
      '1 زلزالي · 2 مش زلزالي · فاضي = مش متقال',
  'No walls yet': 'لسه مفيش حوائط',
  // The seismic page: the zone, the spectrum, the period, the base shear and
  // the chain between them. The engine's own sentences are Arabic already and
  // are printed as they come; these are the page's own labels.
  'the code refuses': 'الكود بيرفض',
  'not entered yet': 'لسه مدخلتش',
  'computed': 'محسوب',
  'not implemented': 'مش منفذ',
  'applied': 'مطبق',
  'partly implemented': 'منفّذ جزئيًا',
  'THE DETAILING THE GRADE ASKS FOR': 'التفصيل اللي الدرجة بتطلبه',
  'the grade and its detailing agree': 'الدرجة وتفصيلها متفقين',
  '{0} selected, and its detailing is not in the build':
      '«{0}» مختارة، وتفصيلها مش موجود في البرنامج',
  '{0}: {1} of {2} requirements met':
      '«{0}»: {1} من {2} اشتراط مطبق — 7.0 مش متاح لحد ما الاشتراطات تتطبق',
  'R, and why it is this number': 'R وليه الرقم ده',
  'Where the period comes from': 'مصدر الزمن الدوري',
  'The period is either the code formula (B-1) or one from an analysis, and the two give different T₁: 5.0 and 7.0 on R are not the only place a wrong T₁ hides. Nothing is computed until the source is chosen.': 'الزمن الدوري يا من معادلة الكود \u2066⁦(B-1)⁩\u2069 يا من تحليل، والاتنين بيدوا T₁ مختلف. مفيش رقم بيتحسب لحد ما المصدر يتحدد.',
  'the height': 'الارتفاع',
  'the dead load': 'الحمل الدائم',
  'What the building is used for': 'المبنى بيستخدم في إيه',
  'one answer: the code states the floor live load for the use': 'إجابة واحدة: الكود بيقول حمل الدور الحي للاستخدام ده',
  'Use': 'الاستخدام',
  'Office': 'مكاتب',
  'School': 'مدارس',
  'Hospital': 'مستشفيات',
  'with the use': 'مع الاستخدام',
  'blank - the card names it': 'فاضل فاضي — الكارت بيسميه',
  'the live load the table gives for the use': 'الحمل الحي اللي الجدول بيديه للاستخدام',
  'three answers pick the roof load from table 4-1': 'تلات إجابات بيختاروا حمل السطح من جدول 4-1',
  'Can it be reached?': 'هل يمكن الوصول إليه؟',
  'Rigid or flexible?': 'جاسئ ولا مرن؟',
  'flat': 'أفقي',
  'up to tan a = 0.60': 'لحد ظا α = 0.60',
  'over tan a = 0.60': 'أكتر من ظا α = 0.60',
  'answer whether the roof can be reached': 'جاوب إذا كان السطح ممكن توصله ولا لأ',
  'answer whether the roof is rigid or flexible': 'جاوب إذا كان السطح جاسئ ولا مرن',
  'answer the slope band of the roof': 'جاوب ميل السطح',
  'table 4-1 has no row for these three answers': 'جدول 4-1 مفيهوش صف للإجابات التلاتة دي',
  'table 4-1 gives a range here, not a number: the loads page takes the value ({0})': 'جدول 4-1 بيدي مدى هنا مش رقم: صفحة الأحمال هي اللي بتاخد القيمة ({0})',
  'the live load': 'الحمل الحي',
  ' and ': ' و',
  // The stair's deflection sentence: one key, and the Arabic beside it. The
  // engine holds the key; the sentence the report prints in Arabic is this
  // entry and not a second composition of the same numbers.
  'delta {0} against {1} \u2066(L/{2}, Eq [{3}])\u2069. The terms: w = {4} dead + {5} live, of which {6}% is sustained; I_g = {7}, I_cr = {8}, M_cr = {9}, M_a = {10}, I_e = {11}; immediate under all loads {12}, immediate under the sustained part {13}, alpha = {14} \u2066(Eq [4-73], xi = 2.00, mu-prime = {15} {16})\u2069, so {17} + ({18} - 1) x {19} = {20}. The live-load part of Eq [4-77] is the total immediate less the dead-only immediate: {21} - {22} = {23} against {24} \u2066(L/360, cl. 4-3-1-2 item ب on printed 4-63)\u2069, and it {25}. Both limits are checks: the heavier one passing alone does not carry the lighter.':
      'الترخيم {0} مقابل {1} \u2066(L/{2}، المعادلة [{3}])\u2069. الحدود: w = {4} حمل ميت + {5} حمل حي، منهم {6}٪ مستمر؛ I_g = {7}، و I_cr = {8}، و M_cr = {9}، و M_a = {10}، و I_e = {11}؛ الترخيم الفوري تحت كل الأحمال {12}، والفوري تحت الجزء المستمر {13}، و alpha = {14} \u2066(المعادلة [4-73]، xi = 2.00، و mu-prime = {15} {16})\u2069، يعني {17} + ({18} - 1) × {19} = {20}. والجزء بتاع الحمل الحي من المعادلة [4-77] هو الفوري الكلي ناقص الفوري تحت الحمل الميت لوحده: {21} - {22} = {23} مقابل {24} \u2066(L/360، البند 4-3-1-2 فقرة (ب)\u2069 على ص.4-63)، و{25}. الاتنين فحصين: عدي الأشد لوحده مش بيغطي على الأقل.',
  'from A_s-prime = {0}': 'من A_s-prime = {0}',
  'as a stated assumption: no compression steel is given at mid-span, and at mu-prime = 0.01 alpha would be 1.33':
      'كافتراض مكتوب: مفيش حديد ضغط مذكور في منتصف البحر، وعند ⁦mu-prime⁩ = 0.01 بيبقى ⁦alpha⁩ = 1.33',
  'holds': 'بيمسك',
  // The coupled-wall route sentence, one key per route.
  'clear span / total depth = {0} >= 4, so the beam satisfies 6-8-2-3-1': 'نسبة البحر الخالص للسمك = \u2066{0} ≥ 4\u2069 → الكمرة الرابطة تفي باشتراطات البند 6-8-3-1',
  'clear span / total depth = {0} is between 2 and 4, so the beam may take 6-8-2-3-1 or the two crossing sets (⁨item ج, p.6-94⁩)': 'نسبة البحر الخالص للسمك = {0} بين 2 و4 → يجوز 6-8-3-1 أو المجموعتين القطريتين (بند ج، ص.⁦6-94⁩)',
  'clear span / total depth = {0} <= 2, so the beam takes two crossing sets of symmetric diagonal steel about mid-span, figure 6-44': 'نسبة البحر الخالص للسمك = \u2066{0} ≤ 2\u2069 → مجموعتين متقاطعتين من التسليح القطري المتماثل حول منتصف البحر (شكل 6-44)',
  'the clear span and the total depth are not held': 'البحر الخالص والسمك الكلي للكمرة الرابطة مش مدخلين',
  // The wall's 6-8-3-6 row: the state is a sentence, and the English is the
  // key the engine holds.
  'cl 6-8-3-6, p.6-93: state NOT APPLICABLE - the wall was taken as part of the seismic-resisting system, and the clause is about the elements that were not. A condition, not a computation.': 'الحالة: مش منطبق — الحائط جزء من النظام المقاوم للزلازل، والبند 6-8-3-6 بيتكلم عن العناصر اللي ما اتحسبتش كجزء من النظام. شرط، مش حساب.',
  'cl 6-8-3-6, p.6-93: state UNDETERMINED - nobody has said whether the wall is part of the seismic-resisting system, so it is not known whether the clause is about this wall at all. The clause asks for a minimum ductility, a design for the moments and shears from the lateral displacement, and transverse ties to 6-8-2-2-2 or 6-8-2-2-2-1. A condition, not a computation.': 'الحالة: مش محدد — محدش قال إذا كان الحائط جزء من النظام المقاوم للزلازل، فمش معروف إذا كان البند ده بيتكلم عن الحائط أصلا. والبند بيطلب: أ. حد أدنى من المطاولة · ب. تصميم على عزوم وقص الإزاحة الجانبية أو تفاصيل تسمح بمفصل لدن · ج. كانات عرضية طبقا ل6-8-2-2-2 أو 6-8-2-2-2-1. شرط، مش حساب.',
  'cl 6-8-3-6, p.6-93: state MET.': 'الحالة: محقق.',
  'cl 6-8-3-6, p.6-93: state NOT VERIFIED - the wall was stated as outside the seismic-resisting system, and the clause still asks it for a minimum ductility, a design for the moments and shears the lateral displacement produces (or detailing that lets a plastic hinge form), and transverse ties to 6-8-2-2-2 or 6-8-2-2-2-1. None of the three is arithmetic and this engine checks none of them, so "not verified" is about the engine, not a defect it found in the wall. A condition, not a computation.': 'الحالة: غير محقق — الحائط متقال إنه مش جزء من النظام المقاوم للزلازل، والبند بيطلب عليه: أ. حد أدنى من المطاولة · ب. تصميم على عزوم وقص الإزاحة الجانبية أو تفاصيل تسمح بمفصل لدن · ج. كانات عرضية طبقا ل6-8-2-2-2 أو 6-8-2-2-2-1. والتلاتة دول مش حسابات والمحرك مابيتحققش منهم، ف«غير محقق» معناها إن المحرك ما تحققش — مش إن الحائط غلط. شرط، مش حساب.',
  // Table (4-1) of ECP 201/2012 (the loads code; the running header says 2011):
  // the row names and the footnote, English
  // key and Arabic entry, so the table carries one sentence per row.
  'ECP 201/2012, table (4-1), printed pp.31-34 (PDF 52-55)':
      'الكود المصري 201/2012، جدول (4-1)، ص.31-34 ⁦(PDF 52-55)⁩',
  'For roofs, both the uniform and the concentrated cases of the actual loads are taken, so that the greatest effect on the structural elements is covered.': 'عند حساب الأحمال على الأسقف، يتم أخذ حالات التحميل لكل من الأحمال المنتظمة والمركزة الناتجة عن الأحمال الفعلية بحيث تعطى أقصى تأثير على العناصر الإنشائية.',
  'Roof, horizontal, not accessible: flexible': 'سطح أفقي لا يمكن الوصول إليه: مرن',
  'Roof, horizontal, not accessible: rigid': 'سطح أفقي لا يمكن الوصول إليه: جاسئ',
  'Roof, slope up to tan a = 0.60, not accessible: flexible': 'سطح ميل حتى ظا أ = 0.60 وغير مستخدم: مرن',
  'The table gives the range and leaves the value to the engineer.': 'الجدول بيدي المدى ويسيب القيمة للمهندس.',
  'Roof, slope up to tan a = 0.60, not accessible: rigid': 'سطح ميل حتى ظا أ = 0.60 وغير مستخدم: جاسئ',
  'Roof, slope over tan a = 0.60, not accessible: flexible': 'سطح ميل أكبر من ظا أ = 0.60 وغير مستخدم: مرن',
  'Roof, slope over tan a = 0.60, not accessible: rigid': 'سطح ميل أكبر من ظا أ = 0.60 وغير مستخدم: جاسئ',
  'The roof can be walked on?': 'السطح يمكن الوصول إليه؟',
  'walked on': 'يمكن الوصول إليه',
  'not walked on': 'لا يمكن الوصول إليه',
  'The roof is rigid?': 'السطح جاسئ ولا مرن؟',
  'rigid': 'جاسئ',
  'flexible': 'مرن',
  'The roof row, table (4-1)': 'صف السطح، جدول (4-1)',
  'the roof slope': 'ميل السطح',
  'whether the roof can be walked on': 'الوصول إلى السطح',
  'whether the roof is rigid': 'نوع السطح',
  'not read: {0} is not entered': 'مش مقروء: {0} غير مدخل',
  '{0} meets the roof row': '{0} مطابق لصف السطح',
  'below the roof row': 'أقل من صف السطح',
  'the roof row is not read': 'صف السطح مش مقروء',
  'Roof, horizontal, accessible': 'سطح أفقي يمكن الوصول إليه (مستخدم)',
  'The table allows the prevailing live load of the repeated floor instead, where that is greater.': 'الجدول بيسمح بحمل الدور المتكرر الغالب بدلها لو كان أكبر.',
  'Roof, slope up to tan a = 0.60, accessible': 'سطح ميل حتى ظا أ = 0.60 ويمكن الوصول إليه (مستخدم)',
  'Determined by the slope, per the table.': 'تحدد تبعا للميل، حسب الجدول.',
  'Roof, slope over tan a = 0.60, accessible': 'سطح ميل أكبر من ظا أ = 0.60 ويمكن الوصول إليه',
  'Residential: rooms': 'مباني سكنية: غرف سكنية',
  'Residential: stairs, kitchens, bathrooms': 'مباني سكنية: سلالم، مطابخ، حمامات',
  'Residential: balconies': 'مباني سكنية: بلكونات',
  'Administrative: office rooms': 'مباني إدارية: غرف مكاتب',
  'Administrative: file rooms in offices': 'مباني إدارية: غرف حفظ الملفات في المكاتب',
  '2 kN/m2 per metre of storage height: not a load until the height is given.': '2 كن/م² لكل متر ارتفاع تخزين: مش حمل قبل ما الارتفاع يتحدد.',
  'Administrative: archive': 'مباني إدارية: أرشيف',
  'Administrative: stairs': 'مباني إدارية: سلالم',
  'Administrative: balconies': 'مباني إدارية: بلكونات',
  'Hospitals: patient treatment rooms': 'مستشفيات: غرف علاج المرضى',
  'Hospitals: patient wards': 'مستشفيات: عنابر علاج المرضى',
  'Hospitals: operating rooms': 'مستشفيات: غرف الجراحة',
  'Hospitals: X-ray rooms': 'مستشفيات: غرف الأشعة',
  'Hospitals: stairs and corridors': 'مستشفيات: سلالم وطرقات',
  'Hospitals: balconies': 'مستشفيات: بلكونات',
  'Schools and universities: classrooms': 'مدارس وجامعات: فصول',
  'Schools and universities: laboratories': 'مدارس وجامعات: معامل',
  'Schools and universities: gymnasiums': 'مدارس وجامعات: صالات رياضية',
  'Schools and universities: book rooms with shelves and aisles': 'مدارس وجامعات: غرف حفظ الكتب ذات أرفف وممرات',
  'Schools and universities: book storage rooms': 'مدارس وجامعات: غرف تخزين الكتب',
  '4 kN/m2 per metre of height: not a load until the height is given.': '4 كن/م² لكل متر ارتفاع: مش حمل قبل ما الارتفاع يتحدد.',
  'Schools and universities: lecture halls': 'مدارس وجامعات: مدرجات',
  'Schools and universities: stairs and corridors': 'مدارس وجامعات: سلالم وطرقات',
  'span/h = {0} against {1} ({2} from table 4-10 {3}){4}':
      'span/h = {0} مقابل {1} ({2} من جدول 4-10{3}){4}',
  ', table 4-10 does not apply to this span':
      '، وجدول 4-10 مش بينطبق على البحر ده',
  'fails': 'بيفشل',
  'The storeys and their loads': 'أدوار المبنى بأحمالها',
  'Storey {0} is started and its {1} is not entered.':
      'الدور {0} مبدوء و{1} مش مدخل.',
  'Seismic': 'الزلازل',
  'The chapter does not permit this building or this method':
      'الباب مش بيسمح بالمبنى ده ولا بالطريقة دي',
  'A question above is still open, so nothing under it ran':
      'سؤال فوق لسه مفتوح، فمفيش حاجة تحته اتحسبت',
  'A check the chapter requires does not pass': 'فحص بيطلبه الباب مش ناجح',
  'Every number below names its clause and its page':
      'كل رقم تحت مكتوب معاه بنده وصفحته',
  'SEISMIC': 'الزلازل',
  'Next: {0} — {1} {2}': 'التالي: {0} — {1} {2}',
  'Next: {0} — {1}': 'التالي: {0} — {1}',
  'The chain is complete and a check below does not pass':
      'المسار كامل والفحص اللي تحت مش ناجح',
  'The chain is complete: zone, spectrum, period, shear':
      'المسار كامل من المنطقة للقص',
  'The place, table (8-2-b)': 'المكان',
  'a_g from the map, figure 8-1': '⁦a_g⁩ من الخريطة، شكل (8-1)',
  'The spectrum type': 'نوع الطيف',
  'The soil class, table (8-3)': 'فئة التربة، جدول (8-3)',
  'Within 40 km of the Mediterranean': 'داخل 40 كم من البحر المتوسط',
  'South of Safaga, within 40 km': 'جنوب سفاجا، داخل 40 كم',
  'Importance group, table (8-9)': 'مجموعة الأهمية، جدول (8-9)',
  'The use, table (8-7)': 'نوع المنشأ، جدول (8-7)',
  'Residential': 'سكني',
  'General': 'عام',
  'Long-term loads': 'أحمال طويلة المدى',
  'The system, table (8-8)': 'النظام الإنشائي، جدول (8-8)',
  'Ductility, 6-8-2-1': 'المطاولة، 6-8-2-1',
  'The construction type, table (8-4)': 'نوع الإنشاء، جدول (8-4)',
  'Steel, welded': 'صلب، وصلات ملحومة',
  'Steel, riveted or bolted': 'صلب، وصلات برشام أو قلاووظ',
  'Reinforced concrete': 'خرسانة مسلحة',
  'Prestressed concrete': 'خرسانة سابقة الإجهاد',
  'Reinforced masonry walls': 'حوائط من المباني المسلحة',
  'Every item of this grade is applied in this build.':
      'كل بنود المطاولة دي مطبقة في النسخة دي.',
  '{0} of {1} items are still open.': '{0} من {1} بند لسه مفتوح.',
  '{0} of these items are printed in the clause and not transcribed yet.':
      '{0} من البنود دي مطبوع في البند ومش متحوّل لسه.',
  'Adequate': 'كافية',
  '{0} N/mm² is not a grade the code prints: its steel rows are 240, 360, 400, 420 and 500, and the joint hoop row is printed at 420 and at 500 and nowhere between. Change the grade in the project\'s materials.': '{0} N/mm² مش درجة يطبعها الكود: صفوف الحديد فيه 240 و360 و400 و420 و500، وصف كانات الوصلة مطبوع عند 420 وعند 500 ومفيش صف بينهم. غير الدرجة من مواد المشروع.',
  'Set it above, 6-8-2-1: Ductility.':
      'تحدده من المدخلات فوق، بند 6-8-2-1: درجة المطاولة.',
  'Limited': 'محدودة',
  'Below the limited rules': 'أقل من المحدودة',
  'Foundations, footings and piles are not designed for this: no seismic case '
          'reaches them, so their design carries gravity alone. The detail is in '
          'the list below.':
      'الأساسات والقواعد والخوازيق مش واخدة زلزال: مفيش حالة زلزالية واصلة لهم، '
      'فتصميمهم على الجاذبية بس. التفصيل في القائمة اللي تحت.',
  'A flat slab inside the system': 'بلاطة مسطحة داخل النظام',
  'Regular in plan, 8-6-3-2': 'منتظم في المسقط الأفقي، 8-6-3-2',
  'Regular in elevation, 8-6-3-3': 'منتظم في المسقط الرأسي، 8-6-3-3',
  'Plan length, L, along the force': 'طول المسقط L في اتجاه القوة',
  'Plan width, B, the resisting lever': 'عرض المسقط B، ذراع المقاومة',
  'The code formula (B-1)': 'معادلة الكود \u2066⁦(B-1)⁩\u2069',
  'An analysis': 'تحليل',
  'The period from the analysis': 'الزمن الدوري من التحليل',
  'The participating mass ratio': 'نسبة الكتلة المشاركة',
  'Base isolated or damped': 'عزل قاعدي أو مخمدات',
  'Elements fixed so they cannot move': 'عناصر مثبتة ما تقدرش تتحرك',
  'Friction coefficient, mu': 'معامل الاحتكاك μ',
  'Required factor against overturning': 'معامل الأمان المطلوب ضد الإقلاب',
  'Required factor against sliding': 'معامل الأمان المطلوب ضد الانزلاق',
  'Required overturning factor': 'معامل الانقلاب المطلوب',
  'Required sliding factor': 'معامل الانزلاق المطلوب',
  'The storey drift, 8-8-3-2': 'الحركة النسبية للدور، 8-8-3-2',
  'Overturning, 8-8-2-4': 'الانقلاب، 8-8-2-4',
  'Sliding, 8-8-2-4': 'الانزلاق، 8-8-2-4',
  'The zone': 'المنطقة',
  'The floor of 8-4-2-1-4 applies: a_g is not below 0.15 g':
      'أرضية 8-4-2-1-4 شغالة: ⁦a_g⁩ مش أقل من 0.15 g',
  'The spectrum factors': 'معاملات الطيف',
  'class': 'فئة',
  'The period T₁': 'الزمن الدوري T₁',
  'From (B-1): C_t × H^0.75, H from the top of the foundation':
      'من \u2066⁦(B-1)⁩\u2069: C_t × H^0.75، وH من سطح الأساس',
  'From the analysis, under the 1.2 × (B-1) cap':
      'من التحليل، تحت سقف 1.2 × \u2066⁦(B-1)⁩\u2069',
  'The design spectrum S_d(T₁)': 'الطيف التصميمي S_d\u2066⁦(T₁)⁩\u2069',
  'Equation ({0}), and the 0.20 a_g γ_I floor governs it':
      'المعادلة ({0})، والأرضية 0.20 ⁦a_g⁩ γ⁦_I⁩ هي الحاكمة',
  'Equation ({0})': 'المعادلة ({0})',
  'λ, the effective mass factor': 'λ، معامل الكتلة الفعالة',
  'The seismic weight W': 'الوزن الزلزالي W',
  'The base shear F_b': 'القص القاعدي ⁦F_b⁩',
  'The storey forces': 'قوى الأدوار',
  'The stability coefficient θ': 'الاستقرار θ',
  'Storey': 'الدور',
  'The design base shear': 'القص القاعدي التصميمي',
  'R for the foundation': 'R للأساس',
  'A pile takes {0}': 'الخازوق بياخد {0}',
  'The other type at T₁': 'النوع التاني عند T₁',
  'A coastal site is run on both types and the worse one governs':
      'الموقع الساحلي بيتحسب بالنوعين والحاكم هو الأسوأ',
  'The accidental eccentricity': 'اللامركزية العارضة',
  'e_ai = 0.05 L · the top storey carries M_ti = {0} kN·m':
      'e_ai = 0.05 L · الدور الأخير عليه ⁦M_ti⁩ = {0} ⁦kN.m⁩',
  'The design drift d_r': 'الإزاحة التصميمية ⁦d_r⁩',
  'The elastic drift is not entered': 'الإزاحة المرنة مش مدخلة',
  '0.7 R d_e · the limit is {0} mm': '0.7 R ⁦d_e⁩ · والحد {0} مم',
  'θ ≤ 0.10: the second-order effects are neglected':
      'θ ≤ 0.10: التأثيرات من الدرجة التانية تهمل',
  '0.10 ≤ θ ≤ 0.20: the forces are multiplied by 1/(1-θ)':
      '0.10 ≤ θ ≤ 0.20: القوى مضروبة في 1/(1−θ)',
  '0.20 < θ ≤ 0.30: a P-Delta analysis is required':
      '0.20 < θ ≤ 0.30: تحليل \u2066⁦(P-Δ)⁩\u2069 مطلوب',
  'θ > 0.30: not permitted': '\u2066θ > 0.30\u2069: غير مسموح',
  'Base shear': 'القص القاعدي',
  // The seismic drawing.
  // Both headers already exist in this map: `Clear length` and `Moment`.
  'THE FORCE ON EACH STOREY': 'القوة على كل دور',
  'the force grows with the height, and the base carries their sum':
      'القوة بتزيد مع الارتفاع، والقاعدة بتشيل مجموعهم',
  'Spectrum': 'الطيف',
  'Period': 'الزمن',
  'Stability': 'الاستقرار',
  'THE ANSWER': 'الإجابة',
  'Level': 'الدور',
  'not chosen': 'مش متحدد',
  'not in the table': 'مش في الجدول',
  'zone': 'منطقة',
  'Pick a place': 'اختار المكان',
  'Change': 'تغيير',
  'Clear': 'مسح',
  'Table (8-2-b) p.119: the zone of each place':
      'جدول \u2066⁦(8-2-b)⁩\u2069 p.119: منطقة كل مكان',
  'Search a governorate or a city': 'دور على محافظة أو مدينة',
  'not entered': 'مش مدخل',
  'Regular': 'منتظم',
  'Irregular': 'غير منتظم',
  'Height of the storey': 'ارتفاع الدور',
  'Dead load of the storey': 'الحمل الدائم للدور',
  'Live load of the storey': 'الحمل الحي للدور',
  'Elastic drift from the analysis': 'الإزاحة المرنة من التحليل',
  'Another storey': 'دور تاني',
  'WHAT IS STILL MISSING': 'اللي لسه ناقص',
  'THE CHAIN, STEP BY STEP': 'المسار، خطوة بخطوة',
  'THE STOREYS': 'الأدوار',
  'THE CHECKS': 'الفحوص',
  'ASSUMPTIONS ON THE RECORD': 'افتراضات مسجلة',
  'THE SITE AND THE GROUND': 'الموقع والأرض',
  'THE BUILDING': 'المبنى',
  'THE STOREYS AND THE PLAN': 'الأدوار والمسقط',
  'THE PERIOD': 'الزمن الدوري',
  'THE CHECKS AND THE FACTORS': 'الفحوص والمعاملات',
  'WHAT THE PAGE DOES NOT DO': 'اللي الصفحة دي مش بتعمله',
  'EVERY TIME': 'كل مرة',
  'Seismic actions on the foundations': 'القوى الزلزالية على الأساسات',
  'No seismic force reaches a footing, a combined footing or a pile cap: the loads engine carries no seismic case, so those elements are designed on gravity alone. The combination exists in the engine and nothing feeds it.': 'مفيش قوة زلزالية بتوصل لقاعدة ولا قاعدة مشتركة ولا هامة خوازيق: محرك الأحمال مافيهوش حالة زلزالية، فالعناصر دي بتتصمم على الجاذبية بس. التركيبة موجودة في المحرك ومفيش حاجة بتغذيها.',
  'The vertical spectrum': 'الطيف الرأسي',
  'The vertical spectrum has its own table, T_C 0.15 s and a factor of 3.0 against the horizontal 0.25-0.6 and 2.5. It is not computed on this page.': 'الطيف الرأسي له جدوله الخاص: ⁦T_C⁩ = 0.15 ث ومعامل 3.0 مقابل من 0.25 إلى 0.6 و2.5 للأفقي. مش بيتحسب في الصفحة دي.',
  'The multimodal method': 'التحليل متعدد الأنماط',
  'An irregular building is refused above, and the method the chapter sends it to is not implemented, so it gets no base shear here.': 'المبنى غير المنتظم مرفوض فوق، والطريقة اللي الباب بيحوله لها مش منفذة، فمفيش قص قاعدي ليه هنا.',
  'The P-Delta analysis': 'تحليل \u2066⁦(P-Δ)⁩\u2069',
  'When 0.20 < theta <= 0.30 the chapter asks for a second-order analysis. The module has P_tot and V_tot per storey; the second-order displacement is what is missing.': 'لما \u20660.20 < θ ≤ 0.30\u2069 الباب بيطلب تحليل من الدرجة التانية. الموديول عنده P_tot وV_tot لكل دور، والناقص هو الإزاحة من الدرجة التانية.',
  'The elastic drift': 'الإزاحة المرنة',
  'The module runs no analysis: d_e per storey is the engineer\'s number from his own model, and without it there is no theta and no drift check.': 'الموديول مابيشغلش تحليل: الإزاحة المرنة ⁦d_e⁩ لكل دور رقم المهندس من موديله، ومن غيرها مفيش θ ولا فحص إزاحة.',
  'The map of figure 8-1': 'خريطة شكل (8-1)',
  'The contours are not digitised. A place table (8-2-b) does not name needs a_g typed from the map.': 'الكنتورات مش مرقمنة. المكان اللي جدول \u2066⁦(8-2-b)⁩\u2069 مابيسميهوش محتاج a_g مكتوبة من الخريطة.',
  'The element actions': 'قوى العناصر',
  'The column moments, the joint capacity and the two directions are in the engine and on no screen yet.': 'عزوم الأعمدة وسعة الوصلة والاتجاهين موجودين في المحرك ومفيش شاشة بتعرضهم لسه.',
  'Plan length L is not entered, so e_ai and the torsional moment of every storey are not computed.':
      'طول المسقط L مش مدخل، ف⁦e_ai⁩ وعزم اللي لكل دور مش محسوبين.',
  'Zone to the base shear': 'من المنطقة للقص القاعدي',

  'Equation (8-16): S_d λ W, with S_d in g and no second division by g':
      'المعادلة (8-16): S_d λ W، وS_d بg فمفيش قسمة تانية على g',
  'Equation (8-18): the distribution adds up to the base shear':
      'المعادلة (8-18): التوزيع بيجمع للقص القاعدي',
  'Table (8-7) p.134: D in full plus ψ_EI of L, storey by storey':
      'جدول (8-7) ⁦p.134⁩: D كامل زائد ψ⁦_EI⁩ من L، دور بدور',
  'ECP 201 · chapter 8': 'كود 201 · الباب 8',
  'Stopped here: {0} — {1} {2}': 'وقفت هنا: {0} — {1} {2}',
  'Stopped here: {0} — {1}': 'وقفت هنا: {0} — {1}',
  'WHAT THE CODE REFUSES': 'اللي الكود بيرفضه',
  'a_g': '‏a_g',
  'Table (8-2-b) p.119': 'جدول \u2066⁦(8-2-b)⁩\u2069 p.119',
  'Table (8-2-a) p.116': 'جدول \u2066⁦(8-2-a)⁩\u2069 p.116',
  'T_B {0} · T_D {1} · γ_I {2} · ν {3} · R {4}':
      'T_B {0} · T_D {1} · γ_I {2} · ν {3} · R {4}',
  'The storey drift': 'الحركة النسبية للدور',
  'Overturning': 'الانقلاب',
  'Sliding': 'الانزلاق',
  '{0}: the floor of clause 8-4-2-1-4, a_g is not below it':
      '{0}: أرضية البند 8-4-2-1-4، وa_g مش أقل منها',
  '{0} {1} · {2}{3}': '{0} {1} · {2}{3}',
  '{0} · the top storey carries {1}': '{0} · والدور الأخير عليه {1}',
  '{0} · the limit is {1}': '{0} · والحد {1}',
  'Equation {0}': 'المعادلة {0}',
  'Equation {0}: S_d λ W, with S_d in g and no second division by g':
      'المعادلة {0}: S_d λ W، وS_d بg فمفيش قسمة تانية على g',
  'Equation {0}: the distribution adds up to the base shear':
      'المعادلة {0}: التوزيع بيجمع للقص القاعدي',
  'Response factor': 'معامل الاستجابة',
  'Foundation factor': 'معامل الأساس',
  'θ ≤ 0.10, so no 1/(1-θ) applies: the design shear is F_b':
      'θ ≤ 0.10 فمفيش 1/(1−θ): القص التصميمي هو F_b',
  'Every seismic force multiplied by 1/(1-θ) = {0}':
      'كل قوة زلزالية مضروبة في 1/(1−θ) = {0}',
  'Type 1, the whole country': 'نوع 1 — البلد كله',
  'Type 2, the coast': 'نوع 2 — الساحل',
  'The numbers the project already holds': 'الأرقام اللي المشروع شايلها',
  'The storey heights, the plan and the loads are typed here, not read from the project. The model carries the floors and their heights, and the loads are areal, so a storey weight is not in it: reading a half-built model would put a number on the page that nobody chose.': 'ارتفاعات الأدوار والمسقط والأحمال بتتكتب هنا، مش بتتقرأ من المشروع. الموديل شايل عدد الأدوار وارتفاعاتها، والأحمال مساحية، فوزن الدور مش موجود فيه: القراءة من موديل نصه مبني بتحط رقم محدش اختاره.',
  // Table (7-1) is a list of Egyptian sites, and the picker draws it on a
  // sheet: a name that stays in English there is the one English line on an
  // Arabic screen, in a list of 22 of them.
  'Site, for the basic wind speed': 'الموقع، لسرعة الرياح الأساسية',
  'The site, from table (7-1)': 'الموقع، من جدول (7-1)',
  '{0} rows, each with the speed the table gives it':
      '{0} صفا، كل صف بسرعته من الجدول',
  'Search a site, or a speed': 'ابحث عن موقع أو سرعة',
  'No site in the table matches that.': 'لا يوجد موقع في الجدول يطابق ذلك.',
  'Marsa Matrouh': 'مرسى مطروح',
  'El Dabaa': 'الضبعة',
  'El Zafarana': 'الزعفرانة',
  'El Salloum': 'السلوم',
  'Ras Sedr': 'رأس سدر',
  'Ain Sokhna': 'العين السخنة',
  'Aswan': 'أسوان',
  'Assiut': 'أسيوط',
  'Hurghada': 'الغردقة',
  'Abu Sweir': 'أبو سوير',
  'Alexandria': 'الإسكندرية',
  'The coastal areas': 'المناطق الساحلية',
  'Cairo': 'القاهرة',
  'Dakhla': 'الداخلة',
  'Siwa': 'سيوة',
  'Luxor': 'الأقصر',
  'Minya': 'المنيا',
  'Fayoum': 'الفيوم',
  'Tanta': 'طنطا',
  'El Tahrir district': 'حي التحرير',
  'Damanhour': 'دمنهور',
  'Mansoura': 'المنصورة',
  'The ground topography, from table (7-2)': 'تضاريس الأرض، من جدول (7-2)',
  '{0} rows, each with the C_t it carries':
      '{0} صفا، كل صف بمعامل C_t الخاص به',
  'Search a row, by its name or its number': 'ابحث في الصفوف بالاسم أو بالرقم',
  'Nothing in the table matches that.': 'لا يوجد في الجدول ما يطابق ذلك.',
  'THE SITE': 'الموقع',
  'WHAT STOPS IT': 'الذي يوقفه',
  'Every number names the table it came from.':
      'كل رقم مذكور بجانبه الجدول الذي جاء منه.',
  'not yet': 'لسه',
  'Next: {0}. {1} inputs still to set.': 'التالي: {0}. وباقي {1} مدخل.',
  'Total force': 'القوة الكلية',
  'Nothing is missing.': 'لا يوجد ناقص.',

  'What is not set': 'اللي مش متحدد',
  'Not computed: {0} is not set': 'مش محسوب: {0} مش متحدد',
  'Not computed: {0} is not set, and {1} more':
      'مش محسوب: {0} مش متحدد، وفيه {1} كمان',
  'Not a code check: the 2025 print has no design clause for stairs':
      'مش فحص كود: طبعة 2025 ملهاش بند تصميم للسلالم',
  'Governing': 'الحاكم',
  'Bearing': 'التحمل',
  'Size': 'المقاس',
  'q max / q allowable': 'أقصى ضغط / الضغط المسموح',
  '{0} of the four ratios are over 1.00; each is named in the sections below.':
      '{0} من النسب الأربع فوق 1.00؛ وكل نسبة مذكورة في الأقسام تحت.',
  'All four ratios are within 1.00, and each is named in the sections below.':
      'النسب الأربع كلها داخل 1.00، وكل نسبة مذكورة في الأقسام تحت.',
  '{0} alternates between {1} mm and {2} mm; the design did not settle on one section.':
      '{0} بيتردد بين {1} مم و{2} مم؛ التصميم ما استقرش على قطاع واحد.',
  'Designed for {0} storeys: {1} m at the ground floor, {2} m typical, cover {3} mm.':
      'محسوب على {0} أدوار: {1} م في الأرضي، و{2} م النموذجي، والغطاء {3} مم.',
  'Designed for {0} storeys: {1} m at the ground floor, {2} m typical; the cover card has no column cover entered, so none is shown.': 'محسوب على {0} أدوار: {1} م في الأرضي، و{2} م النموذجي؛ كارت الغطاء لسه مش مدخل غطاء العمود، فمفيش غطاء معروض.',

  '{0} checks are over their limit; every one of them is named below.':
      '{0} فحوصات فوق حدها، وكل واحد منها مذكور تحت.',
  'Nothing is over its limit; {0} could not be computed and are named below.':
      'مفيش حاجة فوق حدها؛ {0} ما اتحسبوش وكل واحد منهم مذكور تحت.',
  'Every check is within its limit, and every one is named below.':
      'كل الفحوصات جوه حدودها، وكل واحد منها مذكور تحت.',
  'No cap is scheduled: the capacity is q_cup ~ sqrt(fcu / gamma_c) and the steel is As ~ 1/fy, so a cap without its grades has no bars to count. Enter them on the pile cap screen.': 'مش مدخلة: ⁨{0}⁩. مفيش هامة خوازيق بتتجدول: قدرة التحمل q_cup ~ جذر\u2066(fcu / gamma_c)\u2069 والحديد As ~ 1/fy، فهامة من غير رتبها مفيش حديد يتعد. تدخلهم من شاشة هامة الخوازيق.',
  'No combined footing is scheduled: its size comes from the soil report\'s bearing pressure and its steel from the two grades, and the project holds none of them for it yet.': 'مش مدخلة: ⁨{0}⁩. مفيش قاعدة مشتركة بتتجدول: مقاسها جاي من ضغط التحمل في تقرير الجسات وحديدها من الرتبتين، والمشروع لسه مش حامل ولا واحدة منهم.',
  'No combined footing is designed. The bearing pressure is the soil report\'s and the project holds it once, on the footings screen; the two grades are the project\'s. A footing sized on an assumed pressure is an assumption a man builds from, so nothing is drawn until they are entered.': 'مش مدخلة: ⁨{0}⁩.\nمفيش قاعدة مشتركة متصممة. ضغط التحمل بتاع تقرير الجسات والمشروع حامله مرة واحدة على شاشة القواعد؛ والرتبتين بتوع المشروع. قاعدة متقاسة على ضغط مفترض هي افتراض بيتبني عليه، فمفيش حاجة بتترسم لحد ما تدخلهم.',
  'q allowable: entered by you — the soil report\'s value belongs here. f_cu, f_y: the project\'s. gamma_f 1.4, gamma_c 1.5: the code\'s, not yours to set.': 'ضغط التحمل المسموح: بتدخله إنت، وقيمة تقرير الجسات مكانها هنا. ⁦fcu⁩ و ⁦fy⁩: بتوع المشروع. γf = 1.4 و γc = 1.5: بتوع الكود، مش من حقك تغيرها.',
  'No pile cap is designed: the capacity is q_cup ~ sqrt(fcu / gamma_c) and the steel is As ~ 1/fy, so both grades are part of the design. Enter them on the slab screen with f_y, and the checks fill in.': 'مش مدخلة: ⁨{0}⁩.\nمفيش هامة خوازيق متصممة: قدرة التحمل q_cup ~ جذر\u2066(fcu / gamma_c)\u2069 والحديد As ~ 1/fy، فالرتبتين جزء من التصميم. تدخلهم من شاشة البلاطة مع fy، والفحوص تتملي.',
  // The tools section. Every label on it, because it is the one page whose
  // whole content is words: a card whose subtitle stayed English in an Arabic
  // app would be the page half-translated in the place that is easiest to read.
  'Everything that helps work a number out, and is not the design of a member: the analysis, the loads that feed it, the checks and the charts.': 'كل اللي بيساعد في الحساب، ومش تصميم عنصر: التحليل، والأحمال اللي بتغذيه، والفحوصات، والرسومات.',
  'Analysis, loads, checks, charts': 'تحليل وأحمال وفحوصات ورسومات',
  'Structural analysis': 'التحليل الإنشائي',
  'The frame, solved and drawn, before anything is designed on it.':
      'الإطار محلول ومرسوم، قبل ما يتصمم عليه أي عنصر.',
  'Influence lines': 'خطوط التأثير',
  'Influence': 'خطوط التأثير',
  'Wind': 'الرياح',
  'Search': 'بحث',
  'wind': 'رياح',
  'Load chain': 'سلسلة الحمل',
  'Aggregate': 'الركام',
  'Levels': 'المناسيب',
  'Geotech': 'الجيوتقني',
  // The tools page's own lines and its entries' subtitles.
  'Everything that helps work a number out, and is not the design of a member.':
      'كل اللي بيساعد في الحساب، ومش تصميم عنصر.',
  'N, Q, M at a section, and the unit-load line':
      'قوة محورية وقص وعزم عند مقطع، وخط حمل الوحدة',
  'Slab to beam to column to soil': 'من البلاطة للكمرة للعمود للتربة',
  'Size, type, clear spacing': 'المقاس والنوع والتباعد الصافي',
  // The tools section's source references: labels in the reader's language,
  // citations left as they are printed.
  'stiffness solution': 'حل بالمصفوفات',
  'unit-load theorem': 'نظرية حمل الوحدة',
  "the project's loads": 'أحمال المشروع',
  'the boreholes': 'الجسات',
  'One load moving over a span, and the line it draws.':
      'حمل الوحدة بيتحرك على العضو، والخط بيرسم تغير القيمة مع موضعه.',
  'Two tools: the analysis and the influence lines. Every other screen in the app keeps the way in it already had from the home page.': 'أداتان: التحليل الإنشائي وخطوط التأثير. وأي شاشة تانية في التطبيق ليها طريقها اللي كان من الرئيسية.',
  'COMPUTED': 'محسوب',
  'An input is missing, so nothing under it was computed':
      'فيه مدخل ناقص، فمفيش حاجة تحته اتحسبت',
  'Every number names the table it came from':
      'كل رقم مكتوب جنبه الجدول اللي جاي منه',
  'WIND': 'الرياح',
  'Design method': 'طريقة التصميم',
  'An ordinary building, 7-3': 'مبنى عادي، 7-3',
  'New conversation': 'محادثة جديدة',
  ', with {0}': '، مع {0}',
  'Compute': 'احسب',
  'The answer is not computed yet': 'الإجابة لسه مش محسوبة',
  'Update': 'تحديث',
  'No': 'لأ',
  '{0} checks on this project · {1} bar rows · {2} clauses':
      '{0} فحص على المشروع ده · {1} صف حديد · {2} بند',
  'Ask about a check, a bar row or a clause. Answers come from what the app computed and from the clauses it cites; a question it cannot answer says so.':
      'اسأل عن فحص أو سطر في الرسم أو بند. الإجابة من اللي التطبيق حسبه ومن البنود اللي بيستشهد بيها؛ والسؤال اللي التطبيق مالوش فيه إجابة بيقول كده.',
  'An unusual or vibrating structure': 'منشأ غير عادي أو معرض للاهتزاز',
  'Exposure': 'التعرض',
  'Building height': 'ارتفاع المبنى',
  'Plan dimension, long face': 'بعد المسقط، الوش الطويل',
  'Plan dimension, short face': 'بعد المسقط، الوش القصير',
  'Wind direction': 'اتجاه الرياح',
  'Roof shape': 'شكل السقف',
  'Roof slope': 'ميل السقف',
  'Which several-bay case': 'أنهي حالة من حالات البواكي المتعددة',
  'Where most of the openings are': 'مكان معظم الفتحات',
  'C_s, the structure coefficient': '⁦C_s⁩، معامل المنشأ',
  'The height the internal k is read at': 'الارتفاع اللي يتقرأ عنده k الداخلي',
  'Structure material, for C_s': 'مادة المنشأ، ل ⁦C_s⁩',
  'Separated storeys': 'أدوار منفصلة',
  'A lattice tower': 'برج شبكي',
  'Which case': 'أنهي حالة',
  'None, the ordinary building only': 'لا حاجة، المبنى العادي بس',
  'A fence or a billboard': 'سور أو لوحة إعلانات',
  'A chimney or a minaret': 'مدخنة أو مأذنة',
  'A vaulted roof': 'سقف قبوي',
  'A dome': 'قبة',
  'A canopy': 'مظلة',
  'A lattice frame': 'إطار شبكي',
  'Fence length, d': 'طول السور، d',
  'Fence height, h': 'ارتفاع السور، h',
  'Standing on the ground or lifted': 'قايم على الأرض ولا مرفوع',
  'Standing on the ground': 'قايم على الأرض',
  'Lifted on columns': 'مرفوع على أعمدة',
  'The section': 'المقطع',
  'Diameter, d': 'القطر، d',
  'Height, h': 'الارتفاع، h',
  'Depth of the projections, d-prime': 'عمق البروزات، d′',
  'Working, closed, or a minaret': 'شغالة، مقفولة، ولا مأذنة',
  'Angle round the perimeter, phi': 'الزاوية حول المحيط، ⁦phi⁩',
  'Rise': 'الارتفاع',
  'Above a building, or on the ground': 'فوق مبنى ولا على الأرض',
  'Above a building': 'فوق مبنى',
  'Which part of the dome': 'أنهي جزء من القبة',
  'The upper half and the lower side quarters':
      'النص العلوي والأرباع الجانبية السفلية',
  'The lower front': 'الوش السفلي الأمامي',
  'The lower back': 'الوش السفلي الخلفي',
  'Slope of the surface': 'ميل السطح',
  'Depth, d': 'العمق، d',
  'The shape': 'الشكل',
  'Solidity ratio, e': 'نسبة الامتلاء، e',
  'Area of the members': 'مساحة الأعضاء',
  'Area the tower encloses': 'المساحة اللي البرج بيحيطها',
  'Flat members': 'أعضاء مسطحة',
  'Circular members': 'أعضاء دائرية',
  'no alpha, no beta': 'مفيش ألفا ولا بيتا',
  'Table': 'جدول',
  'Centre to centre': 'من المحور للمحور',
  'not set': 'مش محدد',
  'alpha': 'ألفا',
  'beta': 'بيتا',
  'M short': 'M القصير',
  'M long': 'M الطويل',
  'THE RIB': 'العصب',
  'Steel in the rib': 'حديد العصب',
  'the minimum governs, not the moment': 'الحد الأدنى هو الحاكم، مش العزم',
  'the moment governs': 'العزم هو الحاكم',
  'none': 'مفيش',
  'Moment on one rib': 'العزم على عصب واحد',
  'the moment per metre over the rib spacing':
      'العزم لكل متر على مسافة الأعصاب',
  'THE TOPPING': 'الطبقة العلوية',
  'Steel in the topping': 'حديد الطبقة العلوية',
  'the minimum governs': 'الحد الأدنى هو الحاكم',
  'Distribution mesh': 'شبكة التوزيع',
  '3 phi 6 per metre, the clause floor':
      '3 φ 6 لكل متر، الحد الأدنى اللي في البند',
  'TRANSVERSE RIBS': 'الأعصاب العرضية',
  'Count': 'العدد',
  'at mid-span': 'في منتصف البحر',
  'Bottom steel': 'الحديد السفلي',
  'never less than the main rib': 'مش أقل من العصب الرئيسي',
  'Top steel': 'الحديد العلوي',
  'half the bottom, not less': 'نص السفلي، ومش أقل',
  'LIMITS NOT MET': 'الحدود مش مستوفاة',
  'No fire period is set, so the fire cover is not checked against جدول 2-28':
      'مفيش مدة حريق متسجلة، فالغطاء مش بيتفحص على جدول 2-28',
  // The ribbed screen's own limits: the figures the app chose, beside the
  // ones that are his to change. The second reads parallel to
  // 'YOURS TO SET' above, which is the same promise on another card.
  'LIMITS THE APP SETS': 'حدود التطبيق',
  'YOURS TO CHANGE': 'عليك تغييرها',
  'THE PANEL': 'البلاطة',
  'THE FLOOR': 'نوع البلاطة',
  'Solid': 'مصمتة',
  'Which floor this building has. The loads are weighed by it: a solid slab weighs its thickness, and a hollow-block floor weighs the topping, the ribs and the blocks between them, which is lighter for the same depth. Every beam, column and footing reads that weight.': 'البلاطة اللي في المبنى ده نوعها إيه. الأحمال بتتوزن بيها: البلاطة المصمتة وزنها سمكها، والبلاطة الهوردي وزنها الشطفة والعصبيات والبلوك اللي بينهم، وده أخف لنفس السمك. وكل كمرة وعمود وقاعدة بيقرا الوزن ده.',
  'SUPPORT': 'الارتكاز',
  'COMPRESSION FLANGE': 'شفة الضغط',
  'TAP THE PLOT TO PLACE A COLUMN': 'دوس على الأرض عشان تحط عمود',
  'ADD A COLUMN BY HAND': 'ضيف عمود بإيدك',
  'Not placed: {0}.': 'مش متحط: ⁨{0}⁩.',
  '{0} taken off, {1} added by hand.': '⁨{0}⁩ اتشال، و⁨{1}⁩ اتضاف بإيدك.',
  'COMBINED FOOTING PAIRS': 'أزواج القواعد المشتركة',
  '{0} + {1} · {2} m apart': '⁨{0}⁩ + ⁨{1}⁩ · بينهم ⁨{2}⁩ م',
  'Send these pairs to the footings module': 'ابعت الأزواج دي لموديول القواعد',
  'Corners, x,y; x,y; ... in metres, in order round the plot':
      'الأركان، x,y; x,y; ... بالمتر، بالترتيب حوالين الأرض',
  'on the plan': 'على المسقط',
  '{0} · {1}': '⁨{0}⁩ · ⁨{1}⁩',
  'Take this column off': 'شيل العمود ده',
  'Its area goes to the columns around it.':
      'مساحته بتروح للأعمدة اللي حواليه.',
  'Take this grid into the model as its own columns':
      'خد الشبكة دي للموديل كأعمدة لوحدها',
  'No grid yet: the inputs above are not complete.':
      'مفيش شبكة لسه: المدخلات اللي فوق مش كاملة.',
  'base': 'القاعدة',
  'THICKNESS: THREE CONDITIONS': 'السمك: تلات شروط',
  'governing panel': 'البلاطة الحاكمة',
  'cl 4-3-1-3 · table (4-10), L/t at fy = 420':
      'بند 4-3-1-3 · جدول (4-10)، ⁦L/t⁩ عند ⁦fy⁩ = 420',
  'not applicable': 'مش منطبق',
  'a panel is outside the table: the deflection is calculated':
      'بلاطة بره الجدول: الترخيم محسوب',
  'within cl 4-3-1-3 (L/t): this thickness carries it':
      'جوه البند 4-3-1-3 \u2066(L/t)\u2069: السمك ده شايلها',
  'cl 6-2-1-3-2 · a/divisor': 'بند 6-2-1-3-2 · ⁦a/⁩المقسوم عليه',
  'cl 4-3-1-3-2 · Eq 4-82': 'بند 4-3-1-3-2 · معادلة 4-82',
  'at or over 6 m the equation is out of its licence':
      'عند 6 م أو أكتر المعادلة بره نطاق ترخيصها',
  'spans under 6 m': 'بحور أقل من 6 م',
  'ORIENTATIONS TRIED': 'الاتجاهات اللي اتجربت',
  'THE FOOTING': 'القاعدة',
  'the design follows these': 'التصميم ماشي على دي',
  'COLUMNS AND LOAD': 'الأعمدة والحمل',
  'P1 kN': 'P1 kN',
  'P2 kN': 'P2 kN',
  'spacing mm': 'المسافة مم',
  'c1 b mm': '⁦c1⁩ b مم',
  'c1 h mm': '⁦c1⁩ h مم',
  'c2 b mm': '⁦c2⁩ b مم',
  'c2 h mm': '⁦c2⁩ h مم',
  'SOIL AND MATERIALS': 'التربة والمواد',
  'q allowable kN/m²': 'q المسموح kN/m²',
  'Haunch mm': 'الهامة مم',
  'fcu N/mm²': 'fcu نيوتن/مم²',
  'fy N/mm²': 'fy نيوتن/مم²',
  'FOOTING': 'القاعدة',
  'width mm': 'العرض مم',
  'thickness mm': 'السمك مم',
  'cover mm': 'الغطاء مم',
  'bottom bar mm': 'السيخ السفلي مم',
  'top bar mm': 'السيخ العلوي مم',
  'STRAP BEAM': 'كمرة الربط',
  'depth mm': 'العمق مم',
  'no project open: the wall was not written':
      'مفيش مشروع مفتوح: الحيطة مش متسجلة',
  'written as {0}, {1} m long': 'اتسجلت ⁨{0}⁩، طولها ⁨{1}⁩ م',
  'written as {0} walls, the outline as drawn':
      'اتسجلوا ⁨{0}⁩ حوائط، والحد الخارجي زي ما اترسم',
  'no project open: the member was not written':
      'مفيش مشروع مفتوح: العضو مش متسجل',
  'members drawn: {0}, every end on a column':
      'الأعضاء المرسومة: ⁨{0}⁩، وكل نهاية على عمود',
  'no project open: the column was not written':
      'مفيش مشروع مفتوح: العمود مش متسجل',
  'placed as {0} at ({1}, {2})': 'اتحط ⁨{0}⁩ عند (⁨{1}⁩, ⁨{2}⁩)',
  '{0} removed': '⁨{0}⁩ اتشال',
  'closed outline: {0} sides, {1} m2':
      'الحد الخارجي مقفول: ⁨{0}⁩ ضلع، ⁨{1}⁩ م²',
  'write the outline': 'سجل الحد الخارجي',
  'the point is at ({0}, {1}) m: place a column here?':
      'النقطة عند (⁨{0}⁩, ⁨{1}⁩) م: أحط عمود هنا؟',
  'column': 'عمود',
  'the line is {0} m: what is it?': 'الخط طوله ⁨{0}⁩ م: ده إيه؟',
  'beam': 'كمرة',
  'undo': 'تراجع',
  'finish outline': 'اقفل الحد الخارجي',
  'remove {0}': 'شيل ⁨{0}⁩',
  'redo': 'كرر',
  '{0} walls in this project, drawn above':
      '⁨{0}⁩ حيطة في المشروع ده، مرسومين فوق',
  'columns from the grid: {0}': 'أعمدة من الشبكة: ⁨{0}⁩',
  'columns: {0} from the grid, {1} placed on the plan':
      'الأعمدة: ⁨{0}⁩ من الشبكة، و⁨{1}⁩ متحطين على المسقط',
  'Design guide: every step, with its clause and page':
      'دليل التصميم: كل خطوة بندها وصفحتها',
  'Design guides': 'أدلة التصميم',
  '{0} steps': '{0} خطوة',
  'Footing guide': 'دليل القاعدة',
  'Re-design every footing on the chain\'s load':
      'أعد تصميم كل قاعدة على حمل السلسلة',
  'The soil': 'التربة',
  'FROM THE REPORT': 'من التقرير',
  'Allowable bearing kN/m2': 'قدرة التحمل المسموحة ⁦kN/m2⁩',
  'q all': 'q المسموح',
  'not entered: no footing is designed': 'مش مكتوب: مفيش قاعدة متصممة',
  'The cover rule': 'قاعدة الغطاء',
  'YOURS TO SET': 'عليك انت',
  'The haunch': 'الهامة',
  'Table 4-11, p 4-68': 'جدول 4-11، ص 4-68',
  'suggested {0} mm': 'مقترح ⁨{0}⁩ مم',
  'Pu kN': 'Pu kN',
  'Mx kNm': 'Mx kN.m',
  'My kNm': 'My kN.m',
  'column b mm': 'العمود b مم',
  'column h mm': 'العمود h مم',
  'Re-designed on the chain\'s load': 'اتصممت من جديد على حمل السلسلة',
  'Mx and My are the frame\'s joint moments at the column base, from the column design. Type over one and it becomes yours.': '⁦Mx⁩ و⁦My⁩ هما عزوم الوصلة بتاعة الإطار عند قاعدة العمود، جاية من تصميم الأعمدة. لو كتبت فوق أي واحد فيهم يبقى رقمك إنت.',
  'Pile cap guide': 'دليل القاعدة على الخوازيق',
  'THE FOUNDATION': 'الأساس',
  'The footings in this project stand on these piles':
      'قواعد المشروع ده قايمة على الخوازيق دي',
  'THE CAP': 'الهامة',
  'length B mm': 'الطول B مم',
  'width L mm': 'العرض L مم',
  'thickness t mm': 'السمك t مم',
  'CONCRETE AND STEEL': 'الخرسانة والحديد',
  'centre x mm': 'المركز x مم',
  'centre y mm': 'المركز y مم',
  'LOAD': 'الحمل',
  'Ps kN': 'Ps kN',
  'Msx kNm': 'Msx kN.m',
  'Msy kNm': 'Msy kN.m',
  'PILES': 'الخوازيق',
  'pile φ mm': 'قطر الخازوق φ مم',
  'capacity kN': 'القدرة ⁦kN⁩',
  'count': 'العدد',
  'COLUMN POSITION': 'موضع العمود',
  'building code': 'كود البناء',
  'code': 'الكود',
  'practice': 'العرف',
  '{0} risers, span {1} mm, t {2} mm (needs {3})':
      '⁨{0}⁩ قايمة، البحر ⁨{1}⁩ مم، t ⁨{2}⁩ مم (محتاج ⁨{3}⁩)',
  'As {0} mm2/m, spacing {1} mm, reaction {2} kN/m':
      'As ⁨{0}⁩ مم2/م، المسافة ⁨{1}⁩ مم، رد الفعل ⁨{2}⁩ kN/م',
  'How the flight is held': 'القلبة متثبتة إزاي',
  'Stair type': 'نوع السلم',
  'Waist': 'صدر السلم',
  'Saw-tooth': 'مسنن',
  'What does the landing sit on?': 'البسطة قايمة على إيه؟',
  'Wall': 'حيطة',
  'Slab alone': 'بلاطة لوحدها',
  'The bay you marked in the plan': 'الباكية اللي علمتها على المسقط',
  'USE IT': 'استخدمه',
  'no design load: a load is missing on the Loads screen':
      'مفيش حمل تصميم: فيه حمل ناقص في شاشة الأحمال',
  'No sheet: the project has not set {0}.': 'مفيش جدول: المشروع مش كاتب ⁨{0}⁩.',
  'the app\'s demo values: no project is open':
      'قيم التطبيق التجريبية: مفيش مشروع مفتوح',
  'the project\'s slab inputs': 'مدخلات البلاطة في المشروع',
  // The names `WallInputsOfProject.missing` hands to `trf`, so a wall refusal
  // reads as a sentence in Arabic instead of a list of field names. The Latin
  // symbol stays beside the Arabic: an engineer knows `fcd` from the code, and
  // a translation that hides it moves the information instead of carrying it.
  'the wall inputs are not complete': 'مدخلات الحوائط مش كاملة',
  'fcd': 'مقاومة التصميم للخرسانة ⁦(fcd)⁩',
  'dc': 'قطر سيخ العمود ⁦(dc)⁩',
  'dcs': 'قطر كانة العمود ⁦(dcs)⁩',
  'ka': 'المعامل ⁦k_a (ka)⁩',
  'cbd': 'المعامل ⁦cb_d (cbd)⁩',
  'cover': 'الغطاء',
  'bottom steel': 'الحديد السفلي',
  'cover \u2265 MAX(durability, fire), the durability cell is not established yet':
      'الغطاء أكبر من أو يساوي أكبر قيمة بين التعرض والحريق، وخانة التعرض لسه مش متحددة',
  'cover \u2265 MAX(durability, fire)':
      'الغطاء أكبر من أو يساوي أكبر قيمة بين التعرض والحريق',
  'bar': 'السيخ',
  'not designed: the project has not set {0}':
      'مش متصممة: المشروع مش كاتب ⁨{0}⁩',
  'not designed: the Loads screen has no {0}':
      'مش متصممة: شاشة الأحمال مفهاش ⁨{0}⁩',
  'yes, all five conditions pass': 'أيوه، الخمس شروط كلها مستوفاة',
  'no, see the five below': 'لأ، بص على الخمسة اللي تحت',
  'V to q to the pressure': 'من سرعة الرياح إلى ضغطها',
  'Boreholes, piles': 'الجسات والخوازيق',
  'Building': 'المبنى',
  'Elevation, floors, loads': 'المناسيب والأدوار والأحمال',
  'Two columns, one base': 'عمودين وقاعدة واحدة',
  'Hollow block': 'بلوك مفرغ',
  'Panelled': 'الكمرات المتقاطعة',
  'Panelled guide': 'دليل الكمرات المتقاطعة',
  'Hollow block guide': 'دليل البلوك المفرغ',
  'Waffle guide': 'دليل الوافل',
  'Wall guide': 'دليل الحوائط',
  'Stair guide': 'دليل السلالم',
  'AutoCAD': 'أوتوكاد',
  'Crossing beams, both ways': 'كمرات متقاطعة في الاتجاهين',
  'Calculation tools': 'أدوات الحساب',
  'Every screen that works a number out, in the catalogue\'s order.':
      'كل شاشة بتطلع رقم، بترتيب الكتالوج.',
  'Ribbed slab, 6-2-2': 'بلاطة أعصاب، 6-2-2',
  'Panelled beams': 'كمرات متقاطعة',
  'Grid, 6-2-4': 'شبكة، 6-2-4',
  'THE SHARES': 'الأنصبة',
  'PERIMETER BEAMS B3/B4': 'كمرات المحيط ⁦B3/B4⁩',
  'HANGERS': 'المعلقات',
  'THE COEFFICIENTS': 'المعاملات',
  'THE BEAM': 'الكمرة',
  'THE PERIMETER BEAM': 'كمرة المحيط',
  'Span ratio g': 'نسبة البحر g',
  'alpha, short direction': 'ألفا، الاتجاه القصير',
  'beta, long direction': 'بيتا، الاتجاه الطويل',
  'B1, short direction': '⁦B1⁩، الاتجاه القصير',
  'B2, long direction': '⁦B2⁩، الاتجاه الطويل',
  'Line load': 'حمل الكمرة',
  'Moment wL²/8': 'العزم wL²/8',
  'after the sin theta reduction': 'بعد معامل ⁦sin⁩θ',
  'Flange b': 'عرض الشفة b',
  'Effective depth d': 'العمق الفعال d',
  'Steel As': 'الحديد ⁦As⁩',
  'At a crossing, from B1': 'عند التقاطع، من ⁦B1⁩',
  'M at the edge, wL²/11': 'العزم عند الطرف wL²/11',
  'M inside, wL²/9': 'العزم في الداخل wL²/9',
  'B3, spanning the short way': '⁦B3⁩، في الاتجاه القصير',
  'B4, spanning the long way': '⁦B4⁩، في الاتجاه الطويل',
  'Short span m': 'البحر القصير م',
  'Long span m': 'البحر الطويل م',
  'B1 spacing m': 'تباعد ⁦B1⁩ م',
  'B2 spacing m': 'تباعد ⁦B2⁩ م',
  'Width mm': 'العرض مم',
  'Depth mm': 'العمق مم',
  'Slab mm': 'البلاطة مم',
  'Cover mm': 'الغطاء مم',
  'Area factor m': 'معامل المساحة م',
  'B4 area factor m': 'معامل مساحة ⁦B4⁩ م',
  'B4 extra kN/m': 'زيادة على ⁦B4⁩ ⁦kN/m⁩',
  'B3 span m': 'بحر ⁦B3⁩ م',
  'B4 span m': 'بحر ⁦B4⁩ م',
  'Shaker table': 'جدول شاكر',
  'Grashoff': 'جراشوف',
  'designed for': 'مصمم على',
  'Not designed: a field is empty.': 'مش مصمم: فيه خانة فاضية.',
  'The crossing beam has no steel yet.': 'كمرة التقاطع لسه من غير حديد.',
  'share × spacing × W_av': 'النسبة × التباعد × ⁦W_av⁩',
  'multiplies W_av for the beams spanning the short way':
      'بيضرب ⁦W_av⁩ لكمرات الاتجاه القصير',
  'multiplies W_av for the beams spanning the long way':
      'بيضرب ⁦W_av⁩ لكمرات الاتجاه الطويل',
  'the least of 16 ts + b, the spacing, and b + L/5':
      'الأقل من 16 ⁦ts⁩ + b والتباعد و b + ⁦L/5⁩',
  'to the level of As, so the centre of the layers':
      'لمستوى ⁦As⁩، يعني مركز الطبقات',
  'the table: alpha and beta multiply W_av, they do not add to one':
      'الجدول: ألفا وبيتا بيضربوا ⁦W_av⁩ ومجموعهم مش 1',
  'Grashoff, the option: alpha + beta = 1': 'جراشوف (خيار): ألفا + بيتا = 1',
  'outside the 1.0 to 1.5 the clause asks for':
      'بره 1.0 ل1.5 اللي البند بيطلبها',
  'ECP 203/2025': 'ECP 203/2025',
  'per footing, {0} × {1} × {2} m, punching {3}':
      'لكل قاعدة، ⁨{0}⁩ × ⁨{1}⁩ × ⁨{2}⁩ م، الثقب ⁨{3}⁩',
  'per footing': 'لكل قاعدة',
  'per cap': 'لكل قاعدة خوازيق',
  'per wall': 'لكل حيطة',
  '{0} identical, {1}': '⁨{0}⁩ متطابقة، ⁨{1}⁩',
  'per panel, {0} × {1} m': 'لكل بلاطة، ⁨{0}⁩ × ⁨{1}⁩ م',
  'per wall, {0} mm thick, {1} m long, {2} m high':
      'لكل حيطة، سمك ⁨{0}⁩ مم، طول ⁨{1}⁩ م، ارتفاع ⁨{2}⁩ م',
  'per stair, {0} m floor to floor': 'لكل سلم، ⁨{0}⁩ م من دور لدور',
  'the project holds no grid yet': 'المشروع لسه مفيهوش شبكة',
  'Tie beam': 'كمرة ربط',
  'members not measured': 'عناصر مش محسوبة',
  'the design produced no run: no two footings face each other closely enough for a tie between them': 'التصميم مطلعش أي وصلة: مفيش قاعدتين متقابلتين قريب كفاية لكمرة ربط بينهم',
  'no tie-beam design has run for this project': 'مفيش تصميم كمرات ربط اتعمل للمشروع ده',
  'WHAT MOVES THE CONCRETE': 'اللي بيحرك الخرسانة',
  'this lever has nothing to move on this building': 'الرافعة دي مالهاش حاجة تتحرك على المبنى ده',
  'Column section': 'مقطع العمود',
  'the slab area the bill already measures, {0} m2, at 10 mm': 'مساحة البلاطة اللي الفاتورة قايستها، ⁨{0}⁩ م²، على 10 مم',
  'the bill has no beam volume to scale: no beam line is sized': 'الفاتورة مفيهاش حجم كمرات يتقاس عليه: مفيش خط كمرة متسعر',
  'the beam volume the bill measures, {0} m3, over the {1} mm the beam has below the slab': 'حجم الكمرات اللي الفاتورة قايسته، ⁨{0}⁩ م³، على ⁨{1}⁩ مم اللي الكمرة شايلاها تحت البلاطة',
  'no column group has been designed, so no section moves': 'مفيش مجموعة أعمدة متصممة، فمفيش مقطع بيتحرك',
  'each of the {0} designed column groups at 50 mm more on both sides, over its own height': 'كل مجموعة من ال⁨{0}⁩ مجموعة أعمدة متصممة بزيادة 50 مم من الناحيتين، على ارتفاعها',
  'the stair schedule ({0} rows) on the bay the plan marks, one run per floor, {1} runs. The floor landing bottom steel is the floor slab, counted in the slabs; the mid landing is counted both ways and the nosing bar is one per step': 'جدول مقاسات السلم ⁨{0}⁩ صفوف على الخلية المعلمة، شحطة لكل دور، ⁨{1}⁩ شحطات. حديد بسطة الدور السفلي هو بلاطة الدور، محسوب في بند البلاطات؛ وبسطة الشحطة محسوبة في الاتجاهين، وسيخ أنف الدرجة واحد لكل درجة',
  'the landing side of the concave kink: L_d into the flight, Eq 4-66 (4-50), detailing practice': 'ناحية البسطة عند الكسر المقعر: ⁦L_d⁩ جوه الشحطة، معادلة 4-66 (4-50)، ممارسة تفصيل',
  'the stair is not designed: the schedule says why on its rows': 'السلم مش متصمم: الجدول بيقول السبب على صفوفه',
  'the schedule cut no bar for the stair': 'الجدول مقصش أي سيخ للسلم',
  'the stair schedule ({0} rows) on the bay the plan marks, one run per floor, {1} runs': 'جدول مقاسات السلم ⁨{0}⁩ صفوف على الخلية المعلمة، شحطة لكل دور، ⁨{1}⁩ شحطات',
  'the sheet does not count stair steel in its total: its five steel items carry no stair line': 'الشيت مش بيحسب حديد السلم في إجماليه: بنود الحديد الخمسة فيه مفيهاش بند سلم',
  'tap the bay the stair stands in': 'دوس على الخلية اللي السلم واقف فيها',
  'needs a project: open one and the stair is drawn':
      'محتاج مشروع: افتح واحد والسلم بيترسم',
  'needs the concrete grade f_cu: enter it on Inputs':
      'محتاج رتبة الخرسانة ⁦f_cu⁩: اكتبها في المدخلات',
  'Enter the concrete grade': 'اكتب رتبة الخرسانة',
  'The support at the landing': 'السند عند منسوب البسطة',
  'what carries the landing': 'اللي شايل بسطة الشحطة',
  'Formwork, stair': 'الشدات، السلم',
  'the reference details carry a beam there, and a stair carried by nothing is not designed': 'المرجع بيحط كمرة عند البسطة، والسلم اللي مش شايله حاجة مبيتصممش',
  'a beam': 'كمرة',
  'a wall': 'حيطة',
  'the landing alone': 'البسطة لوحدها',
  'the support at the landing level, a beam or a wall': 'السند عند منسوب البسطة، كمرة أو حيطة',
  'The stair this bay allows': 'السلم اللي الخلية دي بتسمح بيه',
  // The way out of the stair's refusal: the field it names lives on the cover
  // card, and the page that refuses is not the page that holds it.
  'Open the cover card': 'افتح كارت الغطا',
  'no stair bay is marked': 'مفيش خلية سلم معلمة',
  'Mid landing': 'بسطة الشحطة',
  'One run': 'الشحطة الواحدة',
  'Runs': 'الشحطات',
  'stair': 'سلم',
  'no stair bay is marked on the plan: the stair is his, and with no bay marked there is nothing to measure':
      'مفيش خلية سلم معلمة على المسقط: السلم بتاعك، ومن غير خلية معلمة مفيش حاجة تتقاس',
  'the stair from the marked bay ({0} × {1} mm): {2} risers of {3} mm on a {4} mm going at {5}°, a {6} mm landing and {7} mm width, one run per floor, {8} runs. The {9} mm waist is the module input, not a design':
      'السلم من الخلية المعلمة ⁨{0}⁩ × ⁨{1}⁩ مم: ⁨{2}⁩ قائمة ب ⁨{3}⁩ مم على درجة ⁨{4}⁩ مم بميل ⁨{5}⁩°، بسطة ⁨{6}⁩ مم وعرض ⁨{7}⁩ مم، شحطة لكل دور، ⁨{8}⁩ شحطات. الوش ⁨{9}⁩ مم مدخل الوحدة، مش تصميم',
  'footings with no column in the model, so they are not drawn':
      'قواعد ملهاش عمود في الموديل، فمش مرسومة',
  'two footings claim column': 'قاعدتين على نفس العمود',
  'Roof off': 'السقف مقفول',
  'Roof on': 'السقف مفتوح',
  'Wall open': 'الحيطة مفتوحة',
  'Wall closed': 'الحيطة مقفولة',
  'nothing selected - tap any part to see it':
      'مفيش حاجة مختارة، دوس على أي جزء تشوفه',
  'kN': 'kN',
  'kN/m': 'kN/م',
  'thickness x density, from the model': 'السمك × الكثافة، من الموديل',
  'the four Loads inputs, added': 'مدخلات الأحمال الأربعة، مجموعها',
  'weight x height, from the Loads screen': 'الوزن × الارتفاع، من شاشة الأحمال',
  'the code\'s factor': 'معامل الكود',
  'wu kN/m': 'wu kN/م',
  'PILE IN UPLIFT': 'خازوق تحت رفع',
  'Every pile is in compression; the least loaded is {0} kN.':
      'كل الخوازيق تحت ضغط؛ وأقلها تحميلا ⁨{0}⁩ kN.',
  'b_o {0} mm, {1} piles deducted; demand against capacity.':
      'b_o ⁨{0}⁩ مم، بعد خصم ⁨{1}⁩ خازوق؛ الطلب مقابل القدرة.',
  'b_o π(φ + d) = {0} mm; demand against capacity.':
      'b_o π\u2066(φ + d)\u2069 = ⁨{0}⁩ مم؛ الطلب مقابل القدرة.',
  'As {0} mm², against Mu,max of Table 4-1.':
      'As ⁨{0}⁩ مم²، مقابل Mu,max من جدول 4-1.',
  'As {0} mm² in the other direction.': 'As ⁨{0}⁩ مم² في الاتجاه التاني.',
  'BEARING': 'التحمل',
  't': 't',
  'L': 'L',
  'H': 'H',
  'Pu': 'Pu',
  'M2': 'M2',
  'M1': 'M1',
  'k': 'k',
  'Fixed': 'مثبت',
  'Pin': 'مفصل',
  'Roller': 'رولر',
  'Free': 'حر',
  'Pinned': 'مفصلي',
  'Continuous': 'مستمر',
  'Bay widening under the thrust': 'اتساع الباكية تحت الدفع',
  'Q_ujh': 'Q_ujh',
  'Q_ujmax': 'Q_ujmax',
  'Column guide': 'دليل العمود',
  'one column': 'عمود واحد',
  '{0} columns': '⁨{0}⁩ عمود',
  'DXF shop drawing for this group': 'رسمة تنفيذية ⁦DXF⁩ للمجموعة دي',
  'How this was computed': 'اتحسب إزاي',
  'NOT DONE': 'مش منفذ',
  'THE APP NOW': 'التطبيق دلوقتي',
  '{0} STEPS': '⁨{0}⁩ خطوة',
  'LESS': 'أقل',
  'THE REST': 'الباقي',
  'the row checks': 'فحوص السطر',
  'the curve reads': 'المنحنى بيقول',
  'the axial alone': 'المحوري لوحده',
  'the moment': 'العزم',
  'kN/m²': 'kN/m²',
  'Wall weight': 'وزن الحيطة',
  'the design needs {0} mm and the limit you set is {1} mm: the design stops here':
      'التصميم محتاج {0} مم والسقف اللي انت حددته {1} مم: التصميم بيقف هنا',
  'the exposure section (the cover is read from Table 4-13 through it, and the app does not choose one)':
      'فئة التعرض (الغطا بيتقرا من جدول ⁦4-13⁩ عن طريقها، والتطبيق مابيختارش واحدة)',
  'the section you entered is not a number: it was not used, and the row is built at {0} mm instead. Enter the section you want, or clear it': 'المقاس اللي كتبته مش رقم: ماتستعملش، والصف اتبنى على {0} مم بدله. اكتب المقاس اللي انت عايزه، أو امسح الخانة',
  'the section you entered is {0} mm and the limit you set is {1} mm: it is used as typed, every check is made on it, and it is above the architectural maximum':
      'المقطع اللي كتبته {0} مم والسقف اللي انت حددته {1} مم: بيتاخد زي ما هو، وكل الفحوص بتتعمل عليه، وهو فوق الحد المعماري',
  'Section above the limit': 'مقطع فوق الحد',
  'not entered: the wall is weighed at the sheet\'s C43 numbers, {0} kN/m2 over {1} m, until you enter it':
      'مش مدخل: الحيطة بتتحسب بأرقام الشيت ⁦C43⁩، {0} kN/m² على ارتفاع {1} م، لحد ما تدخلها',
  'Wall height': 'ارتفاع الحيطة',
  'Clear height of the wall': 'الارتفاع الصافي للحيطة',
  'The drawing is saved, but the share sheet did not open':
      'الرسمة اتحفظت، بس شيت المشاركة مفتحش',
  'The drawing could not be made': 'الرسمة مقدرتش تتعمل',
  'DXF shop drawing for this page': 'رسمة تنفيذية ⁦DXF⁩ للصفحة دي',
  'Combined footings': 'قواعد مشتركة',
  'a load': 'حمل',
  'Beam guide': 'دليل الكمرة',
  'ECP 203/2025 · every step, its clause and its page':
      'ECP 203/2025 · كل خطوة بندها وصفحتها',
  '{0} mm': '⁨{0}⁩ مم',
  'the beam\'s own width, read from the frame':
      'عرض الكمرة نفسه، مقروء من الإطار',
  'panel {0} is not designed: the Loads screen has no {1}':
      'البلاطة ⁨{0}⁩ مش متصممة: شاشة الأحمال مفهاش ⁨{1}⁩',
  'no fire period set': 'زمن مقاومة الحريق مش مكتوب',
  'from the project': 'من المشروع',
  'Not computed: the project has not set {0}.':
      'مش محسوب: المشروع مش كاتب ⁨{0}⁩.',
  'Not computed: the project has not set:': 'مش محسوب: المشروع مش كاتب:',
  'The project holds nothing of this kind yet.':
      'المشروع لسه مفيهوش حاجة من النوع ده.',
  'These are his building\'s own numbers, filled in below: the bays he measured, the floors and the storey height. They are a starting point, not a claim about your building. Change any of them. The design load is not typed here: it is the Loads screen\'s own result, so a new project has none until its loads are entered.': 'دي أرقام مبناه هو، مكتوبة تحت: البواكي اللي قاسها، والأدوار، وارتفاع الدور. دي نقطة بداية، مش كلام عن مبناك انت. غير أي رقم منها. حمل التصميم مش مكتوب هنا: هو ناتج شاشة الأحمال نفسها، فالمشروع الجديد ملهوش حمل لحد ما تتكتب أحماله.',
  'the list could not be read: {0}': 'القايمة مقدرتش تتقرأ: ⁨{0}⁩',
  'Open a project': 'افتح مشروع',
  'The file could not be written.': 'الملف مقدرش يتكتب.',
  'Assumed for the weight: the net allowable pressure is computed on this, not on the designed thickness': 'مفترض لحساب الوزن: الضغط الصافي المسموح بيتحسب على السماكة دي، مش على السماكة المصممة',
  'The sheet\'s assumptions': 'افتراضات الشيت',
  'FROM HIS WORKBOOK': 'من شيت المكتب',
  'Working space': 'مسافة العمل',
  'drives the excavation and the backfill': 'بيحدد الحفر والردم',
  'Blinding thickness': 'سمك النظافة',
  'mm': 'مم',
  'drives the plain concrete quantity': 'بيحدد كمية الخرسانة العادية',
  'Assumed thickness for soil pressure': 'السماكة المفترضة لضغط التربة',
  'Cover and bar diameter': 'الغطاء وقطر السيخ',
  'a LAP splice at each casting joint, two laps a bar: 1.3 L_d from 4-2-5-4-1 item c on printed 4-58, computed at this group\'s own φ{0}. L_d at φ{0}, fcu 30 and fy 400 is {1} mm, so the splice is {2} mm and the two laps are {3} mm of bar. The sheet carries one 1040 mm for every diameter, which is this same rule at φ16 only': 'وصلة تراكب عند كل فاصل صب، تراكبين للسيخ: 1.3 L_d من ⁦4-2-5-4-1⁩ بند ج ص ⁦4-58⁩، محسوبة على φ{0} بتاع المجموعة دي. L_d عند φ{0} وfcu 30 وfy 400 = {1} مم، فالوصلة {2} مم والتراكبين {3} مم سيخ. الشيت بيحمل 1040 مم لكل قطر، وهي نفس القاعدة عند φ16 بس',
  'Not entered: {0}.\nNo pile cap is designed: the capacity is q_cup ~ sqrt(fcu / gamma_c) and the steel is As ~ 1/fy, so both grades are part of the design. Enter them on the slab screen with f_y, and the checks fill in.': 'مش مدخلة: {0}.\nمفيش هامة متصممة: المقاومة q_cup ~ sqrt\u2066(fcu / gamma_c)\u2069 والحديد As ~ 1/fy، فالرتبتين جزء من التصميم. دخلهم في شاشة البلاطة مع fy، والفحوصات تتملي.',

  // The plan drawing sheet
  'Plan': 'المسقط',
  // The column sketch, drawn before the design runs.
  'from the inputs': 'من المدخلات',
  'the grid has no spans yet': 'الشبكة لسه مفيهاش بايات',
  'the grid': 'الشبكة',
  'from the design': 'من التصميم',
  'Footing plan': 'مسقط القاعدة',
  'the size': 'المقاس',
  'the bars and the cover come with the design':
      'الحديد والغطاء بعد التصميم',
  'Back': 'رجوع',
  'Undo': 'تراجع',
  'Redo': 'إعادة',
  'SELECT': 'تحديد',
  'WALL': 'حيطة',
  'BEAM': 'كمرة',
  'Copy': 'نسخ',
  'Move 0.25 m down': 'تحريك 0.25 م لتحت',
  'Move 0.25 m up': 'تحريك 0.25 م لفوق',
  'Move 0.25 m left': 'تحريك 0.25 م للشمال',
  'Move 0.25 m right': 'تحريك 0.25 م لليمين',
  'Rotate 90°': 'لف 90°',
  'Tap a wall, a beam, a column or a hole to pick it.':
      'المس حيطة أو كمرة أو عمود أو فتحة تختارها.',
  'Two taps draw a beam: a member the grid cannot place.':
      'ضغطتين بيرسموا كمرة: عضو الشبكة مش قادرة تحطه.',
  'Two taps draw a hole in the floor.': 'ضغطتين بيرسموا فتحة في البلاطة.',
  'Tap for what this screen does not do yet.':
      'اضغط تشوف اللي الشاشة دي لسه مش بتعمله.',
  'that layer is locked': 'الطبقة دي مقفولة',
  'a column or a hole stays on its own layer':
      'العمود والفتحة بيفضلوا على طبقتهم',
  'a hole that size is a slip of the finger': 'فتحة بالمقاس ده غلطة صباع',
  'moved to {0}': 'اتنقلت على {0}',
  'ALL DIMENSIONS IN mm · every wall, beam and hole is written to the project as it is drawn. ': 'كل الأبعاد بالمليمتر · كل حيطة وكمرة وفتحة بتتكتب في المشروع وهي بتترسم. ',
  'NOT IN THIS BUILD: slabs · stairs · chained and angular dimensions · properties · DXF and PDF out of this drawing': 'مش في البيلد ده: بلاطات · سلالم · أبعاد متسلسلة وزوايا · خصائص · ⁦DXF⁩ و ⁦PDF⁩ من الرسمة دي',
  'W': 'ح',
  'B': 'ك',
  'C': 'ع',
  'O': 'ف',
  'V': 'ف',
  'BEAM above slab': 'كمرة فوق البلاطة',
  'OPENING': 'فتحة',
  'ERASE': 'مسح',
  'GRID': 'شبكة',
  'END': 'طرف',
  'MID': 'منتصف',
  'PERP': 'عمودي',
  'ORTHO': 'قائم',
  '6-2-1-3 item 4': '6-2-1-3 بند 4',
  '6-2-1-3 item 7': '6-2-1-3 بند 7',
  '6-2-1-3 item 5, placed at the top face': '6-2-1-3 بند 5، عند الوش العلوي',
  '6-2-1-1-1 to 6-2-1-3': '6-2-1-1-1 إلى 6-2-1-3',
  '6-2-1-1-1 to 6-2-1-3, on the cantilever moment':
      '6-2-1-1-1 إلى 6-2-1-3، على عزم الكابولي',
  'one-way slab design on the landing span, 6-2-1-1-1 to 6-2-1-3':
      'تصميم بلاطة اتجاه واحد على بحر البسطة، 6-2-1-1-1 إلى 6-2-1-3',
  'Eq 4-66 (4-50); the bend factor 0.75 is table 4-7':
      'معادلة 4-66 (4-50)؛ معامل الانحناء 0.75 من جدول 4-7',
  'a fifth of the main steel and four bars a metre, 6-2-1-3 item 7':
      'خمس الحديد الأساسي وأربع أسياخ في المتر، 6-2-1-3 بند 7',
  'minimum steel, 6-2-1-3 item 6: the section needs it even where the moment does not':
      'الحد الأدنى للحديد، 6-2-1-3 بند 6: القطاع محتاجه حتى لو العزم مش محتاجه',
  'practice — no clause: a bar at the nosing to hold the arris':
      'عارف — مفيش بند: سيخ عند النائمة يمسك الحرف',
  'engineering judgement: the landing edge is a support, so the moment there is negative':
      'تقدير هندسي: طرف البسطة ركيزة، فالعزم هناك سالب',
  'reference p.27, S2 Cantilever: practice, not a code clause':
      'مرجع ص.27، ⁦S2⁩ كابولي: عارف، مش بند كود',
  'the beam design, ECP 203 ch.4':
      'تصميم الكمرة، الكود المصري 203 باب 4',
  'the geometry of a saw-tooth soffit': 'هندسة سقف مسنن',
  '2 phi 10 per step, reference p.187 (practice)':
      'سيخان 10 لكل درجة، مرجع ص.187 (عارف)',
  '5 phi 8 per metre, reference p.184 (practice); the greater of it and 0.0015 b t, 6-2-1-2-3': '5 أسياخ 8 في المتر، مرجع ص.184 (عارف)؛ الأكبر منه ومن 0.0015 b t، 6-2-1-2-3',
  '0.0015 b t, 6-2-1-2-3; 5 phi 8/m is the reference\'s practice':
      '0.0015 ⁦b⁩ ⁦t⁩، 6-2-1-2-3؛ و5 أسياخ 8/م هي عارف المرجع',
  'no drop is entered: the first flight starts at floor level. If it starts below, enter the depth and this row checks the vertical anchorage into it.': 'مفيش هبوط مدخل: أول قلبة بتبدأ عند منسوب الأرضية. لو بتبدأ تحته، ادخل العمق والسطر ده يفحص التماسك الرأسي جواه.',
  'As/3 at the top face: engineering judgement for partial restraint, not a clause; L/4 each side, practice': '⁦As/3⁩ عند الوش العلوي: تقدير هندسي لتقييد جزئي، مش بند؛ ⁦L/4⁩ على كل جانب، عارف',
  'As/3 at the top over the flight edge: engineering judgement for partial restraint, not a clause':
      'As/3 عند الوش العلوي على طرف القلبة: تقدير هندسي لتقييد جزئي، مش بند',
  'flight by flight: {0}': 'قلبة ورا قلبة: {0}',
  'Riser': 'القائمة',
  'Going': 'النائمة',
  'Risers': 'القوائم',
  'Slope': 'الميل',
  'Half landing': 'بسطة نصف الدور',
  'Clear height over the flight': 'الارتفاع الصافي فوق القلبة',
  'Stair width': 'عرض السلم',
  'Clear height': 'الارتفاع الصافي',
  'FROM THE SPACE': 'من الفراغ',
  'WHAT IT IS': 'إيه هو',
  'WITH SOURCES': 'بمصادره',
  'THE LIMITS IT WAS JUDGED BY': 'الحدود الحاكمة',
  'ONE-WAY SLAB': 'بلاطة اتجاه واحد',
  'ONE COMPUTED STAIR': 'سلم واحد محسوب',
  'IN BAND': 'داخل المدى',
  'from the storey height, under the code maximum':
      'من ارتفاع الدور، تحت الحد الأقصى في الكود',
  'from the riser through 2R + T': 'من القائمة على ⁦2R⁩ + T',
  'practice, band 600 to 640': 'العارف، بين 600 و640',
  'from the riser and the going': 'من القائمة والنائمة',
  'four goings, art. 104': 'أربع نائمات، المادة ١٠٤',
  'the storey less what hangs over it': 'الدور ناقص اللي بيتدلدل عليه',
  'Riser, maximum': 'القائمة، الأقصى',
  'Going, minimum': 'النائمة، الأدنى',
  'Going, maximum': 'النائمة، الأقصى',
  'Risers in a row': 'قوائم متتالية',
  'Landing, in goings': 'البسطة، بالنائمات',
  'Width, up to four units': 'العرض، لحد أربع وحدات',
  'Width, over four units': 'العرض، فوق أربع وحدات',
  'Comfort 2R + T, low': 'الراحة ⁦2R⁩ + T، الأدنى',
  'Comfort 2R + T, high': 'الراحة ⁦2R⁩ + T، الأعلى',
  'Egyptian Building Code 119/2008, art. 104': 'المادة ١٠٤ من اللائحة التنفيذية لقانون البناء الموحد ١١٩/٢٠٠٨ - منشورة في نسختين متطابقتين، مش من الوقائع المصرية',
  // The caveat a row read out of 119/2008 carries, and the sentence that says
  // which of the row's two numbers came from where: the citation is the
  // reference the limit was read from, and the value set against it is this
  // app's own sum. The English side is the key; a screen in Arabic reads the
  // Arabic, because a sentence that explains what a number is not cannot be
  // printed in a language the engineer does not read.
  ' (secondary copy: the 119/2008 text held here came from two web sources, not the official gazette)':
      ' (نسخة ثانوية: نص 119/2008 اللي عندنا جاي من مصدرين على النت، مش من الجريدة الرسمية)',
  '{0}{1}. Not the approved basis: ECP 203-2025 has no stair clause. The value set against it is this app\'s arithmetic, not a number read from a clause.':
      '{0}{1}. مش الأساس المعتمد: الكود المصري 203-2025 مافيهوش بند للسلم. والقيمة اللي بتتقارن بيه دي حساب التطبيق، مش رقم مقروء من بند.',
  'Practice (2R + T), no code clause': 'العارف \u2066(2R + T)\u2069، مفيش بند',
  'Practice (2R + 1), no code clause': 'العارف \u2066(2R + 1)\u2069، مفيش بند',
  'Practice, upper bound on a going': 'العارف، حد أعلى للنائمة',
  'Design moment M cos theta': 'عزم التصميم M ⁦cos⁩ θ',
  'Load the heaviest flight puts on the beam':
      'الحمل اللي أثقل قلبة بتحطه على الكمرة',
  'Landing beam, designed': 'كمرة البسطة، متصممة',
  'Steel per step': 'حديد الدرجة',
  'Bars per step': 'أسياخ الدرجة',
  'Self weight, the reference way': 'الوزن الذاتي بطريقة المرجع',
  'The stair against the storey': 'السلم مقابل الدور',
  'half the factored load over the flight span, per metre of beam':
      'نص الحمل التصميمي على بحر القلبة، لكل متر كمرة',
  '24 kN/m3 on the inclined waist plus half a rise':
      '24 ⁦kN/m3⁩ على السقف المائل زائد نص القائمة',
  'self weight plus the finishes': 'الوزن الذاتي زائد التشطيبات',
  'per step, not the S1 count across the width':
      'لكل درجة، مش عدد ⁦S1⁩ على العرض',
  'accepted stair practice (ref. p.17); not a code clause':
      'عارف مقبول في السلالم (مرجع ص.17)؛ مش بند كود',
  't less the cover less half the bar': 'السمك ناقص الغطاء ناقص نص السيخ',
  'rectangular stress block, fcd = fcu/1.5':
      'كتلة إجهاد مستطيلة، ⁦fcd⁩ = ⁦fcu/1.5⁩',
  '6-2-1-3 item 1': '6-2-1-3 بند 1',
  'Cover, from the cover module': 'الغطاء، من موديول الغطاء',
  't_av = t + 70: an approximation for a 140 mm going, not used here (it under-reads at 175)':
      't_av = ⁦t⁩ + 70: تقريب لنائمة 140 مم، مش مستخدم هنا (بيقل عند 175)',
  'OWN DESIGN': 'تصميم داخلي',
  'one-way strip {0} m2': 'شريط اتجاه واحد {0} ⁦m2⁩',
  '45 deg triangle {0} m2': 'مثلث 45° {0} ⁦m2⁩',
  '45 deg trapezoid {0} m2': 'شبه منحرف 45° {0} ⁦m2⁩',
  ' of {0} m2 net, {1} m2 opening': ' من {0} ⁦m2⁩ صافي، {1} ⁦m2⁩ فتحة',
  'The column\'s own weight': 'وزن العمود نفسه',
  'its section x its whole length, counted once':
      'مقطعه × طوله الكامل، محسوب مرة واحدة',
  'the beam ends arriving here, their shares added':
      'أطراف الكمرات اللي بتوصل هنا، بحصصها مجموعة',
  'ITS OWN VALUE': 'قيمتها هي',
  'MATCHES THE CHAIN': 'مطابقة للسلسلة',
  'NO LOAD AT ALL': 'مفيش حمل خالص',
  'NOT CHECKED': 'مش متفحص',
  'in equals out': 'الداخل يساوي الخارج',
  'every beam and column in the middle: what arrives also leaves, and each edge is counted once': 'كل كمرة وكل عمود في النص: اللي بيدخل بيخرج برضه، وكل وصلة بتتحسب مرة واحدة',
  'every element that takes a load hands it on, and each edge has a next one':
      'كل عنصر بياخد حمل بيسلمه، وكل وصلة ليها اللي بعدها',
  'nothing carries it: the load reaches no soil from here':
      'مفيش حاجة بتكمله: الحمل مش بيوصل تربة من هنا',
  'nothing arrives, nothing leaves': 'مفيش داخل ومفيش خارج',
  'nothing: this is where the load starts': 'ولا حاجة: هنا الحمل بيبدأ',
  'no cut': 'مفيش قطع',
  'no design load': 'مفيش حمل تصميمي',
  'the Loads screen has a box empty, so there is no design load':
      'في شاشة الأحمال خانة فاضية، فمفيش حمل تصميمي',
  'the soil takes the floors plus the columns\' own weight; the slabs are the floors alone, so the gap is the columns': 'التربة بتاخد الأدوار زايد وزن الأعمدة نفسها؛ والبلاطات هي الأدوار لوحدها، فالفرق هو الأعمدة',
  'every column, section x its own length x 25 kN/m3, counted once at the base':
      'كل عمود، مقطعه × طوله × 25 ⁦kN/m3⁩، محسوب مرة واحدة عند القاعدة',
  'thickness {0}': 'سمك {0}',
  'Columns\' own weight, {0} columns': 'وزن الأعمدة نفسها، {0} عمود',
  'every footing, {0} floors': 'كل قاعدة، {0} أدوار',
  'slabs over {0} floors + columns\' weight, less what the soil and the columns with no footing take': 'البلاطات على {0} دور + وزن الأعمدة، ناقص اللي التربة والأعمدة اللي من غير قاعدة بياخدوه',
  'the chain gives {0} kN; the footings screen shows no load for this column, so the two cannot be compared': 'السلسلة بتدي {0} ⁦kN⁩؛ وشاشة القواعد مش بتعرض حمل للعمود ده، فالاتنين مش ينفع يتقارنوا',
  'the chain gives {0} kN; the footings screen\'s own figure differs by {1} kN':
      'السلسلة بتدي {0} ⁦kN⁩؛ ورقم شاشة القواعد بيفرق ب {1} ⁦kN⁩',
  '{0} via {1}': '{0} عبر {1}',
  '{0} dead + {1} live': '{0} ميت + {1} حي',
  'not computed: {0}': 'مش محسوب: {0}',
  'Add a hole': 'ضيف فتحة',
  'STOPS HERE': 'بيوقف هنا',
  'NOT IN THE SOIL': 'مش في التربة',
  'NONE': 'مفيش',
  'MIDPOINT': 'منتصف',
  'PERPENDICULAR': 'عمودي',
  'ON WALL': 'على الحيطة',
  'FREE': 'حر',
  'DONE': 'تم',
  'Fit': 'ملء الشاشة',
  'Zoom in': 'تكبير',
  'Zoom out': 'تصغير',
  'DRAWING SHEET · METRES': 'لوحة الرسم · بالمتر',
  'Two taps draw a wall.': 'ضغطتين بيرسموا حيطة.',
  'One tap places a column.': 'ضغطة واحدة تحط عمود.',
  'Tap a wall or a column to pick it.': 'اضغط حيطة أو عمود لتحديده.',
  'Tap what should go.': 'اضغط اللي عايز تشيله.',
  'Next point, or DONE to end the wall.':
      'النقطة اللي بعدها، أو «تم» لإنهاء الحيطة.',
  'Tap once for the start of a wall and once for its end. A column is one tap. The grid, the wall ends and the right angle catch the point for you.': 'اضغط مرة لبداية الحيطة ومرة لنهايتها. والعمود ضغطة واحدة. والشبكة وأطراف الحيطان والزاوية القائمة بيمسكوا النقطة بدالك.',
  'DRAW THE PLAN': 'ارسم المسقط',

  // The plan editor's own words: the tools, the layers, the panel and the
  // refusals a sheet with no project open prints.
  'HOLE': 'فتحة',
  'SLABS': 'بلاطات',
  'OPENINGS': 'فتحات',
  'DIMENSIONS': 'أبعاد',
  'DRAWING SHEET': 'لوح الرسم',
  'FLOOR': 'الدور',
  'MEMBERS': 'الأعضاء',
  'LENGTH': 'الطول',
  'x, defaulted to midspan': 'س، على منتصف البحر',
  'v max, downward': 'أقصى ترخيم، لأسفل',
  'ENDPOINT': 'نقطة النهاية',
  'Make a project': 'اعمل مشروع',
  'Pick a member': 'اختر عنصر',
  'Nothing on the sheet yet': 'مفيش حاجة على الشيت لسه',
  'Try again': 'حاول تاني',
  'Reading the projects folder…': 'بيتقرا مجلد المشاريع…',
  'We could not read the projects folder.': 'مقدرناش نقرا مجلد المشاريع.',
  'closed outline': 'محيط مقفول',
  'Floor {0}': 'الدور {0}',
  'The storeys': 'الأدوار',
  'PER STOREY': 'لكل دور',
  'geometric share, {0} kN at the areal load':
      'توزيع هندسي، {0} ⁦kN⁩ عند الحمل التصميمي',
  'INCOMPLETE': 'ناقص',
  'BALANCED': 'متوازن',
  'NO FOOTING': 'مفيش قاعدة',
  '{0} routes, each counted once': '{0} مسارات، كل واحدة محسوبة مرة واحدة',
  'area x {0} kN/m2': 'المساحة × {0} ⁦kN/⁩م²',
  'every storey that stands on it, plus the column itself':
      'كل دور بيقف عليه، زائد العمود نفسه',
  'AN INPUT': 'مدخل ناقص',
  'Area': 'المساحة',
  'Area of holes in the floors': 'مساحة الفتحات في البلاطات',
  'Area of slab it stands under': 'مساحة البلاطة اللي واقف عليها',
  'Areal design load': 'الحمل التصميمي للمتر',
  'Arrives here': 'بيوصل هنا',
  'Beams and columns': 'كمرات وأعمدة',
  'CARRIES FROM / HANDS TO': 'شايل من / بيسلم ل',
  'Carries from': 'شايل من',
  'Columns reaching no soil': 'أعمدة مش واصلة للتربة',
  'Columns with no footing': 'أعمدة من غير قاعدة',
  'Columns with no footing under them': 'أعمدة مفيهاش قاعدة تحتها',
  'Difference, in less out': 'الفرق: الداخل ناقص الخارج',
  'EDGES': 'الوصلات',
  'EVERY CUT': 'كل قطع',
  'EVERY EDGE': 'كل وصلة',
  'EVERY NUMBER SOURCED': 'كل رقم بمصدره',
  'Element': 'عنصر',
  'Elements that do not balance': 'عناصر مش متوازنة',
  'Finishes, partitions, plaster': 'تشطيبات، قواطيع، محارة',
  'Hands on': 'بيسلم ل',
  'Hands to': 'بيسلم ل',
  'Holes in the floors': 'فتحات في البلاطات',
  'Into the slabs, one floor': 'داخل البلاطات، دور واحد',
  'Into the soil, all floors': 'داخل التربة، كل الأدوار',
  'LEAK': 'تسريب',
  'Load at the base': 'الحمل عند القاعدة',
  'Load, one floor': 'الحمل، دور واحد',
  'NAMED': 'مسمى',
  'One element, both ways': 'عنصر واحد، الاتجاهين',
  'Out of the columns, one floor': 'خارج من الأعمدة، دور واحد',
  'Panels': 'البانلات',
  'ROUTES': 'المسارات',
  'SOURCES': 'المصادر',
  'STOPS': 'بيوقف',
  'Slab against soil': 'البلاطة مقابل التربة',
  'Slab area the chain carries': 'مساحة البلاطة اللي السلسلة شايلاها',
  'THE DIFFERENCE': 'الفرق',
  'The footings screen holds': 'شاشة القواعد شايلة',
  'The tree, level by level': 'الشجرة، مرحلة بمرحلة',
  'The whole chain': 'السلسلة كلها',
  'Through which beam': 'عن طريق أنهي كمرة',
  'Totals': 'الإجماليات',
  'Tree': 'الشجرة',
  'What a column carries': 'العمود شايل إيه',
  'Where a panel goes': 'البلاطة بتروح فين',
  'Where the load stops': 'الحمل بيوقف فين',
  'Which beams take it': 'أنهي كمرات بتاخده',
  'an input, not computed here': 'مدخل، مش محسوب هنا',
  'area x areal load': 'المساحة × الحمل التصميمي',
  'every panel, once': 'كل بلاطة مرة واحدة',
  'named below, not dropped': 'مسمى تحت، مش مسقوط',
  'no footing in the footings screen': 'مفيش قاعدة في شاشة القواعد',
  'nothing carries it on: no footing under this column':
      'مفيش حاجة شايلاه: مفيش قاعدة تحت العمود ده',
  'split between the beams around it': 'مقسمة على الكمرات اللي حواليها',
  'taken out of the panels, not carried': 'متشالة من البلاطات، مش متشالة بحمل',
  'the only line that leaves the last stage short':
      'السطر الوحيد اللي بيخلي المرحلة الأخيرة ناقصة',
  'the sum of the edges, not a copy of the line above':
      'مجموع الوصلات، مش نسخة من السطر اللي فوقه',
  'you drew it: the Beams screen designs it':
      'إنت رسمتها: شاشة الكمرات هي اللي بتصممها',
  'The drawing, as it stands: the floor is the shape your walls close, and every column, beam and hole on this sheet is in it': 'الرسمة زي ما هي: الأرضية هي الشكل اللي حيطانك بتقفله، وكل عمود وكمرة وفتحة على الشيت دي جواها',
  'The drawing, as it stands: every wall, column, beam and hole on this sheet':
      'الرسمة زي ما هي: كل حيطة وعمود وكمرة وفتحة على الشيت دي',
  'SLAB · the project\'s grid outline': 'البلاطة · محيط شبكة المشروع',
  'The bays are the project\'s: these columns are not a grid, so the drawing sets the walls and not the bays': 'البحور بتاعة المشروع: الأعمدة دي مش شبكة، فالرسمة هي اللي بتحدد الحيطان مش البحور',
  'ALL DIMENSIONS IN mm · tap for what this screen does not do yet':
      'كل الأبعاد بالمليمتر · اضغط تشوف اللي الشاشة دي لسه مش بتعمله',
  'ALL DIMENSIONS IN mm · NOT IN THIS BUILD: slabs · stairs · chained dimensions · properties · DXF and PDF out of this drawing': 'كل الأبعاد بالمليمتر · مش في البيلد ده: بلاطات · سلالم · أبعاد متسلسلة · خصائص · ⁦DXF⁩ و ⁦PDF⁩ من الرسمة دي',

  'BEAM above slab · you drew it: the Beams screen designs it':
      'كمرة فوق البلاطة · إنت رسمتها: شاشة الكمرات هي اللي بتصممها',
  'ALL DIMENSIONS IN mm · NOT IN THIS BUILD: slabs · stairs · chained dimensions · properties · PDF out of this drawing': 'كل الأبعاد بالمليمتر · مش في البيلد ده: بلاطات · سلالم · أبعاد متسلسلة · خصائص · ⁦PDF⁩ من الرسمة دي',
  'the frame holds one beam width, and the members you drew are {0} mm and {1} mm':
      'الإطار شايل عرض كمرة واحد، واللي رسمته {0} مم و{1} مم',
  'the frame now builds {0} mm beams, from the one you drew':
      'الإطار بقى بيبني كمرات {0} مم، من اللي رسمته',
  'saved: the drawing is now in the project {0}':
      'اتحفظ: الرسمة بقت في المشروع {0}',
  '{0} mm square': 'مربع {0} مم',
  'PICK': 'متعدد',
  'PICK {0}': 'متعدد {0}',
  'no project open: the wall is not saved yet':
      'مفيش مشروع مفتوح: الحيطة مش محفوظة',
  'no project open: the column is not saved yet':
      'مفيش مشروع مفتوح: العمود مش محفوظ',
  'no project open: the member is not saved yet':
      'مفيش مشروع مفتوح: العنصر مش محفوظ',
  "THE BUILDING'S WALLS · project and sheet": 'حوائط المبنى · المشروع والشيت',
  'walls': 'حيطة',
  'columns': 'عمود',
  'column reactions': 'ردود الأعمدة',
  'Beam: tap a span': 'كمرة: اضغط على البحر',
  'MASONRY': 'المباني',
  'named, not deducted': 'مسمى، ومش متخصوم',
  'Column: tap a crossing': 'عمود: اضغط على تقاطع',
  'no member of this building is measured yet, so the total is over nothing':
      'مفيش عضو في المبني ده محسوب لسه، فالمجموع فوق لا حاجة',
  'no member of this building is weighed yet, so the total is over nothing':
      'مفيش عضو في المبني ده متوزن لسه، فالمجموع فوق لا حاجة',
  'Mortar': 'المونة',
  'the net area at {0} bricks per cubic metre of the brick the project states':
      'صافي المساحة على \u2066{0}\u2069 طوبة في المتر المكعب من الطوب اللي '
          'المشروع محدده',
  'the sum of the {0} walls, openings taken out':
      'مجموع الـ\u2066{0}\u2069 حيطة، والفتحات مشالة منها',
  'Wall {0}': 'حائط {0}',
  'Masonry, net area': 'المباني، صافي المساحة',
  'its own drawn length and its own openings':
      'طوله وارتفاعه المرسومين، وفتحاته اللي فيه',
  'the perimeter and a percentage of openings':
      'المحيط ونسبة مئوية للفتحات',
  'the volume the bricks leave in the wall': 'الحجم اللي الطوب بيسيبه في الحيطة',
  'An opening that is not in its wall': 'فتحة مش في حيطتها',
  'column reactions need a column design, and the project holds no grades':
      'ردود الأعمدة محتاجة تصميم الأعمدة، والمشروع مش فيه الدرجات',
  'the frame is missing a beam, and a column reaction needs a whole frame':
      'الإطار ناقص كمرة — ردود الأعمدة محتاجة إطار كامل',
  'USE THE DRAWN COLUMNS': 'استخدم أعمدة الرسم',
  'The drawn columns are not a complete grid': 'أعمدة الرسم مش شبكة كاملة',
  'torsion: the closed link carries A_str/s of {0} mm2/mm provided against {1} required, at {2} mm centres': 'الفتل: الكانة المغلقة شايلة ⁦A_str/s⁩ = {0} ⁦mm2/mm⁩ مقابل {1} مطلوبة، على مسافات {2} مم',
  'torsion: {0} mm2 of longitudinal steel around the perimeter against {1} mm2 required, at no more than {2} mm apart': 'الفتل: {0} ⁦mm2⁩ حديد طولي على المحيط مقابل {1} ⁦mm2⁩ مطلوبة، وبمسافة مش أكبر من {2} مم',
  'cl 6-7-2-2-5, Eq [6-59], p.6-70: the central band of the short side carries {0} of the short-direction steel, banded rather than spread evenly. In the strip that is {1} mm²/m against the {2} mm²/m a uniform mesh gives there, {3} more; the steel comes out of the edges, which are over-provided instead.': 'بند 6-7-2-2-5، معادلة [6-59]، ص.6-70: الشريط الأوسط من الضلع القصير شايل {0} من حديد الاتجاه القصير، محزم مش موزع بالتساوي. جوه الشريط ده {1} mm²/m مقابل {2} mm²/m اللي شبكة منتظمة بتديها هناك، أي {3} زيادة؛ والحديد بيتخصم من الأطراف اللي بتبقى مزودة أكتر من اللازم.',
  'cl 6-7-2-2-5, Eq [6-59], p.6-70: the central band of the other side carries {0} of the L-direction steel: {1} mm²/m in the strip against {2} mm²/m spread evenly.': 'بند 6-7-2-2-5، معادلة [6-59]، ص.6-70: الشريط الأوسط من الضلع التاني شايل {0} من حديد اتجاه ⁦L⁩: {1} mm²/m جوه الشريط مقابل {2} mm²/m موزعة بالتساوي.',
  'Stated as seismic: the critical-region spacing comes from the frame ductility grade, and the two clauses print different numbers - cl 6-8-2-2-2 (limited) caps it at 200 mm, cl 6-8-2-3-1 (adequate) at 150 mm. The rows below carry the one that applies, with its page.': 'معلن إنه مقاوم للزلازل: مسافة المنطقة الحرجة بتيجي من درجة مطيلية الإطار، والبندين بيطبعوا رقمين مختلفين — بند 6-8-2-2-2 (محدودة) بيحدها ب200 مم، وبند 6-8-2-3-1 (كافية) ب150 مم. الصفوف اللي تحت شايلة اللي ينطبق، مع صفحته.',
  'not designed: {0}': 'مش مصمم: {0}',
  'NEAREST': 'الأقرب',
  'more steel': 'حديد أكتر',
  'more concrete': 'خرسانة أكتر',
  'CONTOURS AT A FIXED AXIAL': 'خطوط الكنتور عند حمل محوري ثابت',
  'tap one': 'اضغط واحد',
  'NEAR THE LIMIT': 'قريب من الحد',
  'OUTSIDE, MARGINALLY': 'بره، بفارق ضئيل',
  '{0}% of the capacity is left': 'فاضل {0}% من المقاومة',
  '{0}% over the capacity': 'زيادة {0}% على المقاومة',
  'No column is designed yet: this project has no spans or no storeys. Set the plan and the floors, and every grid point brings its column here.': 'مفيش عمود متصمم لسه: المشروع ده ملوش بحور ولا أدوار. حدد المسقط والأدوار، وكل نقطة في الشبكة هتجيب عمودها هنا.',
  'Concrete structures design': 'تصميم المنشآت الخرسانية',
  'Start a design': 'ابدأ تصميم',
  'The arithmetic is inside the app': 'الحسابات جوه البرنامج',
  'Ask the assistant': 'اسأل المساعد',
  'Founding depth m': 'عمق التأسيس m',
  'Df': 'Df',
  'the founding depth from the drawings': 'عمق التأسيس من الرسومات',
  'never below 80 mm (cl 6-2-1-2-1 item 3 (p.6-4))':
      'مش أقل من 80 مم (بند 6-2-1-2-1 بند فرعي 3 (ص.6-4))',
  'The bays came from the drawn columns': 'البحور جت من الأعمدة المرسومة',
  'Two columns at least are needed for a grid':
      'الشبكة محتاجة عمودين على الأقل',
  '{0} is not on a line with any other column': '{0} مش على خط مع أي عمود تاني',
  'The grid has a hole: {0} of {1} crossings carry a column':
      'في الشبكة فراغ: {0} من {1} تقاطع شايلين عمود',
  'Restore my grid': 'رجع بحوري',
  'from project materials': 'من درجات المشروع',
  'The frame is drawn from the bay, the height and the two sections. The moment and the axial on it are em dashes until the grades and the loads above are numbers.': 'الإطار مرسوم من البحر والارتفاع والقطاعين. والعزم والمحوري عليه شرطات لحد ما الدرجات والأحمال اللي فوق تبقى أرقام.',
  'The three load cases are three frame solutions, so the cases are named and their columns print em dashes until the grades and the loads are entered.': 'حالات التحميل التلاتة تلات حلول للإطار، فالحالات مسماة وأعمدتها بتطبع شرطات لحد ما الدرجات والأحمال تتكتب.',
  'at mid-span, counted on': 'عند منتصف البحر، محسوب على',
  'e and S': 'e و S',
  'clear space e, and centres S = e + b':
      'الفراغ الصافي e، والمسافات S = e + b',
  'cl 4-2-5-3-1: 1.00 x (Mu/Qu) + la = {0} mm against the larger of his ladder {1} mm and the code ld + 0.30d = {2} mm, so {3} mm, {4}; the third-of-steel rule and the 150 mm minimum are not checkable from a cut length': 'بند 4-2-5-3-1: 1.00 × \u2066(Mu/Qu)\u2069 + la = {0} مم مقابل الأكبر من سلمه {1} مم وld الكود + 0.30d = {2} مم، يعني {3} مم، {4}؛ وقاعدة تلت الحديد وحد ال150 مم مش ممكن التحقق منهم من طول قطع.',
  'nothing is scheduled: {0}.': 'مفيش جدول: {0}.',
  'Ld, his ladder: bottom / top': '⁦Ld⁩، سلمه: سفلي / علوي',
  'ld, cl 4-2-5-3-1': '⁦ld⁩، بند 4-2-5-3-1',
  'The concrete grade is the project\'s, entered once and read by every element: it is on the slab screen with f_y. Enter it and the flight is designed; nothing here is designed on a default.': 'درجة الخرسانة بتاعة المشروع، بتتكتب مرة وكل عنصر بيقراها: موجودة في شاشة البلاطة مع ⁦fy.⁩ اكتبها والقلبة هتتصمم؛ ومفيش حاجة هنا بتتصمم على قيمة افتراضية.',
  'The level line on this sheet reads "typical floor": the app has not been given the level this stair serves, so it does not print one. A level on your own S-09 is yours, and if it disagrees with the rise the sheet says so in a note instead of moving the number.': 'سطر المنسوب على اللوحة دي مكتوب «دور متكرر»: التطبيق ماخدش المنسوب اللي السلم ده بيخدمه، فمش بيطبع منسوب. والمنسوب على ⁦S-09⁩ بتاعتك بتاعك، ولو اختلف مع الارتفاع اللوحة بتقول كده في ملاحظة بدل ما تحرك الرقم.',
  'Ld is developed from the support face, so the bearing plus this width is the length the landing bars develop into. 0 means the project has not stated one and the anchorage check fails and names it. It comes from the beams in the model, not from a number in the code.': '⁦Ld⁩ بتتحقق من وش الركيزة، فالتحمل زائد العرض ده هو الطول اللي حديد البسطة بيتحقق فيه. و0 يعني المشروع مذكرش قيمة، وفحص التثبيت بيفشل ويسميها. وهي بتيجي من كمرات الموديل، مش من رقم في الكود.',
  'How far the first flight starts below the floor. 0 means no drop: the flight starts at floor level, and the screen says so in words rather than passing a zero as if it were measured. With a drop, the bottom bars turn down into it and their anchorage is vertical, measured from the face of the beam at the drop.': 'القلبة الأولى بتبدأ قد إيه تحت الأرضية. و0 يعني مفيش هبوط: القلبة بتبدأ عند منسوب الأرضية، والشاشة بتقول كده بالكلام بدل ما تعدي صفر كأنه مقيس. ومع الهبوط، حديد السفلي بيتني لتحت جواه وتثبيته رأسي، بيتقاس من وش الكمرة عند الهبوط.',
  'Clear storey height hu': 'الارتفاع الصافي للدور ⁦hu⁩',
  'SEISMIC MINIMUM, 6-8-3-3': 'الحد الأدنى الزلزالي، 6-8-3-3',
  'The bar diameter and the spacing of the distributed steel. The clause puts a floor and a cap on both (bar at least 10 mm, spacing at most 200 mm), and a steel percentage fixes neither. A blank field stays blank and the row says what it needs.': 'قطر السيخ ومسافات الحديد الموزع. البند بيحدد حد أدنى وحد أقصى للاتنين (السيخ 10 مم على الأقل، والمسافة 200 مم على الأكثر)، ونسبة الحديد مش بتحدد ولا واحد فيهم. والخانة الفاضية تفضل فاضية والصف يقول محتاج إيه.',
  'vertical bar': 'سيخ رأسي',
  'vertical spacing': 'مسافات رأسية',
  'horizontal bar': 'سيخ أفقي',
  'horizontal spacing': 'مسافات أفقية',
  'end bars, each end': 'أسياخ الطرف، كل طرف',
  'end bar diameter': 'قطر سيخ الطرف',
  // The walls' two refusals: a project that has not entered the grades designs
  // no wall, and the screen says which input is missing rather than drawing a
  // wall on the app's own numbers.
  'No wall is drawn: the project has not entered {0}.':
      'مفيش حيطة مرسومة: المشروع مادخلش {0}.',
  'No closed form for this support arrangement, so the engine is not cross-checked here. The formula on this screen is written for the supports the shape ships with.': 'مفيش صيغة مقفولة لترتيب الركائز ده، فالمحرك مش متقاطع عليه هنا. الصيغة اللي على الشاشة مكتوبة لركائز الشكل زي ما هو جاي.',
  'Envelope over {0} load cases': 'المغلف على {0} حالة تحميل',
  '{0} nodes, {1} members, {2} load cases in the envelope':
      '{0} عقدة، {1} عضو، {2} حالة تحميل في المغلف',
  'Delete the last member': 'امسح آخر عضو',
  'Confirm delete': 'أكد المسح',
  'Influence line: {0} at {1} m on member {2}':
      'خط التأثير: {0} عند {1} م على العضو {2}',
  'Axial': 'محوري',
  'The curve is drawn between the nodes and the section; the peak is read at the section.':
      'المنحنى مرسوم بين العقد والمقطع؛ والقمة بتتقري عند المقطع نفسه.',
  'Peak ordinate {0} m at {1} m along the line':
      'أقصى ترتيبة {0} م عند {1} م على الخط',
  'DRAWN LINE': 'خط مرسوم',
  'Draw a line': 'ارسم خطا',
  'Tap an empty space to place a node. Tap one node, then another, to join them with a member. Tap a node and press Support to change what holds it.': 'دوس في مكان فاضي تحط عقدة. دوس على عقدة وبعدين على تانية تربطهم بعضو. ودوس على عقدة واضغط «الركيزة» تغير اللي شايلها.',
  'Support': 'الركيزة',
  'Put the load on the last member': 'حط الحمل على آخر عضو',
  'no nodes are drawn yet': 'مفيش عقد مرسومة لسه',
  'no members are drawn yet': 'مفيش أعضاء مرسومة لسه',
  'N is zero everywhere: this line carries no axial load, so there is no axial diagram to draw.': 'قوة النون صفر على طول الخط: مفيش حمل محوري مطبق، فمفيش رسمة محورية تترسم.',
  'Q is zero everywhere: this line carries no transverse load, so there is no shear diagram to draw.':
      'قوة القص صفر على طول الخط: مفيش حمل عرضي مطبق، فمفيش رسمة قص تترسم.',
  'M is zero everywhere: this line carries no load, so there is no bending diagram to draw.':
      'عزم الانحناء صفر على طول الخط: مفيش حمل مطبق، فمفيش رسمة عزم تترسم.',
  'No wall is designed: the project has not entered {0}. A wall sized on a grade nobody entered is a wall for another building.': 'مفيش حيطة متصممة: المشروع مادخلش {0}. والحيطة اللي بتتحسب على رتبة محدش دخلها هي حيطة مبنى تاني.',
  // Nine literals the screens already translate and the dictionary did not
  // carry: l10n_keys_test lists them, and each one printed English on an
  // Arabic screen.
  '{0}: {1} - {2}.': '\u2068{0}\u2069: \u2068{1}\u2069 - \u2068{2}\u2069.',
  'the panel': 'البلاطة',
  'the column': 'العمود',
  'the footing': 'القاعدة',
  'clear {0} mm against {1} mm required ({2}, Ø{3}, aggregate {4} mm)': 'الخلوص \u2068{0}\u2069 مم مقابل \u2068{1}\u2069 مم المطلوبة (\u2068{2}\u2069، Ø\u2068{3}\u2069، الركام \u2068{4}\u2069 مم)',
  'PASS cl. 7-3-3-1 item ب: {0}': 'مطابق cl. 7-3-3-1 فقرة ب: \u2068{0}\u2069',
  'FAIL cl. 7-3-3-1 item b: {0} - the bars as detailed cannot be poured at this spacing': 'غير مطابق cl. 7-3-3-1 فقرة ب: \u2068{0}\u2069 - الأسياخ كما هي مرسومة لا يمكن صبها بهذا التقارب',
  '{0}: no bar in this schedule is at centres, so cl. 7-3-3-1 item b has no row to check.': '{0}: مفيش سيخ في الجدول ده على مسافات، فبند 7-3-3-1 فقرة ب مش عنده صف يتراجع.',
  '{0} {1}. {2}': '{0} {1}. {2}',
  'per footing, {0} × {1} m': 'لكل قاعدة، {0} × {1} م',
  'Not stated': 'غير مذكور',
  // The source column beside a row: the member and the floor its force is
  // counted on.
  '{0}, a floor': '{0}، الدور',
  // The source column is a third of the sheet wide: the sentence it held
  // wrapped the number onto its own line, so it says the two things it has.
  // The number is the meaning: a row that prints the group and drops the load
  // it carries says nothing. Shortened with a separator, never emptied.
  '{0} carries {1} a floor': '{0} · {1}',
  'Column stirrup spacing': 'تباعد كانات العمود',
  'not asked': 'مش متسأل',
  'Design checks': 'التحقق من التصميم',
  'ECP 203 / 2025 · preliminary, not an execution approval':
      'الكود المصري 203 / 2025 · مبدئي، مش اعتماد تنفيذ',
  'ECP 203 / 2025': 'الكود المصري 203 / 2025',
  'preliminary, not an execution approval': 'مبدئي، مش اعتماد تنفيذ',
  'Coverage': 'التغطية',
  'no limit': 'من غير حد',
  'Review': 'مراجعة',
  'failures': 'راسب',
  'CHECK': 'البند',
  'CHECK A SECTION': 'افحص مقطعا',
  'The engine picks the section': 'المحرك يختار المقطع',
  'I have a section': 'عندي مقطع',
  'The section met its own demand': 'المقطع غطى الحمل المطلوب منه',
  'the section width is not written': 'العرض مش مكتوب — اكتب العرض',
  'the section depth is not written': 'العمق مش مكتوب — اكتب العمق',
  'the cover is {0} mm and the bars need {1} mm on each side, and the section is {2} by {3} mm':
      'الغطاء {0} مم والحديد محتاج {1} مم على كل وش، والمقطع {2}×{3} مم',
  'Depth H (mm)': 'العمق H، مم',
  'The engine sizes the section, or you do and the rows judge it':
      'المحرك يحجم المقطع، أو تحجمه أنت والصفوف تحكم عليه',
  'No design: the grades are not stated':
      'مفيش تصميم: الرتب مش معلنة',
  'STATUS': 'الحالة',
  'up to': 'حتى',
  'at least': 'على الأقل',
  'not computed': 'مش محسوب',
  "not designed: the project has set no cap, so no quantity is priced for one. A cap from the engine's sample would be another building's concrete under this bill": 'مش مصمم: المشروع مش كاتب هامة خوازيق، فمفيش كمية متسعرة لها. هامة من عينة المحرك يبقى خرسانة مبنى تاني تحت فاتورة المشروع ده',
  'not designed: the project has set no combined footing, so no quantity is priced for one':
      'مش مصممة: المشروع مش كاتب قاعدة مشتركة، فمفيش كمية متسعرة لها',
  'not designed: no cap, so no steel is priced for one':
      'مش مصممة: مفيش هامة خوازيق، فمفيش حديد متسعر لها',
  'not designed: no cap, so no formwork is priced for one':
      'مش مصممة: مفيش هامة خوازيق، فمفيش شدة خشبية متسعرة لها',
  'the lines above, added; a line marked — is a member this project has not designed and adds nothing': 'السطور اللي فوق مجموعها؛ والسطر المعلم ب — عضو المشروع ما صممهوش، وبيضيف صفر',
  'the lines above, added; laps and beam stirrups are in no page of this set, and a line marked — adds nothing': 'السطور اللي فوق مجموعها؛ الوصلات وكانات الكمرات مش في أي صفحة من المجموعة، والسطر المعلم ب — بيضيف صفر',
  'P = {0} kN at {1} m': 'P = {0} ⁦kN⁩ عند {1} m',
  'w = {0} kN/m from {1} to {2} m': 'w = {0} ⁦kN/m⁩ من {1} إلى {2} m',
  'M = {0} kNm at {1} m': 'M = {0} kNm عند {1} m',
  'The truss needs at least three joints - you have {0}.':
      'الجمالون محتاج 3 عقد على الأقل — عندك {0}.',
  'No members: add at least one member.':
      'مفيش أعضاء — ضيف عضو واحد على الأقل.',
  'No valid members: every member has to join two different joints.':
      'مفيش أعضاء صالحة — كل عضو لازم يوصل عقدتين مختلفتين.',
  'two spans': 'بحرين',
  'fixed both ends': 'مثبتة الطرفين',
  'point': 'مركز',
  'distributed': 'موزع',
  'L = {0} m · {1} supports': 'L = {0} m · عدد الركائز {1}',
  'Tap a support to change its type, and a load to select it.':
      'دوس على ركيزة تغير نوعها، وعلى حمل تحدده.',
  'The beam is not stable.': 'الكمرة مش ثابتة.',
  'N = 0 at every section: the beam carries vertical load only, so there is no axial force.':
      'N = 0 في كل مقطع: الكمرة محملة عمودي بس، مفيش قوة محورية.',
  'Shear Q at the section {0} m': 'القص Q عند المقطع {0} m',
  'Moment M at the section {0} m': 'العزم M عند المقطع {0} m',
  'Shear and moment at {0} m': 'القص والعزم عند {0} m',
  'Equilibrium of the left part - the engine gives the same number':
      'اتزان الجزء الشمال — المحرك يعطي نفس الرقم',
  'Method: equilibrium of the part left of the section - the reaction less every load to its left.':
      'الطريقة: اتزان الجزء الشمال من المقطع — رد الفعل ناقص كل حمل على شماله.',
  'Simple beam - the influence line by equation at x* = {0} m':
      'الكمرة البسيطة — خط التأثير بالمعادلة عند x* = {0} m',
  'Shear at support A - the engine at the same position':
      'قص عند الركيزة A — المحرك عند نفس الموضع',
  'Shear at support B - the engine at the same position':
      'قص عند الركيزة B — المحرك عند نفس الموضع',
  'Moment at the section {0} m': 'عزم عند المقطع {0} m',
  'free': 'حر',
  'EXAMPLE - a ready example, not your data': 'مثال جاهز — مش بياناتك',
  'Supports: pin at joint {0} and roller at joint {1} - change them with the two sliders below.':
      'الإسناد: مفصل عند عقدة {0} ورولر عند عقدة {1} — غيرهما من الحالتين تحت.',
  'Return the path to the bottom chord': 'رجع المسار للوتر السفلي',
  'Rejected: {0}': 'مرفوض: {0}',
  '{0} The shape has to be statically determinate (m + r = 2j) before forces or influence lines come out. Change the members or the supports.': '{0} الشكل لازم يكون محدد استاتيكيا \u2066(m + r = 2j)\u2069 قبل ما تطلع قوى أو خطوط تأثير. عدل الأعضاء أو الإسناد.',
  'free truss · {0} joints · {1} members': 'جمالون حر · {0} عقدة · {1} عضو',
  '{0} truss · {1} members': 'جمالون {0} · {1} عضو',
  'length {0} m': 'طول {0} m',
  'Drag the load along the bottom chord; it snaps to the joints.':
      'اسحب الحمل على الشريط السفلي وهو بينط على العقد.',
  'Joint coordinates: {0} · diagonal length {1} m and its angle {2}°':
      'إحداثيات العقد: {0} · طول القطري {1} m وزاويته {2}°',
  'The truss is not stable.': 'الجمالون مش ثابت.',
  'A unit load travels the joints of the bottom chord, and the value is the member force. Positive = tension, negative = compression. Equilibrium at every joint: {0} kN.': 'حمل وحدة بيتحرك على عقد الشريط السفلي، والقيمة هي قوة العضو. موجب = شد، سالب = ضغط. اتزان كل عقدة: {0} ⁦kN.⁩',
  'Free shape: checked by equilibrium at every joint (residual {0} kN) and by the degree of indeterminacy - not by a written closed solution. The shape is statically determinate, and the numbers are as right as the engine.': 'شكل حر: متحقق بالاتزان على كل عقدة \u2066(الباقي {0} kN)\u2069 وبعدد درجات عدم التحديد — مش بحل مغلق مكتوب. الشكل محدد استاتيكيا، والأرقام صحيحة بقدر ما المحرك صحيح.',
  'Warren is checked by a written closed solution (P/sinθ and P) and by equilibrium.':
      'Warren متحقق بحل مغلق مكتوب \u2066(P/sinθ وP)\u2069 وبالاتزان.',
  'The {0} template is checked by equilibrium (every joint) and by the degree of indeterminacy - not by a written closed solution. The numbers are as right as the engine, and equilibrium alone is not proof.': 'قالب {0} متحقق بالاتزان (كل عقدة) وعدد درجات عدم التحديد — مش بحل مغلق مكتوب. الأرقام صحيحة بقدر ما المحرك صحيح، والاتزان مش إثبات وحيد.',
  'From the app engine, compared with the closed solutions in the automated test.':
      'من محرك التطبيق، ومقارنته بالحلول المغلقة في الاختبار الآلي.',
  'The sliders move: a new load not added yet.':
      'السلايدرين بيحركوا: حمل جديد لسه ما اتضافش.',
  'The sliders move: load number {0}, selected.':
      'السلايدرين بيحركوا: الحمل رقم {0} المحدد.',
  'Load number {0} was added and selected - move it with the slider, or drag it on the drawing.':
      'اتضاف حمل رقم {0} واتحدد — حركه بالسلايدر، أو اسحبه على الرسمة.',
  'Add this load to the beam': 'أضف الحمل ده للكمرة',
  'Add a new load': 'أضف حمل جديد',
  'Joints ({0})': 'العقد ({0})',
  'Every joint has an x and a y. Tap "Tap the drawing to add a joint" and the joint lands exactly where you tapped, and you can drag any joint on the drawing to move it.': 'كل عقدة ليها x و ⁦y.⁩ دوس على «دوس على الرسمة» وتقدر تضيف عقدة مكان دوسك بالظبط، وتسحب أي عقدة على الرسمة تغير مكانها.',
  'Members ({0})': 'الأعضاء ({0})',
  'Tap the drawing to add a joint': 'دوس على الرسمة يضيف عقدة',
  'The envelope was not computed: {0}': 'المغلف مش اتحسب: {0}',
  'Every span carries its dead and live load. Cases solved: {0}':
      'لكل بحر حمله الدائم والحي. عدد الحالات اللي اتحلت: {0}',
  'Alternating loading needs at least two spans, so the cases here are: dead, and dead + full live.': 'التحميل بالتناوب محتاج بحرين على الأقل، فالحالات هنا: دائم، ودائم + حي كامل.',
  'Span {0}': 'البحر {0}',
  'Tap a critical value to see the case that produced it.':
      'دوس على القيمة الحرجة تشوف الحالة اللي أنتجتها بمنحناها.',
  'Open case: {0}': 'الحالة المفتوحة: {0}',
  'This case alone: Mmin = {0} kNm · Mmax = {1} kNm':
      'الحالة دي لوحدها: ⁦Mmin⁩ = {0} ⁦kNm⁩ · ⁦Mmax⁩ = {1} ⁦kNm⁩',
  'Every member at once - the largest tension, compression and load position':
      'كل الأعضاء مرة واحدة — أقصى شد وضغط وموضع الحمل',
  'The unit load travels the joints of the bottom chord, and the values are multiplied by the load P = {0} kN. The position is where the load gives the value.': 'حمل الوحدة بيمشي على عقد الشريط السفلي، والقيم مضروبة في الحمل P = {0} ⁦kN.⁩ الموضع = موضع الحمل اللي بيدي القيمة.',
  'Verification: {0} - every number in the table rests on an influence line computed by the same engine, and no number is without a method.': 'طريقة التحقق: {0} — كل رقم في الجدول مبني على خط تأثير محسوب بنفس المحرك، ومفيش رقم بلا طريقة.',
  'equilibrium at every joint + the degree of indeterminacy':
      'اتزان كل عقدة + درجة عدم التحديد',
  'The matrix solve for the same load - the two numbers have to match':
      'حل المصفوفة لنفس الحمل — الرقمين لازم يتطابقوا',
  'The member influence line - equilibrium at every joint with the load at {0} m':
      'خط تأثير العضو — اتزان كل عقدة عند الحمل على {0} m',
  'Axle train - the moment at the section {0} m':
      'عربة أحمال — العزم عند المقطع {0} m',
  'The trolley moves as one piece: the response at any position is the sum of (axle load x the influence value there). Method: {0}.': 'العربة بتتحرك كوحدة واحدة: استجابة أي موضع = مجموع (حمل المحور × قيمة خط التأثير عنده). الطريقة: {0}.',
  'axle': 'محور',
  'The position shown is where the trolley (its first axle) gives the value, not where the section is - the section is fixed at {0} m.': 'الموضع المكتوب هو موضع العربية (المحور الأول) اللي بيدي القيمة، مش موضع المقطع — المقطع ثابت عند {0} ⁦m.⁩',
  'Verification: linear superposition on the moment influence line, and the influence line itself is checked by a closed solution (simple beam: M = PL/4) and by equilibrium - the value here inherits that.': 'طريقة التحقق: تركيب خطي على خط تأثير العزم، وخط التأثير نفسه متحقق بحل مغلق \u2066(كمرة بسيطة: M = PL/4)\u2069 وبالاتزان — القيمة هنا بتورث تحققه.',
  'Support {0}': 'الركيزة {0}',
  'degree of indeterminacy': 'درجة عدم التحديد',
  'Section cut': 'مقطع',
  'Drag the load': 'اسحب الحمل',
  'Selected': 'محدد',
  'blue = tension (+) · orange = compression (−)':
      'أزرق = شد (+) · برتقالي = ضغط (−)',
  'a written closed solution (P/sinθ and P) + equilibrium at every joint':
      'حل مغلق مكتوب \u2066(P/sinθ وP)\u2069 + اتزان كل عقدة',
  'Beams tab guide': 'دليل تبويب الكمرات',
  'N · Q · M and the influence lines': 'N · Q · M وخطوط التأثير',
  '1) Pick the support type 2) Pick the load type and place it 3) Tap "Add" 4) Pick the load from the list and move it with the slider, or drag it on the drawing.': '1) اختار نوع الركيزة 2) اختار نوع الحمل وحطه 3) دوس «أضف» 4) اختار الحمل من اللستة وحركه بالسلايدر أو اسحبه على الرسمة.',
  'Simply supported, cantilever, two spans, three or four spans, or fixed both ends. This is what sets the beam shape and the number of reactions.': 'بسيطة، كابولي، بحرين، 3 أو 4 بحور، أو مثبتة الطرفين. ده اللي بيحدد شكل الكمرة وعدد ردود الأفعال.',
  'Point, distributed, or moment. The shape follows the type: distributed asks for a length, moment asks for its value.': 'مركز، موزع، أو عزم. الشكل بيتغير مع النوع: الموزع بيسأل عن طول، والعزم عن قيمته.',
  'The drawing is the control panel': 'الرسمة هي لوحة التحكم',
  'Tap any support to change its type on its own. Tap an added load to select it. Drag the selected load along the beam and it moves, and the numbers follow the drag.': 'دوس على أي ركيزة تغير نوعها لوحدها. دوس على حمل مضااف تحدده. اسحب الحمل المحدد على الكمرة يتحرك مكانه، والأرقام بتتغير مع السحب.',
  'The slider and the box': 'السلايدر والخانة',
  'Every value has a slider and a box beside it: the slider moves it as you drag, and the box writes the number exactly. Both are the same value.': 'كل قيمة ليها شريط وخانة جنبه: الشريط بيحركها وهو بيتحرك، والخانة بتكتب الرقم بالظبط. الاتنين نفس القيمة.',
  'It turns the load on the sliders into a fixed load on the beam, and selects it at once. After that the sliders edit the selected load instead of making a new one.': 'بيحول الحمل اللي على السلايدرات لحمل ثابت على الكمرة، وبيحدده فورا. السلايدرات بعد كده بتعدل الحمل المحدد، مش بتعمل حمل جديد.',
  'The load list': 'لستة الأحمال',
  'Every added load sits under the drawing: tap it to select it (it takes a colour on the drawing), and "delete" removes it. The slider edits only the selected one.': 'كل حمل مضااف تحت الرسمة: دوس عليه يحدده (بيتلون على الرسمة)، و«حذف» بيشيله. السلايدر بيعدل اللي محدد بس.',
  'The reading section': 'مقطع القراءة',
  'The slider sets where the shear and the moment are read, and the dashed line on the drawing is the same place.': 'السلايدر بيحدد مكان قراءة القص والعزم، والخط المتقطع على الرسمة هو نفسه.',
  'The diagrams and the influence lines': 'المخططات وخطوط التأثير',
  'M and Q under the drawing, and the influence lines under them: a unit load travelling the span, each drawing at its own scale.': 'M و Q تحت الرسمة، وتحتها خطوط التأثير: حمل وحدة بيتحرك على البحر، وكل رسمة بمقياسها.',
  'The load cases': 'حالات التحميل',
  'Every span carries its dead and live load, and the envelope gathers the cases and gives the largest and the smallest value.':
      'لكل بحر حمله الدائم والحي، والمغلف بيجمع الحالات ويطلع أقصى وأقل قيمة.',
  'The beam carries vertical load only, so N = 0 at every section.':
      'الكمرة محملة عمودي بس، ف N = 0 في كل مقطع.',
  'Pin and roller give the same numbers in a beam with vertical loads; the difference shows in the frame.': 'المفصلية والبعجل بيدوا نفس الأرقام في كمرة بأحمال رأسية؛ الفرق بيظهر في الإطار.',
  'Trusses tab guide': 'دليل تبويب الجمالونات',
  'Joints and members · tension and compression · influence lines':
      'عقد وأعضاء · قوى شد وضغط · خطوط تأثير',
  '1) Pick the shape or build a free truss 2) Add the joints 3) Connect the members 4) Set the pin and the roller - and the numbers come out on their own.': '1) اختار الشكل أو ابني جمالون حر 2) ضيف العقد 3) وصل الأعضاء 4) حدد المفصل والرولر — والأرقام تطلع لوحدها.',
  'Warren, Pratt, Howe or free. The ready shapes change by the number of panels and by their length and height on the sliders.': 'وارن أو برات أو هو أو «حر». الأشكال الجاهزة بتتغير بعدد البنلات وطولها وارتفاعها بالسلايدرات.',
  'Joints': 'العقد',
  'Every joint has an x box and a y box. There is no line where you write coordinates: you can type the two numbers, or tap the drawing to add a joint where you tapped.': 'كل عقدة ليها خانة x وخانة ⁦y.⁩ مفيش سطر بتكتب فيه إحداثيات: تقدر تكتب الرقمين، أو تدوس على الرسمة تضيف عقدة في المكان اللي دوست عليه.',
  'Members': 'الأعضاء',
  'Every member runs from joint to joint, from two lists. "Delete" removes the member, and joints left unconnected stay visible.': 'كل عضو من عقدة لعقدة، من قايمتين. «امسح» بيشيل العضو، والعقد اللي مش متوصلة بتفضل ظاهرة.',
  'Supports': 'الإسناد',
  'The pin and the roller are set by joint. If both sit on the same joint or on the same vertical, the screen says why and gives no numbers.': 'المفصل والرولر بيتحددوا بالعقدة. لو الاتنين على نفس العقدة أو على نفس الرأسي، الشاشة بتقول السبب ومابتطلعش أرقام.',
  'The unit load path': 'مسار حمل الوحدة',
  'The influence line is read on a path: the bottom chord by default, or from joint to joint with the two sliders.': 'خط التأثير بيتقرأ على مسار: الوتر السفلي افتراضيا، أو من عقدة لعقدة بالسلايدرين.',
  'The forces': 'القوى',
  'Every member in its colour: tension or compression, with the number on the member itself. The member table under them gives the largest tension and the largest compression.': 'كل عضو بلونه: شد أو ضغط، والرقم على العضو نفسه. وجدول الأعضاء تحتهم بأقصى شد وأقصى ضغط.',
  'A free truss has to be statically determinate (m + r = 2j) before numbers come out.': 'الجمالون الحر لازم يكون محدد استاتيكيا \u2066(m + r = 2j)\u2069 قبل ما تطلع أرقام.',
  'A joint added from the drawing takes the place you tapped, so it moves as you draw.':
      'العقد اللي بتتضاف من الرسمة بتاخد مكان الدوسة نفسه، فتتحرك زي ما ترسم.',
  'Frame tab guide': 'دليل تبويب الإطار',
  'Joints, members and sections': 'عقد وأعضاء ومقاطع',
  '1) Tap a joint or a member on the drawing 2) Change the support, the load or the size from the card that appears 3) Drag the joint itself if you want to change the shape.': '1) دوس على عقدة أو عضو في الرسمة 2) غير الإسناد أو الحمل أو المقاس من الكارت اللي بيظهر 3) اسحب العقدة نفسها لو عايز تغير الشكل.',
  'The joint': 'العقدة',
  'Tap a joint: you set its support (fixed, pin, roller, none) and its vertical load.':
      'دوس على عقدة: تختار إسنادها (مثبتة، مفصلية، بعجل، بدون) وحملها الرأسي.',
  'The member': 'العضو',
  'Tap a member: its width and depth on the sliders, its length and angle by typing. Splitting the member from the drawing adds a joint on the member itself.': 'دوس على عضو: عرضه وعمقه بالسلايدرات، وطوله وزاويته بالكتابة. تقسيم العضو من الرسمة بيضيف عقدة على العضو نفسه.',
  '"Example frame" brings back the default shape, and "delete member" and "delete joint" remove the one you selected.': '«مثال إطار» بيرجع الشكل الافتراضي، و«امسح العضو» و«امسح العقدة» بيشيلوا اللي انت محدد.',
  'The slab thickness and the sections: every value has a slider and a box, and both are the same number.':
      'سماكة البلاطة والمقاطع: كل قيمة ليها شريط وخانة، والاتنين نفس الرقم.',
  'Building frame tab guide': 'دليل تبويب فريم المبنى',
  'A frame line from the project data': 'خط إطار من بيانات المشروع',
  '1) Pick the X or Y axis 2) Pick the frame line 3) Pick the column base - and the rest is read from the project.': '1) اختار المحور X أو Y 2) اختار خط الإطار 3) اختار قاعدة الأعمدة — والباقي بيتقرا من المشروع.',
  'The axis and the line': 'المحور والخط',
  'Every frame line comes from the project data: the spans and the levels from the project screen, not typed here.': 'كل خط إطار من بيانات المشروع: البحور والمناسيب من شاشة المشروع، مش مكتوبة هنا.',
  'The column base': 'قاعدة الأعمدة',
  'Fixed or pinned. This sets the base moments and how the moments are shared onto the beams.':
      'مثبت أو مفصلي. ده اللي بيحدد عزوم القاعدة وتوزيع العزوم على الكمرات.',
  'The sections': 'المقاطع',
  'The column and beam sections come from the design engine itself, so the frame solves with the section the sheet designs with.': 'مقاطع الأعمدة والكمرات من محرك التصميم نفسه، فالفريم بيحل بالمقطع اللي الشيت بيصمم بيه.',
  'The numbers': 'الأرقام',
  'The total load, Σ base reactions, the difference and the largest moment - with the rest of the equilibrium.':
      'الحمل الكلي، Σ ردود القواعد، الفرق، وأقصى عزم — مع باقي الاتزان.',
  'The screen needs an open project with its dimensions; without one it says "missing inputs".':
      'الشاشة بتحتاج مشروع مفتوح بأبعاده؛ من غيره بتقول «مدخلات ناقصة».',
  'Hall frame tab guide': 'دليل تبويب إطار القاعة',
  'One span · the connection type from the soil':
      'بحر واحد · نوع الوصلة من التربة',
  '1) Pick the soil 2) Pick the system, the type and the slope 3) Move the span and the height - and the depth and the connection are computed.': '1) اختار التربة 2) اختار النظام والنوع والميل 3) حرك البحر والارتفاع — والعمق والوصلة بيتحسبوا.',
  'Weak or stiff: it suggests the connection type and the system, and the decision shows in the line under it.':
      'ضعيفة أو صلبة: بترشح نوع الوصلة والنظام، والقرار بيظهر في سطر تحتها.',
  'The system': 'النظام',
  'An ordinary frame or an independent rigid frame (monolithic). Monolithic forces a fixed base.':
      'إطار عادي أو جاسئ مستقل (مونوليث). المونوليث بيفرض قاعدة مثبتة.',
  'The type and the slope': 'النوع والميل',
  'The number of hinges, and whether the span is level or sloping. The ratio applies to the sloping span L′.': 'عدد المفاصل، والبحر أفقي أو مايل. البحر المايل L′ هو اللي النسبة بتتطبق عليه.',
  'The dimensions': 'الأبعاد',
  'The apex height, the span, the column height, the secondary-beam bay: all of them on the slider and the box.': 'ارتفاع القمة، البحر، ارتفاع العمود، بحرة الكمرات الثانوية: كلها بالسلايدر والخانة.',
  'The depth and the connection': 'العمق والوصلة',
  'The beam depth and the column depth come from the ratio, and you can pin them or change them.':
      'عمق الكمرة وعمق العمود بيتحسبوا من النسبة، وتقدر تثبتهم أو تغيرهم.',
  'Hall frame - the type from the soil, the depth from the ratio':
      'إطار القاعة — النوع من التربة، والعمق من النسبة',
  'weak (clay)': 'ضعيفة — طفلة —',
  'no data': 'مفيش بيانات',
  'stiff': 'صلبة',
  'The lecture picks for {0} and a span of {1} m: {2} - {3} ({4})':
      'المحاضرة تختار ل{0} وبحر {1} م: {2} — {3} ({4})',
  'ordinary frame': 'إطار عادي',
  'independent rigid frame (monolithic)': 'جاسئ مستقل (مونوليث)',
  'Monolithic forces a fixed base, so the type is "fixed" - choosing another type leaves the monolithic system.': 'المونوليث يفرض قاعدة مثبتة، فالنوع «مثبت» — اختيار نوع تاني بيخرج من نظام المونوليث.',
  'three-hinged': '3 مفاصل',
  'two-hinged': '2 مفصلي',
  'level': 'أفقي',
  'sloping': 'مايل',
  'Apex height': 'ارتفاع القمة',
  'The sloping span L′ = {0} m, and the ratio applies to it, not to the level span (lecture 8, p 7)': 'البحر المايل L′ = {0} م، والنسبة بتتطبق عليه لا على البحر الأفقي (محاضرة 8 ص 7)',
  'Column height': 'ارتفاع العمود',
  'Secondary-beam bay': 'بحرية الكمرات الثانوية',
  'A choice that goes against the soil/span': 'اختيار يخالف التربة/البحر',
  'Source: {0}': 'المصدر: {0}',
  'The depth from the span': 'العمق من البحر',
  'The ratio {0} ({1}) on {2} m: the depth runs from ⁦{3}⁩ to ⁦{4}⁩ mm.':
      'النسبة {0} ({1}) على {2} م: العمق من ⁦{3}⁩ إلى ⁦{4}⁩ مم.',
  'Chosen beam depth': 'عمق الكمرة المختار',
  'Chosen column depth': 'عمق العمود المختار',
  'Load on the beam': 'الحمل على الكمرة',
  'from the area': 'من مساحة',
  '{0} kN/m² × {1} m': '{0} kN/m² × {1} م',
  'Beam depth': 'عمق الكمرة',
  'The chosen depth is below the ratio\'s limit by ⁦{0}⁩ mm - the lecture\'s own example on p 34 took 1.40 m instead of 1.43 m, 28.6 mm below the ratio.': 'العمق المختار أقل من حد النسبة ب⁦{0}⁩ مم — مثال المحاضرة ص 34 نفسه أخذ 1.40 م بدل 1.43 م، أي أقل من النسبة ب28.6 مم.',
  'The beam-to-column connection': 'الوصلة بين الكمرة والعمود',
  'Column depth': 'عمق العمود',
  'The analysis': 'التحليل',
  'Vertical at the base V': 'الرأسي عند القاعدة V',
  'Horizontal thrust H': 'الدفع الأفقي H',
  'Connection moment': 'عزم الوصلة',
  'Crown moment': 'عزم القمة',
  'Crown': 'القمة',
  'Crown height': 'ارتفاع القمة',
  'Inclined span': 'البحر المائل',
  'Largest moment in the beam': 'أقصى عزم في الكمرة',
  'Base moment': 'عزم القاعدة',
  '{0} - {1}': '{0} — {1}',
  'Equilibrium residual ⁦{0}⁩ · total load ⁦{1}⁩ kN · ⁦ΣV = {2}⁩ kN':
      'باقي الاتزان ⁦{0}⁩ · الحمل الكلي ⁦{1}⁩ kN · ⁦ΣV = {2}⁩ kN',
  'The internal forces in every member': 'القوى الداخلية لكل عضو',
  'The member is designed for M and N together (lecture 8, p 14), not for the moment alone: a column ⁦{0}⁩ mm with a moment ⁦{1}⁩ kN·m and an axial force ⁦{2}⁩ kN is not a column with the same moment and no force.': 'العضو بيتصمم على M و N مع بعض (محاضرة 8 ص 14)، مش على العزم لوحده: عمود ⁦{0}⁩ مم بعزم ⁦{1}⁩ kN·m وقوة محورية ⁦{2}⁩ kN غير عمود بنفس العزم من غير قوة.',
  'A monolithic connection - connection design (clause 6-6-2)':
      'وصلة مونوليث — تصميم الوصلات \u2066(clause 6-6-2)\u2069',
  'The page cited is the PDF page (confirmed), not the printed page: clause 6-6-2 - PDF p. 256 · Table 6-15 - PDF p. 258 · Eq 6-58 - PDF p. 257 · Eq 6-63a/b - PDF p. 282 · Eq 6-64 - PDF p. 283 · Table 4-9 - PDF p. 133.': 'الاستشهاد برقم صفحة ال⁦PDF⁩ (مؤكد) مش الصفحة المطبوعة: ⁦clause⁩ 6-6-2 — ⁦PDF⁩ ⁦p.⁩ 256 · ⁦Table⁩ 6-15 — ⁦PDF⁩ ⁦p.⁩ 258 · ⁦Eq⁩ 6-58 — ⁦PDF⁩ ⁦p.⁩ 257 · ⁦Eq⁩ ⁦6-63a/b⁩ — ⁦PDF⁩ ⁦p.⁩ 282 · ⁦Eq⁩ 6-64 — ⁦PDF⁩ ⁦p.⁩ 283 · ⁦Table⁩ 4-9 — ⁦PDF⁩ ⁦p.⁩ 133.',
  'Connection type': 'نوع الوصلة',
  'type I': 'نوع I',
  'type II (seismic)': 'نوع ⁦II⁩ (زلازل)',
  'The column': 'العمود',
  'end (roof)': 'منتهي (سطح)',
  'Confinement': 'الحصر',
  'four faces': '4 أوجه',
  'three faces': '3 أوجه',
  'other': 'غير ذلك',
  'λ ({0})': 'λ ({0})',
  'Effective connection width': 'عرض الوصلة الفعال',
  'Connection depth': 'عمق الوصلة',
  'Q_beam (the elastic frame shear)': '⁦Q_beam⁩ (قص الإطار المرن)',
  'Shear capacity': 'قدرة القص',
  'Utilisation on Q_beam': 'استغلال على ⁦Q_beam⁩',
  'Q_ujh (the connection steel)': '⁦Q_ujh⁩ (حديد الوصلة)',
  'A_s at the face (provided)': 'A_s عند الوش \u2066(provided)\u2069',
  '{0} mm²{1}': '{0} مم²{1}',
  'Beam cover of the connection face - the confinement limit is 75%':
      'نسبة تغطية وجه الوصلة بالكمرة — حد الحصر 75٪',
  'type II': 'نوع ⁦II⁩',
  'not continuous': 'غير مستمر',
  '{0} - the code table, page 258': '{0} — جدول الكود، صفحة 258',
  'the connection is confined': 'الوصلة محصورة',
  'the connection is not confined': 'الوصلة غير محصورة',
  'the connection type - clause six, page 256':
      'نوع الوصلة — البند السادس، صفحة 256',
  'If the beam were confining, the coefficient kj rises and the ratio changes with the column size - the condition is for each connection, not a general rule.': 'لو الكمرة كانت حاصرة، معامل ⁦kj⁩ بيزيد، والنسبة بتتغير مع مقاس العمود — الشرط لكل وصلة مش حكم عام.',
  '{0} governs - the critical-region ties, page 282':
      'يحكم {0} — كانات المنطقة الحرجة، صفحة 282',
  'An added condition: at least three longitudinal bars on every face of the column - page 282.':
      'شرط إضافي: 3 أسياخ طولية على الأقل في كل وجه من أوجه العمود — صفحة 282.',
  'the base value before the coefficients': 'الحد الأساسي قبل المعاملات',
  '{0} governs - the connection tie equation, page 282':
      'يحكم {0} — معادلة كانتات الوصلة، صفحة 282',
  'A_st provided = {0} branches φ{1} = {2} mm²{3}':
      'A_st المتاح = {0} أفرع φ{1} = {2} مم²{3}',
  ' - short by {0} mm²': ' — ناقص {0} مم²',
  ' - enough': ' — كافي',
  'Suggested: {0} branches φ{1} = {2} mm²{3} - instead of {4} branches φ{5} ({6} mm²)':
      'المقترح: {0} أفرع φ{1} = {2} مم²{3} — بدل {4} أفرع φ{5} ({6} مم²)',
  ' (or {0} branches φ{1} = {2} mm² - the smallest area that is enough)':
      ' (أو {0} أفرع φ{1} = {2} مم² — أقل مساحة كافية)',
  'a vertical extension of not less than 12φ - the beam hook equation, page 283':
      'امتداد رأسي لا يقل عن 12φ — معادلة خطاف الكمرة، صفحة 283',
  'from the beam engine at the column face, not a new calculation':
      'من محرك الكمرة عند وش العمود، مش حساب جديد',
  'The provided area comes from the beam engine, and the code takes it on from there.':
      'المتاح من محرك الكمرة، والكود بياخد الموضوع.',
  'No bar combination is chosen, so the connection steel is the minimum.':
      'مفيش تركيبة أسياخ مختارة، فحديد الوصلة حد أدنى.',
  'the connection steel equation, page 257': 'معادلة حديد الوصلة، صفحة 257',
  'governed by {0} - {1}': 'محكوم ب {0} — {1}',
  'the smaller of the two - {0}': 'الأصغر من الاثنين — {0}',
  'the beam moment at the column face, from the frame analysis':
      'عزم الكمرة عند وش العمود من تحليل الإطار',
  'The moment on the opposite face is zero - the hall connection has one beam.':
      'العزم على الوش المقابل صفر — وصلة القاعة فيها كمرة واحدة.',
  'the elastic frame shear, not Q_ujh - {0}': 'قص الإطار المرن، مش ⁦Q_ujh⁩ — {0}',
  'Code check: Q_ujh {0} kN {1} Q_ujmax {2} kN (utilisation {3}) - {4} ({5} · {6})': 'فحص الكود: ⁦Q_ujh⁩ {0} ⁦kN⁩ {1} ⁦Q_ujmax⁩ {2} ⁦kN⁩ (استغلال {3}) — {4} ({5} · {6})',
  'the connection passes': 'الوصلة تجتاز',
  'the connection does not pass: the column has to be enlarged or the beam steel reduced':
      'الوصلة ما تجتازش: لازم تكبير العمود أو تقليل حديد الكمرة',
  'On the elastic shear: Q_beam {0} is more than {1} kN - the column has to be enlarged or the moment reduced, and the connection is not accepted ({2})': 'على القص المرن: ⁦Q_beam⁩ {0} أكبر من {1} ⁦kN⁩ — لازم تكبير العمود أو تقليل العزم، والوصلة لا تعتمد ({2})',
  'The elastic shear (Q_beam): {0} of a capacity of {1} kN (utilisation {2}) - this is an indicator of the elastic shear, not the code check - the check that counts above is Q_ujh against Q_ujmax ({3})': 'القص المرن \u2066(Q_beam)\u2069: {0} من قدرة {1} kN (استغلال {2}) — ده مؤشر على القص المرن مش فحص الكود — الفحص المعتمد فوق هو Q_ujh مقابل Q_ujmax ({3})',
  'On the elastic shear: Q_beam {0} ≤ {1} kN at a utilisation of {2} ({3})':
      'على القص المرن: ⁦Q_beam⁩ {0} ≤ {1} ⁦kN⁩ باستغلال {2} ({3})',
  'Qucol (the column shear)': '⁦Qucol⁩ (قص العمود)',
  'The detail on the grades the project holds: fcu {0} and fy {1}':
      'التفصيلة على درجات المشروع: ⁦fcu⁩ {0} و ⁦fy⁩ {1}',
  'the code table, page 133{0}': 'جدول الكود، صفحة 133{0}',
  'REVIEW: the hook comes from the assumption "the available is half the column depth", and the real vertical space in a {0} mm beam is more than Ld - the assumption needs a decision: is the bond vertical inside the beam (so it stays straight), or horizontal past the column axis (so it is a hook)?': '⁦REVIEW⁩: الخطاف ناتج عن افتراض «المتاح = نصف عمق العمود»، والفراغ الرأسي الحقيقي في كمرة {0} مم أكبر من ⁦Ld⁩ — الافتراض محتاج قرار: هل التماسك رأسي جوه الكمرة (يبقى على استقامة) ولا أفقي بعد محور العمود (يبقى خطاف)؟',
  'The real hinge': 'المفصل الحقيقي',
  'gap ⁦{0}⁩ mm · x = ⁦{1}⁩ mm · e = ⁦{2}⁩ mm - {3}':
      'فراغ ⁦{0}⁩ مم · x = ⁦{1}⁩ مم · e = ⁦{2}⁩ مم — {3}',
  'An allowable-stress method - from the lecture, not used in the design':
      'طريقة إجهادات مسموحة — من المحاضرة، مش مستخدمة في التصميم',
  'The lecture gives allowable stresses for steel of 0.60 fy in compression and shear (lecture 8, p 31). The design in the app is by design strength (the Egyptian code 203), so this number is for reading only and enters no design calculation.': 'المحاضرة تعطي إجهادات مسموحة للحديد 0.60 ⁦fy⁩ للضغط والقص (محاضرة 8 ص 31). التصميم في البرنامج بالقوة التصميمية (الكود المصري 203)، فالرقم ده للقراءة فقط ولا يدخل في أي حساب تصميم.',
  'The detail needs fcu and fy from the project':
      'التفصيلة محتاجة ⁦fcu⁩ و ⁦fy⁩ من المشروع',
  'Project data': 'بيانات المشروع',
  'Geometry': 'الهندسة',
  'Values read from the project geometry': 'القيم المقروءة من هندسة المشروع',
  'Values read from the project load and wind inputs':
      'القيم المقروءة من مدخلات الأحمال والرياح في المشروع',
  'Inputs and results from the project seismic run':
      'المدخلات والنتائج من حساب الزلازل المحفوظ في المشروع',
  'Heights by floor': 'ارتفاعات الأدوار',
  'Length X': 'الطول في اتجاه X',
  'Length Y': 'الطول في اتجاه Y',
  'X bays': 'عدد البحور في اتجاه X',
  'Y bays': 'عدد البحور في اتجاه Y',
  'Covers': 'الغطاء',
  'Current cover inputs for each member': 'قيم الغطاء الحالية لكل عنصر',
  'Use type': 'نوع الاستخدام',
  'Region': 'المنطقة',
  'Wind load': 'حمل الرياح',
  'Wind exposure class': 'فئة تعرض الرياح',
  'The bearing pressure used by the footing design':
      'قدرة التحمل التي يستخدمها تصميم القواعد',
  'The footing design uses allowable bearing from footing data. The value in soil data is not used by design.':
      'قدرة التحمل المصمم عليها من بيانات القواعد. القيمة المكتوبة في بيانات التربة مش هي اللي التصميم بيستخدمها.',
  'Missing: soil type · groundwater level · foundation level':
      'ناقص: نوع التربة · منسوب المياه الجوفية · منسوب الأساس',
  'Response factor R': 'معامل الاستجابة R',
  'Importance factor': 'معامل الأهمية',
  'Spectral soil type': 'نوع التربة الطيفية',
  'Seismic weight': 'الوزن الزلزالي',
  'Counts from the project geometry and designs':
      'الأعداد من هندسة المشروع وتصميم عناصره',
  'No screen edits this field': 'مفيش شاشة بتعدله',
  'PROJECT DATA / EVERY NUMBER THE PROJECT HOLDS':
      'بيانات المشروع / كل رقم في المشروع',
  'the building the modules design': 'المبنى اللي الموديولات بتصممه',
  'Spans in X': 'البحور في اتجاه X',
  'Spans in Y': 'البحور في اتجاه Y',
  'Storeys': 'عدد الأدوار',
  'Column side': 'قطاع العمود',
  'The plan': 'المسقط',
  'drawn on the grid': 'مرسوم على الشبكة',
  'LEVELS': 'المناسيب',
  'Benchmark': 'الروبير',
  'Benchmark level': 'منسوب الروبير',
  'Backsight': 'قراية الشعاع الخلفي',
  'Ground slope in X': 'ميل الأرض في اتجاه X',
  'Ground slope in Y': 'ميل الأرض في اتجاه Y',
  'MATERIALS AND COVER': 'المواد والغطاء',
  'Concrete f_cu': 'رتبة الخرسانة ⁦f_cu⁩',
  'Steel f_y': 'إجهاد الحديد ⁦f_y⁩',
  'Nominal maximum size': 'أكبر مقاس اسمي',
  'the project’s own': 'بتاع المشروع',
  'Floor live load': 'الحمل الحيوي للأدوار',
  'Roof live load': 'الحمل الحيوي للسطح',
  'Finishes': 'التشطيبات',
  'Slab thickness on the loads page': 'سماكة البلاطة في صفحة الأحمال',
  'The governorate': 'المحافظة',
  'from the place screen': 'من شاشة المكان',
  'V, q, the pressure': 'V، q، الضغط',
  'zone to the base shear': 'من المنطقة للقص القاعدي',
  'THE SOIL': 'التربة',
  'The ground': 'الأرض',
  'Foundations on piles': 'الأساسات على خوازيق',
  'missing': 'ناقص',
  'no project open': 'مفيش مشروع مفتوح',
  'not saved yet': 'لسه متحفظش',
  'last changed {0}': 'آخر تعديل {0}',
  'COMPLETE': 'كامل',
  '{0} MISSING': 'ناقص {0}',
  '{0} of {1} lines have a value': '{0} من {1} سطر لهم قيمة',
  'Every line above is read from the project, not typed here: a value with a door opens the screen that owns it, and an empty line says it is missing rather than printing a zero nobody entered.': 'كل سطر فوق مقروء من المشروع، مش مكتوب هنا: السطر اللي جنبه سهم بيفتح الشاشة اللي بتعدله، والسطر الفاضي بيقول إنه ناقص بدل ما يطبع صفر محدش كتبه.',
  'Every number the project holds, each line a door to its screen':
      'كل رقم في المشروع، وكل سطر بيودي للشاشة اللي بتعدله',
  'MATERIAL COST': 'تكلفة المواد',
  'Enter prices': 'دخل الأسعار',
  '{0} of {1} lines have no price and are not in this total.':
      '{0} من {1} بند مالهمش سعر ومش داخلين في الإجمالي ده.',
  'Gravel': 'الزلط',
  'Brick': 'الطوب',
  'RC concrete': 'خرسانة مسلحة',
  'Reinforcing steel': 'حديد التسليح',
  'Cement': 'أسمنت',
  'Sand': 'رمل',
  'Gravel / dolomite': 'زلط / دولومايت',
  'Bricks': 'طوب',
  'LIVE PLAN': 'المخطط',
  'QUANTITIES': 'الكميات',
  'STEEL BY ELEMENT': 'توزيع الحديد على العناصر',
  'CONCRETE BY ELEMENT': 'توزيع الخرسانة على العناصر',
  '{0} checks computed · {1} pass{2}': '{0} فحص محسوب · {1} مطابق{2}',
  '{0} checks · {1} failing{2}': '{0} فحص · {1} إخفاق{2}',
  '{0} not computed': '{0} مش محسوب',
  // The header's states, one fragment each: a state with no rows in it is left
  // out and the total closes the line.
  '{0} failed': 'فشل \u2066{0}\u2069',
  '{0} under review': 'مراجعة \u2066{0}\u2069',
  '{0} not applicable': 'مش منطبق \u2066{0}\u2069',
  '{0} not checked': 'مش مفحوص \u2066{0}\u2069',
  '{0} silent': 'ساكت \u2066{0}\u2069',
  '{0} passed': 'عدّى \u2066{0}\u2069',
  '{0} rows in all': '\u2066{0}\u2069 صف في الإجمالي',
  'worst first': 'الأخطر الأول',
  // The same sentence doc_l10n carries, in the app's own map: the source line
  // asks tr() for it, and a key that only the document map knows comes back
  // English - which is how an Arabic label ended up in front of an English
  // sentence.
  'this row has no translated note': 'ملاحظة هذا الصف غير مترجمة',
  'limit {0}': 'الحد {0}',
  'required {0}': 'المطلوب {0}',
  'utilisation {0}': 'الاستغلال {0}',
  'computed elements only: {0}': 'العناصر المحسوبة بس: {0}',
  '{0} m³ per footing': '{0} م³ للقاعدة',
  '{0} kg / m³ concrete': '{0} كجم/م³ خرسانة',
  '{0} bags of 50 kg': '{0} شيكارة 50 كجم',
  'Review required ·': 'مراجعة مطلوبة ·',
  'numeric failure': 'إخفاق رقمي',
  'numeric failures': 'إخفاق رقمي',
  'Grid': 'الشبكة',
  'Dimensions': 'الأبعاد',
  'by element': 'بالعنصر',
  '{0} floors · {1} × {2} m · ECP 203/2025':
      '{0} أدوار · {1} × {2} م · ⁦ECP⁩ 203/2025',
  '{0} columns, {1} walls': '{0} عمود، {1} حائط',
  'NOT ASKED': 'مش مطلوب',
  '{0} of {1} check families feed this board{2}':
      '{0} من {1} عائلة فحص بتغذي اللوحة{2}',
  'levels': 'المستويات',
  'chain': 'السلسلة',
  'footing bearing': 'ضغط القاعدة',
  'aggregate': 'الركام',
  'clear spacing': 'التباعد الصافي',
  'column dimension': 'أبعاد العمود',
  'deflection': 'الترخيم',
  'ribbed span': 'البحر المضلع',
  'stability': 'الاتزان',
  'the size cannot be poured with the mesh under it: {0}':
      'المقاس مش هيتصب بالشبكة اللي تحته: {0}',
  'not computed until you enter: {0}': 'مش محسوب لحد ما تدخل: {0}',
  'not implemented in the app: {0} - the clause has not been read, so there is no verdict':
      'مش منفذ في البرنامج: {0} — البند مش مقروء، فمفيش حكم',
  'the size is inside every limit': 'المقاس جوه كل الحدود',
  'current suggestion: {0}. Tap the type you confirm from the quarry report.':
      'الاقتراح الحالي: {0}. اضغط على النوع اللي تأكده من تقرير المحجر.',
  'the fire table is still under review ({0}) - {1} mm is a minimum, and it may come out higher once the table is read': 'جدول الحريق لسه تحت المراجعة ({0}) — {1} مم ده حد أدنى، وممكن يطلع أعلى لما الجدول يتقرأ',
  'section {0}': 'قسم {0}',
  '{0} at {1} - {2}': '{0} عند {1} — {2}',
  'no fire period': 'مفيش مدة حريق',
  '{0} hours': '{0} ساعة',
  '{0} (default)': '{0}، افتراضي',
  '{0} {1}: least column dimension {2} mm': '{0} {1}: أقل بعد للعمود {2} مم',
  'environmental cover from {0} ({1}) - carbonation: the app prints the condition chosen for this element, not every row of the table.': 'الغطاء البيئي من {0} ({1}) — كربنة: التطبيق بيطبع الشرط البيئي المختار للعنصر ده، مش كل صفوف الجدول.',
  'the table\'s footnote: rust risk may be nil in some of these conditions, so this cover is a minimum and not an absolute. This table is for carbonation; chlorides have their own tables ({0}, {1}) and are not supported here.': 'حاشية الجدول: مخاطر الصدأ ممكن تكون معدومة في بعض الظروف دي، فالغطاء هنا حد أدنى مش مطلق. والجدول ده للكربنة؛ الكلوريدات ليها جداول تانية ({0}، {1}) ومش مدعومة في البرنامج.',

  // The stair's own inputs. Both printed in English on the Arabic screen
  // because their keys were never written, and a field whose name is in the
  // other language is how the bearing got read as the wall: the reader had to
  // guess what the number under it meant.
  'Bearing at each end': 'التحمل عند كل طرف',
  'Support width at the landing': 'عرض الركيزة عند البسطة',
  // The two landing-span sentences and the cantilever one: the stair detailing
  // asks for them, and they were missing, so an Arabic row carried an English
  // clause line. The Arabic is the one ar-final carries for the same rows.
  '6-2-1-2-1 to 6-2-1-2-3, on the cantilever moment':
      '6-2-1-2-1 إلى 6-2-1-2-3، على عزم الكابولي',
  'one-way slab design on the landing span, 6-2-1-2-1 to 6-2-1-2-3':
      'تصميم بلاطة اتجاه واحد على بحر البسطة، 6-2-1-2-1 إلى 6-2-1-2-3',
  // The shell, the dashboard and the two engine sentences that were handed to
  // tr() with no entry: each printed English on an Arabic deck because a key
  // table nobody had filled is a table nobody can use.
  'Note': 'ملاحظة',
  'Fail': 'فاشل',
  'This module screen is the next step. Cards, charts and tokens from the dashboard are reusable here.': 'شاشة الوحدة دي هي الخطوة الجاية. الكروت والرسوم وال⁦tokens⁩ من اللوحة تتنفع تتستخدم هنا.',
  'Coming next': 'قادم',
  'Quantities breakdown': 'تفصيل الكميات',
  'ECP 203 / 201 · preliminary': '⁦ECP⁩ 203 / 201 · أولي',
  'ECP 203 / 201 · preliminary, not an execution approval': '⁦ECP⁩ 203 / 201 · أولي، مش اعتماد تنفيذي',
  'Limit': 'الحد',
  'Building elevation': 'منسوب المبنى',
  'Maximum floors allowed for this project': 'أقصى عدد أدوار مسموح للمشروع ده',
  'Not to scale': 'مش على المقياس',
  'LAYERS': 'الطبقات',
  'Bays X': 'بواكي X',
  'Bays Y': 'بواكي Y',
  'Columns / floor': 'أعمدة / دور',
  'Largest column': 'أكبر عمود',
  'Quantity indicators': 'مؤشرات الكميات',
  'Against the usual range for framed buildings': 'مقارنة بالمدى المعتاد للمباني الهيكلية',
  'Above range': 'أعلى من المدى',
  'Below range': 'أقل من المدى',
  'In range': 'داخل المدى',
  'Enter unit prices (EGP)': 'أدخل أسعار الوحدات (ج.م)',
  'RC DESIGN & TAKEOFF': 'تصميم خرسانة وحصر كميات',
  'Development build · not code-verified': 'نسخة تطوير · غير متحقق من الكود',
  'Development build': 'نسخة تطوير',
  'Not code-verified. Review required.': 'غير متحقق من الكود. مراجعة مطلوبة.',
  'Designer': 'المصمم',
  'Toggle theme': 'تبديل الوضع',
  'Notifications': 'الإشعارات',
  'Export report': 'تصدير التقرير',
  'Search modules, elements…': 'ابحث في الوحدات والعناصر…',
  'Structural plan': 'المسقط الإنشائي',
  'Material cost': 'تكلفة المواد',

  // The quantities and materials layer: the bill's five families and the lines
  // under them, the cost card's six materials, the bricks of
  // جدول Tables B146:G151, and the inputs a new project must enter before it
  // has a bill. The English side is the key, so the label a test asserts on is
  // the label the page prints.
  'CONCRETE': 'الخرسانة',
  'FORMWORK': 'الشدات',
  'EARTHWORK': 'الحفر والردم',
  'SETTING OUT': 'التوقيع',
  'Footings, reinforced': 'القواعد المسلحة',
  'Footings, plain (lean)': 'القواعد العادية (النظافة)',
  'Concrete, total': 'إجمالي الخرسانة',
  'Concrete, stair': 'الخرسانة، السلم',
  'Steel, total': 'إجمالي حديد التسليح',
  'Steel, stair': 'الحديد، السلم',
  'Formwork, footings': 'شدات القواعد',
  'Formwork, pile cap': 'شدات قاعدة الخازوق',
  'Formwork, total': 'إجمالي الشدات',
  'Excavation': 'الحفر',
  'Backfill': 'الردم',
  'Footing plan area': 'مساحة القواعد في المسقط',
  'Red brick 25x12x6': 'طوب أحمر 25×12×6',
  'Solid cement 20x10x6': 'طوب أسمنتي مصمت 20×10×6',
  'Hollow 40x20x20': 'طوب أسمنتي مفرغ 40×20×20',
  'Hollow 40x10x20': 'طوب أسمنتي مفرغ 40×10×20',
  'AAC 60x20x25': 'طوب خفيف ⁦AAC⁩ 60×20×25',
  'Hollow red 25x12x12': 'طوب أحمر مفرغ 25×12×12',
  // What a new project has to enter, in his workbook's own words:
  // المدخلات Inputs C71 to C87, C122 and C123.
  'the openings percentage': 'نسبة الفتحات',
  'the external wall brick': 'نوع طوب الحوائط الخارجية',
  'the internal wall brick': 'نوع طوب الحوائط الداخلية',
  'the external wall thickness': 'سمك الحوائط الخارجية',
  'the internal wall thickness': 'سمك الحوائط الداخلية',
  'the wall height': 'ارتفاع الحائط',
  'the internal wall length per square metre':
      'طول الحوائط الداخلية لكل متر مربع من البلاطة',
  'the plaster thickness': 'سمك المحارة',
  'the floor mortar thickness': 'سمك مونة الأرضيات',
  'the sand fill thickness': 'سمك رمل الردم تحت البلاط',
  'the masonry mortar': 'مونة المباني',
  'the plaster mortar': 'مونة المحارة',
  'the concrete mix': 'خلطة الخرسانة',
  // The mix block, المدخلات Inputs C108:C121.
  'the slump class': 'درجة التشغيل (الهبوط)',
  'the maximum aggregate size': 'أقصى مقاس للركام',
  'the standard deviation': 'الانحراف المعياري',
  'the sand percentage': 'نسبة الرمل',
  'the minimum cement content': 'أقل محتوى أسمنت',
  'the cement specific gravity': 'الكثافة النوعية للأسمنت',
  'the sand specific gravity': 'الكثافة النوعية للرمل',
  'the gravel specific gravity': 'الكثافة النوعية للزلط',
  'the sand bulk density': 'الكثافة الظاهرية للرمل',
  'the gravel bulk density': 'الكثافة الظاهرية للزلط',
  'the entrapped air': 'نسبة الهواء المحبوس',
  'the k of f_cm': 'المعامل k في ⁦f_cm⁩',
  'the maximum water/cement ratio': 'أقصى نسبة ماء إلى أسمنت',
  'the admixture percentage': 'نسبة الإضافات',

  'NOT CALCULATED  {0}, so table 4-10 does not exempt this member and cl. 4-3-1-3(d) on p.4-65 requires the calculation: total deflection under all loads not more than L/250 (Eq [4-74], cl. 4-3-1-2 on p.4-63), L/450 for a cantilever (Eq [4-75]), the sustained part times alpha = xi/(1 + 50 mu-prime) (Eq [4-73], xi = 2.00 at five years). {1}, and it is not assumed: enter it in "Sustained share of the live load" on the stair and the row calculates.':
      'مش محسوب — {0}، فجدول 4-10 مش بيعفي العنصر ده والبند 4-3-1-3-1 بيطلب الحساب: الترخيم الكلي تحت كل الأحمال ما يزيدش عن \u2066L/250\u2069 (المعادلة \u2066[4-74]\u2069)، و\u2066L/450\u2069 للكابولي (المعادلة \u2066[4-75]\u2069)، والجزء المستمر مضروب في \u2066alpha = xi/(1 + 50 mu-prime)\u2069 (المعادلة \u2066[4-73]\u2069، \u2066xi = 2.00\u2069 عند خمس سنين). {1}، ومش مفترضة: اكتبها في «نسبة الحمل الحي المستمر» على السلم والسطر يحسب.',
  'No service load: the allowable capacity is a service value and the ultimate load is not one. Q max is {0} kN at the ultimate load. Enter P_s (and M_s when there is a moment); converting P_u is a guessed service load.': 'لا حمل خدمة: القدرة المسموحة قيمة خدمية والحمل النهائي ليس كذلك. أقصى Q هو {0} kN عند الحمل النهائي. أدخل P_s \u2066(و M_s عند وجود عزم)\u2069؛ تحويل P_u حمل خدمة مخمن.',
  'No service pile load, so uplift cannot be read. The ultimate load does not settle it either: uplift is a service phenomenon.': 'لا حمل خدمة على الخازوق، فلا يمكن قراءة الرفع. الحمل النهائي لا يحسمه أيضا: الرفع ظاهرة خدمية.',
  'Tie capacity': 'مقاومة الشداد',
  'Node capacity': 'مقاومة العقدة',
  'Strut angle to the member axis': 'زاوية ميل الضاغط على محور العنصر',
  'the strut is not steeper than 26 degrees to the axis':
      'يجب ألا تقل زاوية ميل الضاغط عن 26 درجة مع محور العنصر',
  'the beam has no concrete or steel grade, and the crack width follows both':
      'الكمرة ملهاش رتبة خرسانة أو صلب، وعرض الشرخ بيتبع الاتنين',
  'the exposure condition is not chosen: Table 4-11 gives four and the app does not pick one':
      'شرط التعرض مش مختار: جدول \u2066(4-11)\u2069 فيه أربعة والتطبيق مابيختارش واحد',
  'Section {0}': 'القسم {0}',
  'the limit {0}': 'الحد {0}',
  'no exposure section is defined: the cover is read from table 4-13 '
          'through it, and the app does not choose one':
      'مفيش فئة تعرض معرّفة: الغطا بيتقرأ من جدول ⁦4-13⁩ عن طريقها، والتطبيق مايختارش واحدة بنفسه',
  'Choose the section': 'اختار فئة التعرض',
  'the design does not run until they are entered':
      'والتصميم مش هيشتغل قبل ما تدخلهم',
  'not there': 'مش موجود',
  'One storey: there is no typical storey to state':
      'دور واحد: مفيش دور متكرر يتكتب',
  'prestressed': 'سابقة الإجهاد',
  'reinforced': 'المسلحة',
  'Exposure condition, Table 4-11':
      'شرط التعرض — جدول \u20664-11\u2069',
  // The refusal, as against the field's label. A refusal that names the item
  // and not the screen sends the reader to look for it in nineteen pages; the
  // words are the label's own so the field he finds is the one he was told
  // about.
  'Exposure condition, Table 4-11 — on the Inputs screen, in the cover card':
      'شرط التعرض — جدول \u20664-11\u2069، في شاشة المدخلات جوه كارت الغطا',
  'the cover — on the Inputs screen, in the cover card':
      'الغطا، في شاشة المدخلات جوه كارت الغطا',
  // Two different questions a reader took for one: the cover's own
  // condition (tables 2-21 to 2-23) and the crack width's (table 4-11).
  'Two questions, two tables, and both are asked':
      'سؤالين من جدولين مختلفين في الكود، والاتنين بيتسألوا.',
  'the limit the crack width is held to': 'الحد اللي بيتقارن بيه عرض الشرخ',
  'Change in inputs': 'غيرها في المدخلات',
  'Not set': 'مش محدد',
  'the service moment is not held, so there is nothing that cracks the section':
      'عزم التشغيل مش مدخل، فمفيش حاجة تشقق القطاع',
  'no crack: the section is at or below its cracking moment (M_cr/M >= 1), so no width was computed; {0}':
      'مفيش شرخ: القطاع عند عزم التشقق أو أقل منه \u2066(M_cr/M >= 1)\u2069، فعرض الشرخ مش محتسب؛ الحد {0}',
  // The two sentences a source carries when the code is silent. They print on
  // a card and in a report, so they live here and the engine passes the key.
  'the code is silent on a plain-concrete layer: chapters 1-9 were mapped and none is about plain concrete. Sized as site practice, not as a code check':
      'الكود ساكت عن طبقة الخرسانة العادية: الأبواب 1..9 اتفحصت ومفيش باب عنها. المقاس عرف تنفيذي، مش فحص كود',
  'the 2025 code has no tank or silo chapter; the previous edition is not in our hands, so its silence is not checked':
      'كود 2025 مالوش باب للخزانات ولا الصوامع؛ والطبعة السابقة مش في إيدينا فسكوتها مش متحقق',
  // The deep-beam notes: a sentence with a number in it, so a slot rather than
  // a fixed string, and both languages here rather than in the engine.
  'l/d = {0} is at or under {1}': '⁦l/d⁩ = {0} عند {1} أو أقل',
  'l/d = {0} is over {1}: an ordinary beam, and the clause does not apply':
      'l/d = {0} أكبر من {1}: كمرة عادية والبند ماينطبقش',
  'q_u = Q_u/\u2066(b g)\u2069 with g = {0} mm, Eq [4-56-أ]; the ceiling is Eq (4-27) times delta_d = {1}, Eq [4-56-ب]':
      'q_u = Q_u/\u2066(b g)\u2069 بحيث g = {0} مم، معادلة [4-56-أ]؛ والسقف هو معادلة (4-27) مضروبة في delta_d = {1}، معادلة [4-56-ب]',
  'Eq (4-29) times delta_dc = {0}, capped at 0.30 sqrt\u2066(f_cu/gamma_c)\u2069, Eq [4-56-د]':
      'معادلة (4-29) مضروبة في delta_dc = {0}، بسقف 0.30 sqrt\u2066(f_cu/gamma_c)\u2069، معادلة [4-56-د]',
  'q_su = q_u - q_cu\u2066(cracked)\u2069, Eq [4-56-ه], capped at 0.23 sqrt\u2066(f_cu/gamma_c)\u2069; split delta_h {0} and delta_v {1}':
      'q_su = q_u - q_cu(المتشققة)، معادلة [4-56-ه]، بسقف 0.23 sqrt\u2066(f_cu/gamma_c)\u2069؛ والتوزيع delta_h {0} و delta_v {1}',
  'the fire table prints the siliceous row apart: 20, 25, 30, 40 and 50 mm at 1, 1.5, 2, 3 and 4 hours, p.2-39':
      'الجدول يطبع صف السيليسي منفصلا: 20، 25، 30، 40، 50 مم عند 1 و1٫5 و2 و3 و4 ساعات؛ ص.2-39',
  'the fire table prints carbonate and medium weight in one row: 20, 25, 30 and 40 mm, p.2-39':
      'الجدول يطبع الكربوناتي ومتوسط الوزن في صف واحد: 20، 25، 30، 40 مم؛ ص.2-39',
  'the column table prints three rows; siliceous is 200, 200, 250, 300, 400 and 450 mm at 30 minutes, 1, 1.5, 2, 3 and 4 hours, so 300 mm at two hours, p.2-41':
      'الجدول يطبع ثلاثة صفوف؛ السيليسي 200، 200، 250، 300، 400، 450 مم عند 30 دقيقة و1 و1٫5 و2 و3 و4 ساعات، يعني 300 مم عند ساعتين؛ ص.2-41',
  'the column table prints the medium-weight row: 200, 200, 250, 250, 300 and 400 mm, so 250 mm at two hours like carbonate, p.2-41':
      'الجدول يطبع صف متوسط الوزن: 200، 200، 250، 250، 300، 400 مم، يعني 250 مم عند ساعتين زي الكربوناتي؛ ص.2-41',
  'the column table prints the carbonate row: 200, 200, 250, 250, 300 and 400 mm, so 250 mm at two hours, p.2-41':
      'الجدول يطبع صف الكربوناتي: 200، 200، 250، 250، 300، 400 مم، يعني 250 مم عند ساعتين؛ ص.2-41',
  'the table prints no column at this fire period; the printed periods are 30 minutes and 1, 1.5, 2, 3 and 4 hours':
      'الجدول لا يطبع عمودا لزمن الحريق المطلوب؛ الأزمنة المطبوعة 30 دقيقة و1 و1٫5 و2 و3 و4 ساعات',
  'the least dimension {0} mm is not below the {1} mm the table asks at {2} hours ({3})':
      'أقل بعد {0} مم لا يقل عن {1} مم المطلوبة عند {2} ساعة ({3})',
  'the least dimension {0} mm is below the {1} mm the table asks at {2} hours ({3}): the section is small, not the cover':
      'أقل بعد {0} مم أقل من {1} مم المطلوبة عند {2} ساعة ({3}) — القطاع نفسه صغير، مش الغطاء',

  // The walls: the bar detail, the seven states, and the extra M-N analysis.
  // The engines carry the English key; the page picks the language.
  ' · Detail: {0} each face - {1} mm2/m a face ({2} mm2/m both faces), the bar >= {3} mm and the spacing <= {4} mm ({5})':
      ' · التفريد: {0} لكل وش — {1} مم²/م للوش ({2} مم²/م للوشين)، القطر ≥ {3} مم والتباعد ≤ {4} مم ({5})',
  ' · No detail: the largest bar of the schedule at {0} mm gives {1} mm2/m a face, short by {2} mm2/m - the wall needs a thicker section or a smaller area':
      ' · مفيش تفريد: أقصى ما يعطيه أكبر سيخ في الجدول عند {0} مم هو {1} مم²/م للوش، ناقص {2} مم²/م — الحائط محتاج سمك أكبر أو مساحة أقل',
  ' · No horizontal detail: the largest bar of the schedule gives {0} mm2/m a face, short by {1} mm2/m':
      ' · مفيش تفريد أفقي: أقصى ما يعطيه أكبر سيخ في الجدول {0} مم²/م للوش، ناقص {1} مم²/م',
  ' · the wall is not seismic, so the ceiling that applies is {1}, and {2} would have asked for {0} mm':
      ' · والحائط مش زلزالي، فالسقف المطبق {1}، و{2} كان هيطلب {0} مم',
  '{8}: the arrangement in the vertical detail row, compared here - the bar {1} mm >= {2} mm and the spacing {3} mm <= {4} mm ({5}) - {6}{7}':
      '{8}: الترتيب اللي في سطر تفريد الرأسي، بيتقارن هنا — القطر {1} مم ≥ {2} مم والتباعد {3} مم ≤ {4} مم ({5}) — {6}{7}',
  '{7}: the arrangement in the horizontal detail row, compared here - the bar {1} mm >= {2} mm and the spacing {3} mm <= {4} mm ({5}) - {6}':
      '{7}: الترتيب اللي في سطر تفريد الأفقي، بيتقارن هنا — القطر {1} مم ≥ {2} مم والتباعد {3} مم ≤ {4} مم ({5}) — {6}',
  'As,h >= {0} % of the section = {1} mm2 ({2} mm2/m) · the bar >= 8 mm and not under a quarter of the vertical bar, and 10 mm for a seismic wall · the spacing <= 200 mm in both':
      'As أفقي ≥ {0}٪ من المقطع = {1} مم² ({2} مم²/م) · القطر ≥ 8 مم ومش أقل من ربع قطر الرأسي، و10 مم للحائط الزلزالي · التباعد ≤ 200 مم في الحالتين',
  'REVIEW: enter H (mm)':
      'REVIEW: ادخل ⁦H⁩، مم',
  'REVIEW: enter Pu (kN)':
      'REVIEW: ادخل Pu \u2066(kN)\u2069',
  'REVIEW: enter Pu, t, L, H and k':
      'REVIEW: ادخل ⁦Pu⁩ وt وL وH وk',
  'REVIEW: enter k':
      'REVIEW: ادخل k',
  'REVIEW: enter rho %':
      'REVIEW: ادخل rho %',
  'REVIEW: enter t (mm)':
      'REVIEW: ادخل ⁦t⁩، مم',
  'REVIEW: enter t and L':
      'REVIEW: ادخل t وL',
  'REVIEW: enter t and L (mm)':
      'REVIEW: ادخل ⁦t⁩ و⁦L⁩، مم',
  'REVIEW: enter t, H and Lf':
      'REVIEW: ادخل t وH وLf',
  'accepted':
      'مقبول',
  'an extra analysis beside the 6-56 row, not a clause; the two are read together':
      'تحليل إضافي جنب سطر 6-56، مش بند من الكود، والاتنين بيتقروا مع بعض',
  'enter Pu, M2 and M1':
      'ادخل ⁦Pu⁩ و⁦M2⁩ و⁦M1⁩',
  'enter rho %':
      'ادخل نسبة التسليح ⁦rho⁩',
  'enter rho % to choose the bar':
      'ادخل نسبة التسليح ⁦rho⁩ لاختيار السيخ',
  'enter rho % to choose the spacing':
      'ادخل نسبة التسليح ⁦rho⁩ لاختيار التباعد',
  'enter t and L':
      'ادخل t وL',
  'enter t, H, Lf and bracing 1 or 2':
      'ادخل t وH و⁦Lf⁩ وتقييد 1 أو 2',
  'enter t, H, k and Pu':
      'ادخل t وH وk و⁦Pu⁩',
  'enter t, L and rho':
      'ادخل t وL و⁦rho⁩',
  'enter t, L, rho and Pu':
      'ادخل t وL و⁦rho⁩ و⁦Pu⁩',
  'enter the concentrated bars at the ends':
      'ادخل أسياخ التركيز عند النهايات',
  'moment capacity against the design moment':
      'سعة العزم مقابل عزم التصميم',
  'place the concentrated bars on the wall plan and enter them':
      'وزع أسياخ التركيز على مخطط الحائط وأدخلها',
  'refused':
      'مرفوض',
  'slenderness against Table 6-13':
      'النحافة مقابل حد الجدول 6-13',
  'the 4 % ceiling on the actual section':
      'الحد الأقصى 4٪ من المقطع الفعلي',
  'the Eq 6-56 capacity against Pu':
      'سعة 6-56 مقابل ⁦Pu⁩',
  'the distributed vertical steel against the seismic floor and 6-5':
      'الرأسي الموزع مقابل الحد الزلزالي والحاكم مع 6-5',
  'the engine places no concentrated bars and reads no corners: the requirement is detailed on the drawing per figure (6-43)':
      'المحرك مش بيوزع أسياخ التركيز ولا بيقرأ الأركان والتقاطعات: الشرط يتفصل على الرسم حسب شكل (6-43)',
  'Vertical detail: {0} each face - {1} mm2/m a face ({2} mm2/m both faces), the bar >= {3} mm and the spacing <= {4} mm ({5})':
      'تفريد الرأسي: {0} لكل وش — {1} مم²/م للوش ({2} مم²/م للوشين)، القطر ≥ {3} مم والتباعد ≤ {4} مم ({5})',
  'No vertical detail: the largest bar of the schedule at {0} mm gives {1} mm2/m a face, short by {2} mm2/m - the wall needs a thicker section or a smaller area':
      'مفيش تفريد رأسي: أقصى ما يعطيه أكبر سيخ في الجدول عند {0} مم هو {1} مم²/م للوش، ناقص {2} مم²/م — الحائط محتاج سمك أكبر أو مساحة أقل',
  'Horizontal detail: {0} each face - {1} mm2/m a face ({2} mm2/m both faces), the bar >= {3} mm and the spacing <= {4} mm ({5})':
      'تفريد الأفقي: {0} لكل وش — {1} مم²/م للوش ({2} مم²/م للوشين)، القطر ≥ {3} مم والتباعد ≤ {4} مم ({5})',
  'No horizontal detail: the largest bar of the schedule gives {0} mm2/m a face, short by {1} mm2/m':
      'مفيش تفريد أفقي: أقصى ما يعطيه أكبر سيخ في الجدول {0} مم²/م للوش، ناقص {1} مم²/م',
  'the horizontal bar against its floor (8 mm or a quarter of the vertical bar)':
      'قطر الأفقي مقابل الحد (8 مم أو ربع قطر الرأسي)',
  'the horizontal bar and spacing under 6-8-3-3-2 (b)':
      'قطر الأفقي وتباعده حسب 6-8-3-3-2 (ب)',
  'the horizontal spacing against the 200 mm ceiling':
      'تباعد الأفقي مقابل سقف 200 مم',
  "cl 6-8-3-3-3 (d), p.6-91: the concentrated vertical bars are tied with stirrups that meet cl 6-8-2-3-2. Of that clause this app holds p.6-87 - read at 300 dpi, its own footer seen, printed page 6-87, PDF 280 - and the part read prints (a) the least side 300 mm and 0.40, (b) 20 d_b, (c) the sum of the columns' moments at least 1.2 times the beams'. It prints no tie spacing. So the spacing is NOT STATED IN THE PART OF THE PAGE WE HAVE, and a concentrated bar with no tie buckles: the rest of p.6-87 is where it would be, and this row will not choose a number the page does not carry.":
      "البند 6-8-3-3-3 (د) ص.٦-٩١: أسياخ التركيز الرأسية بتتربط بكانات بتحقق 6-8-2-3-2. واللي التطبيق معاه من البند ده ص.٦-٨٧ — مقروءة على ٣٠٠ ⁦dpi⁩ والفوتر اتشاف، الصفحة المطبوعة ٦-٨٧، ⁦PDF⁩ ٢٨٠ — والجزء المقروء بيطبع (أ) أصغر بعد ٣٠٠ مم و٠٫٤٠، (ب) ٢٠ ⁦d_b⁩، (ج) مجموع عزوم الأعمدة ≥ ١٫٢ مرة الكمرات. ومفيش فيه تباعد كانات. يعني التباعد غير محدد في الجزء اللي معانا من الصفحة، وسيخ تركيز من غير كانة بيتعرج: باقي ص.٦-٨٧ هو مكانه، والسطر ده مش هيختار رقم مش مطبوع.",
  'the horizontal spacing against the {0} mm ceiling':
      'تباعد الأفقي مقابل سقف {0} مم',
  'the horizontal spacing needs the vertical bar':
      'تباعد الأفقي محتاج قطر الرأسي',
  'enter the vertical bar: 15 d_b sets the horizontal spacing':
      'أدخل قطر الرأسي: 15 مرة قطره هي اللي تحدد تباعد الأفقي',
  'the total vertical steel against 0.50 per cent of A_creq{0}':
      'التسليح الرأسي الكلي مقابل 0.50٪ من ⁦A_creq⁩{0}',
  ' · the seismic floor of 6-8-3-3-1 is {0} mm2 and 6-5 is above it at {1}, so 6-5 governs':
      ' · أرضية 6-8-3-3-1 هي {0} مم² و6-5 أعلى منها عند {1}، فـ6-5 هو الحاكم',
  'the minimum against what the ratio carries':
      'التسليح الأدنى مقابل اللي النسبة بتديه',
  'the vertical bar against the 10 mm floor':
      'قطر الرأسي مقابل حد 10 مم',
  'the vertical bar and spacing under 6-8-3-3-1 (b)':
      'قطر الرأسي وتباعده حسب 6-8-3-3-1 (ب)',
  'the vertical spacing against the {0} ceiling':
      'تباعد الرأسي مقابل سقف {0}',
  'ties are required when the distributed vertical steel is over 1 % of the section':
      'الكانات واجبة لما الرأسي الموزع يزيد عن 1٪ من المقطع',
  'total vertical = distributed + the ends, against 0.40 % of the section':
      'الرأسي الكلي = الموزع + التركيز عند النهايات، مقابل 0٫40٪ من المقطع',
  'Plan drawing': 'الرسمة',
  'Openings': 'الفتحات',
  'rows ({0})': 'الصفوف ({0})',
  'one wall': 'حيطة واحدة',
  'two walls': 'حيطتان',
  'walls (3-10)': 'حيطان',
  'walls (11+)': 'حيطة',
  'one opening': 'فتحة واحدة',
  'two openings': 'فتحتان',
  'openings (3-10)': 'فتحات',
  'openings (11+)': 'فتحة',
  'one piece of furniture': 'قطعة أثاث واحدة',
  'two pieces of furniture': 'قطعتا أثاث',
  'pieces of furniture (3-10)': 'قطع أثاث',
  'pieces of furniture (11+)': 'قطعة أثاث',

  'walls and openings': 'الحيطان والفتحات',
  'X0 (m)': '⁦x0⁩ (م)',
  'Y0 (m)': '⁦y0⁩ (م)',
  'X1 (m)': '⁦x1⁩ (م)',
  'Y1 (m)': '⁦y1⁩ (م)',
  't (mm)': 'السمك، مم',
  'from (m)': 'من بدايتها (م)',
  'width (m)': 'العرض (م)',
  'height (m)': 'الارتفاع (م)',
  'sill (m)': 'منسوب العتبة (م)',
  'SQUARE': 'زاوية قايمة',
  'CLOSE': 'إغلاق',
  'SAME LENGTH': 'نفس الطول',
  'not a number': 'مش رقم',
  'no length': 'مفيش طول',
  'in the wall': 'في الحيطة',
  'drawn, not designed': 'مرسومة، مش متصممة',
  // On a piece of furniture 'drawn, not designed' says nothing: nothing about a
  // desk is designed by this app. What is true of it is that it carries no load
  // and is counted in no quantity.
  'no load, no quantity': 'مفيش عليها أحمال ومش محسوبة في الكميات',
  'not in the quantities': 'مش في الكميات',
  'not in the takeoff yet': 'لسه مش واصلة للحصر',
  'Angle between two walls': 'الزاوية بين حيطتين',
  'Readings': 'قراءات',
  'the shape closes here': 'الشكل هيقفل هنا',
  'its wall was deleted ({0})': 'حيطتها اتحذفت ({0})',
  'outside the wall ({0} m)': 'برة طول الحيطة ({0} م)',
  'this wall is now as long as {0} ({1} m)': 'الحيطة بقت بطول {0} ({1} م)',
  'close to {0} ({1} m) - {2} m out': 'قريبة من {0} ({1} م) - الفرق {2} م',
  'to draw a wall: + then Wall, then drag on the sheet': 'عشان ترسم حيطة: دوس + وبعدين حيطة، وبعدين اسحب على اللوحة',
  'Pick the pen up: drag on the sheet to draw a wall': 'ارفع القلم: اسحب على اللوحة عشان ترسم حيطة',
  'Pen is up: tap to put it down': 'القلم مرفوع: دوس عشان تنزّله',
  'Wall: drag on the sheet': 'حيطة: اسحب على اللوحة',
  'One strip of the panel: the thickness and the two spans as the fields hold them, and no bar the engine has not designed': 'شريحة من البلاطة: السماكة والبحرين زي ما الحقول شايلاهم، ومفيش سيخ لأن المحرك ماشتغلش',
  'Eraser is up: tap to put it down': 'الممحاة مرفوعة: دوس عشان تنزّلها',
  'Pick the eraser up: tap a wall or a piece to delete it': 'ارفع الممحاة: دوس على حيطة أو قطعة عشان تشيلها',
  'Copy it, then tap where it goes': 'انسخها، وبعدين دوس فين تروح',
  'tap where the copy goes': 'دوس فين النسخة تروح',
  'the project has not typed a slab cover, and the stair is detailed to it':
      'المشروع مش كاتب غطا البلاطة، والسلم متفصل على الغطا ده',
  '{0} walls · {1} openings': 'حيطة {0} · فتحة {1}',
  'draw a wall on the canvas and its row appears here':
      'ارسم حيطة على القماش وصفها هيظهر هنا',
  'Delete this wall?': 'تحذف الحيطة دي؟',
  'The row goes, and its openings stay in the project marked as hanging. Undo puts the row back.':
      'الصف بيتشال، وفتحاته تفضل في المشروع معلقة بسببها. وال⁦undo⁩ بيرجع الصف.',
  'Delete the selected wall': 'احذف الحيطة المختارة',
  'Door': 'باب',
  'Window': 'شباك',
  'A whole room': 'أوضة كاملة',
  '3D model': 'المجسم',
  'Square walls: tap to draw any angle': 'حيطان متعامدة: دوس ترسم بأي زاوية',
  // The snaps, one switch each: a snap that cannot be turned off is a prison.
  'Snap to forty-five degrees': 'سناب على ٤٥ درجة',
  'a column stands on a crossing: tap where two grid lines meet':
      'العمود بيقف على تقاطع: دوس على نقطة بتلتقي فيها خطين من الشبكة',
  'that is a column: a beam runs on the span beside it':
      'ده عمود: الكمرة بتمشي على المسافة اللي جنبه',
  'a beam runs between two columns: tap the span between them':
      'الكمرة بتمشي بين عمودين: دوس على المسافة اللي بينهم',
  'Snaps': 'السنابات',
  'a wall snaps to 0 or 90 degrees, so a corner is a right angle':
      'الحيطة بتتسنّب على ٠ أو ٩٠ درجة، فالركن يطلع قايم',
  'a wall snaps to 45 degrees when that is clearly nearer than square':
      'الحيطة بتتسنّب على ٤٥ درجة لما تكون أقرب من القايمة بفرق واضح',
  'the point lands on the nearest 0.25 m of the grid':
      'النقطة بتقف على أقرب ٠٫٢٥ متر في الشبكة',
  'a point near the end of a wall lands exactly on that end':
      'النقطة اللي تقرب من طرف حيطة بتقف على الطرف بالظبط',
  'a point near the middle of a wall lands on the middle':
      'النقطة اللي تقرب من نص حيطة بتقف على النص',
  'a point near a wall lands on the wall itself, not beside it':
      'النقطة اللي تقرب من حيطة بتقف على الحيطة نفسها مش جانبها',
  'the wall being drawn takes the length of the wall it faces':
      'الحيطة اللي بترسمها بتاخد طول الحيطة اللي مقابلها',
  'the run closes into a room when it comes back to where it started':
      'الرسمة بتتقفل أوضة لما ترجع لنفس النقطة اللي بدأت منها',
  'Generate the grid from the drawing': 'ولّد الشبكة من الرسمة',
  'Generate': 'ولّد',
  'the drawing gives {0} lines one way and {1} the other, and {2} crossings':
      'الرسمة بتدي {0} خط في اتجاه و{1} في الاتجاه التاني، و{2} تقاطع',
  'these lines are in the model and not in the drawing, and they stay':
      'الخطوط دي في الموديل ومش في الرسمة، وهتفضل زي ما هي',
  'the drawing has no grid in it yet: draw two walls that cross':
      'الرسمة لسه مفيهاش شبكة: ارسم حيطتين بيتقاطعوا',
  '45 DEGREES': '٤٥ درجة',
  'Square walls: hold the angle': 'حيطان قايمة: امسك الزاوية',
  'Snap to the grid': 'سناب على الشبكة',
  'Snap to wall ends': 'سناب على أطراف الحيطان',
  'Snap to the middle of a wall': 'سناب على نص الحيطة',
  'Snap onto a wall': 'سناب على الحيطة نفسها',
  "Match the opposite wall's length": 'خلي طول الحيطة زي اللي مقابلها',
  'Close the shape on its first point': 'اقفل الشكل على أول نقطة',
  'Any angle: tap to hold walls square': 'أي زاوية: دوس تخلي الحيطان متعامدة',
  'Desk': 'مكتب',
  'Chair': 'كرسي',
  'Turn it a quarter turn': 'لفه ربع لفة',
  'Delete the selected item': 'احذف العنصر المختار',
  'hold a wall first: a door is cut in a wall':
      'امسك حيطة الأول: الباب بيتقطع في حيطة',
  'the wall is {0} m and the opening is {1} m': 'الحيطة {0} م والفتحة {1} م',
  'furniture': 'أثاث',
  'Items': 'العناصر',
  'x (m)': 'x (م)',
  'y (m)': 'y (م)',
  'angle (deg)': 'الزاوية، درجة',
  'Measure between two points': 'قيس بين نقطتين',
  'on a wall': 'على جسم حيطة',
  'Bed': 'سرير',
  'Sofa': 'كنبة',
  'Wardrobe': 'دولاب',
  'Dining table': 'ترابيزة سفرة',
  'Kitchen counter': 'كاونتر مطبخ',
  'Sink': 'حوض',
  'WC': 'قاعدة حمام',
  'Bathtub': 'بانيو',
  'in a wall or a door swing': 'جوه حيطة أو في مسار باب',
  'against a wall': 'لازق في حيطة',
  'hold a wall first: an offset is drawn beside it':
      'امسك حيطة الأول: الإزاحة بتترسم جانبها',
  'offset {0} beside itself': 'إزاحة {0} جانب نفسه',
  'distance in metres': 'المسافة بالمتر',
  'Offset to the left': 'إزاحة للشمال',
  'Offset to the right': 'إزاحة لليمين',
  'the distance must be a number above zero': 'المسافة لازم رقم أكبر من صفر',
  'Offset the selected wall': 'إزاحة الحيطة المختارة',
  'Cut a wall back to this one': 'اقص حيطة على الحيطة دي',
  'Grow a wall until it reaches this one': 'طول حيطة لحد الحيطة دي',
  'Wall tools': 'أدوات الحيطة',
  'this is the wall it grows to: tap the wall that is too short':
      'دي الحيطة اللي بتطول عليها: دوس على الحيطة القصيرة',
  'it does not reach the held wall even if it grows, so nothing changed':
      'مش هتوصل للحيطة الممسوكة حتى لو اتمددت، فمفيش حاجة اتغيرت',
  'this is the wall you are cutting back to: tap the wall that goes':
      'دي الحيطة اللي بتقص عليها: دوس على الحيطة اللي هتتشال',
  'these two do not cross inside the wall, so there is nothing to cut':
      'الاتنين مش بيتقاطعوا جوه الحيطة، فمفيش حاجة تتقص',

  'Project': 'المشروع',
  'Sheet': 'اللوحة',
  'Scale': 'المقياس',
  'NOT TO SCALE': 'بدون مقياس',
  'Rev': 'الإصدار',
  'Date': 'التاريخ',
  'NOTES': 'ملاحظات',
  'HOW EACH NUMBER WAS MADE': 'إزاي كل رقم اتكوّن',
  'page visited, text not copied': 'الصفحة اتزارت والنص مش منقول',
  'every step the run took, with the clause and the page behind it': 'كل خطوة المشوار عملها، وجنبها البند والصفحة',
  'BAR SCHEDULE': 'جدول حديد التسليح',
  'GENERAL BAR SCHEDULE': 'جدول تسليح عام',
  'WALL DETAILS': 'تفاصيل الحوائط',
  'STAIR DETAILS': 'تفاصيل السلم',
  'COMBINED FOOTING': 'قاعدة مشتركة',
  'PILE CAP': 'قاعدة خازوق',
  'PILE CAP DETAILS': 'تفاصيل قاعدة الخازوق',
  'Piles are not drawn on this sheet: the pile layout is S-04.':
      'الخوازيق مش مرسومة على اللوحة دي: توزيع الخوازيق في ⁦S-04.⁩',
  'FOUNDATION -1.500': 'الأساس -1.500',
  'All dimensions in millimetres unless stated otherwise.':
      'كل الأبعاد بالمليمترات إلا إذا ذكر غير ذلك.',
  'Concrete grade f_cu = 30 N/mm2, steel f_y = 400 N/mm2.':
      // No equation inside an Arabic sentence: the symbol stands in brackets at
      // the end of its clause and the value and the unit are Arabic before it.
      // Nothing here needs a reader's bidi to be right.
      'رتبة الخرسانة 30 نيوتن/مم² \u2066(f_cu)\u2069، والحديد 400 نيوتن/مم² \u2066(f_y)\u2069.',
  'Bar marks refer to the schedule on the right of this sheet.':
      'أرقام أسياخ الحديد تقرأ من الجدول على يمين اللوحة.',


  'the wall table prints three rows by reinforcement ratio and one cover row, 30 minutes to 4 hours, p.2-41':
      'جدول الحوائط يطبع ثلاثة صفوف بنسبة التسليح وصفا للغطاء، من 30 دقيقة إلى 4 ساعات؛ ص.2-41',
  'not permitted':
      'غير مسموح',
  'the fire table prints a dash: this section is not permitted at this rating':
      'جدول 2-26: شرطة — القطاع مش مسموح بالتصنيف ده',
  'the governing cover is not computed: {0} is not set':
      'الغطاء الحاكم مش محسوب: {0} مش محدد',
  'the rows these choices move claim no cover: {0} is not set':
      'الصفوف اللي بتتحرك بالاختيارات دي مش بتدعي غطا: {0} مش محدد',
  'Crack width  w_k': 'عرض الشرخ  \u2066w_k\u2069',
  'the check was refused': 'الفحص مرفوض',
  'against the crack-width limit ': 'مقابل حد عرض الشرخ ',
  'crack width limit': 'حد عرض الشرخ',
  'FLEXURE': 'الانحناء',
  'CRACKING': 'الشروخ',
  'Beam support': 'ارتكاز الكمرة',
  'Prestressing': 'سابقة الإجهاد',
  'carbonate or medium weight': 'كربوناتي أو متوسط الوزن',
  '{0} — the tables print no row for it':
      '{0} — الجدول مفيهوش صف للمدة دي',
  "the fire table prints no row at {0} h: half an hour takes 100 mm, the one-hour band's cover, as this app's decision":
      'جدول الحريق مالوش صف عند {0} ساعة: نص ساعة بتاخد 100 مم — غطا شريحة الساعة — وده قرار التطبيق',
  "the fire table prints no row at {0} h for {1}: half an hour takes 100 mm, the one-hour band's cover, as this app's decision":
      'جدول الحريق مالوش صف عند {0} ساعة في: {1} — نص ساعة = 100 مم من شريحة الساعة، قرار التطبيق',
  'Plan length': 'طول المسقط',
  'Plan width': 'عرض المسقط',
  'THE GATES': 'البوابات',
  'THE SHARE OF EACH ELEMENT': 'نصيب كل عنصر من القوة',
  '8-7-3-2-3 item 5, p.137: the storey force over the elements by their own stiffness, not equally':
      'البند 8-7-3-2-3 فقرة (5) ص.137: القوة الأفقية للدور تتوزع على العناصر حسب جساءتها الفعلية، مش بالتساوي',
  'No building is open': 'مفيش مبنى مفتوح',
  'The concrete and steel grades are not entered': 'رتبة الخرسانة ورتبة الحديد مش مدخلة',
  'The seismic run produced no case': 'تشغيل الزلازل مطلعش حالة',
  'No element resists a push in this direction': 'مفيش عنصر يقاوم دفع في الاتجاه ده',
  'a wall\'s stiffness is not in this distribution: it is not a member of the frame, and a share handed to it would leave the frame carrying 0.1 % of the force with nothing designed for the other 99.9 %. The frame takes the whole force, which is conservative for the frame, and the wall is not designed':
      'جساءة الحيطة مش داخلة التوزيع ده: الحيطة مش عضو في الإطار، ولو أديناها نصيب، الإطار هيشيل 0.1% من القوة ومفيش حاجة متصممة على ال99.9% الباقية. الإطار بياخد القوة كلها، وده محافظ للإطار، والحيطة مش متصممة',
  'delta = 1 + 0.6 [x/Le] is not applied: the space frame adds the accidental torsion M_ti = e_ai F_i of 8-7-3-2-4 item 1, and item 2 offers delta only where no more accurate method is available':
      'معامل التكبير δ = 1 + 0.6 \u2066[x/Le]\u2069 مش مطبق: النموذج الفراغي بيضيف عزم اللي الإضافي M_ti = e_ai·F_i من البند 8-7-3-2-4 فقرة (1)، وفقرة (2) بتسمح بδ بس لما مفيش طريقة أدق متاحة',
  'asked, and it did not stop the run': 'عدت',
  'the run stopped above it, so it was not asked': 'مش متسألة',
  'height': 'ارتفاع',
  'drift': 'إزاحة',
  'The frame is solved under gravity alone: no lateral load is applied, so the sway and the widening of the bay are not measured. A zero here would be the absence of a measurement printed as one.':
      'الإطار بيتحل بالجاذبية بس: مفيش حمل جانبي بيتطبق، فالإزاحة الأفقية '
      'واتساع الباكية مش مقاسين. الصفر هنا يبقى غياب قياس مطبوع كإنه قياس.',
  'Beam axis to the column centre': 'محور الكمرة لمركز العمود',
  'CODE, p.4-50': 'الكود، ص. \u20664-50\u2069',
  'Column width': 'عرض العمود',
  'Dead load': 'الحمل الدائم',
  'Frame height': 'ارتفاع الإطار',
  'A flat slab is not permitted inside a frame of adequate ductility':
      'لا يسمح باستخدام البلاطات المسطحة في الإطارات ذات المطاولية الكافية',
  'Equation (B-1) for structures up to 60 m high':
      'المعادلة \u2066⁦(B-1)⁩\u2069 للمنشآت حتى ارتفاع 60 مترا',
  'For 0.20 < θ ≤ 0.30 the analysis must be a (P-Δ) analysis':
      'في حالة 0.20 < θ ≤ 0.30 يجب التحليل بطريقة \u2066⁦(P-Δ)⁩\u2069',
  'R for moment-resisting frames: 7.0 adequate · 5.0 limited':
      'R للإطارات المقاومة للعزوم: 7.0 كافية · 5.0 محدودة',
  'Roof joint: one column below the joint, so ΣM_c = the column capacity = {0} kN·m. The axial compression {1} of A_g f_cu is above 0.04, so the condition is required: ΣM_c = {2} kN·m against 1.2 × ΣM_g = {3} kN·m.':
      'وصلة سطح: عمود واحد تحت العقدة، فΣ⁦M_c⁩ = سعة العمود = {0} ك⁦N.⁩م. الضغط المحوري {1} من ⁦A_g⁩ ⁦f_cu⁩ فوق 0٫04، فالشرط مطلوب: Σ⁦M_c⁩ = {2} ك⁦N.⁩م مقابل 1٫2 × Σ⁦M_g⁩ = {3} ك⁦N.⁩م.',
  'Seismic zones — table (8-2-a) and the map, figure (8-1) p.118':
      'المناطق الزلزالية — جدول \u2066⁦(8-2-a)⁩\u2069 وخريطة شكل (8-1) p.118',
  'The axial compression {1} of A_g f_cu is above 0.04, so the condition is required: ΣM_c = {2} kN·m against 1.2 × ΣM_g = {3} kN·m.':
      'الضغط المحوري {1} من ⁦A_g⁩ ⁦f_cu⁩ فوق 0٫04، فالشرط مطلوب: Σ⁦M_c⁩ = {2} ك⁦N.⁩م مقابل 1٫2 × Σ⁦M_g⁩ = {3} ك⁦N.⁩م.',
  'The beam axis to the centre of the column section ≤ a quarter of the column dimension, measured perpendicular to the beam axis':
      'المسافة بين محور الكمرة ومنتصف قطاع العمود ≤ ربع بعد العمود',
  'The beam axis to the column centre ≤ a quarter of the column dimension':
      'المسافة بين محور الكمرة ومنتصف العمود ≤ ربع بعد العمود',
  'The beam capacities, the axial load, the gross area or f_cu is missing, and equation [6-62] needs all four.':
      'مقاومة الكمرات أو الحمل المحوري أو مساحة المقطع الإجمالية أو ⁦f_cu⁩ ناقصة، والمعادلة [6-62] محتاجة الأربعة.',
  'The beam width ≤ the smaller of (column width + beam depth) and twice the column width':
      'عرض الكمرة ≤ الأقل من (عرض العمود + عمق الكمرة) أو ضعف عرض العمود',
  'The beam width ≤ the smaller of column width + beam depth, or twice the column width':
      'عرض الكمرة ≤ الأقل من (عرض العمود + عمق الكمرة) أو ضعف عرض العمود',
  'The column depth along the beam is not less than twenty times the largest bar':
      'بعد العمود في اتجاه الكمرة لا يقل عن 20 مثل قطر أكبر سيخ',
  'The design spectrum is not sufficient for a base-isolated or damped structure':
      'الطيف التصميمي غير كاف لمنشآت ذات قواعد مطاطية أو مخمدات',
  'The frame is not declared seismic-resisting, so clause 6-8-2-1 does not apply to it: without a ductility grade there is no verdict on its geometry, and no passing by silence.':
      'الإطار مش معلن إنه مقاوم للزلازل، فالبند \u20666-8-2-1\u2069 مش موجه له. من غير إعلان المطاولة مفيش حكم على هندسته، ومفيش تمرير بالصمت.',
  'The least side of the column section is not less than 300 mm':
      'أصغر بعد في قطاع العمود لا يقل عن 300 مم',
  'The period from an analysis may not exceed 1.2 × the (B-1) value':
      'T من التحليل يجب ألا يزيد عن 1.2 × قيمة \u2066⁦(B-1)⁩\u2069',
  'The period must come with a participating mass above 90 %':
      'الزمن الدوري يجب أن يحقق كتلة مشاركة أكبر من 90٪',
  'The ratio of the least side to the greatest is preferably not less than 0.40':
      'يفضل ألا تقل نسبة أصغر بعد إلى أكبر بعد عن 0٫40',
  'The simplified method is permitted only for a building regular in both plans':
      'الطريقة المبسطة مسموحة للمنتظم في المسقطين فقط',
  "The spectrum's last equation ends at T ≤ 4 s":
      'آخر معادلة للطيف تنتهي عند T ≤ 4 ثانية',
  'T₁ ≤ 4T_C, or T₁ ≤ 2.0 s':
      'T₁ ≤ ⁦4T_C⁩ أو T₁ ≤ 2.0 ثانية',
  'a storey row with a number missing':
      'صف دور فيه رقم ناقص',
  'cl 6-8-2-1(a) p.6-81: needs the column dimension perpendicular to the beam axis. It was not held, so no limit is printed.':
      'cl ⁦6-8-2-1⁩(أ) ص.⁦6-81⁩: محتاج بعد العمود العمودي على محور الكمرة. مش متاح، فمفيش حد مطبوع.',
  'cl 6-8-2-1(a) p.6-81: the distance between the beam axis and the centre of the column section may not exceed a quarter of the column dimension perpendicular to the beam axis. **The model cannot hold a column offset from the beam axis** — beams sit on grid lines and columns on their intersections, so the distance is zero by construction and not by check. The condition is not met, and it is not checkable until the offset has an input.':
      'cl ⁦6-8-2-1⁩(أ) ص.⁦6-81⁩: الشرط إن المسافة بين محور الكمرة ومنتصف قطاع العمود ما تزيدش على ربع بعد العمود في الاتجاه العمودي على المحور. **الموديل مابيمثلش إزاحة عمود عن محور الكمرة** — الكمرات على خطوط الشبكة والأعمدة على تقاطعاتها، فالمسافة صفر بالبناء ومش بالفحص. الشرط مش متحقق، هو مش قابل للفحص لحد ما يبقى فيه مدخل للإزاحة.',
  'cl 6-8-2-1(a) p.6-81: the distance {0} against {1} = a quarter of the column dimension {2} measured perpendicular to the beam axis — figure {3} p.6-82.':
      'cl ⁦6-8-2-1⁩(أ) ص.⁦6-81⁩: المسافة {0} مقابل {1} = ربع بعد العمود {2} في الاتجاه العمودي على محور الكمرة — شكل {3} ص.⁦6-82⁩.',
  'cl 6-8-2-1(b) p.6-81: needs the beam width, the beam depth and the column dimension perpendicular to the beam axis. One of them was not held, so no limit is printed rather than a limit with a guessed term in it.':
      'cl ⁦6-8-2-1⁩(ب) ص.⁦6-81⁩: محتاج عرض الكمرة وعمقها وبعد العمود العمودي على محور الكمرة. واحد منهم مش متاح، فمفيش حد مطبوع بدل حد فيه رقم متخمن.',
  'cl 6-8-2-1(b) p.6-81: the beam width {0} against {1}, the lesser of {2} and {3} — governing: {5} · the column dimension used is the one perpendicular to the beam axis «the beam on axis {6}»':
      'cl ⁦6-8-2-1⁩(ب) ص.⁦6-81⁩: عرض الكمرة {0} مقابل {1} = الأقل من {2} و{3} — الحاكم: {4} · بعد العمود المستخدم هو العمودي على محور الكمرة «الكمرة على محور {6}»',
  'cl 6-8-2-1(b) p.6-81: the beam width {0} against {1}, the lesser of {2} and {3} — governing: {5} · the column dimension used is the one perpendicular to the beam axis «the beam on axis {6}» · this frame is outside 6-8-2, so its ductility level and its R are not established, and the app must not design it silently':
      'cl ⁦6-8-2-1⁩(ب) ص.⁦6-81⁩: عرض الكمرة {0} مقابل {1} = الأقل من {2} و{3} — الحاكم: {4} · بعد العمود المستخدم هو العمودي على محور الكمرة «الكمرة على محور {6}» · الإطار ده بره ⁦6-8-2⁩، فمستوى المطاولة وقيمة R مش مثبتين له، والتطبيق مش المفروض يصممه في صمت',
  'column end zone: 15 phi capped at 200 mm, 100 mm at the end':
      'منطقة نهاية العمود: 15 قطر سيخ بحد أقصى 200 مم، و100 مم عند الطرف',
  'regularity in elevation':
      'انتظام المسقط الرأسي',
  'regularity in plan':
      'انتظام المسقط الأفقي',
  "the building's use (residential / general / long-term loads) — it sets ψ_EI, α and γ_I":
      'نوع المنشأ (سكني / عام / طويل الأحمال) — يغذي ψ⁦_EI⁩ وα وγ⁦_I⁩',
  'the ductility level (adequate / limited / less than limited)':
      'مستوى المطاولة (كافية / محدودة / أقل من المحدودة)',
  'the importance group':
      'مجموعة الأهمية',
  'the participating mass ratio':
      'نسبة الكتلة المشاركة',
  'the period from the analysis':
      'الزمن الدوري من التحليل',
  'the soil class':
      'فئة التربة',
  'the spectrum type, (1) or (2)':
      'نوع الطيف (1) أو (2)',
  'the storeys with their loads':
      'أدوار المبنى بأحمالها',
  'the structural system':
      'النظام الإنشائي',
  'ΣM_c is not less than 1.2 ΣM_g where the axial compression exceeds 0.04 A_g f_cu':
      'Σ⁦M_c⁩ لا تقل عن 1٫2 Σ⁦M_g⁩ حيث الضغط المحوري > 0٫04 ⁦A_g⁩ ⁦f_cu⁩',
  'θ = P_tot d_r / (V_tot h) at every storey':
      'θ = P_tot d_r / \u2066(V_tot h)\u2069 لكل الأدوار',
  'θ is not permitted to exceed 0.30':
      'غير مسموح أن يزيد المعامل θ عن 0.30',
  'Frames resisting in this direction': 'عدد الإطارات المقاومة في الاتجاه ده',
  'column groups': 'مجموعة أعمدة',
  'Column groups': 'مجموعات الأعمدة',
  'groups': 'مجموعات',
  'settled': 'استقرت',
  'not settled': 'ماستقرتش',
  'beam.refusal.grades': 'رتب الخرسانة والحديد مش مدخلة {0}، وعمق المقطع والحديد بيتحسبوا منها. أدخل الرتب في المشروع والصفحة دي تتصمم لوحدها.',
  'beam.refusal.loads': 'الأحمال مش مدخلة، فمفيش حمل يتصمم عليه الخط.',
  'beam.refusal.cover': 'الغطا الخرساني مش مدخل، وعمق المقطع ومواضع الحديد بتتحسب منه. أدخل الغطا في المشروع والصفحة دي تتصمم لوحدها.',
  'beam.refusal.coverSection': 'قسم التعرض اللي الغطا بيتقرا بيه مش مذكور، فالغطا اللي الخط ده بيتصمم عليه مفيش له جدول يتقرا. حدّد القسم في المشروع والصفحة دي تتصمم لوحدها.',
  'element.refusal.grades': 'رتب الخرسانة والحديد مش مدخلة، وكل تصميم في المبنى بيبدأ منها. أدخل الرتب في المشروع والعناصر دي تتصمم لوحدها.',
  'Consistency: the storey forces add up to the base shear': 'اتساق: مجموع قوى الأدوار بيساوي قاعدة القص',
  'Frames resisting in X, of the lines the grid draws': 'إطارات مقاومة في X من خطوط الشبكة',
  'Frames resisting in Y, of the lines the grid draws': 'إطارات مقاومة في Y من خطوط الشبكة',
  'the number of frames resisting in this direction': 'عدد الإطارات المقاومة في الاتجاه ده',
  'CODE-VERIFIED': 'متحقق من الكود',
  'STAIR {0} SECTIONS (mm)': 'قطاعات السلم {0}، مم',
  '{0} FLIGHT {1} x {2} WAIST {3} WIDTH {4}': '{0} شاحط {1} × {2} سماكة الشاحط {3} العرض {4}',
  'THETA {0} deg RISE {1} RUN {2} GOING {3} RISER {4}': 'θ = {0} درجة القائمة {1} النائمة {2} النائمة {3} القائمة {4}',
  'BOTTOM {0} COVER {1}': 'السفلي {0} الغطاء {1}',
  'The 2025 print has no design clause for stairs: the flight is a one-way solid slab under 6-2-1-1-1, 6-2-1-2 and 6-2-1-3.': 'طبعة 2025 مفيهاش بند تصميم للسلالم: الشاحط بلاطة مصمتة باتجاه واحد تحت \u20666-2-1-1-1\u2069 و\u20666-2-1-2\u2069 و\u20666-6-2-1-3\u2069.',
  'from the grid': 'من الشبكة',
  'Beam lines': 'خطوط الكمرات',
  'spans': 'بحور',
  'bays': 'باكيات',
  'Slab panels': 'بلاطات',
  'X direction': 'اتجاه X',
  'Y direction': 'اتجاه Y',
  'panel one': 'بلاطة',
  'two panels': 'بلاطتين',
  'panels': 'باكيات',
  'panel many': 'بلاطة',
  'project': 'مشروع',
  'Client': 'العميل',
  'Materials': 'المواد',
  'The bill reads these, and nothing else': 'الحصر بيقرا الأرقام دي، ومش بيقرا غيرها',
  'Openings percentage': 'نسبة الفتحات',
  'External wall thickness': 'سماكة الحيطة الخارجية',
  'Internal wall thickness': 'سماكة الحيطة الداخلية',
  'Wall height, for the quantities': 'ارتفاع الحيطة، للحصر',
  'Internal wall per m2 of floor': 'طول الحيطة الداخلية لكل م² أرضية',
  'Plaster thickness': 'سماكة المحارة',
  'Floor mortar thickness': 'سماكة مونة الأرضية',
  'Sand fill thickness': 'سماكة الدفان',
  'Brick waste': 'هالك الطوب',
  'External wall brick': 'طوب الحيطة الخارجية',
  'Internal wall brick': 'طوب الحيطة الداخلية',
  'Masonry mortar': 'مونة المباني',
  'Plaster mortar': 'مونة المحارة',

  'the numbers every element shares': 'الأرقام اللي كل العناصر بتشترك فيها',
  'every value is entered': 'كل القيم مدخلة',
  'Concrete grade': 'رتبة الخرسانة',
  'Steel grade': 'رتبة الحديد',
  'Bar diameter': 'قطر حديد التسليح',
  'bay': 'باكية',
  'bay one': 'بحر',
  'two bays': 'بحرين',
  'bay many': 'بحرا',
  'group one': 'مجموعة',
  'beam line one': 'خط كمرات',
  'two beam lines': 'خطي كمرات',
  'beam line few': 'خطوط كمرات',
  'beam line many': 'خط كمرات',
  'two groups': 'مجموعتين',
  'group many': 'مجموعة',
  'column one': 'عمود',
  'two columns': 'عمودين',
  'column many': 'عمودا',
  'floor one': 'دور',
  'two floors': 'دورين',
  'floor many': 'دورا',
  'the side the design starts from': 'المقاس اللي التصميم بيبدأ منه',
  'the width the design starts from': 'العرض اللي التصميم بيبدأ منه',
  'not defined': 'مش محدد',
  // The last chip on a row of choices: it does not choose a value, it opens the
  // field where a value that is not on the list is typed.
  'Custom': 'مخصص',
  'take off': 'شيله',
  'put back': 'رجعه',
  'taken off the model': 'مشيل من الموديل',
  'per storey': 'للدور',
  'Stirrup spacing': 'تباعد الكانة',
  'The sheet holds these eight': 'الشيت فيه تمن مدخلات',
  'not said': 'مش مذكورة في الشيت',
  'the building and its loads': 'المبنى وأحماله',
  'model.loadsMissing': 'المشروع ناقصه {0}',
  'model.loadConflict': 'حمل التصميم والأحمال مش متفقين: {0}',
  'seismic.need.soil': 'فئة التربة — بتحدد معاملات التربة و⁦Sd⁩',
  'seismic.need.spectrum': 'نوع الطيف (1) أو (2) — بيحدد عوامل التربة و⁦Sd⁩',
  'seismic.need.importance': 'مجموعة الأهمية — بتحدد ⁦gamma_I⁩',
  'seismic.need.safaga': 'الموقع جنوب سفاجة داخل 40 كم — بيرفع ⁦ag⁩ لأرضية 0٫15',
  'seismic.need.coast': 'القرب من ساحل البحر المتوسط — بيضيف طيف النوع التاني للمقارنة',
  'seismic.need.flatSlab': 'وجود بلاطة مسطحة في النظام — بتفعل رفض 6-8-2-3 مع المطاولية الكافية',
  'seismic.need.driftFixed': 'العناصر المثبتة اللي مش بتتفاعل — بتغير حد الترخيم حسب البند 8-8-3-2',
  'bar_db': 'قطر حديد التسليح',
  'columns.missing.fcu': 'رتبة الخرسانة ⁦f_cu⁩',
  'columns.missing.fy': 'رتبة الحديد ⁦f_y⁩',
  'columns.missing.cover': 'الغطاء الخرساني للأعمدة',
  'columns.missing.barDia': 'قطر حديد التسليح',
  'The grid': 'الشبكة',
  '5 · 5 · 6': '5 · 5 · 6',
  'What each column carries': 'كل عمود شايل إيه',
  'no load on this column': 'مفيش حمل على العمود ده',
  'Tributary areas sum to': 'مساحات التحميل مجموعها',
  'against a plan of': 'مقابل مسطح',
  'slab.cover.durabilityNotSet': 'مش محدد في المشروع ده',
  'slab.cover.chainNotResolved': 'سلسلة الغطاء مش محلولة',
  'slab.cover.fireRequirement': 'الغطاء \u2066≥\u2069 المطلوب لفترة الحريق',
  'slab.cover.durabilityRequirement': 'الغطاء \u2066≥\u2069 المطلوب للدوام',
  'slab.cover.bothLegs': 'الغطاء \u2066≥\u2069 الأكبر بين الظروف البيئية والحريق',
  'slab.cover.oneLegUnknown': 'الغطاء \u2066≥\u2069 الأكبر بين الظروف البيئية والحريق، ورجل واحدة مش محددة',
  'columns.missing.floors': 'عدد الأدوار',
  'columns.missing.hGround': 'ارتفاع الدور الأرضي',
  'columns.missing.hTypical': 'ارتفاع الدور المتكرر',
  'columns.missing.beamDepth': 'عمق أعمق كمرة',
  'footings.skipped.noColumns': 'القواعد اتخطت: مفيش أعمدة على الشبكة تتصمم عليها.',

  "A number that decides every element is entered here. A number that belongs to one element is entered on that element's screen.": 'أي رقم بيأثر على كل العناصر بيتكتب هنا. وأي رقم بيخص عنصر واحد بيتكتب في شاشة العنصر ده.',
  // --- the report action's steps ------------------------------------------
  // What the report was doing when it stopped. The engineer reads this line in
  // the app, so it is the app's language and not the sheet's.
  // The aggregate's scale bar: a reference cube and a grain, each with its
  // size, on the drawing that shows what the mix is made of.
  'reference cube {0} mm': 'مكعب مرجعي {0} مم',
  'grain {0} mm': 'حبيبة {0} مم',
  'building the page': 'بناء الصفحة',
  'finding the app documents folder': 'البحث عن مجلد مستندات التطبيق',
  'making the reports folder': 'إنشاء مجلد التقارير',
  'writing the PDF': 'كتابة ملف ⁦PDF⁩',
  'The seismic storey table has an incomplete row ({0}). A missing number is not zero: zero reduces the weight and the base shear without showing it, so the run stops until it is written — and if zero is meant, write it.':
      'جدول الأحمال الزلزالية فيه صف مش مكتمل ({0}). الرقم الغايب مش صفر: الصفر بيقلل الوزن والقص القاعدي من غير ما يبان، فالحساب واقف لحد ما يتكتب — ولو الصفر مقصود، اكتبه.',
  'storey {0}: incomplete': 'صف {0}: ناقص',
  'storey {0}: {1} not entered': 'صف {0}: {1} مش مدخل',
  // The stability note's fallback: the check ran on 0.90D alone because the
  // vertical component could not be formed. seismic_engine.dart prints it.
  'Overturning and sliding are computed on 0.90D alone: the vertical component was not formed (no spectrum type or no ground acceleration). 8-8-2-4 p.151 asks for 0.90D - E_v, and the number here is higher than that one.':
      'الانقلاب والانزلاق محسوبين على ⁦0.90D⁩ لوحدها: المركبة الرأسية مش مكونة (النوع الطيفي أو العجلة مش مدخلين). التركيبة اللي البند 8-8-2-4 ⁦p.151⁩ بيطلبها هي ⁦0.90D⁩ − ⁦E_v⁩، والرقم هنا أعلى منها.',
  'the storey level': 'المنسوب',
  'dead load': 'الحمل الميت',
  'live load': 'الحمل الحي',
  'not computed: {0} not stated': 'مش محسوب: {0} مش مدخل',
  'no lateral case reached this footing: the project has no wind run and '
          'no seismic run, so there is no horizontal force to check against':
      'مفيش حالة أفقية وصلت للقاعدة: المشروع ملهوش تشغيل رياح ولا تشغيل زلازل، '
          'فمفيش قوة أفقية تتحقق عليها',
  'the horizontal load': 'الحمل الأفقي',
  'the horizontal load (by stiffness, 8-7-3-2-3 p.137, with the torsion of '
      '8-7-3-2-4 p.138-139)':
      'الحمل الأفقي (بالجساءة، \u20668-7-3-2-3\u2069 ص137، مع التواء \u20668-7-3-2-4\u2069 ص\u2066138-139\u2069)',
  'the friction coefficient': 'معامل الاحتكاك',
  'Friction coefficient': 'معامل الاحتكاك',
  'the required sliding factor': 'معامل الأمان المطلوب للانزلاق',
  'the overturning moment': 'عزم الإقلاب',
  'the footing dimension': 'بعد القاعدة',
  'the required overturning factor': 'معامل الأمان المطلوب للإقلاب',
  'Sliding at the footing, 8-8-2-4': 'الانزلاق عند القاعدة، \u20668-8-2-4\u2069',
  'Overturning at the footing, 8-8-2-4': 'الإقلاب عند القاعدة، \u20668-8-2-4\u2069',
  'uplift: the axial under the seismic combination is {0} kN, so there is no friction to resist sliding and no weight to resist overturning': 'القاعدة بتقلع: القوة المحورية تحت تركيبة الزلازل {0} ⁦kN⁩، فمفيش احتكاك يقاوم الانزلاق ومفيش وزن يقاوم الإقلاب',
  'Short span': 'البحر القصير',
  'Long span': 'البحر الطويل',
  'Design load wu': 'حمل التصميم ⁦wu⁩',
  'Continuous edges, short way': 'الأطراف المستمرة في اتجاه البحر القصير',
  'Continuous edges, long way': 'الأطراف المستمرة في اتجاه البحر الطويل',
  'Dead part of the load': 'الجزء الميت من الحمل',
  'Live part of the load': 'الجزء الحي من الحمل',
  'Sustained part of the live load': 'الجزء المستمر من الحمل الحي',
  'End of tension zone, from the support face': 'نهاية منطقة الشد من وجه الركيزة',
  'Verification': 'التحقق',
  'Top mesh, short direction, item 9 of 6-2-1-2-3': 'شبكة علوية، الاتجاه القصير، البند 9 من \u20666-2-1-2-3\u2069',
  'Top mesh, long direction, item 9 of 6-2-1-2-3': 'شبكة علوية، الاتجاه الطويل، البند 9 من \u20666-2-1-2-3\u2069',
  'the long direction': 'الاتجاه الطويل',
  'Largest main-bar spacing in the moment regions, item a of 6-2-1-3-4': 'أكبر تباعد بين الأسياخ الرئيسية في مناطق العزوم، البند أ من \u20666-2-1-3-4\u2069',
  'Secondary steel against the main direction, item a of 6-2-1-3-4': 'التسليح في الاتجاه الثانوي مقابل الاتجاه الرئيسي، البند أ من \u20666-2-1-3-4\u2069',
  'Bars per metre in the moment regions, item a of 6-2-1-3-4': 'عدد الأسياخ في المتر في مناطق العزوم، البند أ من \u20666-2-1-3-4\u2069',
  'The bar chosen for each area, and what it provides': 'السيخ المختار لكل مساحة، واللي بيوفره',
  '{0} mm2/m needed, {1} chosen, {2} mm2/m provided': 'محتاج {0} مم²/م، المختار {1}، بيوفر {2} مم²/م',
  'the design chose no bars, so there is no bar to print': 'التصميم ماختارش أسياخ، فمفيش سيخ يطبع',
  'the schedule cannot build one of the areas at a spacing a slab bar may be called at: it needs {0} mm2/m, the largest bar at the tightest legal spacing provides {1} mm2/m, a shortfall of {2} mm2/m': 'الجدول مش قادر يبني واحدة من المساحات بتباعد ينفع لسيخ بلاطة: محتاج {0} مم²/م، وأكبر سيخ بأضيق تباعد مسموح بيوفر {1} مم²/م، ناقص {2} مم²/م',
  'the widest spacing between the main bars in the moment regions is {0} mm, against the {1} mm the clause allows': 'أوسع تباعد بين الأسياخ الرئيسية في مناطق العزوم {0} مم، والحد {1} مم',
  'the main bars are {0} mm apart in the moment regions, and the clause allows {1} mm': 'الأسياخ الرئيسية متباعدة {0} مم في مناطق العزوم، والبند بيسمح بـ{1} مم',
  'the secondary direction carries {0} mm2 a metre against {1} mm2 a metre in the main one, a share of {2} per cent against the quarter the clause asks for': 'الاتجاه الثانوي فيه {0} مم²/م مقابل {1} مم²/م في الاتجاه الرئيسي، نسبة {2} في المية والربع مطلوب',
  'the secondary direction carries only {0} mm2 a metre against {1} mm2 a metre in the main one, {2} per cent where the clause asks for a quarter': 'الاتجاه الثانوي فيه {0} مم²/م بس مقابل {1} مم²/م في الاتجاه الرئيسي، {2} في المية والبند بيطلب الربع',
  'one direction has no steel in the design, so there is no ratio between the two to judge': 'اتجاه واحد مفيش فيه حديد في التصميم، فمفيش نسبة بين الاتنين تتحكم عليها',
  '{0} bars a metre at the widest spacing, against the five the clause asks for - the same limit as the {1} mm, stated as a count': '{0} سيخ في المتر عند أوسع تباعد، والمطلوب خمسة - نفس الحد بتاع {1} مم بس معدود',
  '{0} bars a metre at the widest spacing, and the clause asks for five - the same limit as the {1} mm, stated as a count': '{0} سيخ في المتر عند أوسع تباعد، والبند بيطلب خمسة - نفس الحد بتاع {1} مم بس معدود',
  'the design chose no bars, so there is no count to judge': 'التصميم ماختارش أسياخ، فمفيش عدد يتحكم عليه',
  'the short direction': 'الاتجاه القصير',
  'the clause reaches slabs thicker than 160 mm, and this one is {0} mm, so no top mesh is asked for': 'البند بيوصل للبلاطات اللي سمكها أكتر من 160 مم، والبلاطة دي {0} مم، فمفيش شبكة علوية مطلوبة',
  '{0} mm2/m of top mesh against the {1} mm2/m the clause asks in the {2} (thickness {3} mm > 160)': '{0} مم²/م شبكة علوية مقابل {1} مم²/م المطلوبة في {2} (\u2066السمك {3} مم > 160\u2069)',
  'the panel is {0} mm thick, so item 9 asks for {1} mm2/m of top mesh in the {2}, and the design places {3} mm2/m.': 'البلاطة {0} مم، فالبند 9 بيطلب {1} مم²/م شبكة علوية في {2}، والتصميم بيحط {3} مم²/م.',
  'The 20 per cent share governs: 20 per cent of the {0} mm2/m main steel is {1} mm2/m, and the floor is {2} mm2/m': 'الحاكم نسبة الـ20٪: 20٪ من الرئيسي {0} مم²/م = {1} مم²/م، والأرضية {2} مم²/م',
  'The five 8 bars a metre floor governs: 20 per cent of the {0} mm2/m main steel is {1} mm2/m, and the floor is {2} mm2/m': 'الحاكم أرضية 5 أسياخ 8 مم/م: 20٪ من الرئيسي {0} مم²/م = {1} مم²/م، والأرضية {2} مم²/م',
  'Bottom steel reaching the supports, short direction, item 5 of 6-2-1-2-3': 'الحديد السفلي الواصل للركائز، الاتجاه القصير، البند 5 من \u20666-2-1-2-3\u2069',
  'Bottom steel reaching the supports, long direction, item 5 of 6-2-1-2-3': 'الحديد السفلي الواصل للركائز، الاتجاه الطويل، البند 5 من \u20666-2-1-2-3\u2069',
  'Curtailment at the fifth of the clear span, item 3 of 6-2-1-2-3': 'الكمس عند خمس البحر الخالص، البند 3 من \u20666-2-1-2-3\u2069',
  'Bar extension past the tension zone, item 2 of 6-2-1-2-3': 'امتداد السيخ بعد منطقة الشد، البند 2 من \u20666-2-1-2-3\u2069',
  'Smallest main bar diameter, item 8 of 6-2-1-2-3': 'أصغر قطر للسيخ الرئيسي، البند 8 من \u20666-2-1-2-3\u2069',
  'Welded mesh route, item 6 of 6-2-1-2-3': 'مسار الشبك الملحوم، البند 6 من \u20666-2-1-2-3\u2069',
  '{0} over its limit · {1} not computed · {2} under review · {3} passed':
      '{0} فوق حدها · {1} مش محسوب · {2} تحت المراجعة · {3} عدى',
  '{0} failed · {1} not computed · {2} under review · {3} passed': 'فشل \u2066{0}\u2069 · مش محسوب \u2066{1}\u2069 · مراجعة \u2066{2}\u2069 · عدى \u2066{3}\u2069',
  // The header's own count, with every state it holds: the four above summed to
  // 501 against 540 rows and the missing 39 were in states it never named.
  '{0} failed · {1} not computed · {2} under review · {3} not applicable · '
          '{4} not checked · {5} silent · {6} passed · {7} rows in all':
      'فشل \u2066{0}\u2069 · مش محسوب \u2066{1}\u2069 · مراجعة \u2066{2}\u2069 · '
          'مش منطبق \u2066{3}\u2069 · مش مفحوص \u2066{4}\u2069 · '
          'ساكت \u2066{5}\u2069 · عدّى \u2066{6}\u2069 · '
          '\u2066{7}\u2069 صف في الإجمالي',
  '{0} rows, the ones that failed first': '{0} صف، الأخطر الأول',
  'no element design has run: nothing has been checked yet': 'مفيش تصميم عنصر اشتغل: مفيش حاجة اتفحصت لسه',
  'The panel and the materials': 'البلاطة والمواد',
  'The exposure class, and the cover the table prints for it': 'فئة التعرض، والغطاء اللي الجدول بيطبعه لها',
  'Cover to durability': 'غطاء الظروف البيئية (مم)',
  // The footing kern: the engine returns the English key, the dictionary holds
  // the Arabic. 6-7-2-1, p.6-69.
  'the resultant is outside the kern (6 ex/B + 6 ey/L > 1), so part of the base lifts off the soil. 6-7-2-1, p.6-69, assumes a linear pressure over the whole base, and the 2025 print carries no rule for the lifted case, so no pressure is given here rather than a number the soil cannot take.': 'القاعدة فصلت عن التربة: اللامركزية خارج النواة \u2066(6 ex/B + 6 ey/L > 1)\u2069، فجزء من القاعدة بيشيل من غير تربة. البند 6-7-2-1 ص.6-69 بيفترض توزيع ضغط خطي على القاعدة كلها، والطبعة 2025 مفيهاش حكم للحالة دي، فمفيش ضغط بيتطبع هنا بدل رقم التربة مش قادرة تستحمله.',
  // The results board (the 'boq' page): the six cards, the ten families,
  // the bill's own table and its steel lines, ported onto this engine.
  'Neck columns': 'ميدات',
  'Concrete, member by member': 'الخرسانة، عضوا عضوا',
  'Volume m³': 'الحجم م³',
  'Checks': 'الفحوصات',
  'Section checks': 'فحوصات القطاع',
  'every row this section is checked on, and what decided it':
      'كل صف بيتفحص عليه القطاع، واللي حكم عليه',
  'Results board': 'لوحة النتائج',
  'no project is open': 'مفيش مشروع مفتوح',
  'open a project, or make one, and this page is made from its own numbers':
      'افتح مشروع أو اعمل واحد، والصفحة دي تتعمل من أرقامه هو',
  'enter the spans on the model screen, and the grid the checks run on exists':
      'ادخل البحور في شاشة الموديل، والشبكة اللي الفحوص بتشتغل عليها تبقى موجودة',
  'open the element you are designing and run its design, and its rows are '
      'listed here':
      'افتح العنصر اللي بتصممه وشغل تصميمه، وصفوفه تتكتب هنا',
  'the bill has no member: nothing in the model is designed yet':
      'الحصر ملهوش عضو: مفيش حاجة في الموديل متصممة لسه',
  '{0} floors': '{0} أدوار',
  'the project has no grid yet: no spans are entered':
      'المشروع لسه من غير شبكة: مفيش بحور مدخلة',
  'the building is not built yet: {0} is not entered':
      'المبنى لسه مش مبني: {0} غير مدخل',
  'the project sheet holds the building: open it and fill the field it names':
      'ورقة المشروع فيها بيانات المبنى: افتحها واملأ الحقل اللي هيسميه',
  'the number of storeys': 'عدد الأدوار',
  'the storey heights': 'ارتفاعات الأدوار',
  'the column side': 'ضلع العمود',
  'The deflection exemption, cl 4-3-2': 'إعفاء الترخيم، بند 4-3-2',
  'The clause waives the deflection calculation only where these two hold':
      'البند بيعفي من حساب الترخيم بس لما الاتنين دول يتحققوا',
  'Clear spacing between the bars': 'المسافة الصافية بين الأسياخ',
  'What the project needs': 'المطلوب',
  '{0} inputs waiting': 'ناقص {0}',
  '{0} inputs waiting · {1} checks waiting on them': 'ناقص {0} · {1} فحص مستني',
  '{0} waiting': 'المطلوب {0}',
  'Hide': 'إخفاء',
  'opens {0} checks · {1}': 'يفتح {0} فحص · {1}',
  'opens {0} checks': 'يفتح {0} فحص',
  '{0} · {1} checks': '{0} · {1} فحص',
  'no check can run without it: the building is not built yet': 'من غيرها مفيش فحص: المبنى لسه مش مبني',
  'no element is designed until it is entered: the beams, the slabs, the '
      'columns and the footings all wait on it':
      'من غيرها مفيش تصميم: الكمرات والبلاطات والأعمدة والقواعد كلها مستنية',
  'whether the adjoining elements are affected by the deflection':
      'هل العناصر الملاصقة بتتأثر بالترخيم؟',
  'the bracing in X and Y': 'التقييد في اتجاهي X و Y',
  'the exposure section': 'قطاع التعرض',
  'no screen holds this field yet: the app can name it and cannot fix it':
      'مفيش شاشة فيها المكان ده لسه: التطبيق يعرف إنه ناقص ومش قادر يصلحه',
  'the number of frames resisting in X': 'عدد الإطارات المقاومة في اتجاه X',
  'the number of frames resisting in Y': 'عدد الإطارات المقاومة في اتجاه Y',
  'a seismic run for this building': 'رن زلزالي للمبنى ده',
  'the walls carry every horizontal force, and the five conditions of '
      'cl 6-4-2 hold':
      'الحوائط شايلة كل قوة أفقية، وبنود 6-4-2 الخمسة متحققة',
  'the cover the column is designed at': 'الغطا اللي العمود بيتصمم بيه',
  'The concrete and the steel': 'الخرسانة والحديد',
  'the two grades every design below is held to':
      'الرتبتين اللي كل تصميم تحتهم محسوب عليهم',
  'Where it stands': 'البيئة اللي بيتبني فيها',
  'the section of table 4-11 the building stands in: the cover is read through it':
      'قطاع جدول 4-11 اللي المبنى واقف فيه: الغطا بيتقرأ من خلاله',
  'the cover this section gives: column {0} · beam {1} · slab {2} · footing {3} mm':
      'الغطا اللي القطاع ده بيديه: عمود {0} · كمرة {1} · بلاطة {2} · قاعدة {3} مم',
  'the cover the beam is designed at': 'الغطا اللي الكمرة بتتصمم بيه',
  'the cover the slab is designed at': 'الغطا اللي البلاطة بتتصمم بيه',
  'the cover the footing is designed at': 'الغطا اللي القاعدة بتتصمم بيه',
  'Enter': 'ادخل',
  'the horizontal load the analysis gives': 'الحمل الأفقي من التحليل',
  'the axial load the analysis gives': 'الحمل المحوري من التحليل',
  'the overturning moment the analysis gives': 'عزم الإقلاب من التحليل',
  'the friction coefficient under the footing': 'معامل الاحتكاك تحت القاعدة',
  'the sliding and overturning factors the code asks for': 'معاملي الأمان المطلوبين للانزلاق والإقلاب',
  'the footing dimension in the direction checked': 'مقاس القاعدة في الاتجاه المفحوص',
  'the footing and the soil on it': 'وزن القاعدة والتربة فوقها',
  'the bearing width of the support': 'عرض ارتكاز الكمرة على السند',
  'the service axial load on the cap': 'الحمل المحوري الخدمي على القاعدة',
  'The bars sit {0} mm apart clear, round a perimeter of {1} mm with {2} bars, against the {3} mm the clause asks for at least. The aggregate limb of the same clause (one and a half times the nominal size) is not applied: the column carries no aggregate size.':
      'المسافة الصافية بين الأسياخ {0} مم، على محيط {1} مم بعدد {2} سيخ، والحد الأدنى {3} مم. حد الركام في نفس البند — مرة ونص أكبر مقاس — مش مطبق: العمود مالوش مقاس ركام.',
  'the slab thickness': 'سماكة البلاطة',
  'the spans in X': 'البحور في اتجاه X',
  'the spans in Y': 'البحور في اتجاه Y',
  'a project': 'مشروع',
  'Preliminary-design tool. Not an execution approval.':
      'أداة تصميم أولي، وليست موافقة تنفيذ.',
  '+ members not measured': 'المبنى ناقص: عناصر مش محسوبة',
  'not verified': 'مش متحقق',
  'the grades are not entered: {0}': 'الرتب مش مدخلة: {0}',
  'saved {0}': 'آخر حفظ {0}',
  'the concrete grade': 'رتبة الخرسانة',
  'the steel grade': 'رتبة الحديد',
  'no member has been designed yet': 'مفيش عنصر متصمم لسه',
  'the project has not entered {0}': 'المشروع مدخلش {0}',
  'the takeoff has not run': 'الحصر لسه مجراش',
  '{0} m³ per built m²': '{0} م³ لكل م² مبني',
  '{0} kg per m³': '{0} كجم/م³',
  'concrete {0} · mortars {1} · fill {2}': 'خرسانة {0} · مونة {1} · ردم {2}',
  'pcs': 'طوبة',
  'external {0} · partitions {1}': 'حوائط خارجية {0} · قواطيع {1}',
  'no column has been designed': 'مفيش عمود متصمم',
  'sections {0}': 'المقاطع {0}',
  'the aggregate calculation is in the engine and its inputs are in the project; its result does not reach the bill yet':
      'حساب الركام موجود في المحرك ومدخلاته في المشروع، ومخرجاته مش واصلة للحصر لسه',
  'the seismic page: no zone, soil or ductility level is entered':
      'صفحة الزلازل: مفيش منطقة ولا نوع تربة ولا مستوى مطاولة — التلاتة مش مدخلين',
  'Frame joints': 'وصلات الإطار',
  'the ductility level and the joint capacities the column design does not hand out':
      'مستوى المطاولة وقدرات الوصلة: تصميم الأعمدة مش بيطلعهم',
  'the joints are checked on the portal frame page: the board does not run a frame, and this project holds no stored joint result':
      'الوصلات بتتفحص على صفحة الإطار البوابي: اللوحة مش بتشغّل إطار، والمشروع ده مش مسجل عنده نتيجة وصلات',
  'no stair is on the plan': 'مفيش سلم على المسقط',
  'the pile cap inputs: no cap is entered': 'مدخلات القاعدة الخازوقية: مفيش قاعدة مدخلة',
  'Clear spacing': 'التباعد الصافي بين الأسياخ',
  'the bars per row in each section: the schedule prints the bars as text, not a row-by-row arrangement':
      'ترتيب الأسياخ في الصفوف: جدول الحديد بيطبع الأسياخ كنص، مش صفوف بأعداد',
  'Column dimensions': 'أبعاد الأعمدة',
  'Deflections': 'الانحرافات',
  'the worst span: {0} mm against {1} mm, {2}': 'أسوأ بحر: {0} مم مقابل {1} مم، {2}',
  'and its verdict is not computed: one limb of the clause has no limit yet':
      'وحكمه مش محسوب: فيه جزء من البند لسه مالوش حد',
  '{0} of the {1} spans carry a number and no verdict':
      '{0} من {1} بحر معاهم رقم ومن غير حكم',
  'no beam line is designed yet, so no span has a deflection to read':
      'مفيش خط كمرة اتصمم لسه، فمفيش بحر عنده انحراف يتقرا',
  'the deflection rows are made and carry no number: the span, the service load or the steel is not held':
      'صفوف الانحراف اتعملت ومعهاش رقم: البحر أو حمل الخدمة أو الحديد مش متسجل',
  'the after-finishes deflection row is stated (Eqs 4-78, 4-79) and left open in the sheet, so no number is claimed':
      'صف الانحراف بعد التشطيبات مذكور في الشيت (المعادلتين 4-78 و4-79) ومتساب مفتوح، فمفيش رقم بيتقال',
  'the coarse aggregate of the mix over {0} m3 of concrete; the sand is {1} m3 on its own line':
      'الركام الخشن للخلطة على {0} م³ خرسانة؛ والرمل {1} م³ في سطر لوحده',
  'the material takeoff has not run for this project':
      'حساب المواد مشتغلش للمشروع ده',
  'the material takeoff is missing {0}': 'حساب المواد ناقصه {0}',
  'the mix produced no gravel: the concrete total or the mix is not held':
      'الخلطة مطلعتش ركام: إجمالي الخرسانة أو الخلطة مش متسجل',
  'The two columns and the soil':
      'العمودين والتربة',
  'From the soil report and the project':
      'من تقرير التربة والمشروع',
  'Dead load on the first column':
      'الحمل الميت على العمود الأول',
  'Dead load on the second column':
      'الحمل الميت على العمود التاني',
  'Service load on the first column':
      'حمل الخدمة على العمود الأول',
  'Service load on the second column':
      'حمل الخدمة على العمود التاني',
  'Centre-to-centre spacing':
      'المسافة بين المحورين',
  'First column, b':
      'العمود الأول، b',
  'First column, h':
      'العمود الأول، h',
  'Second column, b':
      'العمود التاني، b',
  'Second column, h':
      'العمود التاني، h',
  'Soil modulus E_soil':
      'معامل مرونة التربة ⁦E_soil⁩',
  'Footing thickness':
      'سماكة القاعدة',
  'Footing width':
      'عرض القاعدة',
  'missing: {0}':
      'ناقص: {0}',
  'the combined footing is designed from the soil report and the grades: until they are entered there is no footing, and none is drawn':
      'القاعدة المشتركة بتتصمم من تقرير التربة والرتب: لحد ما يدخلوا مفيش قاعدة، ومفيش حاجة بتترسم',
  'The design returned nothing':
      'التصميم مارجّعش حاجة',
  'the input is complete and the engine returned no design':
      'المدخلات كاملة والمحرك مارجّعش تصميم',
  'The bearing pressure, maximum':
      'ضغط التربة، الأقصى',
  'The bearing pressure, minimum':
      'ضغط التربة، الأدنى',
  'The utilisation':
      'نسبة الاستغلال',
  'Rigid or flexible':
      'جامدة ولا مرنة',
  'Punching ratio':
      'نسبة الثقب',
  'Shear ratio, longitudinal':
      'نسبة القص الطولي',
  'Shear ratio, transverse':
      'نسبة القص العرضي',
  'Bottom steel, longitudinal':
      'حديد سفلي طولي',
  'Transverse steel per metre':
      'حديد عرضي في المتر',
  'the soil modulus E_soil, measured by a plate load test or read off the soil report':
      'معامل مرونة التربة ⁦E_soil⁩، مقاس باختبار تحميل بلاطة أو مقروء من تقرير التربة',
  'Every number is the engine\'s, on the clause it cites':
      'كل رقم من المحرك، على البند اللي بيستشهد بيه',
  'The length': 'الطول',
  'The width': 'العرض',
  'The thickness': 'السماكة',
  'joints':
      'وصلة',
  '{0} joint rows, none failing':
      '{0} صف وصلة، ولا واحد راسب',
  '{0} of {1} joint rows fail':
      '{0} من {1} صف وصلة راسب',
  'the stored joint result is older than the project: the portal frame page has not run since the last change':
      'نتيجة الوصلات المخزّنة أقدم من المشروع: صفحة الإطار البوابي مشتغلتش بعد آخر تعديل',
  'Ribbed spans': 'البلاطات المضلعة',
  'the panel {0} is designed on the effective span {1} m, {2}':
      'البلاطة {0} متصممة على البحر الفعال {1} م، {2}',
  'the panel {0} has a span that cannot be built: {1}':
      'البلاطة {0} فيها بحر ميتنفذش: {1}',
  'the ribbed design is refused: {0}': 'تصميم البلاطة المضلعة مرفوض: {0}',
  'the ribbed design is missing {0}': 'تصميم البلاطة المضلعة ناقصه {0}',
  'the ribbed panels are not read on this page': 'البلاطات المضلعة مش مقروءة على الصفحة دي',
  'the slabs are solid: the ribbed spans of 6-2-1-1-1 apply to a ribbed or waffle panel, and this project has none':
      'البلاطات مصمتة: بنود البحر الفعال 6-2-1-1-1 بتخص البلاطة المضلعة أو ال ⁦waffle⁩، والمشروع ده مفيهوش ولا واحدة',
  'the ribbed-span check is in the engine; its result does not reach the bill yet':
      'فحص البلاطات المضلعة موجود في المحرك، ونتيجته مش واصلة للحصر لسه',
  'the seismic page: the overturning and sliding factors are not entered':
      'صفحة الزلازل: معاملات الانقلاب والزحف مش مدخلة',
  'not represented in the model': 'غير ممثل في الموديل',
  'Item': 'البند',
  'Length / area': 'الطول / المساحة',
  'Volume m3': 'الحجم م3',
  'Weight kg': 'الوزن كجم',
  'Elevation': 'الواجهة',
  'Ground floor': 'الدور الأرضي',
  'Concrete by member': 'الخرسانة حسب العنصر',
  'the biggest reason: {0} — it holds back {1} lines': 'أكبر سبب: {0} — بيفتح {1} سطور',
  'without it the footings are not designed, and {0} lines of the bill stay without a number': 'من غيرها القواعد مش بتتصمم، و{0} سطر في الحصر بيفضل من غير رقم',
  'the allowable bearing pressure is not entered': 'ضغط التربة المسموح مش مدخل',
  // The reasons the footing design refuses to run, as the engine words them.
  // They reach the screen through tr(), and without an entry here they printed
  // in English on an Arabic page - the sentence that tells him which field to
  // fill was the one sentence he could not read.
  'the allowable bearing pressure is not entered: it is read from the soil '
          'report, and no indicative table is filled in for it':
      'ضغط التحميل المسموح للتربة مش مدخل: بيتقرا من تقرير التربة، ومفيش جدول '
          'استرشادي متسجل بيه',
  'the founding depth is not entered: it is the overburden the net pressure '
          'is taken with, and the excavation the quantities are counted on':
      'منسوب التأسيس مش مدخل: بيه بيتحسب الحمل الترابي اللي الضغط الصافي بيتاخد '
          'بيه، والحفر اللي الكميات بتتحسب عليه',
  'the concrete grade f_cu is not entered': 'درجة الخرسانة ⁦f_cu⁩ مش مدخلة',
  'the steel grade f_y is not entered': 'درجة الحديد ⁦f_y⁩ مش مدخلة',
  'the dead-to-live split is not entered: it comes from the loads, and this '
          'project has not got them':
      'نسبة الحمل الميت للحي مش مدخلة: بتيجي من الأحمال، والمشروع ده مفيهوش أحمال',
  'the soil density is not entered: it is the weight standing on the pad and '
          'the overburden the net pressure is taken with, and no typical value '
          'is filled in for it':
      'كثافة التربة مش مدخلة: هي الوزن الواقع على القاعدة والحمل الترابي اللي '
          'الضغط الصافي بيتاخد بيه، ومفيش قيمة استرشادية متسجلة',
  'the concrete density is not entered: the pad weight the two equilibrium '
          'checks resist with comes from it':
      'كثافة الخرسانة مش مدخلة: منها بيتحسب وزن القاعدة اللي فحصي الاتزان '
          'بيقاوموا بيه',
  'the columns are not designed': 'الأعمدة لسه مش متصممة',
  'the footings are not designed': 'القواعد لسه مش متصممة',
  'the tie-beam design has not run': 'تصميم كمرات الربط لسه ماشتغلش',
  'the project has no pile cap': 'المشروع مالوش قاعدة خازوقية',
  '{0} lines measured': 'خطوط متقاسة: {0}',
  '{0} line counted': 'خطوط متقاسة: {0}',
  '{0} lines not measured': 'خطوط مش متقاسة: {0}',
  '{0} line not counted': 'خطوط مش متقاسة: {0}',
  'no footing has been designed; the columns it stands on have no design yet, and the bearing pressure is not entered': 'مفيش قاعدة متصممة: الأعمدة اللي هي واقفة عليها لسه من غير تصميم، وضغط التربة مش مدخل',
  'no footing has been designed: the columns it stands on have no design yet, or the bearing pressure is not entered': 'مفيش قاعدة متصممة: الأعمدة اللي هي واقفة عليها لسه من غير تصميم، أو ضغط التربة مش مدخل',
  'no footing has been designed, so there is no blinding under one': 'مفيش قاعدة متصممة، فمفيش نظافة تحتها',
  'no column has been designed: the project has no grades, or the frame did not reach a column': 'مفيش عمود متصمم: المشروع مالوش رتب، أو الإطار موصلش لعمود',
  'no footing has been designed, so it has no sides to form': 'مفيش قاعدة متصممة، فمفيش جوانب تتشدد',
  'no footing has been designed, so no footing steel is counted': 'مفيش قاعدة متصممة، فمفيش حديد قواعد محسوب',
  'no footing has been designed, so nothing is excavated for one': 'مفيش قاعدة متصممة، فمفيش حفر محسوب',
  'no footing has been designed, so there is no pit to backfill': 'مفيش قاعدة متصممة، فمفيش حفرة تردم',
  'no footing has been designed, so it has no plan area': 'مفيش قاعدة متصممة، فمفيش مساحة مسقط',
  'no column has been designed, so no column steel is counted': 'مفيش عمود متصمم، فمفيش حديد أعمدة محسوب',
  'the project has set no cap, so no cap steel is counted': 'المشروع مافيهوش قاعدة خازوقية، فمفيش حديد ليها محسوب',
  'the project has set no cap, so no formwork is counted for one': 'المشروع مافيهوش قاعدة خازوقية، فمفيش شدة ليها محسوبة',
  'the project has set no cap, so no concrete is counted for one': 'المشروع مافيهوش قاعدة خازوقية، فمفيش خرسانة ليها محسوبة',
  'no beam line has been designed, so the schedule has no rows': 'مفيش كمرة متصممة، فالجدول مافيهوش صفوف',
  'no slab panel has been designed, so no slab steel is counted': 'مفيش بلاطة متصممة، فمفيش حديد بلاطات محسوب',
  'the model has no beam line': 'الموديل مافيهوش خط كمرة',
  'the model has no element for it, so nothing about it is counted here': 'الموديل ليس فيه عنصر له، فلا يحسب منه شيء هنا',
  'inside the columns: the bottom group runs from the footing up': 'داخل الأعمدة: المجموعة السفلية تمتد من القاعدة لأعلى',
  'not wired': 'مش موصول',
  'no quantity': 'مفيش كمية',
  "the concrete mix's coarse aggregate": 'الزلط الخشن بتاع خلطة الخرسانة',
  // The site layout page: the plot, the grid the engine places on it, and the
  // reasons it gives. The engine's own sentences are keys already; these are the
  // page's labels and the three facts it owns.
  'SITE LAYOUT': 'تخطيط الموقع',
  'the plot the grid stands on': 'الأرض اللي الشبكة واقفة عليها',
  'The plot': 'الأرض',
  'Buildable area, after setbacks': 'المساحة القابلة للبناء، بعد الارتدادات',
  'Concrete grade fcu': 'رتبة الخرسانة ⁦fcu⁩',
  'Steel grade fy': 'رتبة الحديد ⁦fy⁩',
  'Smallest bay you set': 'أصغر باكية تقبلها',
  'Direction the ground falls': 'اتجاه ميل الأرض',
  'every choice, and the rule it came from': 'كل اختيار، والقاعدة اللي جاء منه',
  'Grid angle': 'زاوية الشبكة',
  'Bays across x': 'البواكي في اتجاه x',
  'Bays across y': 'البواكي في اتجاه y',
  'Longest bay': 'أطول باكية',
  'Largest short span': 'أكبر بحر قصير',
  'beta_p at that span': '⁦beta_p⁩ عند البحر ده',
  'Smallest spacing allowed': 'أصغر مسافة مسموحة بين عمودين',
  'The closest pair': 'أقرب عمودين',
  'Candidates merged': 'مواضع اندمجت',
  'Dropped near the boundary': 'مواضع اتشالت قريبة من الحد',
  'Grid positions inside an opening': 'مواضع شبكة جوه فتحة',
  'THE PANELS': 'البلاطات',
  'the governing panel, and the three conditions it was checked against': 'البلاطة الحاكمة، والشروط التلاتة اللي اتحققت عليها',
  'the thickness you entered carries it': 'السمك اللي دخلته شايلها',
  'the thickness you entered does not carry it': 'السمك اللي دخلته مش شايلها',
  'Eq 4-82, the two-way route': 'المعادلة 4-82، مسار الاتجاهين',
  'span to depth': 'البحر إلى العمق',
  'Table 4-10 waiver': 'إعفاء جدول 4-10',
  'applies': 'ينطبق',
  'does not apply': 'مش ينطبق',
  'THE COLUMNS': 'الأعمدة',
  'the area each one carries, and the live load on it': 'المساحة اللي كل عمود شايلها، والحمل الحي عليها',
  'Distance to the boundary': 'البعد عن الحد',
  'WARNINGS': 'تحذيرات',
  'cannot stand as it is': 'مش ينفع يمر كده',
  'nothing to warn about': 'مفيش تحذير',
  'COMBINED FOOTINGS': 'قواعد مشتركة',
  'the pairs whose footings cannot stand apart': 'الأزواج اللي قواعدها مش قادرة تقف منفصلة',
  'the engine will not place a grid until these are entered': 'المحرك مش هيحط شبكة قبل ما دول يتكتبوا',
  'The project holds no plot yet: enter its spans, floors and slab thickness on Inputs': 'المشروع لسه مفيهوش أرض: اكتب بحوره وأدواره وسمك البلاطة في المدخلات',
  'Orientation': 'اتجاه',
  'the footings need {0} m between their centres': 'القواعد محتاجة {0} م بين محاورها',
  'The ground slope is not entered, so no level is stated: the columns carry no base offset and the plot has no fall. This is not flat ground - it is ground nobody described. Enter 0 if the ground is level.': 'ميل الأرض مش متكتب، فمفيش منسوب بيتقال: الأعمدة مش شايلة أي فرق في القاعدة والأرض مفيهاش هبوط. دي مش أرض مستوية — دي أرض محدش وصفها. اكتب 0 لو الأرض مستوية.',
  'The column spacing you set is not a length.': 'المسافة اللي كتبتها بين الأعمدة مش طول.',
  // The concrete mix page: the block's own labels are in MixInputs.keyLabels
  // and are keys already; these are the page's headings, the design's rows and
  // the engine's five notes.
  'CONCRETE MIX': 'الخلطة الخرسانية',
  'the block a cubic metre is made from': 'البلوكة اللي المتر المكعب بيتعمل منها',
  'THE MIX': 'الخلطة',
  'the mix these numbers make, per cubic metre': 'الخلطة اللي الأرقام دي بتطلعها، لكل متر مكعب',
  'the mix is not computed until these are entered': 'الخلطة مش محسوبة قبل ما دول يتكتبوا',
  'the engine refused these inputs': 'المحرك رفض المدخلات دي',
  'the mean strength': 'متوسط المقاومة',
  'w/c from the strength': 'مياه/أسمنت من المقاومة',
  'w/c used': 'مياه/أسمنت المستخدمة',
  'held to the durability ceiling': 'متمسكة بسقف الظروف البيئية',
  'water': 'المياه',
  'cement': 'الأسمنت',
  'admixture': 'الإضافات',
  'aggregate by volume': 'الركام بالحجم',
  'sand': 'الرمل',
  'gravel': 'الزلط',
  'the density': 'الكثافة',
  'bags per cubic metre': 'شكاير في المتر المكعب',
  'sand, loose volume': 'الرمل، حجم مفكك',
  'gravel, loose volume': 'الزلط، حجم مفكك',
  'nothing to note': 'مفيش ملاحظة',
  'w/c held to the durability ceiling': 'نسبة المياه للأسمنت متمسكة بسقف الظروف البيئية',
  'cement held to the minimum': 'الأسمنت متمسك بالحد الأدنى',
  'cement above 450 kg/m3': 'الأسمنت فوق 450 كجم/م‎³',
  'aggregate volume small': 'حجم الركام صغير',
  'aggregate volume large': 'حجم الركام كبير',
  'sand percentage must be between 0 and 100': 'نسبة الرمل لازم تكون بين 0 و100',
  'max w/c must be positive': 'أقصى نسبة مياه/أسمنت لازم تكون موجبة',
  'fcu must be positive': '⁦fcu⁩ لازم يكون موجب',
  // The plate sheets page: the words a reader sees on it, in both languages.
  'Plate sheets': 'لوحات الرسم',
  'Draw the sheets': 'ارسم اللوحات',
  'Drawing...': 'بيترسم...',
  'Not drawn': 'مش مرسوم',
  'the footing plan needs the cover it was designed with':
      'مسقط القاعدة محتاج الغلاف اللي اتصممت بيه',
  'the footing has no size or no mesh to draw':
      'القاعدة ملهاش مقاس ولا شبكة حديد تترسم',
  'The stair, drawn': 'السلم مرسوم',
  'the plan and the section, from the engine that designs it':
      'المسقط والمقطع، من المحرك اللي بيصممه',
  'the stair is refused': 'السلم مرفوض',
  'the column has no section yet': 'العمود لسه ملهوش مقطع',
  'Close the section': 'اقفل المقطع',
  'at the ends': 'عند الأطراف',
  'Drawing on: two taps stop it': 'الرسم شغال · اضغط مرتين تقفله',
  'no rows yet: tap + and pick Wall, then drag on the sheet': 'مفيش صف لسه: دوس + واختار «حيطة»، وبعدين اسحب على اللوحة',
  'the pen is down: drag on the sheet to draw a wall': 'القلم شغال: اسحب على اللوحة عشان ترسم حيطة',
  // cl 6-8-2-3-1 (ب): the row that compares the positive capacity at the face with the negative.
  'Positive capacity at the face, as a fraction of the negative':
      'المقاومة الموجبة عند الوش كنسبة من المقاومة السالبة',
  // The same clause, the other condition: the span's capacity against a quarter at the face.
  'Span capacity, as a fraction of the greatest at the face':
      'مقاومة البحر كنسبة من أكبر مقاومة عند الوش',
  'the line is {0} cm and the least is 5 cm': 'الخط كان {0} سم، والحد الأدنى 5 سم',
  'The frame joints, the clauses of 6-8-2': 'وصلات الإطار، ودي بنود 6-8-2',
  'the frame page, which designs the frame and its joints': 'صفحة الإطار، اللي بتصمّم الإطار ووصلاته',
  'the frame has not been designed on its page, and its joint rows are made there': 'الإطار ماتصممش على صفحته، وصفوف وصلاته بتتعمل هناك',
  'the frame has changed since its joints were checked: rows kept from the frame it was would describe a frame that is not this one, so they are not printed': 'الإطار اتغيّر بعد ما وصلاته اتفحصت، والصفوف اللي محفوظة من الإطار القديم هتوصف إطار مش ده، فمش بنطبعها',
  'Longitudinal steel against the spacing ceiling, 6-4-7 item ب': 'الحديد الطولي مقابل حد المسافات، 6-4-7 بند ب',
  'the storey forces sum to the base shear: the analysis closes': 'قوى الأدوار بتجمع على قاعدة القص، والتحليل مقفول',
  'the storey forces do not sum to the base shear: every number carried from this run is suspect': 'قوى الأدوار مش بتجمع على قاعدة القص، وكل رقم جاي من التحليل ده مش مضمون',
  'the design base shear': 'قاعدة القص التصميمية',
  'the pen went up mid-drag': 'القلم اتقفل والسحب شغال، فالسحب اتلغى',
  'the finger moved less than 8 px': 'الصباع اتحرك أقل من 8 بكسل — ده مش سحب',
  'Column sections: show the strip': 'مقاطع الأعمدة: اعرض الشريط',
  'Column sections: hide the strip': 'مقاطع الأعمدة: اخفي الشريط',
  'this member is not a beam of the model': 'العنصر ده مش كمرة في الموديل',
  'the aggregate size is not entered': 'مقاس الركام مش مدخل',
  'the beam has no section yet': 'الكمرة لسه ملهاش مقطع',
  'the grades are not stated': 'الرتب مش معلنة',
  'from the beam schedule': 'من جدول حديد الكمرات',
  'from the column design': 'من تصميم الأعمدة',
  'this member is not a column of the model': 'العنصر ده مش عمود في الموديل',
  'The frame, drawn': 'الإطار مرسوم',
  'the bay and the storey, at their own sizes':
      'البحرة والدور، بمقاساتهم الحقيقية',
  'The joint, drawn': 'الوصلة مرسومة',
  'the bars hooked into the column, and the ties':
      'الأسياخ المعقوفة في العمود، والكانات',
  'Drawn': 'اترسم',
  'Main steel at the top against required':
      'الحديد الرئيسي في الوش العلوي مقابل المطلوب',
  'Main bar spacing': 'تباعد الحديد الرئيسي',
  'Top bars anchored into the beam': 'تثبيت الأسياخ العلوية في الكمرة',
  'Down-turn at the free end fits the waist': 'النزلة عند الطرف الحر جوه السماكة',
  'Comfort relation 2R + T': 'علاقة الراحة ⁦2R⁩ + T',
  '{0} mm inside {1} to {2} mm': '{0} ⁦mm⁩ جوه من {1} لـ{2} ⁦mm⁩',
  'risers': 'قائمة',
  'flights': 'صعود',
  'Risers in one flight': 'عدد القوائم في الصف',
  'sheets': 'ورقة',
  'numbers': 'رقم',
  'No project is open, so there is no cover: a cover sheet with no project name is not handed over':
      'مفيش مشروع مفتوح، فمفيش غلاف: ورقة غلاف بلا اسم مشروع مابتتسلّمش',
  'No project is open': 'مفيش مشروع مفتوح',
  'Every span is drawn from its own length and its line design. Column and slab plates are not wired to this page yet.': 'كل بحر بيترسم من طوله وتصميم خطه. لوحات الأعمدة والبلاطات لسه مش موصولة بالصفحة دي.',
  'Every span is drawn from its own length and its line design. The pile layout and one cap detail per cap size come from the caps the engine designed. The stair, the footings and their schedule, the columns, the beam sheet and the pile caps are exported with this set. The wall and the slab plates are not drawn on this page yet.': 'كل بحر بيترسم من طوله وتصميم خطه. مخطط الخوازيق وتفصيلة قاعدة لكل مقاس بتيجي من القواعد اللي المحرك صممها. السلم والقواعد وجدولها والأعمدة ولوحة الكمرات وقواعد الخوازيق بتتصدر مع الطقم ده. لوحات الحوائط والبلاطات لسه مش بترسم على الصفحة دي.',
  'Pile layout': 'مخطط توزيع الخوازيق',
  'the spacing is practice: ECP 203 has no pile clause': 'التباعد ده ممارسة: الكود 203 ملهوش بند خوازيق',
  "the schedule weighs its rows, not each member: this member's steel is inside the line for its kind":
      'جدول التسليح بيوزن صفوفه، مش كل عضو لوحده: حديد العضو ده داخل في سطر نوعه',
  // --- carried by the results port: the member lists, their pages and the
  // sentences the engine's own rows print under them.
  'Aggregate grading': 'تدرج الركام',
  'the grading check is in the engine and its inputs are in the project; its verdict does not reach this page yet. The quantity in the card above is the takeoff\'s own': 'فحص التدرج موجود في المحرك ومدخلاته في المشروع، وحكمه لسه مابيوصلش للصفحة دي. أما الكمية في الكارت فوق فهي كمية الحصر نفسها',
  'Steel, member by member': 'الحديد، عضوا عضوا',
  'Concrete sections': 'القطاعات الخرسانية',
  'Steel sections': 'قطاعات الحديد',
  'the same reason as under the concrete sections: {0}':
      'نفس السبب المكتوب تحت القطاعات الخرسانية: {0}',
  'Measured section': 'القطاع المقاس',
  'the slab thickness is counted with the slab, not with the beam':
      'سمك البلاطة محسوب مع البلاطة، مش مع الكمرة',
  'Volume per floor': 'الحجم لكل دور',
  'Top bars': 'الأسياخ العلوية',
  'Required anchorage': 'طول التثبيت المطلوب',
  'Maximum pressure': 'أقصى ضغط',
  'Steel percentage': 'نسبة الحديد',
  'Axial utilisation (of 1.00)': 'الاستغلال المحوري — من 1.00',
  'Bending utilisation (of 1.00)': 'استغلال العزم — من 1.00',
  'the cap for this case is {0}': 'الحد المسموح للحالة دي {0} — جدول 6-8، ص. 6-43',
  '{0} cases, both directions': '{0} حالة، في الاتجاهين',
  'no stair cell is marked, so no stair is counted':
      'مفيش خلية سلم متعلمة، فمفيش سلم معدود',
  'nothing was counted for this member': 'العنصر ده مفيش حاجة اتعدت ليه',
  'Element checks': 'فحوصات العناصر',
  '{0} of {1} elements': '{0} من {1} عنصر',
  'the element designs do not return their checks yet':
      'تصميمات العناصر لسه مابترجعش فحوصاتها',
  'no element design has run': 'مفيش تصميم عناصر اتعمل',
  '{0} not in the ring: {1}': '{0} مش في الدونات: {1}',
  'the factors are entered, and the footing has no horizontal load or '
      'overturning moment to check: nothing on the path writes them':
      'المعاملات مدخلة، والقاعدة ملهاش حمل أفقي ولا عزم انقلاب تتفحص بيه: '
      'مفيش حاجة في المسار بتكتبهم',
  'the code allows up to {0} %': 'الكود بيسمح لحد {0}٪',
  'the demand is {0} kN': 'الطلب {0} ⁦kN⁩',
  'the depth is enlarged ×{0}': 'العمق مكبر ×{0}',
  'no thickness entered · the clause asks {0} mm · the thinnest panel {1}': 'مفيش سماكة مدخلة · البند بيطلب {0} مم · أرفع بلاطة {1}',
  // The two-way panel's rows: the words beside the engine's numbers.
  'Thickness used': 'السماكة المستخدمة',
  'the span/depth route of the code': 'طريق نسبة البحر إلى العمق في الكود',
  'the fallback route: a condition of the equation did not hold': 'المسار البديل: لم يتحقق أحد شروط المعادلة',
  'the thickness typed on this page is below what the route requires, so the span/depth control does not hold': 'السماكة المدخلة أقل من السماكة التي يتطلبها المسار، فضابط نسبة البحر إلى العمق غير متحقق',
  'the thickness the design used': 'السماكة اللي استخدمها التصميم',
  'M short, +': 'عزم البحر القصير، موجب',
  'M short, -': 'عزم البحر القصير، سالب',
  'M long, +': 'عزم البحر الطويل، موجب',
  'M long, -': 'عزم البحر الطويل، سالب',
  'A_s short, +': 'حديد البحر القصير، موجب',
  'A_s long, +': 'حديد البحر الطويل، موجب',
  'Shear q_u': 'القص المطلوب ⁦q_u⁩',
  'Shear q_cu': 'القص المقاوم ⁦q_cu⁩',
  'no top steel required': 'مش مطلوب حديد علوي',
  'the panel, its steel and the two numbers that decide them': 'البلاطة وحديدها والرقمين اللي بيحكموا عليهم',
  'the capacity is {0} kN': 'والقدرة {0} ⁦kN⁩',
  'the resistance is {0} kN': 'المقاومة {0} ⁦kN⁩',
  'Soil capacity': 'قدرة التربة',
  'the pressure is {0} ≤ the allowable {1} kN/m2':
      'الضغط {0} ≤ المسموح {1} \u2066kN/m²\u2069',
  'Concrete bearing under the column': 'ارتكاز الخرسانة تحت العمود',
  'clause': 'بند',
  // The slab's shrinkage and temperature check: the engine names it and the
  'Shrinkage and temperature steel': 'حديد الانكماش ودرجة الحرارة',
  'The lateral check was not performed: the column design and the model disagree on the number of columns ({0} and {1}).':
      'الفحص الجانبي ما اتعملش: تصميم الأعمدة والمبنى مختلفين في عدد الأعمدة ({0} و{1}).',
  'The lateral check was not performed for column {0}: it is not one of the model columns.':
      'الفحص الجانبي ما اتعملش للعمود {0}: مش من أعمدة المبنى.',
  'the lateral case {0} does not close: {1}':
      'الحالة الجانبية {0} مش مقفولة: {1}',
  'the net allowable is {0} kPa': 'المسموح الصافي {0} ك.باسكال',
  'above the net allowable of {0} kPa': 'أعلى من المسموح الصافي {0} ك.باسكال',
  'Punching depth': 'عمق البنش',
  'Shear depth': 'عمق القص',
  'Flexure depth': 'عمق الانحناء',
  'the depth the check needs is {0} mm': 'العمق اللي الفحص بيطلبه {0} مم',
  'the bar schedule weighs the beam line for one storey':
      'جدول التسليح بيوزن خط الكمرة لدور واحد',
  'the slab marks are one floor': 'ماركات البلاطة محسوبة لدور واحد',
  '{0} bars, {1} mm cut, {2} kg': '{0} سيخ، طول القص {1} مم، {2} كجم',
  'needs {0} mm²/m and the schedule gives {1} mm²/m':
      'محتاجة {0} مم²/م والجدول بيدي {1} مم²/م',
  'no check is stored for a blinding footing: it is plain concrete under the pad, and its thickness comes from the Footings page':
      'مفيش فحص متخزن لقاعدة النظافة: دي خرسانة عادية تحت القاعدة، وسمكها من صفحة القواعد',
  '{0} kg of it is the main bars and {1} kg the stirrups':
      'منها {0} كجم أسياخ رئيسية و{1} كجم كانات',
  'the first along B, the second along L': 'الأول في اتجاه B، والتاني في اتجاه L',
  'Source': 'المصدر',
  'Footing size': 'مقاس القاعدة',
  'the Footings page: bars, dowels and mesh': 'صفحة القواعد: الأسياخ والاشاير والشبكة',
  'the Column page: main steel and stirrups': 'صفحة الأعمدة: الحديد الأساسي والكانات',
  'this kind is weighed once: the design keeps no split per member':
      'النوع ده بيتوزن مرة واحدة: التصميم مش محتفظ بتقسيم لكل عضو',
  'the seismic page: no seismic input is saved for this project':
      'صفحة الزلازل: مفيش مدخلات زلازل محفوظة للمشروع ده',
  'design base shear, {0} storeys': 'قوة القص الأساسية، {0} أدوار',
  'overturning factor, limit {0}': 'معامل الانقلاب، الحد {0}',
  'the overturning and sliding factors are not computed':
      'معاملا الانقلاب والانزلاق مش محسوبين',
  'the seismic run stopped before a number':
      'حساب الزلازل وقف قبل ما يوصل لرقم',
  'the slab cover': 'غطاء البلاطة',
  'open a kind to see its members, then a member to see its page':
      'افتح نوع تشوف أعضاؤه، وبعدين افتح العضو تشوف صفحته',
  'Formwork': 'الشدة الخشبية',
  'no slab panel reached the schedule, so no slab steel is counted':
      'مفيش بلاطة وصلت لجدول التسليح، فمفيش حديد بلاطات محسوب',
  'Parapet': 'سور السطح',
  'Lift shaft': 'بئر الأسانسير',
  'Retaining walls': 'الحوائط الساندة',
  'the slab design is waiting for {0}': 'تصميم البلاطة مستني {0}',
  '{0} of {1} beam lines have no designed depth, so no beam is measured: {2}': 'من {1} خط كمرة، {0} من غير عمق متصمم، فمفيش كمرة بتتقاس: {2}',
  'the slab thickness is not set':
      'سمك البلاطة مش مدخل',
  'the plan has no area yet':
      'المسقط لسه مفيهوش مساحة',
  'the foundation here is the footings on the Footings page: this building has no pile cap':
      'الأساس هنا هو القواعد اللي في صفحة القواعد: المبنى ده مالوش قاعدة خازوقية',
  'nothing of this family has been designed, so it carries no steel':
      'مفيش حاجة من العيلة دي اتصممت، فمالهاش حديد',
  'nothing measured, so there is no allowance to add':
      'مفيش حاجة مقاسة، فمفيش هالك يتضاف',
  'the tie-beam design is refused, so there is no tie to list':
      'تصميم كمرات الربط مرفوض، فمفيش وصلة تتسجل',
  'the stair is not laid out':
      'السلم مش متخطط',
  'reference value':
      'قيمة مرجعية',
  'a reference value - replace it with the soil report':
      'قيمة مرجعية — بدلها بقيمة تقرير الجسات',
  // The verification page's footing clause, 6-7-5-1: the sentence and the two
  // states, and the not-computed line. The page prints them through tr/trf, so
  // the English side is the key itself and the Arabic is here.
  'Footings, raft foundations and pile heads under seismic loads': 'القواعد وأساسات اللبشة وهامات الخوازيق تحت أحمال الزلازل',
  'there is no footing design': 'مفيش تصميم للقواعد',
  'a column or a wall: its bars extend into the footing for the bond length': 'عمود أو حائط: أسياخه تمتد داخل القاعدة بطول التماسك',
  'a footing under a column that may see seismic tension: top steel for the tension moment': 'قاعدة يرتكز عليها عمود قد يتعرض لقوى شد من الزلازل: تسليح علوي لعزم الشد',
  'not computed: there is no designed footing to read a tension state off': 'مش محسوب: مفيش قاعدة مصممة أقرأ عليها حالة الشد',
  'a column or a wall: its bars extend into the footing for the bond length, with a right-angle leg': 'عمود أو حائط: أسياخه تمتد داخل القاعدة بطول التماسك مع رجل بزاوية قائمة',
  'available {0} mm, required {1} mm ({2}){3}': 'المتاح {0} مم والمطلوب {1} مم ({2}){3}',
  'tension': 'شد',
  'compression': 'ضغط',
  ', and the right-angle leg is drawn': '، والرجل القائمة مرسومة',
  ', and the right-angle leg is not drawn': '، والرجل القائمة مش مرسومة',
  'no seismic case is stated, so whether the column sees tension is not known, and the top steel is not designed': 'مفيش حالة زلزالية معلنة، فمش معروف إذا كان العمود بيتعرض لشد، والتسليح العلوي مش مصمم',
  'the column is in tension {0} kN under 0.90D - E_v, the clause asks for top steel, and this engine does not design it': 'العمود في شد {0} ⁦kN⁩ تحت ⁦0.90D⁩ − ⁦E_v⁩، والبند بيطلب تسليح علوي، والمحرك مابيصممهوش',
  'the seismic axial is +{0} kN: no tension, so no top steel is required': 'المحوري الزلزالي +{0} ⁦kN⁩: مفيش شد، فمفيش تسليح علوي مطلوب',
  'not computed - needs d_r': 'مش محسوب - محتاج ⁦d_r⁩',
  'The stability coefficient θ is not computed: no storey carries an elastic drift d_r (8-8-2-2 p.150). The forces below are S_d λ W, and the second-order amplification 1/(1-θ) is not verified - review the drifts. The verdict on the structure is review until they are.': 'معامل الاستقرار θ مش محسوب: مفيش إزاحة ⁦d_r⁩ لكل دور (8-8-2-2 ص.150). القوى تحت محسوبة من ⁦S_d⁩ λ W، ومضاعفة تأثيرات الدرجة الثانية 1/(1−θ) غير متحققة — راجع الإزاحات. الحكم على المنشأ ⁦review⁩ لحد ما تتأكد.',
  'θ is not computed - no d_r, and the second-order effects are not verified (8-8-2-2 p.150-151)': 'θ مش محسوب — مفيش ⁦d_r⁩، وتأثيرات الدرجة الثانية غير متحققة (8-8-2-2 ص.150–151)',
  'θ is not computed: it needs d_r at every storey from a displacement analysis. The forces printed are S_d λ W, and the second-order amplification 1/(1-θ) is not verified - review the drifts.': 'θ مش محسوب: محتاج ⁦d_r⁩ لكل دور من تحليل الإزاحات. القوى المطبوعة هي ⁦S_d⁩ λ W، ومضاعفة تأثيرات الدرجة الثانية 1/(1−θ) غير متحققة — راجع الإزاحات.',
  'Storey {0} is {1} m high, and every storey needs a height: without one there is no period, no spectrum and no base shear.': 'الدور رقم {0} ارتفاعه {1} م، ولازم يكون لكل دور ارتفاع: من غيره مفيش زمن ولا طيف ولا قص قاعدي.',
  'A height is required at every storey': 'لازم يكون لكل دور ارتفاع',
  // The pile caps, on the footings page: one row per column and the reason a
  // column has none. The engine returns the keys; the Arabic lives here.
  'Pile caps': 'قواعد الخوازيق',
  'PILE LAYOUT': 'توزيع الخوازيق',
  'its code names no column in the model': 'كودها مش بيسمي عمود في الموديل',
  'under each column, on its own load': 'تحت كل عمود، على حمله',
  'No pile cap': 'مفيش قاعدة خوازيق',
  'the borehole layers': 'طبقات الجسة',
  'the nominal maximum aggregate size': 'أكبر مقاس للركام',
  'the dead-to-live split the service load is taken with': 'نسبة الحمل الميت للحي اللي بيتحسب بيها الحمل الخدمي',
  'the soil on the project is the sample, so there is no capacity and no count to make from it': 'التربة اللي على المشروع عينة مش موقعك، فمفيش قدرة ولا عدد يتحسبوا',
  'no layer is recorded at the founding level, so there is no pile type to choose and no capacity to compute': 'مفيش طبقة مسجلة عند منسوب التأسيس، فمفيش نوع خازوق يتختار ولا قدرة تتحسب',
  'the borehole ends at or above the founding level, so there is no layer for a pile to stand in': 'الجسة بتخلص عند منسوب التأسيس أو فوقه، فمفيش طبقة يقف فيها الخازوق',
  'the column carries no load at its base, so there is nothing to put on a pile': 'العمود مش شايل حمل عند قاعدته، فمفيش حاجة تتحط على خازوق',
  'the column design did not run, so there is no load to put on a pile': 'تصميم الأعمدة ماشتغلش، فمفيش حمل يتحط على خازوق',
  'the one bearing pressure the project holds: the ground has no layers, so nothing derives it': 'ضغط التحمل الوحيد اللي المشروع شايله: مفيش طبقات، فمفيش حاجة تشتقه',
  'the ground has no layers and no bearing pressure is entered': 'مفيش طبقات ولا ضغط تحمل مدخل',
  'no layer carries a q_all, so the typed pressure decides': 'مفيش طبقة عليها ⁦q_all⁩، فالرقم المكتوب هو اللي بيحكم',
  'no layer carries a q_all and none is typed': 'مفيش طبقة عليها ⁦q_all⁩ ولا رقم مكتوب',
  'the model holds no wall yet: draw the walls on the plan and they arrive here':
      'الموديل مفيهوش حيطة لسه: ارسم الحوائط على الرسمة وهي بتيجي هنا',
  'Draw the walls on the plan': 'ارسم الحوائط على الرسمة',
  'the model holds no wall yet': 'الموديل مفيهوش حائط لسه',
  'the walls are not computed': 'الحوائط مش محسوبة',
  'not placed': 'مش متوضع',
  'the wall plate is exported from the plates page': 'لوحة الحائط بتتصدر من صفحة اللوحات',
  'the plate carries the shear state as a note, in the engine\'s own words': 'اللوحة بتحمل حالة القص كملاحظة، بنص المحرك نفسه',
  'The steel, as the schedule cuts it': 'التسليح، زي ما الجدول بيقطعه',
  'the same rows the plate and the bill are cut from': 'نفس الصفوف اللي اللوحة والحصر بيتقطعوا منها',
  '{0} walls in the model': '{0} حائط في الموديل',
  'Q_u, from the frame analysis': '⁦Q_u⁩، من تحليل الإطار',
  'from the frame analysis': 'من تحليل الإطار',
  'Part of the seismic system': 'جزء من النظام المقاوم للزلازل',
  'the change was not saved': 'التغيير ماتحفظش',
  'Shear, 6-8-3-5': 'القص، 6-8-3-5',
  'Concentrated vertical steel at the ends and corners': 'التسليح الرأسي المركز عند الأطراف والأركان',
  'Minimum vertical steel': 'أدنى تسليح رأسي',
  'Maximum vertical steel': 'أقصى تسليح رأسي',
  'Vertical bar diameter': 'قطر أسياخ التسليح الرأسي',
  'Vertical bar spacing': 'تباعد أسياخ التسليح الرأسي',
  'Horizontal bar diameter': 'قطر أسياخ التسليح الأفقي',
  'Horizontal bar spacing': 'تباعد أسياخ التسليح الأفقي',
  'Moment capacity against the design moment': 'سعة العزم مقابل عزم التصميم',
  'Moment capacity  Mu': 'سعة العزم ⁦Mu⁩',
  'the steel this section gives against the moment it is designed for':
      'الحديد اللي المقطع بيديه مقابل العزم المصمم عليه',
  'Span moment  M': 'عزم البحر  M',
  "the span's own moment, before any override the design was given": 'عزم البحر نفسه، قبل أي تجاوز اتدى للتصميم',
  'Design moment used  Mu': 'عزم التصميم المستخدم  ⁦Mu⁩',
  'the moment this section was designed for': 'العزم اللي اتصمم عليه المقطع ده',
  'clear height over the diameter; Table 6-7 p.6-43 for the short-column limit, Table 6-8 for the ceiling':
      'الارتفاع الصافي على القطر؛ جدول 6-7 ص.6-43 لحد العمود القصير، وجدول 6-8 للسقف',
  'the design is being computed': 'التصميم بيتحسب',
  'the numbers fill this page when the run finishes; there is nothing to type or open':
      'الأرقام هتكمل الصفحة دي لما التشغيل يخلص؛ مفيش حاجة تتكتب أو تتفتح',
  'the design has not run yet': 'التصميم لسه ماتشغلش',
  'Computing': 'بيتحسب',
  'the columns are being designed; the page fills itself when the run finishes':
      'الأعمدة بتتصمم؛ الصفحة هتكمل لوحدها لما التشغيل يخلص',
  'Section limit  Mu lim': 'حد المقطع  ⁦Mu⁩ ⁦lim⁩',
  'the balanced limit of the section as detailed': 'حد الاتزان للمقطع كما هو مفصل',
  'Moment against the section limit': 'العزم مقابل حد المقطع',
  'the design moment against the balanced limit': 'عزم التصميم مقابل حد الاتزان',
  'Ties linking the vertical and horizontal steel': 'الكانات اللي بتربط الراسي والأفقي',
  'The total vertical steel, 0.40 % of the section': 'التسليح الرأسي الكلي، 0.40٪ من المقطع',
  'Axial capacity, Eq 6-56': 'سعة المحوري، معادلة 6-56',
  'Slenderness against its limit': 'النحافة مقابل حد الجدول 6-13',
  'M-N interaction in the wall plane (extra analysis)': 'تقاطع العزم والمحوري في مستوى الحائط (تحليل إضافي)',
  'Vertical distributed steel, 6-5 and the seismic floor': 'التسليح الرأسي الموزع مقابل 6-5 والحد الزلزالي',
  'Vertical bar and spacing, seismic clause': 'قطر وتباعد الأسياخ الرأسية حسب بند الزلازل 6-8-3-3-1',
  'Horizontal distributed steel area': 'مساحة التسليح الأفقي الموزع',
  'Horizontal bar and spacing, seismic clause': 'قطر وتباعد الأسياخ الأفقية حسب بند الزلازل 6-8-3-3-2',
  '0.40 % floor, 6-5-2-2-1 alone': 'أرضية ٠٫٤٠٪ المنصوصة في 6-5-2-2-1 لوحدها، من غير صف جدول ٦-١٤',
  'Elements outside the seismic-resisting system': 'العناصر خارج النظام المقاوم للزلازل',
  'Tie beams between coupled shear walls': 'الكمرات الرابطة بين حوائط القص المزدوجة',
  'concentrated, both ends': 'مركز، على النهايتين',
  'Lf, the clear distance between horizontal supports': 'المسافة الصافية بين الركائز الأفقية ⁦Lf⁩',
  'k from Eq 6-56': 'المعامل k من معادلة 6-56',
  'the support case (1 = more than one horizontal support, 2 = a single one)': 'حالة الركيزة (1 = أكثر من ركيزة أفقية، 2 = ركيزة واحدة)',
  'the bracing class (1 = restrained at both ends, 2 = free to rotate)': 'فئة التقييد (1 = مقيد من الطرفين، 2 = حر الدوران)',
  'field missing': 'ناقص حقل',
  'the slenderness ratio against the limit the table gives this restraint': 'نسبة النحافة مقابل الحد اللي الجدول بيديه للتقييد ده',
  'the moment capacity from the interaction against M2, the design moment': 'سعة العزم من تفاعل المحوري والعزم مقابل عزم التصميم ⁦M2⁩',
  'enter Q_u from the analysis': 'أدخل ⁦Q_u⁩ من تحليل الإطار',
  'P_u': 'P_u',
  'Q_u': 'Q_u',
  'Rib bars · count / running to the support': 'أسياخ النصب · العدد / المستمرة للركيزة',
  'the minimum governs; the flexure value is below it': 'الحد الأدنى بيحكم؛ قيمة الانحناء أقل منه',
  'the count is arithmetic · where the bars that do not run on may stop is not known here, so no cut-off is claimed, and the clause that says how many continue (6-2-2-4) is not read': 'العدد حسابي · مكان وقوف الأسياخ اللي مش مكملة للركيزة مش معروف هنا، فمفيش نقطة قطع تدعى، وبند عدد الأسياخ المستمرة (6-2-2-4) مش مقروء',
  'the count is arithmetic · the {0} that do not run on may stop at {1} mm from the face, where the moment passes what the others carry plus Ld': 'العدد حسابي · {0} أسياخ مش مكملة للركيزة تقدر تقف عند {1} مم من الوجه، عند النقطة اللي العزم فيها يعدي اللي شايلينه الباقيين + ⁦Ld⁩',
  'Ribbed panel steel': 'حديد البلاطة المفرغة',
  'the sum of the panel\'s own schedule rows': 'مجموع صفوف جدول البلاطة نفسها',
  'The building\'s panels': 'بلاطات المبنى',
  'required: the app\'s own flexure formula · minimum: 6-2-1-2-3': 'المطلوب: صيغة التطبيق للانحناء · الحد الأدنى: 6-2-1-2-3',
  'flexure: the app\'s own formula · minimum: 6-2-1-2-3': 'الانحناء: صيغة التطبيق · الحد الأدنى: 6-2-1-2-3',
  'Sub-slab steel · minimum': 'حديد البلاطة السفلية · حد أدنى',
  'a minimum, not a design: 6-2-1-2-3 on the topping section; the blocks carry nothing, 6-2-2-1 p.6-14': 'حد أدنى وليس تصميما: 6-2-1-2-3 على مقطع الطبة؛ البلوك لا يحمل شيئا، 6-2-2-1 ص.6-14',
  'the count is arithmetic · two bars run to the support, this app\'s own floor; 6-2-2-4 sets how many continue, and this app keeps two': 'العدد حسابي · التنين اللي بيوصلوا للركيزة قرار التطبيق: بند عدد الأسياخ المستمرة 6-2-2-4 بيحدد كام سيخ يكمل، والتطبيق بيمشي اتنين',
  'copied from the main rib, {0} mm wide by {1} mm deep: the app\'s own decision, not a design of the transverse rib': 'منسوخ من العصب الرئيسي، عرض {0} مم وعمق {1} مم: قرار التطبيق، مش تصميم للعصب العرضي',
  'span + 2 x 0.75 Ld, the sheet\'s own rule (Bars!I46) and not a code clause; the curtailment note in 6-2-2-4 is read: it sets a solid zone over the support and prints no length. The app\'s decision: the solid zone is the support width, and that width is the supporting beam\'s - a number this engine does not hold, so the row names the decision and no length': 'البحر + 2 × 0.75 ⁦Ld⁩، قاعدة الشيت ⁦Bars⁩!⁦I46⁩ مش بند كود؛ وملاحظة التقصير في 6-2-2-4 مقروءة: بتطلب التصميت عند الركيزة وما بتحددش طوله. قرار التطبيق: منطقة التصميت = عرض الركيزة، والعرض ده عرض الكمرة الساندة — رقم المحرك ده مش ماسكه، فالسطر بيسمي القرار ومابيطبعش طول',
  'Transverse rib steel · bottom / top': 'حديد العصب العرضي · سفلي / علوي',
  'the same section as the main rib, {0} mm wide by {1} mm deep': 'نفس مقطع العصب الرئيسي، عرض {0} مم وعمق {1} مم',
  'Rib bars · development length': 'أسياخ النصب · طول التمديد',
  'Rib bars · may stop at': 'أسياخ النصب · ممكن تقف عند',
  'the print sets no moment along the span, so this app claims no cut-off point: every bar runs to the support': 'الطبعة مش بتطبع عزم على طول البحر، فالتطبيق مش بيدعي نقطة قطع: كل سيخ بيمشي للركيزة',
  'from the face of the support, past the development length': 'من وجه الركيزة، بعد طول التمديد',
  'Transverse ribs': 'الأعصاب العرضية',
  'rib': 'عصب',
  'CODE 6-2-2-2 pp.6-14, 6-15: one rib at mid-span at 3 kN/m2 or less; above it one rib for 4.00-7.00 m and three over 7.00 m': 'كود 6-2-2-2 ص.6-14، 6-15: عصب واحد في منتصف البحر عند 3 ⁦kN/m2⁩ أو أقل؛ فوق كده عصب واحد لبحر 4.00-7.00 م وتلاتة فوق 7.00 م',
  'The same numbers as the fields, drawn to the bay': 'نفس أرقام الحقول، مرسومة على البحر',
  'vertical scale x3': 'المقياس الرأسي ×3',
  'The waffle is not drawn yet: its section is not the one-way ribbed one.': 'الوافل لسه مش بيترسم: قطاعه مش قطاع الاتجاه الواحد.',
  'Ends held': 'الأطراف مسنودة',
  'the panel\'s own state, and the state every row below was designed on': 'حالة البلاطة نفسها، وكل صف تحتها اتصمم عليها',
  'Support moment': 'عزم الركيزة',
  'not computed: the engine gave no support moment for this panel': 'مش محسوب: المحرك مرجعش عزم ركيزة للبلاطة دي',
  'the hogging case of the support state, Eq [6-2] p.6-5': 'حالة العزم السالب لحالة الارتكاز، ⁦Eq⁩ [6-2] ص.6-5',
  'Top steel over the support': 'الحديد العلوي على الركيزة',
  'no top steel is claimed while the support moment is not computed': 'مفيش حديد علوي بيدعى والعزم مش محسوب',
  'from the support moment; minimum: 6-2-1-2-3': 'من عزم الركيزة؛ والحد الأدنى 6-2-1-2-3',
  'Reaction per rib': 'رد الفعل لكل عصب',
  'the bottom steel is taken on wl²/8 over the design span, which is more than the mid-span moment of a continuous panel, so it is conservative; the top steel is computed from the support moment of 6-2; the curtailment note in 6-2-2-4 is read: it sets a solid zone over the support and prints no length, so this app takes the solid zone as the support width and every bar runs to the support': 'الحديد السفلي محسوب على wl²/8 على بحر التصميم، وهو أكبر من عزم البحر للبلاطة المستمرة، فهو محافظ؛ والحديد العلوي محسوب من عزم الركيزة، البند 6-2؛ وملاحظة التقصير في 6-2-2-4 مقروءة: بتطلب التصميت عند الركيزة وما بتحددش طوله — التطبيق بياخد منطقة التصميت = عرض الركيزة، وكل سيخ بيمشي للركيزة',
  'no increase: the panel is stated simply supported': 'مفيش زيادة: البلاطة معرفة بسيطة',
  '6-1 (d) p.6-1: +10% at the first support': '6-1 د ص.6-1: +10% عند أول ارتكاز',
  '6-1 (d) p.6-1: +20% at the face of the first interior support': '6-1 د ص.6-1: +20% عند وجه أول ركيزة داخلية',
  'no increase: 6-1 (d) is about continuous slabs': 'مفيش زيادة: البند 6-1 د بتخص البلاطات المستمرة',
  'Shear at d from the face': 'القص عند d من الوجه',
  'Shear stress / limit': 'إجهاد القص / الحد',
  'limit 0.16 sqrt(fcu/gamma_c), cl. 6-2-1-2-4': 'الحد 0.16 جذر ⁦fcu/⁩γc، بند 6-2-1-2-4',
  'How the ends are held': 'إزاي الأطراف مسنودة',
  'Simply supported': 'بسيطة',
  'End span': 'بحر طرفي',
  'Topping bar db': 'قطر سيخ الطبة',
  'Topping mesh · short way': 'شبكة الطبة · الاتجاه القصير',
  'Topping mesh · long way': 'شبكة الطبة · الاتجاه الطويل',
  'capped at 200 mm by 6-2-1-3-4-أ p.6-9, which is the two-way slab clause: a ribbed slab has no spacing cap of its own in 6-2-2': 'بسقف 200 مم من 6-2-1-3-4-أ ص.6-9، وهو بند بلاطات الاتجاهين: البلاطة المفرغة ليس لها سقف مسافة خاص بها في 6-2-2',
  'The waffle is still designed on the one-way ribbed path; the coefficient table is not read yet.': 'حساب الوافل لسه على مسار الاتجاه الواحد — الأعصاب في اتجاه واحد — وجدول معاملات الاتجاهين بيتقرا.',
  'Panel type': 'نوع البلاطة',
  'Ribbed (hordi)': 'مفرغة هوردي',
  'Waffle': 'وافل',
  'a ribbed panel: the ribs, the topping and the block between': 'بلاطة مفرغة: الأعصاب والطبة والبلوك بينهم',
  'a solid panel: the section, and nothing else': 'بلاطة صلبة: المقطع وبس',
  'Clear space between ribs e': 'الصافي بين الأعصاب e',
  'Rib spacing S, centres': 'تباعد الأعصاب S بين المراكز',
  'Rib width b': 'عرض النصب b',
  'Block density': 'كثافة البلوك',
  'The self weight still weighs this panel as solid: this density is not read in the calculation.':
      'الوزن الذاتي لسه بيحسب البلاطة دي مصمتة: الكثافة دي مش مقروءة في الحساب.',
  'Topping ts': 'سماكة الطبة ⁦ts⁩',
  'Overall depth t': 'العمق الكلي t',
  'Rib steel · required / minimum': 'حديد النصب · المطلوب / الحد الأدنى',
  'Topping steel · flexure / minimum': 'حديد الطبة · الانحناء / الحد الأدنى',
  'Rib bars · to support / required': 'أسياخ النصب · للركيزة / المطلوب',
  'the minimum steel governs this rib': 'الحد الأدنى للحديد هو اللي بيحكم النصب ده',
  'Sub-slab steel': 'حديد البلاطة السفلية',
  'Effective span': 'البحر الفعال',
  'the durability table is not established in this tree yet': 'جدول الظروف البيئية لسه مش مقروء في النسخة دي',
  'the centre-to-centre distance': 'المسافة بين المراكز',
  'clear span plus the slab thickness': 'البحر الصافي + سماكة البلاطة',
  '1.05 times the clear span': '1.05 × البحر الصافي',
  'the clear span': 'البحر الصافي',
  'The worst number in the set, and every check behind it': 'أعلى رقم في المجموعة، وكل فحص وراه',
  'per panel, {0} × {1} m, {2} mm deep, ribs at {3} mm':
      'لكل بلاطة، {0} × {1} م، عمق {2} مم، والأعصاب كل {3} مم',
  'the count is arithmetic · the {0} that do not run on may stop at {1} mm '
      'from the face, where the moment passes what the others carry plus Ld · '
      "two bars run to the support, this app's own floor; 6-2-2-4 sets how many continue, and this app keeps two":
      'العدد حساب · ال{0} اللي مش مكملة قد ما تقف على {1} مم من الوش، حيث '
      'العزم بيعدي اللي الباقي شايله زائد ⁦Ld⁩ · واللي بيكمل للركيزة اتنين، قرار '
      'التطبيق؛ والبند 6-2-2-4 بيحدد العدد، والتطبيق بيمشي اتنين',
  '—': '—',
  'The frame as a section: each member with its own b×h, the joints cast, and the extreme moment written on the member that carries it':
      'الإطار كمقطع: كل عنصر بأبعاده، والعقد مصبوبة، والعزم الأقصى مكتوب على العنصر اللي شايله',
  'Members: b×h in mm. Dimensions: m. End moments: kN·m. Supports: fixed or pinned as chosen above.':
      'العناصر: العرض×العمق بالمم. الأبعاد بالمتر. عزوم الأطراف بالكيلو نيوتن·متر. الارتكاز مقيد أو مفصلي زي ما اخترت فوق.',
  'Column {0}': 'عمود {0}',
  'Footing {0}': 'قاعدة {0}',
  'Slab {0}': 'بلاطة {0}',
  // The two element keys the engines hand out and this dictionary did not
  // answer: `elementLabel` printed the key itself, so a pile cap and a stair
  // were the two elements named in English on an Arabic page.
  'Pile cap {0}': 'قاعدة خازوقية {0}',
  // The verification header's line for the families that produced no rows: the
  // one number a header that counts rows cannot show.
  '{0} families have no check: {1}': '\u2068{0}\u2069 عائلة من غير أي فحص: \u2068{1}\u2069',
  'nothing was computed for it': 'مفيش أي حاجة اتحسبت لها',
  'Stair {0}': 'سلم {0}',
  'Highest utilisation': 'أقصى استغلال',
  'the requirement for {0} is the greater of {1}': 'المطلوب لـ{0} هو الأكبر من {1}',
  'and': 'و',
  'the bracing is not stated, so table 6-8\'s slenderness cap is not read and no column is checked: the state is a claim about the walls and the five conditions of cl 6-4-2, and it is the engineer\'s to make': 'التقييد مش متسجل، فسقف النحافة بتاع جدول 6-8 مش مقروء ومفيش عمود بيتفحص: الحالة ادعاء عن الحوائط وخمس شروط في البند 6-4-2، وهي قرار المهندس',
  'the comparison needs the steel extended in this direction at the section, and this design names a bar per direction without where each one starts and ends, so the row stays a dash rather than a pass built on the panel\'s largest area': 'المقارنة محتاجة مساحة الحديد الممتد في الاتجاه ده عند المقطع، والتصميم بيسمي سيخ لكل اتجاه من غير ما يقول كل سيخ بيبدأ وينتهي فين، فالسطر بيفضل شرطة مش عدى مبني على أكبر مساحة في البلاطة',
  '{0} per cent of the gross section, {1} mm2 a metre': '{0} في المية من القطاع الكلي، {1} مم2 للمتر',
  '0.6/f_y of it, {0} mm2 a metre': '⁦0.6/f_y⁩ منها، {0} مم2 للمتر',
  '0.3 f_ctr/f_y of it, Eq [6-61-b] on p.6-76, {0} mm2 a metre': '0.3 ⁦f_ctr/f_y⁩ منها، معادلة ⁦6-61-b⁩ ص.6-76، {0} مم2 للمتر',
  'never fewer than five 10 mm bars a metre, {0} mm2': 'مش أقل من خمس أسياخ 10 مم في المتر، {0} مم2',
  'a suspended slab': 'بلاطة معلقة',
  'a slab cast on the ground': 'بلاطة مصبوبة على الأرض',
  'the grade or the thickness is not held, so the clause asks for an area this app cannot work out': 'الدرجة أو السمك مش موجود، فالبند بيطلب مساحة التطبيق مش قادر يحسبها',
  'the clause asks for 0.6/f_y of the gross section and the steel grade is not held': 'البند بيطلب ⁦0.6/f_y⁩ من القطاع الكلي ودرجة الحديد مش موجودة',
  'Eq [6-61-b] asks for 0.3 f_ctr/f_y and the steel grade is not held': 'معادلة ⁦6-61-b⁩ بتطلب 0.3 ⁦f_ctr/f_y⁩ ودرجة الحديد مش موجودة',
  'under review: {0} · {1} · {2} %': 'تحت المراجعة: {0} · {1} · {2} %',
  'no check carries both a number and a limit yet': 'مفيش فحص معاه رقم وحد في نفس الوقت لسه',
  'the other {0} checks': 'الفحوصات التانية: {0}',
  '6-1 (d), printed p.6-1: reaction at the first support +10%, shear at the face of the first interior support of an end span +20%': '6-1 د، المطبوع ص.6-1: رد الفعل عند أول ارتكاز +10%، والقص عند وجه أول ركيزة داخلية لبحر طرفي +20%',

  'no increase: the panel is stated simply supported, and 6-1 (d) is about continuous slabs': 'لا زيادة: البلاطة معلنة بسيطة الارتكاز، والبند 6-1 د يخص البلاطات المستمرة',

  'the thickness is not stated': 'السماكة مش محددة',
  'the length is not stated': 'الطول مش محدد',
  'the height is not stated': 'الارتفاع مش محدد',
  'the position is not a number': 'الموقع مش رقم',
  'Thickness required': 'السماكة المطلوبة',
  // The two-way panel's printed coefficient table, the route that produced
  // each moment, the concentrated load of cl. 6-2-1-5-2, and the two
  // conditions of the yield-line method.
  'Moment coefficients \u03b1, \u03b2 \u00b7 table {0}': 'المعاملات α و β · جدول {0}',
  'table (6-1), p.6-8: a solid slab cast with beams at a live load of 5 kN/m\u00b2 or less': 'جدول (6-1)، ص.6-8: بلاطة مصمتة مصوبة مع الكمرات، حمل حي 5 ⁦kN/⁩م² أو أقل',
  'table (6-2-b), p.6-15: the live load is above 5 kN/m\u00b2, and the paragraph on p.6-9 sends it there': 'جدول (6-2-ب)، ص.6-15: الحمل الحي أكبر من 5 ⁦kN/⁩م²، والفقرة على ص.6-9 بتحول له',
  "the code route governed here at {0}; the sheet's table gave {1}, which is lower": 'طريق الكود حكم هنا ب{0}؛ وجدول الشيت أعطى {1} وهو أقل',
  'the shared-edge moment of 6-9 needs the neighbouring panel, and this engine designs one bay at a time': 'عزم الحد المشترك في معادلة 6-9 محتاج البلاطة المجاورة، والمحرك بيمشي باكية واحدة',
  'Concentrated load \u00b7 6-2-1-5-2': 'حمل مركز · 6-2-1-5-2',
  'Concentrated load P_a1 / P_b1': 'الحمل المركز ⁦P_a1⁩ / ⁦P_b1⁩',
  'Eq 6-13a / 6-13b': 'معادلة 6-13-أ / 6-13-ب',
  'Distribution width, short / long \u00b7 Eq 6-14 / 6-15': 'عرض التوزيع، قصير / طويل · معادلة 6-14 / 6-15',
  'S1 and S2 from the contact area plus 2c + t, figure 6-3': '⁦S1⁩ و⁦S2⁩ من مساحة التلامس زائد ⁦2c⁩ + t، شكل 6-3',
  'Extra moment from the point load, short / long': 'العزم الإضافي من الحمل المركز، قصير / طويل',
  "the share over its own printed width, on the panel's own span denominator": 'النصيب على عرض التوزيع المطبوع، وعلى مقام البحر الخاص بالبلاطة',
  'Total moment the steel is designed on, short / long': 'العزم الكلي اللي الحديد بيتصمم عليه، قصير / طويل',
  "the distributed moment plus the point load's own": 'عزم الحمل الموزع زائد عزم الحمل المركز',
  "M'u / Mu \u00b7 6-2-1-4": "M'u / Mu \u00b7 6-2-1-4",
  'c/d \u00b7 6-2-1-4': 'c/d \u00b7 6-2-1-4',
  'the panel is designed by the coefficient route, not by the yield-line method, so this condition does not apply': 'البلاطة متصممة بطريق المعاملات، مش بطريقة خطوط الكسر، فالشرط ده مش منطبق',
  'the yield-line method is not used for this panel': 'طريقة خطوط الكسر مش مستخدمة للبلاطة دي',
  'Concentrated load P': 'الحمل المركز P',
  'Contact length along the long span': 'بعد التلامس في اتجاه البحر الطويل',
  'Contact length along the short span': 'بعد التلامس في اتجاه البحر القصير',
  'L/t': 'L/t',
  // Two sentences the reports page hands to tr() with no entry behind them, so
  // an Arabic screen printed them in English. A key with no entry is the quiet
  // way that happens.
  'the beams plate set, from the same model the plates page draws: the schedule and the elevation on one sheet, the sections on the next':
      'طقم لوحات الكمرات، من نفس الموديل اللي صفحة اللوحات بترسمه: الجدول والمسقط في ورقة، والقطاعات في اللي بعدها',
  'Step: open the building and add a beam line':
      'الخطوة: افتح المبنى وضيف خط كمرة',
  'the project holds no building model yet, so there is no plate set to draw':
      'المشروع لسه مفيهوش موديل مبنى، فمفيش طقم لوحات يترسم',
  'Concentrated steel at the wall intersections': 'التسليح المركز عند تقاطعات الحوائط',
  'no end of this wall meets another wall, so there is no intersection to detail': 'مفيش طرف من الحائط ده بيلتقي بحائط تاني، فمفيش تقاطع يتفصل',
  'an end of this wall meets another wall: {0}. cl 6-8-3-3-3 (a) puts concentrated steel at the intersections and the pages this engine holds do not state how much, so the amount is UNDETERMINED': 'طرف من الحائط ده بيلتقي بحائط تاني: {0}. البند 6-8-3-3-3 (أ) بيحط حديد مركز عند التقاطعات، والصفحات اللي المحرك معاه مش بتقول مقداره — فالمقدار غير محدد',
  'this wall meets another wall: {0}. {1}': 'الحائط ده بيلتقي بحائط تاني: {0}. {1}',
  'cl 6-8-3-3-3 (a) puts concentrated steel at the intersections and the pages this engine holds do not state how much, so the amount is UNDETERMINED': 'البند 6-8-3-3-3 (أ) بيحط حديد مركز عند التقاطعات، والصفحات اللي المحرك معاه مش بتقول مقداره — فالمقدار غير محدد',
  'every joint on this wall is an end of a wall, so 6-8-3-3-3 (c) states the concentrated steel at each one: 0.2 per cent inside the critical region and 0.1 per cent outside it; how long the critical region is at a wall end is not stated on the pages this engine holds': 'كل تقاطع على الحائط ده هو نهاية حائط، فالبند 6-8-3-3-3 (ج) بيقول مقدار الحديد المركز عند كل واحد منهم: ٠٫٢٪ جوا المنطقة الحرجة و٠٫١٪ براها؛ وطول المنطقة الحرجة عند نهاية الحائط مش مذكور في الصفحات اللي المحرك معاه',
  'and the wall that ends there carries the steel of 6-8-3-3-3 (c): {0} mm2 inside the critical region (0.2 per cent of its section) and {1} mm2 outside it (0.1 per cent), tied by 6-8-3-3-3 (d)': 'والحائط اللي بينتهي عنده شايل حديد البند 6-8-3-3-3 (ج): {0} مم² جوا المنطقة الحرجة (٠٫٢٪ من مقطعه) و{1} مم² براها (٠٫١٪)، ومربوط بكانات حسب 6-8-3-3-3 (د)',
  // Q_u: the analysis computes the wall's share of the storey shear, and the
  // field on the card is the engineer's override of it. One value, one writer.
  'Q_u, the wall\'s share of the storey shear':
      'قوة القص على الحائط، نصيبه من قوة الدور',
  'not computed: the project holds no seismic run with a base shear, and no Q_u is entered':
      'مش محسوب: المشروع مافيهوش تحليل زلازالي بقوة قص أساس، ومفيش قوة قص مدخلة',
  'entered by the engineer, and it governs over the analysis\'s share of the storey shear (8-7-3-2-3 item 5, p.137)':
      'مدخل من المهندس، وهو الحاكم على نصيب التحليل من قوة الدور — 8-7-3-2-3 بند 5، ص.138',
  'the wall\'s share of the storey shear, divided over the walls by their own stiffness (8-7-3-2-3 item 5, p.137) with the torsional factor of 8-7-3-2-4, Eq 8-20':
      'نصيب الحائط من قوة الدور، موزعة على الحوائط بجساءتها هي — 8-7-3-2-3 بند 5، ص.138 — مع معامل اللي 8-7-3-2-4، معادلة 8-20',
  'your override': 'رقمك انت',
  'computed from the storey shear': 'محسوب من قوة الدور',
  'Q_u: the analysis computes it, and a number typed here is your override':
      'قوة القص: التحليل بيحسبها. الرقم اللي تكتبه هنا هو اللي بيتحسب.',
  'the wall\'s share of the shear at storey {0} - the forces at and above it - divided over the walls of that storey by their own stiffness (8-7-3-2-3 item 5, p.137) with the torsional factor of 8-7-3-2-4, Eq 8-20':
      'نصيب الحائط من قوة القص في الدور ⁦{0}⁩ — القوى عند الدور ده وفوقه — موزعة على حوائط الدور ده بجساءتها هي، 8-7-3-2-3 بند 5 ص.138، مع معامل اللي 8-7-3-2-4، معادلة 8-20',

  'The bracing in {0} is not stated, so H0/H has no table to read: table 6-10-1-a (braced) and table 6-10-1-b (unbraced) on p.6-45 both answer it, and neither is read on a guess. Answer the direction, or state the factor by hand.':
      'التقييد في {0} مش مذكور، فـ⁦H0/H⁩ مالوش جدول يتقرا: جدول 6-10-1-أ (مقيد) وجدول 6-10-1-ب (غير مقيد) ص.6-45 الاتنين بيجاوبوا عليه، ومفيش واحد فيهم بيتقرا على تخمين. جاوب على الاتجاه، أو اكتب المعامل بإيدك.',
  'concrete walls continuous over the full height of the building, connected to the foundations, carrying every horizontal force':
      'حوائط خرسانية مستمرة بكامل ارتفاع المبنى ومتصلة بالأساسات وتنقل كل القوى الأفقية',
  'a roughly symmetric layout in plan': 'توزيع متماثل تقريبا في المسقط',
  'no large openings that disturb the shear deformation': 'لا فتحات كبيرة تؤثر على تشكلات القص',
  'no sudden change of stiffness up the height': 'لا تغير فجائي في الجساءة على الارتفاع',
  'loads even over the full height': 'انتظام الأحمال على كامل الارتفاع',
  'Section too small': 'المقطع صغير',
  'the section is too small: make the column bigger':
      'المقطع صغير — كبر العمود',
  'Cover and bar': 'الغطا والسيخ',
  'Section limit': 'حد المقطع',
  'the section is too small: make the column bigger. {0} bars of {1} mm need {2} mm of perimeter at the clear spacing the clause asks for and this section gives {3} mm; the steel is {4} % against a {5} % ceiling':
      'المقطع صغير — كبر العمود. {0} سيخ قطر {1} مم محتاجين {2} مم محيط على التباعد الصافي اللي البند بيطلبه، والمقطع ده بيدي {3} مم؛ والحديد {4} ٪ مقابل سقف {5} ٪',
  'the cover was read for the bar the config carried and this section is built with {0} mm: the cover was not re-read for it':
      'الغطا اتحسب لسيخ تاني والمقطع ده مبني ب{0} مم: الغطا ما اتحسبش ليه تاني',
  'The model holds no wall, so there is no wall plate': 'الموديل مفيهوش ولا حائط، فمفيش لوحة حوائط',
  'The walls are not computed: {0} is not entered': 'الحوائط مش محسوبة: {0} مش مدخل',
  'The walls are not computed: {0} are not entered': 'الحوائط مش محسوبة: {0} مش مدخلة',
  'The walls are not computed: {0}': 'الحوائط مش محسوبة: {0}',
  'The column bar the walls are detailed to': 'سيخ العمود اللي الحوائط بتتقطع عليه',
  'Bar diameter, mm': 'قطر السيخ، مم',
  'the column design chose {0} mm, so the walls are detailed to it': 'تصميم الأعمدة اختار {0} مم، فالحوائط بتتقطع عليه',
  'no column design has chosen a bar yet: type the bar the walls are detailed to, and the walls design on it': 'تصميم الأعمدة لسه مااختارش سيخ: اكتب السيخ اللي الحوائط بتتقطع عليه، والحوائط تتصمم عليه',
  'Needs data: tie beams between coupled shear walls': 'محتاج بيانات — الكمرات الرابطة بين حوائط القص',
  'not part of this wall: cl 6-8-3-7 is checked once the six fields are entered': 'مش من تصميم الحائط ده: البند 6-8-3-7 بيتحقق لما الستة حقول تتكتب',
  'Shear force': 'قوة القص',
  'typed by hand': 'مكتوب بإيدك',
  'steel ratio': 'نسبة التسليح',
  'The analysis computes {0}; the rest is typed by hand': 'التحليل بيحسب: {0}. الباقي مكتوب بإيدك',
  'Beam {0}': 'كمرة {0}',
  // Check names the engines print: a name is the reader's sentence, not the
  // engine's, and an English one inside an Arabic row is the failure he sees
  // first. The beam, flat-slab and circular-column rows had none of these.
  'Sagging moment at midspan': 'عزم موجب في منتصف البحر',
  'Hogging moment at the support': 'عزم سالب عند الركيزة',
  'Shear stress against the section ceiling': 'إجهاد القص مقابل الحد الأعلى للمقطع',
  'Bearing at the support': 'تحمل الركيزة',
  'Lateral restraint of the compression face': 'التقييد الجانبي لوجه الضغط',
  'Longitudinal steel against the maximum': 'التسليح الطولي مقابل الحد الأقصى',
  'column strip': 'الشريحة العمودية',
  'condition 1: the panel ratio': 'الشرط 1: نسبة البلاطة',
  'condition 1: three rows each way': 'الشرط 1: تلات بحور في كل اتجاه',
  'condition 2: adjacent spans': 'الشرط 2: البحور المجاورة',
  'condition 3: live against dead': 'الشرط 3: الحمل الحي مقابل الميت',
  'drop panel depth': 'عمق البلاطة الساقطة',
  'drop panel width': 'عرض البلاطة الساقطة',
  'link diameter': 'قطر الكانة',
  'link spacing': 'تباعد الكانات',
  'minimum thickness': 'أقل سماكة',
  'punching': 'القص الثاقب',
  'section capacity': 'سعة المقطع',
  'slenderness': 'النحافة',
  'span-middle top bar length': 'طول الحديد العلوي في منتصف البحر',
  'static moment': 'العزم الساكن',
  'strip moments': 'عزوم الشرائح',
  'strip widths': 'عروض الشرائح',
  // The source line under a check: what the verdict was built on. An English
  // source on an Arabic row is a verdict the reader cannot check. Clause and
  // equation numbers are not translated - they are the code's own labels.
  'e against L/6, the kern of a rigid pad': 'e مقابل ⁦L/6⁩، نواة قاعدة صلدة',
  'the app\'s own arithmetic on the engine\'s inputs': 'حساب التطبيق نفسه على مدخلات المحرك',
  'the cover was read for another bar': 'الغطاء اتقرأ لسيخ تاني',
  'the footing has no equilibrium: no lateral case reached it': 'القاعدة مالهاش اتزان: مفيش حالة أفقية وصلتلها',
  'uplift': 'الرفع',
  'uplift is not verified': 'الرفع مش متحقق',
  'uplift is not verified: nothing computes the smallest axial the column puts on this footing': 'الرفع مش متحقق: مفيش حاجة بتحسب أقل حمل محوري العمود بيحطه على القاعدة',
  'uplift is not verified: no combination puts the column in tension, and its design assumes it is in compression': 'الرفع مش متحقق: مفيش تركيبة بتحط العمود في شد، وتصميمه مفترض إنه مضغوط',
  'the column pushes down {0} kN at its smallest, so the pad does not lift': 'العمود بيدفع لتحت {0} ⁦kN⁩ في أقل حالة، فالقاعدة مش هترتفع',
  'the tension is {0} kN and what holds the pad down is {1} kN': 'الشد {0} ⁦kN⁩ واللي ماسك القاعدة {1} ⁦kN⁩',
  'the tension {0} kN is more than the {1} kN holding the pad down': 'الشد {0} ⁦kN⁩ أكتر من الـ {1} ⁦kN⁩ اللي ماسكة القاعدة',
  'the section capacity at the bottom face': 'سعة المقطع عند الوجه السفلي',
  'the section capacity at the top face': 'سعة المقطع عند الوجه العلوي',
  'the sizing loop\'s own exit': 'خروج حلقة التحجيم نفسها',
  'the steel the section holds': 'الحديد اللي المقطع شايله',
  'transformed section, n = 10, Eq [4-87]': 'مقطع مكافئ، n = 10، معادلة [4-87]',
  'M at the largest': 'العزم عند أكبر قيمة',
  'Simple beam, triangular load, peak at A': 'كمرة بسيطة، حمل مثلثي، القمة عند A',
  'Simple beam, triangular load, peak at B': 'كمرة بسيطة، حمل مثلثي، القمة عند B',
  'without laps {0} · with laps {1}': 'من غير وصلات {0} · بوصلات {1}',
  'the workbook prints {0}': 'الشيت بيطبع {0}',
  'the workbook laps {0} m in compression, the app {1} m in tension (cl. 4-2-5-4-1, p.4-58) — the difference {2} kg': 'الشيت بيحسب وصلة ضغط {0} م، والتطبيق وصلة شد {1} م، بند 4-2-5-4-1 ص.4-58 — الفرق {2} كجم',
  // The tools tab: the stiffness kernel's page, and its three cases.
  'The closed form is the reference: the kernel\'s number is the solution, the formula is the check, and the difference between them below 1e-9 prints as 0.': 'المعادلة المغلقة هي المرجع: رقم النواة هو الحل، والمعادلة هي الفحص، والفرق بينهم أقل من ⁦1e-9⁩ بيتطبع صفر.',
  'R_A': 'R_A',
  'R_B': 'R_B',
  'R_C': 'R_C',
  'midspan moment': 'عزم المنتصف',
  'left support shear': 'قص الركيزة اليسرى',
  'M max': 'أقصى عزم',
  'x of M max': 'موضع أقصى عزم',
  'deflection max': 'أقصى ترخيم',
  'x of deflection max': 'موضع أقصى ترخيم',
  'M at A': 'العزم عند A',
  'M max (sagging)': 'أقصى عزم موجب',
  'M at B': 'العزم عند B',
  'Simply supported beam, uniform load': 'كمرة بسيطة بحمل منتظم',
  'Propped cantilever, uniform load': 'ناتئ مسنود بحمل منتظم',
  'Two equal spans, continuous, uniform load': 'بحران متساويان، مستمرة، بحمل منتظم',
  'fixed at A · support at B': 'مثبتة عند A · ركيزة عند B',
  'pinned at A · support at B': 'مفصلية عند A · ركيزة عند B',
  'pinned at A · supports at B and C': 'مفصلية عند A · ركيزتان عند B وC',
  'span {0} m · load {1} kN/m · EI {2} kN·m²': 'بحر {0} m · حمل {1} ⁦kN/m⁩ · ⁦EI⁩ {2} kN·m²',
  'each span {0} m · load {1} kN/m · EI {2} kN·m²': 'لكل بحر {0} m · حمل {1} ⁦kN/m⁩ · ⁦EI⁩ {2} kN·m²',
  'every station measured from A': 'المواضع من A',
  'kernel': 'النواة',
  'formula': 'المعادلة',
  'diff': 'الفرق',
  'Stiffness kernel': 'نواة الصلابة',
  'One solver for every line: nodes, members, supports and loads in, reactions and section forces out.': 'حلال واحد لكل خط: عقد وأعضاء وركائز وأحمال داخلة، وردود أفعال وقوى قطاعات خارجة.',
  'Simple beam': 'كمرة بسيطة',
  'Propped cantilever': 'ناتئ مسنود',
  'Two spans': 'بحران',
  // The tools tab: the stiffness kernel's page, and its three cases.
  'Detailing · 6-2-1-3-4': 'التسليح · بند 6-2-1-3-4',
  'the design chose no bars, so there is no spacing to judge': 'التصميم مختارش أسياخ، فمفيش مسافة تتحكم',
  'Largest main-bar spacing in the moment regions': 'أكبر مسافة بين الأسياخ الرئيسية في مناطق العزوم',
  'cl. 6-2-1-3-4-أ, p.6-9: not more than 200 mm between the main bars in the moment regions, short / long': 'بند 6-2-1-3-4-أ، ص.6-9: أكبر مسافة بين الأسياخ الرئيسية في مناطق العزوم 200 مم، قصير / طويل',
  'Bars per metre in the moment regions': 'عدد الأسياخ في المتر في مناطق العزوم',
  'cl. 6-2-1-3-4-أ, p.6-9: at least 5 bars per metre. The same limit as the 200 mm above, stated as a count: 1000 / 200 = 5': 'بند 6-2-1-3-4-أ، ص.6-9: 5 أسياخ في المتر على الأقل. نفس حد الـ200 مم اللي فوق، مكتوب كعدد: 1000 / 200 = 5',
  'Secondary steel as a share of the main': 'التسليح الثانوي كنسبة من الرئيسي',
  'cl. 6-2-1-3-4-أ, p.6-9: the secondary direction is at least a quarter of the main one, on the areas the design computed': 'بند 6-2-1-3-4-أ، ص.6-9: الاتجاه الثانوي ربع الرئيسي على الأقل، على المساحات اللي التصميم حسبها',
  'Positive steel cut next to a continuous edge · 6-2-1-3-4-ب': 'تخفيض التسليح الموجب عند الحرف المستمر · بند 6-2-1-3-4-ب',
  'the clause allows a quarter off the positive steel next to a continuous edge, and this panel has none': 'البند بيسمح بربع تخفيض في التسليح الموجب عند الحرف المستمر، والبلاطة دي ملهاش حرف مستمر',
  'the clause allows a quarter off the positive steel next to a continuous edge. This engine does not take it: the steel is the full moment\'s, so the row is an allowance not taken, not a condition met': 'البند بيسمح بربع تخفيض في التسليح الموجب عند الحرف المستمر. المحرك مبياخدهوش: الحديد على العزم الكامل، فالسطر ده سماح مش متاخد، مش شرط متحقق',
  'not taken': 'مش متاخد',
  'SHEET TABLE': 'جدول الشيت',
  'the shared-edge moment of 6-9 needs the neighbouring panel, and this engine designs one bay at a time. The number is the workbook\'s table\'s, and it has no origin in the code': 'عزم الحد المشترك في معادلة 6-9 محتاج البلاطة المجاورة، والمحرك بيمشي باكية واحدة. والرقم من جدول الشيت، والجدول ده مالوش أصل في الكود',
  'the sheet\'s table governed here at {0}; the code route gave {1}, which is lower. The table the steel is designed on is the workbook\'s, and it has no origin in the code': 'جدول الشيت حكم هنا بـ{0}؛ وطريق الكود أعطى {1} وهو أقل. والجدول اللي الحديد بيتصمم عليه هو جدول الشيت، ومالوش أصل في الكود',
  'Minimum steel, top face': 'الحد الأدنى للحديد العلوي',
  'The clause floor governs the top steel here; the moment alone needs': 'الحد الأدنى للبند هو اللي بيحكم الحديد العلوي هنا؛ والعزم لوحده بيطلب',
  // Why a footing set has no footing under a column. The engine hands back a key
  // and its numbers, so these are the page's words with the numbers as slots.
  'the column design is refused: {0}': 'تصميم الأعمدة مرفوض: {0}',
  'the column design produced no columns for this model':
      'تصميم الأعمدة مطلعش أعمدة للموديل ده',
  'the column starts at floor {0}: it is carried by the floor below it, so it has no footing':
      'العمود بيبدأ من الدور {0}: الدور اللي تحته هو اللي شايله، فمالوش قاعدة',
  'the column is not active in the column design':
      'العمود مش فعال في تصميم الأعمدة',
  'the column has no design rows: its design was refused or never ran':
      'العمود مالوش صفوف تصميم: تصميمه مرفوض أو ماجراش',
  "the column's sizing loop did not settle in {0} passes, so the load it carries is short":
      'حلقة تحجيم العمود ماستقرتش في {0} لفة، فالحمل اللي شايله ناقص',

  // The two refusals the bill's footing row carries, as keys: the engine hands
  // them back with their numbers kept apart.
  'the seismic page has no input for this project':
      'صفحة الزلازل ملهاش مدخلات للمشروع ده',
  'the steel waste allowance from the sheet\'s practice value, {0}% of the steel in these rows: {1} kg. It is not a code value and is not folded into any element row above':
      'بدل الهالك من قيمة الشيت العملية، {0}% من حديد الصفوف دي: {1} كجم. ده مش رقم كود ومش مدموج في أي صف عنصر فوق',
  'the concrete waste allowance from the sheet\'s practice value, {0}%. It is not a code value. No row in this set carries a concrete volume, so there is nothing here for the percentage to act on':
      'بدل هالك الخرسانة من قيمة الشيت العملية، {0}%. ده مش رقم كود. مفيش صف في المجموعة دي شايل حجم خرسانة، فمفيش حاجة النسبة تشتغل عليها',
  'no footing has been designed: the columns it stands on have no design yet':
      'مفيش قاعدة اتصممت: الأعمدة اللي هي واقفة عليها لسه ملهاش تصميم',
  'Not entered: {0}. No manual cap is scheduled: the capacity is q_cup ~ sqrt(fcu / gamma_c) and the steel is As ~ 1/fy, so a cap without its grades has no bars to count. Enter them on the pile cap screen.':
      'مش مدخل: {0}. مفيش حصر لغطاء يدوي: المقاومة \u2066q_cup ~ sqrt(fcu / gamma_c)\u2069 والحديد \u2066As ~ 1/fy\u2069، فغطاء من غير درجاته مالوش أسياخ تتحسب. أدخلهم في شاشة الغطاء.',
  'the columns have no stated ends: the end condition at each end, cl 6-4-5-1, is not entered, and a column with no stated ends has no base numbers for a footing to take':
      'الأعمدة ملهاش نهايات مذكورة: حالة النهاية عند كل طرف، البند 6-4-5-1، مش مدخلة، والعمود اللي نهاياته مش مذكورة مالوش أرقام أساس القاعدة تاخدها',


  'the exposure section of table 4-11 is not set for this project, and the crack width limit is read from it':
      'قسم التعرض من جدول ⁦4-11⁩ مش متحدد للمشروع ده، وحد عرض الشرخ بيتقرا منه',

  'exterior, no edge beam': 'خارجي، من غير كمرة حافة',

  'Tie beam depth (Inputs C99)': 'عمق كمرة الربط (⁦Inputs C99⁩)',

  '0.15 % at 200 mm, 0.30 % at 600 mm, linear between, per face and direction':
      '⁦0.15 %⁩ عند ⁦200⁩ مم، و⁦0.30 %⁩ عند ⁦600⁩ مم، وخط مستقيم بينهم، لكل وش واتجاه',

  'No design: ': 'مفيش تصميم: ',
  // The keys this patch adds; a duplicate key is a compile error, so each one
  // is written only when the map does not already carry it.
  'exterior, with an edge beam': 'خارجي، بكمرة حافة',
  'Tie beam width (Inputs C98)': 'عرض كمرة الربط (⁦Inputs C98⁩)',
  'Cover to the link': 'الغطاء للكانة',

  // panelled screen — screens
  'Crossed beams': 'كمرات متقاطعة',
  'ECP 203-2025 · the grid of a two-way panel · 6-2-4 p.6-16': '⁦ECP⁩ 203-2025 · شبكة بلاطة تعمل في اتجاهين · بند 6-2-4 ص.6-16',
  'The panel': 'البلاطة',
  'the two spans set the share each beam takes': 'البحرين بيحددوا نصيب كل كمرة',
  'The long span': 'البحر الطويل',
  'The short span': 'البحر القصير',
  'The load': 'الحمل',
  'the long-span beam takes': 'كمرة البحر الطويل بتاخد',
  'the short-span beam takes': 'كمرة البحر القصير بتاخد',
  'The section and the materials': 'المقطع والمواد',
  'The slab thickness': 'سماكة البلاطة',
  'The beam width': 'عرض الكمرة',
  'The nominal maximum aggregate': 'المقاس الاعتباري الأكبر للركام',
  'The beam depth': 'عمق الكمرة',
  'The bar': 'السيخ',
  'The link': 'الكانة',
  'f_cu': 'fcu',
  'f_y': 'fy',
  'Which beam': 'أنهي كمرة',
  'the short-span beam': 'كمرة البحر القصير',
  'the long-span beam': 'كمرة البحر الطويل',
  'The design': 'التصميم',
  'enter the two spans, the load and the section, and the beam is designed': 'أدخل البحرين والحمل والمقطع، والكمرة تتصمم',
  'The line load': 'حمل المتر الطولي',
  'The moment before the reduction': 'العزم قبل التخفيض',
  'The angle the beam is skewed at': 'الزاوية اللي الكمرة مايلة بيها',
  'The reduction': 'معامل التخفيض',
  'The design moment': 'عزم التصميم',
  'The effective flange width': 'العرض الفعال للشفة',
  'The effective depth': 'العمق الفعال',
  'The steel': 'التسليح',
  'The minimum of 4-2-1-2-4': 'الحد الأدنى للبند 4-2-1-2-4',
  'The bars': 'الأسياخ',
  'The layers': 'عدد الطبقات',
  'The shear': 'القص',
  'The concrete shear stress': 'إجهاد القص للخرسانة',
  'The stirrup spacing': 'تباعد الكانات',
  'The checks': 'الفحوصات',
  'the demand against the capacity, and a word for the state, so a printed sheet still says it': 'المطلوب مقابل المتاح، وكلمة للحكم، عشان الورقة المطبوعة تقوله',
  'the shear against the section': 'القص مقابل المقطع',
  'the shear is over what the section takes, and no stirrup helps': 'القص أعلى من اللي المقطع بيستحمله، ومفيش كانة بتنفع',
  'the section takes the shear': 'المقطع بيستحمل القص',
  'who carries the shear': 'مين شايل القص',
  'the concrete alone': 'الخرسانة لوحدها',
  'the stirrups, at': 'الكانات، على',
  'the concrete alone carries the shear, so the spacing above is the minimum': 'الخرسانة لوحدها شايلة القص، فالتباعد اللي فوق هو الحد الأدنى',
  'the stirrups carry the shear, at the spacing above': 'الكانات شايلة القص، على التباعد اللي فوق',
  'the bars in a layer against the legs': 'الأسياخ في الطبقة مقابل الأرجل',
  'legs': 'أذرع',
  'more bars than legs is a detailing decision: raise the legs, or accept the bars between them': 'أسياخ أكتر من الأرجل قرار تفصيل: زوّد الأرجل، أو اقبل الأسياخ بينها',
  'the legs take the bars of one layer': 'الأرجل شايلة أسياخ الطبقة',
  'The drawing': 'الرسمة',
  'the section the numbers above belong to, with its dimensions on it': 'المقطع اللي الأرقام اللي فوق بتاعته، ومقاساته مرسومة عليه',  'Your own average, if you want one': 'متوسطك إنت، لو عايز واحد',
  'The load the panel carries': 'الحمل اللي البلاطة شايلاه',
  'the slab, the beams under it, and the average a square metre carries': 'البلاطة والكمرات اللي تحتها، والمتوسط اللي المتر المربع بيشيله',
  'The covering': 'التشطيبات',
  'The live load': 'الحمل الحي',
  'The beams\' total length': 'الطول الكلي للكمرات',
  'enter the covering, the live load and the beams\' length, and the average is computed': 'أدخل التشطيبات والحمل الحي وطول الكمرات، والمتوسط بيتحسب',
  'The slab alone': 'البلاطة لوحدها',
  'The beams, in total': 'الكمرات، بالكامل',
  'The panel area': 'مساحة البلاطة',
  'The average, which the design uses': 'المتوسط، اللي التصميم بيستخدمه',
  'the design below uses this average': 'التصميم اللي تحت بيستخدم المتوسط ده',
  'the design below uses your number': 'التصميم اللي تحت بيستخدم رقمك إنت',
  'and not the average above': 'ومش المتوسط اللي فوق',
  'The slab of the panel': 'بلاطة الكمرات المتقاطعة',
  'the thickness the span allows, and the steel the lecture puts in it': 'السماكة اللي البحر بيسمح بيها، والحديد اللي المحاضرة بتحطه فيها',
  'enter the short span, the thickness, the covering and the live load, and the slab is read': 'أدخل البحر القصير والسماكة والتشطيبات والحمل الحي، والبلاطة بتتقرا',
  'The thickness the span allows, from': 'السماكة اللي البحر بيسمح بيها، من',
  'The slab load': 'حمل البلاطة',
  'The depth, short direction': 'العمق في الاتجاه القصير',
  'The depth, long direction': 'العمق في الاتجاه الطويل',
  'the thickness inside the span\'s range': 'السماكة جوه مدى البحر',
  'the thickness sits inside the ratio the span allows': 'السماكة جوه النسبة اللي البحر بيسمح بيها',
  'the thickness is outside the ratio: the ratio is the lecture\'s and the engineer decides': 'السماكة بره النسبة: النسبة من المحاضرة والمهندس هو اللي بيقرر',
  'the floor of 4-3-1-3-2 p.4-66': 'الحد الأدنى للبند 4-3-1-3-2 ص.4-66',
  'The slab steel, each way': 'حديد البلاطة في كل اتجاه',
  'measured to the steel': 'مقاس للحديد',  'the code\'s floor for a slab': 'الحد الأدنى للكود للبلاطة',
  'the clear between layers': 'الخلوص بين الطبقات',

  // panelled checks — screens

  // panelled drawing — screens
  'the section and the steel are the engine\'s, on the clauses above': 'المقطع والتسليح من المحرك، على البنود اللي فوق',
  'the drawing is not to scale on a screen; the dimensions printed on it are the design\'s': 'الرسم مش بمقياس على الشاشة؛ المقاسات المكتوبة عليه هي مقاسات التصميم',
  'the founding level':
      'منسوب التأسيس',
  'the exposure section of table 4-11, which the crack width limit w_max is read from':
      'قسم التعرض من جدول ٤-١١، اللي حد فتح الشرخ ⁦w_max⁩ بيتقرا منه',
  'The tie section as the fields hold it: b and h, and nothing the engine has not computed':
      'مقطع الكمرة الرباطة زي ما الحقول شايلاه: ⁦b⁩ و⁦h⁩، ومفيش حاجة المحرك ماحسبهاش',
  'One panel and the two beams crossing it: the two spans and the width, and nothing the engine has not computed':
      'لوحة واحدة والكمرتين اللي بتتقاطعوا فيها: البحرين والعرض، ومفيش حاجة المحرك ماحسبهاش',
  'a span is missing or not above zero': 'بحر ناقص أو مش أكبر من صفر',
  'the slab thickness is not set or not above zero': 'سماكة البلاطة مش محددة أو مش أكبر من صفر',
  'the topping bar is not entered or not above zero on the slab page': 'سيخ الشريحة مش مدخل أو مش أكبر من صفر على صفحة البلاطة',
  // The soil report page: the borehole, its layers, the water, the test piles
  // and the recommendation. The Latin a reader has to keep straight - q_all,
  // SPT, cu, phi, gamma, the workbook cell - carries its own isolate.
  'SOIL REPORT': 'تقرير التربة',
  // The nav row's label, the same page under the name the sidebar gives it.
  'Soil report': 'تقرير التربة',
  'from the soil card': 'من كارت التربة',
  'from the boreholes': 'من الجسات',
  'entered on this card': 'مدخل على الكارت',
  'the layers decide this number: the typed capacity is not what the design uses': 'الطبقات هي اللي بتحكم الرقم ده: القدرة المكتوبة مش اللي التصميم بيستخدمها',
  'from the q_all of the borehole layers: the lowest one at the founding level': 'من q_all في طبقات الجسات: أقلها عند منسوب التأسيس',
  'description': 'الوصف',
  'as the report words it': 'زي ما التقرير صايغها',
  'still missing: {0}': 'لسه ناقص: {0}',
  'open the soil card': 'افتح كارت التربة',
  'the boreholes, their layers, the water, and the foundation the ground supports':
      'الجسات وطبقاتها ومنسوب المياه، والأساس اللي الأرض شايلاه',
  'the level the layers are read at, and the level the design reads: Inputs!C91':
      'المنسوب اللي بتتقرا عنده الطبقات، والمنسوب اللي التصميم بيقراه: \u2066Inputs!C91\u2069',
  'The water table': 'منسوب المياه الجوفية',
  'depth below the ground surface, as the soil report gives it':
      'عمقه تحت سطح الأرض زي ما تقرير الجسات بيقول',
  'The ground level': 'منسوب سطح الأرض',
  'the report\'s own levels; left empty, the levels are depths below the surface':
      'مناسيب التقرير نفسها؛ لو سيبته فاضي، المناسيب تبقى أعماق تحت السطح',
  'THE BOREHOLE LAYERS': 'طبقات الجسة',
  'one borehole, from the top down, in the order the report logged it':
      'جسة واحدة، من فوق لتحت، بالترتيب اللي التقرير سجلها بيه',
  'no layer is entered: add the first one from the soil report, and the recommendation and the pile capacity start working on your site':
      'مفيش طبقة مدخلة: ضيف أول طبقة من تقرير الجسات، وساعتها بس التوصية وقدرة الخازوق يشتغلوا على موقعك',
  'Add a layer': 'ضيف طبقة',
  'Remove the last layer': 'اشيل آخر طبقة',
  'THE TEST PILES': 'الخوازيق الاختبارية',
  'Add a test pile': 'ضيف خازوق اختباري',
  'Remove the last pile': 'اشيل آخر خازوق',
  'The soil at the founding level': 'التربة عند منسوب التأسيس',
  'what the report calls the layer the footing bears on':
      'الاسم اللي التقرير بيقول بيه على الطبقة اللي القاعدة بتستند عليها',
  'Layer {0}': 'طبقة {0}',
  'Pile {0}': 'خازوق {0}',
  'type': 'النوع',
  'the layers give {0} kN allowable, {1} kN ultimate, at a safety factor of {2}':
      'الطبقات بتدي {0} ⁦kN⁩ مسموح، و{1} ⁦kN⁩ حد أقصى، بمعامل أمان {2}',
  'the number is held up by an input the report has and this page does not: read it as incomplete':
      'الرقم واقف على مدخل التقرير فيه والصفحة دي مابتسألش عنه: اقراه ناقص',
  'no capacity: the type, the diameter and the length are needed, and the layers above':
      'مفيش قدرة: محتاج النوع والقطر والطول، والطبقات اللي فوق',
  'THE RECOMMENDATION': 'التوصية',
  'the foundation the ground supports, with the reason for it and for each one left out':
      'الأساس اللي الأرض شايلاه، ومعاه السبب، وسبب استبعاد كل بديل',
  'the load needs {0} m² of footing at this pressure, {1}% of the footprint':
      'الحمل محتاج {0} م² قواعد على الضغط ده، {1}٪ من المسقط',
  'Why not the others': 'ليه مش التانيين',
  'the frame analysis did not reach them: {0}': 'تحليل الإطار ماأوصلهومش: {0}',
  'The bracing in {0} is stated braced, and the five conditions of cl 6-4-2 (p.6-41) are not confirmed: a direction is not read as braced until they are. Confirm them on the columns page, or state the factor by hand.':
      'التقييد في {0} متقال مربوط، وشروط البند \u20666-4-2\u2069 الخمسة (ص.\u20666-41\u2069) مش متأكدة: الاتجاه مابيتقريش مربوط قبل ما تتأكد. أكّدهم في صفحة الأعمدة، أو اكتب المعامل بيدك.',
  'The bracing in {0} and {1} is stated braced, and the five conditions of cl 6-4-2 (p.6-41) are not confirmed: a direction is not read as braced until they are. Confirm them on the columns page, or state the factor by hand.':
      'التقييد في {0} و{1} متقال مربوط، وشروط البند \u20666-4-2\u2069 الخمسة (ص.\u20666-41\u2069) مش متأكدة: الاتجاه مابيتقريش مربوط قبل ما تتأكد. أكّدهم في صفحة الأعمدة، أو اكتب المعامل بيدك.',
  'braced in {0}: the five conditions of cl 6-4-2, p.6-41 are not confirmed, so the direction is not read as braced - confirm them on the columns page':
      'مربوط في {0}: شروط البند \u20666-4-2\u2069 الخمسة، ص.\u20666-41\u2069، مش متأكدة، فالاتجاه مابيتقريش مربوط — أكّدهم في صفحة الأعمدة',
  'braced in {0} and {1}: the five conditions of cl 6-4-2, p.6-41 are not confirmed, so neither direction is read as braced - confirm them on the columns page':
      'مربوط في {0} و{1}: شروط البند \u20666-4-2\u2069 الخمسة، ص.\u20666-41\u2069، مش متأكدة، فمفيش اتجاه بيتقري مربوط — أكّدهم في صفحة الأعمدة',
  'the water level is not entered, so the recommendation says nothing about dewatering':
      'منسوب المياه مش مدخل، فالتوصية مابتقولش حاجة عن النزح',
  'the area checks (the raft and the combined footing) need the total service load, which this page does not ask for: the recommendation reads the ground alone':
      'فحوصات المساحة (اللبشة والقواعد المشتركة) محتاجة الحمل الكلي في التشغيل، والصفحة دي مابتسألش عنه: التوصية بتقرا الأرض لوحدها',
  'the load': 'الحمل',
  // the site gate, and five keys other screens translate
  'the place comes first': 'المكان الأول',
  'This page designs nothing until the project has a place.': 'الصفحة دي مش بتصمم حاجة لحد ما المشروع يبقى ليه مكان.',
  'Open the site page from the sidebar and pick the governorate and the city, or read the place from the device: the wind speed, the exposure and the seismic zone are read from there and from nothing else.': 'افتح صفحة الموقع من القايمة واختار المحافظة والمدينة، أو اقرا المكان من الجهاز: سرعة الرياح وفئة التعرض والمنطقة الزلزالية بتتقرا من هناك ومش من أي حاجة تانية.',
  'Step: open a design page and enter its inputs': 'الخطوة: افتح صفحة تصميم وأدخل مدخلاتها',
  'loads screen': 'شاشة الأحمال',
  '{0} of {1} rows do not pass': '{0} من {1} صف مش عدّيين',
  '{0} rows, every one of them a pass': '{0} صف، كلهم عدّوا',
  'no row is computed for this beam': 'مفيش صف محسوب للكمرة دي',
  'cover card': 'كارت الغطا',
  'the slab design card': 'كارت تصميم البلاطة',
  'the clear cover is not entered: the cover card holds it, and no row here computes until it does':
      'الغطاء الصافي مش مدخل: كارت الغطا هو اللي شايله، ومفيش صف هنا بيحسب قبله.',
  'reading the reports folder': 'بيقرا مجلد التقارير',
  'with a picture': 'بصورة',

  // the wind page says where a typed speed lives
  'the speed is typed by you on the site page, not the table\'s: it is kept in the site record, and the site row above is the place it was typed for': 'السرعة مكتوبة بإيدك على صفحة الموقع، مش من الجدول: محفوظة في سجل الموقع، وصف الموقع اللي فوق هو المكان اللي اتكتبت له',

  'Open the page that holds it':
      'افتح الصفحة اللي فيها',
  'the deflection of this panel is not calculated: the span/depth rule of Table (4-10), cl. 4-3-1-3-1, exempts it, so the code does not ask for the calculation':
      'ترخيم البلاطة دي مش محسوب: قاعدة البحر/السمك في جدول (4-10)، بند 4-3-1-3-1، بتعفيها فالكود مابيطلبش حساب',
  // four keys other screens translate and the map did not carry
  'This beam': 'الكمرة دي',
  'All checks pass': 'كل الفحوصات عدّت',
  'rows not passing': 'صفوف مش عادية',
  'the footings are not computed': 'القواعد مش محسوبة',

  // one key a screen translates and the map did not carry
  'the drawing page stopped': 'صفحة الرسم وقفت',

  // The crack card on the beam page: the two numbers, the ratio between them,
  // the face the moment came from, and the source line. Each Latin run inside
  // an Arabic sentence is isolated, or the numbers reorder and read backwards.
  'the computed width': 'العرض المحسوب',
  'the limit, Table 4-12': 'الحد المسموح، جدول \u20664-12\u2069',
  'the ratio, width to limit': 'النسبة، العرض للحد',
  'the moment is taken on the {0} face': 'العزم مأخوذ على الوش {0}',
  'top (hogging)': 'العلوي (سالب)',
  'bottom (sagging)': 'السفلي (موجب)',
  'the width the section cracks against the limit the code sets':
      'عرض الشرخ مقابل الحد اللي الكود بيحدده',
  'cl. 4-3-2 · eq [4-83] · Table 4-12, the crack-width limit · printed p.4-67, '
      'the limit p.4-69':
      'بند \u20664-3-2\u2069 · معادلة \u2066[4-83]\u2069 · جدول \u20664-12\u2069، '
          'حد عرض الشرخ · مطبوع ص \u20664-67\u2069، والحد ص \u20664-69\u2069',
  // What the card is waiting for, named field by field.
  'the cover': 'الغطا',
  'the number of bars': 'عدد الأسياخ',
  'the service moment': 'عزم التشغيل',
  'the exposure condition, Table 4-11':
      'شرط التعرض، جدول \u20664-11\u2069',
  'Width': 'العرض',
  'the section width and depth': 'عرض المقطع وعمقه',
  // Ten keys, each counted against this map on the head it was built on and
  // each appearing exactly once below: a repeated key in a constant map does
  // not compile, and the count is the only check there is where no analyzer
  // runs.
  '{0} need an input': 'محتاج مدخل \u2066{0}\u2069',
  '{0} to review': 'محتاج مراجعة \u2066{0}\u2069',
  '{0} the engine does not check': 'المحرك مش بيفحصه \u2066{0}\u2069',
  '{0} with a silent clause': 'بند من غير حكم \u2066{0}\u2069',
  'Frames resisting in X, of {0} lines': 'إطارات مقاومة في X، من \u2066{0}\u2069 خط',
  'Frames resisting in Y, of {0} lines': 'إطارات مقاومة في Y، من \u2066{0}\u2069 خط',
  '{0} kN/m2 · {1} · {2}': '\u2066{0}\u2069 kN/m2 · {1} · {2}',
  'a beam runs on the grid, and the grid is not entered: {0}': 'الكمرة بتمشي على الشبكة، والشبكة مش مدخلة: {0}',
  'a column stands where the grid crosses, and the grid is not entered: {0}': 'العمود بيقف على تقاطع الشبكة، والشبكة مش مدخلة: {0}',
  'the model computes {0}, and the field holds {1}': 'الموديل بيحسب \u2066{0}\u2069، والخانة فيها \u2066{1}\u2069',
};

/// A verdict sentence whose first word is the app's own status and whose rest
/// is the sheet's sentence verbatim: the status word is translated, the sheet's
/// words are not touched.
String statusText(String s) {
  // The chip is a word on screen, so it follows the reader's language in both
  // directions. It used to return the Arabic for every status word whatever the
  // language, which is how an all-English screen came to carry «راسب» in its
  // corner, the mirror of the English blocks that stayed in his Arabic Settings.
  if (!isArabic) return tr(s);
  for (final w in const ['FAIL', 'REVIEW', 'PASS', 'OPEN', 'CLEAN', 'EMPTY']) {
    if (s == w) return _statusAr[w] ?? w;
    if (s.startsWith('$w ')) {
      return '${_statusAr[w] ?? w}${s.substring(w.length)}';
    }
  }
  // A state word that is not a verdict ('AS HIS FILE', 'LOCAL') still goes
  // through the dictionary, so a chip is never the one English word on screen.
  return tr(s);
}

/// The status words on their own. 'OPEN' is a button word in the projects list
/// and a status word on a row, and one key cannot carry both meanings.
///
/// Three of these are dead: `'Group'`, `'this project carries no {0}, so no bar
/// of this element can be designed from it and none is printed…'`, and `'This
/// number is what 6-8-2-2-3 (a) compares, and what the schedule counts the
/// column stirrups from: leave it empty and that row has no number.'`. They are
/// in this map and not in `_ar`, so [tr] never reaches them. They are not this
/// branch's debt and they are left where they are, recorded here so the next
/// reader does not think they were moved by accident.
/// The English side of a dotted key.
///
/// A sentence key carries its English in the key itself, so `tr` can return the
/// key and be right. A dotted key has no sentence in it: `beams.no_panel` is an
/// address, not words. Before this map, `tr` returned the key on an English
/// page and the reader was shown `beams.no_panel` where a sentence belongs.
///
/// Every dotted key in [_ar] belongs here, and every key here belongs in [_ar]:
/// test/l10n/dotted_key_guard_test.dart fails on either side missing.
/// The keys each side carries, for the guard that keeps the two sides equal.
///
/// A dotted key is an address, not a sentence: `tr` cannot return it as words on
/// an English page, so a dotted key present in one map and absent from the other
/// prints the address to a reader. `test/l10n/dotted_key_guard_test.dart` fails
/// on either side missing, which is why the two sets are exposed.
Set<String> get englishKeys => _en.keys.toSet();
Set<String> get arabicKeys => _ar.keys.toSet();

const Map<String, String> _en = {
  // A dotted key is an address, not a sentence: `tr` looks it up here, and a
  // key that lives in the Arabic map alone prints its address to a reader on
  // the English page. These fifteen were Arabic-only after the port; the guard
  // that counts them is test/l10n/dotted_key_guard_test.dart.
  //
  // The four beams lines were invisible to that guard until it learned that an
  // address segment can carry an underscore: `beams.no_span` has one, and the
  // predicate read it as a sentence, so it was never counted. They were on the
  // English page as their own address, and nothing said so.
  // The fifteen the debt list carried, each written here so the list can go.
  // They were Arabic in `_ar` and absent here, which prints the address on an
  // English page. None of them is carried by a screen yet: the list was debt
  // in the dictionary, not a defect a reader had met.
  'columns.missing.barDia': 'the bar diameter',
  'columns.missing.beamDepth': 'the depth of the deepest beam',
  'columns.missing.hGround': 'the ground floor height',
  'columns.missing.hTypical': 'the typical floor height',
  'footings.skipped.noColumns':
      'the footings are skipped: there are no columns on the grid to design '
      'them on',
  'model.loadConflict': 'the design load and the entered loads disagree: {0}',
  'model.loadsMissing': 'the project is missing {0}',
  'seismic.need.driftFixed':
      'fixed elements that do not interact - they change the drift limit '
      '(clause 8-8-3-2)',
  'seismic.need.flatSlab':
      'the presence of a flat slab in the system - it triggers the 6-8-2-3 '
      'refusal once the slenderness is met',
  'slab.cover.bothLegs': 'cover ≥ the larger of durability and fire',
  'slab.cover.chainNotResolved': 'the cover chain is not resolved',
  'slab.cover.durabilityNotSet': 'not set in this project',
  'slab.cover.durabilityRequirement': 'cover ≥ the durability requirement',
  'slab.cover.fireRequirement': 'cover ≥ the fire period requirement',
  'slab.cover.oneLegUnknown':
      'cover ≥ the larger of durability and fire, and one leg is not set',
  'beams.no_span':
      '{0} stands on {1} of the grid columns, so there is no span between two '
      'of them to design. The line is on the drawing and carries nothing in '
      'this floor: give it a second column or take it off the grid',
  'beams.frame_not_converged':
      'the beam frame did not converge, so no moment could be read from it and '
      'the design stops here rather than printing a number it did not solve',
  'beams.no_panel':
      'the span on {0} has no slab beside it, so there is no load share to '
      'take from it. This span is designed on its own weight if we give it '
      'zero, so the line refuses instead of inventing a number',
  'beams.cantilever_two_way':
      'cantilever: the load is wu × a {0} m load width, not a slab edge, and '
      'the slab above it works in two directions. The distribution this line '
      'carries is the one-way one, so the overhang is left at REVIEW',
  'beams.cantilever_width': 'the cantilever\'s load width',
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
  'beam.refusal.coverSection':
      'the exposure section the cover is read by is not stated, so there is no '
          'table to read this line\'s cover from. State the section on the '
          'project and this page designs itself',
  'element.refusal.grades':
      'the concrete and steel grades are not entered, and every design in the '
          'building starts from them. Set the grades in the project and these '
          'elements design themselves',
  'columns.missing.cover': 'the columns\' concrete cover',
  'columns.missing.fcu': 'the concrete grade f_cu',
  'columns.missing.floors': 'the number of floors',
  'columns.missing.fy': 'the steel grade f_y',
  'seismic.need.coast':
      'proximity to the Mediterranean coast - it adds the type 2 spectrum for '
      'comparison',
  'seismic.need.importance': 'the importance group - it sets gamma_I',
  'seismic.need.safaga':
      'the site within 40 km south of Safaga - it raises ag to a ground value '
      'of 0.15',
  'seismic.need.soil': 'the soil class - it sets the soil factors and Sd',
  'seismic.need.spectrum':
      'the spectrum type, (1) or (2) - it sets the soil factors and Sd',
};

const Map<String, String> _statusAr = {
  // The column card's two lines: the reason a column needs review, and the
  // building the design is for. Both are read by the engineer before he trusts
  // a size, so both are translated.

  // Added by this branch: the keys train does not carry. Everything else
  // in this file is train's wording, because a merge that keeps the older
  // entry looks successful and silently reverts a correction.
  'this project carries no {0}, so no bar of this element can be designed from it and none is printed. Set the grade in the project, and this schedule fills itself from that one value': 'هذا المشروع لا يحمل \u2068{0}\u2069، فلا يمكن تصميم أي سيخ لهذا العنصر منه ولا يطبع شيء. اضبط الرتبة في المشروع، وهذا الجدول يمتلئ من تلك القيمة وحدها',
  'Group': 'المجموعة',
  'This number is what 6-8-2-2-3 (a) compares, and what the schedule counts the column stirrups from: leave it empty and that row has no number.': 'الرقم ده هو اللي البند 6-8-2-2-3 (أ) بيقارنه، وهو اللي الجدول بيعد بيه كانات العمود: سيبه فاضي والسطر ده مالوش رقم.',
};

bool get isArabic => currentLanguage == 'ar';

/// The word for a punching verdict's state, in the reader's language.
String punchStateWord(PunchState state) => switch (state) {
  PunchState.pass => tr('PASS'),
  PunchState.fail => tr('FAIL'),
  PunchState.review => tr('REVIEW'),
  PunchState.notComputed => tr('NOT COMPUTED'),

};

/// A unit, in the reader's language: the symbol stays Latin, the unit is
/// Arabic. Decided here once instead of at three hundred call sites.
String unitOf(String latin) => isArabic ? (_units[latin] ?? latin) : latin;

/// The units the dictionary knows, for the test that keeps a painter from
/// writing one of them by hand.
List<String> unitKeys() => _units.keys.toList(growable: false);


/// The units, keyed by the Latin symbol the engine prints.
///
/// Eighteen of these keys are not in `_ar`, and the absence is deliberate, not
/// a miss: a unit is read by [unitOf] and never by [tr], so the map that holds
/// the dictionary has no business holding `kN·m` as if it were a sentence. A
/// key here that also sat in `_ar` would be a word the translator could change
/// without the sheet changing, which is the drift this file exists to stop.
const Map<String, String> _units = {
  // A force and a load per metre, the two units the drawing writes beside a
  // member. They are in the dictionary for the same reason every other unit is:
  // a unit typed into a painter is a second place for it to be wrong, and the
  // one that was wrong here said kN/m beside a moment.
  'kN': 'kN',
  // The metre and the load per metre are Latin on the drawing in either
  // language. A unit is a symbol, not a word: an Arabic letter inside one is
  // read as a Latin letter - «kN/م» printed as «kN/p» at 9 px, which is not a
  // unit at all. Arabic belongs in the sentence beside the number, never inside
  // the symbol.
  'm': 'm',
  'kN/m': 'kN/m',
  'kN/m³': 'kN/م\u200E³',
  'kN·m': 'kN·م',
  'kN.m': 'kN·م',
  'kNm': 'kN·م',
  'mm²': 'مم\u200E²',
  'mm2': 'مم\u200E\u200E²',
  'cm²': 'سم\u200E²',
  'cm2': 'سم\u200E\u200E²',
  'm²': 'م\u200E²',
  'm2': 'م\u200E²',
  'm3': 'م\u200E³',
  'm³': 'م\u200E³',
  'cm': 'سم',
  'kg': 'كجم',
  'kg/m3': 'كجم/م‎³',
  'ton': 'طن',
  // A squared unit is a letter and a sign: the sign is a European Number and
  // is pulled onto the letter beside it without the mark, so «م²» prints as a
  // digit run inside the Arabic.
  'kN/m2': 'kN/م\u200E\u200E²',
  'N/mm2': 'ن/مم⁦⁩‎²',
  'N/mm²': 'ن/مم⁦⁩‎²',
  'MPa': 'م.ب',
  'no.': '',
  'brick': 'طوبة',
};

/// The string in the chosen language. English is the key, so a missing entry is
/// the English text and never an empty line.
/// The dictionary itself, read-only, so a test can prove that every long
/// sentence a screen passes to tr() is in it. A missing key falls back to
/// English, which is visible on a render but invisible in a diff: this is the
/// hook that makes the drift catchable.
const Map<String, String> translations = _ar;

/// The unit map, read-only, so a test can prove that a squared unit carries the
/// mark that keeps its sign on its letter.
const Map<String, String> unitMap = _units;

/// A formula, which is not a sentence.
///
/// `CHOOSE(fire band, 0.5, 1)` is the case this was written for: it reached
/// [tr] as if it were a sentence, the lookup missed, and the isolate wrapped
/// round the whole of it printed the band reversed. A formula is read as one
/// thing or not at all, so it never goes through the dictionary: [trKey]
/// returns it untouched, and [tr] refuses it in a test.
///
/// The test is the shape and not the words: a function call at the start, or an
/// equals sign between two tokens, and no sentence punctuation anywhere. A
/// sentence that carries an equation inside it - "2R + T = {3} mm, the going
/// and the riser" - is a sentence with an equation in it, and the dictionary
/// holds it as one.
final RegExp _equation = RegExp(
  r'^\s*[A-Za-z_][A-Za-z0-9_.]*\s*\('
  r'|\b[A-Za-z0-9_.\)\]]+\s*=\s*[A-Za-z0-9_(\[{+\-]',
);
/// A full stop that ends a sentence or a clause, not the point inside a
/// decimal: `0.5` and `p.6-41` are numbers, and `offered.` is a sentence.
final RegExp _sentenceMark = RegExp(r'[;:!?]|\.(?=\s|$)');

/// True when this string is a formula and not a sentence. See [_equation].
bool isFormula(String s) =>
    !_sentenceMark.hasMatch(s) && _equation.hasMatch(s);

/// Every key [tr] was handed that the dictionary does not hold.
///
/// Recorded inside [tr] and nowhere else, because that is the one place every
/// request passes through. A guard that reads call sites sees `tr('literal')`
/// and is blind to `tr(variable)` and to a sentence printed without `tr` at
/// all - which is how nineteen English sentences reached the reports page while
/// the guard reported three.
///
/// The record is written inside an `assert`, so it does not exist in a release
/// build: shipping code cannot accumulate strings in a set, and the mechanism
/// is compiled out rather than merely switched off.
final Set<String> missingTrKeys = <String>{};

/// Empty the record between cases.
///
/// One screen's misses must not be read as the next screen's: a test that
/// renders two pages and finds a sentence in the wrong one names the wrong
/// screen, and a report that names the wrong screen is worse than no report.
void clearMissingTrKeys() => missingTrKeys.clear();

String tr(String en) {
  // A key is a sentence by the dictionary's own decision, so it passes: the
  // guard is for the string that was never meant to be read as words.
  assert(
    _ar.containsKey(en) || !isFormula(en),
    'tr() was handed a formula, which it cannot translate: "$en". '
    'A formula is not a sentence; read it through trKey().',
  );
  final s = _ar[en] ?? en;
  assert(() {
    if (!_ar.containsKey(en)) missingTrKeys.add(en);
    return true;
  }());
  // A dotted key has no sentence in it, so the English side is the map's, not
  // the key's. A sentence key still answers with itself.
  if (!isArabic) return _en[en] ?? en;
  // A sentence with slots is isolated after the slots are filled: the isolate
  // would sit between the braces and the number and the fill would miss.
  return s.contains('{') ? s : ltrRefs(s);
}

/// A string that may be a sentence or may be a formula.
///
/// The dictionary first: a sentence it holds is translated the way [tr]
/// translates it. A string it does not hold comes back exactly as it was
/// written - no isolate, no lookup - because the caller cannot know which of
/// the two it has, and a formula that takes the sentence path comes back in
/// pieces: the isolate wraps each Latin run on its own.
///
/// `CHOOSE(fire band, 0.5, 1)` and a sheet formula are read through this.
String trKey(String en) {
  if (!isArabic) return _en[en] ?? en;
  final String? s = _ar[en];
  if (s == null) return en;
  return ltrRefs(s);
}

/// The one place a two-language pair is chosen for a sentence the dictionary
/// cannot hold: one the engine builds with its own numbers inside it.
///
/// The twin is written beside the sentence, never as a fragment of it, so a
/// screen set to English never draws an Arabic judgement inside an English
/// line. A test walks every call and refuses a pair whose halves are not one
/// sentence each.
String pickText(String ar, String en) => isArabic ? ar : en;

/// The direction units of a line, isolated so the paragraph cannot reorder
/// them: Arabic stays with the paragraph, and every stretch that is not Arabic
/// between two Arabic stretches is one left-to-right unit.
///
/// The unit is the phrase, not the word. This function used to isolate each
/// Latin token on its own, and the paragraph then placed the tokens: an
/// English sentence in an Arabic page came out backwards - `case 1: base not
/// designed to resist moments` printed as «moments resist to designed not base
/// 1: case» - and an equation inside an Arabic sentence came out in pieces,
/// `B' = B - 2e` printing its prime before its letter. A phrase inside one
/// isolate has nothing left for the paragraph to place.
///
/// A line with no Arabic in it is one unit from end to end: it has one
/// direction, and that direction is the one it was written in.
String ltrRefs(String s) => isArabic ? isolateLtrRuns(s) : s;

/// The isolation itself, with no question about the page's language.
///
/// [arf] builds the Arabic twin of a sentence that a plate prints later, in a
/// language chosen when the sheet is made, so the twin has to be isolated when
/// it is written and not when it is read. Without this, a clause number written
/// into an Arabic sentence by an engine printed in the paragraph's direction:
/// «6-7-2-1» came out «1-2-7-6» on the footing card, and the number a reader
/// opens the book at was a page that is not there.
String isolateLtrRuns(String s) {
  if (s.isEmpty) return s;
  if (_isOneIsolate(s)) return s;
  // The isolates already in the line are the old rule's, one per token, and a
  // number written `\u2068{0}\u2069` carries one of its own. They are read as
  // formatting and not as text: the units are built again from the characters,
  // so `\u20681\u2069 × \u20682\u2069` is one unit and not two the paragraph
  // may place either way round.
  final String clean = _withoutLtrIsolates(s);
  if (!_arabic.hasMatch(clean)) return '$_lri$clean$_pdi';
  final out = StringBuffer();
  var i = 0;
  while (i < clean.length) {
    final String c = clean[i];
    // A right-to-left isolate is a sentence the engine wrapped itself, and a
    // left-to-right isolate that reached here is one the dictionary wrote: both
    // are carried across as they stand and are not read into.
    if (c == _rli || c == _lri) {
      final int end = _isolateEnd(clean, i);
      out.write(clean.substring(i, end));
      i = end;
      continue;
    }
    if (_arabic.hasMatch(c)) {
      out.write(c);
      i++;
      continue;
    }
    // The unit runs to the next Arabic character, spaces and all: a sentence
    // is one unit, and so is an equation with spaces in it.
    var j = i;
    while (j < clean.length &&
        !_arabic.hasMatch(clean[j]) &&
        !_isIsolateOpen(clean[j])) {
      j++;
    }
    // A stretch with no letter and no digit in it - the spaces and the dashes
    // between two Arabic words - is not a unit of its own. The sentence's own
    // marks stay with the sentence: a colon before an equation and a comma
    // after one belong to the Arabic line, and taken into the isolate they
    // would sit at its far end, the other side of the equation.
    var start = i;
    var end = j;
    while (start < end && _sentenceMarks.contains(clean[start])) {
      start++;
    }
    while (end > start && _sentenceMarks.contains(clean[end - 1])) {
      end--;
    }
    out.write(clean.substring(i, start));
    out.write(_letterOrDigit.hasMatch(clean.substring(start, end))
        ? '$_lri${clean.substring(start, end)}$_pdi'
        : clean.substring(start, end));
    out.write(clean.substring(end, j));
    i = j;
  }
  return out.toString();
}

/// The line with the left-to-right and first-strong isolates taken out of it.
/// A right-to-left isolate and what is inside it are left alone.
String _withoutLtrIsolates(String s) {
  final StringBuffer out = StringBuffer();
  var rtlDepth = 0;
  for (var i = 0; i < s.length; i++) {
    final String c = s[i];
    if (c == _rli) {
      rtlDepth++;
      out.write(c);
      continue;
    }
    if (c == _pdi && rtlDepth > 0) {
      rtlDepth--;
      out.write(c);
      continue;
    }
    if (rtlDepth > 0) {
      out.write(c);
      continue;
    }
    // A balanced left-to-right isolate round a run with no Arabic in it is
    // already the answer, and it is carried across as it stands. A dictionary
    // entry may therefore write its own isolation and keep it: stripping it and
    // building it again gave the same picture but not the same string, and the
    // difference was invisible - which of the two isolate marks survived was a
    // thing a translator could not predict.
    if (c == _lri) {
      final int end = _isolateEnd(s, i);
      final String inside = s.substring(i + 1, end > i + 1 ? end - 1 : end);
      if (end > i + 1 && s[end - 1] == _pdi && !_arabic.hasMatch(inside)) {
        out.write(s.substring(i, end));
        i = end - 1;
        continue;
      }
      continue;
    }
    if (c == _fsi || c == _pdi) continue;
    out.write(c);
  }
  return out.toString();
}

const String _lri = '\u2066';
const String _rli = '\u2067';
const String _fsi = '\u2068';
const String _pdi = '\u2069';

bool _isIsolateOpen(String c) => c == _lri || c == _rli || c == _fsi;

/// True when the whole line already sits inside one isolate: [ltrRefs] has
/// been here, and a second pass would only put an isolate round an isolate.
bool _isOneIsolate(String s) =>
    s.length > 2 && _isIsolateOpen(s[0]) && s[s.length - 1] == _pdi &&
    _isolateEnd(s, 0) == s.length;

/// The end of the isolate that opens at [at], past its closing mark.
int _isolateEnd(String s, int at) {
  var depth = 0;
  for (var i = at; i < s.length; i++) {
    if (_isIsolateOpen(s[i])) depth++;
    if (s[i] == _pdi) {
      depth--;
      if (depth == 0) return i + 1;
    }
  }
  return s.length;
}

/// The Arabic a line can carry: letters, the Arabic comma and question mark,
/// and the Arabic-Indic digits, which belong to the Arabic side of the line
/// and are never taken out of it.
final RegExp _arabic = RegExp(
  r'[\u0600-\u06FF\u0750-\u077F\u08A0-\u08FF\uFB50-\uFDFF\uFE70-\uFEFF]',
);

/// A unit worth isolating: something in it is read, not only spaced.
final RegExp _letterOrDigit = RegExp(r'[A-Za-z0-9]');

/// The marks of a sentence, which belong to it and not to the run inside it.
const String _sentenceMarks = ' \t\u00A0,.;:،؛\u2013\u2014·';

/// A whole sentence the engine wrote in Arabic, marked as a right-to-left
/// paragraph, so a page whose own direction is left to right cannot reorder it.
String rtlSentence(String s) {
  if (s.isEmpty) return s;
  if (!RegExp(r'[\u0600-\u06FF]').hasMatch(s)) return s;
  if (s.startsWith('\u2067')) return s;
  return '\u2067${ltrRefs(s)}\u2069';
}

/// A clause's item letter, in the Latin alphabet: the printed page numbers its
/// items أ، ب، ج, and an English line that carried those letters was an Arabic
/// letter inside an English sentence.
String latinItem(String item) => switch (item) {
  'أ' => 'a',
  'ب' => 'b',
  'ج' => 'c',
  'د' => 'd',
  'هـ' || 'ه' => 'e',
  _ => item,
};

/// A line that is read on its own: one isolate round the whole of it when it
/// has no Arabic, and [ltrRefs]' units when it has some.
String ltrLine(String s) {
  if (!isArabic || s.isEmpty) return s;
  return ltrRefs(s);
}

/// A sentence with slots. `{0}`, `{1}` are filled from [args] after the
/// translation is chosen, so the order of the numbers in Arabic is the order
/// the Arabic sentence wants and not the English one.
/// One run of text that must keep its own direction inside a line that may be
/// right to left: a number with its unit, a code, a dimension.
///
/// A sentence assembled by joining an Arabic fragment to an English one prints
/// its numbers in the wrong order - "checks, 0 failing 12" is what
/// `'$n checks, $f failing'` becomes in Arabic. The numbers go in their own
/// isolate; the words around them are the sentence.
String ltrIsolate(String text) => '\u2066$text\u2069';

/// A page citation: the book's own number, in the book's own digits, in an
/// isolate of its own.
///
/// The digits are Latin because the book prints them Latin. A page headed 6-7
/// that the app calls «٦-٧» sends a man looking in the book for a number that
/// is not there, so the Arabic side keeps the page as the book has it and
/// speaks Arabic around it.
///
/// The isolate goes round the number and not round the citation. A golden
/// printed «\u2066ص. 6-7\u2069» as 7-6: inside one isolate the Arabic prefix
/// still carries its own direction and reorders the digits beside it. Round the
/// digits alone the page reads 6-7 in any sentence that holds it.
String pageRef(String page) {
  // A clause can sit on more than one page ("6-7, 4-57"), and the pages are
  // separate numbers: one isolate round both let the second page's digits turn
  // around, and the Latin comma between them read as part of the first number.
  final List<String> pages = page
      .split(',')
      .map((String p) =>
          latinDigits(p.replaceFirst(RegExp(r'^(p\.|ص\.)\s*'), '').trim())
              .replaceFirst(RegExp(r'^[-\s]+'), ''))
      .where((String p) => p.isNotEmpty)
      .toList();
  if (pages.isEmpty) return isArabic ? 'ص.' : 'p.';
  final String joined =
      isArabic ? pages.map(ltrIsolate).join('، ') : pages.join(', ');
  return isArabic ? 'ص.${joined}' : 'p.${joined}';
}

/// A number written the way a printed book writes it: the digits a page and a
/// clause are addressed by. Not a display choice - the reverse of [arDigits],
/// and the only direction a reference travels.
String latinDigits(String s) => s.replaceAllMapped(
      RegExp(r'[\u0660-\u0669]'),
      (Match m) => '${m[0]!.codeUnitAt(0) - 0x0660}',
    );

const List<String> _arabicDigit =
    <String>['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];

/// The same number in the digits the Arabic side of the app prints: the
/// dictionary writes ٢٠٠, and a count that came out 200 beside it reads as a
/// different kind of number.
String arDigits(int n) => '$n'.split('').map((String d) {
      final int v = d.codeUnitAt(0) - 0x30;
      return v >= 0 && v <= 9 ? _arabicDigit[v] : d;
    }).join();

/// The plural of an English noun, for a count that is not one: an s, or an es
/// after a sibilant. A noun whose plural is its own word passes it instead.
String _enPlural(String en) {
  const List<String> sibilant = <String>['s', 'x', 'z', 'ch', 'sh'];
  for (final String end in sibilant) {
    if (en.toLowerCase().endsWith(end)) return '${en}es';
  }
  return '${en}s';
}

/// A count and its noun, in the form Arabic wants for that number.
///
/// Arabic changes the noun with the count, and `'$n بحر'` is wrong for every
/// count but one - it is the first thing an Arabic reader notices, and it was
/// the reason this exists: بحر واحد · بحرين · ٣ بحور · ١١ بحرا.
///
/// * 1 - [one], the singular with its واحد: `بحر واحد`
/// * 2 - [two], the dual, which carries the count itself: `بحرين`
/// * 0, and 3 to 10, and every count whose last two digits are 3 to 10 - [few],
///   the plural after its number: `٣ بحور`
/// * 11 and over - [many], the singular accusative after its number: `١١ بحرا`
/// * 100 and over with a last-two-digit count of 0, 1 or 2 - [overHundred], the
///   bare singular: `١٠٠ بحر`. It defaults to [many], which is right for a noun
///   whose accusative and singular are the same word and one alef wrong for the
///   rest, so a caller with a noun ending in ة passes it.
///
/// The English side is the plain `1 bay` / `4 bays`. [en] is the singular and
/// the plural is built from it - an s, or an es after a sibilant - so a noun
/// with a plural of its own (one footing, two feet) passes [enPlural].
String arCount(
  int n, {
  required String en,
  String? enPlural,
  required String one,
  required String two,
  required String few,
  required String many,
  String? overHundred,
}) {
  if (!isArabic) {
    if (n == 1) return '1 $en';
    return '$n ${enPlural ?? _enPlural(en)}';
  }
  if (n == 1) return one;
  if (n == 2) return two;
  final int lastTwo = n.abs() % 100;
  if (n == 0) return '${arDigits(n)} $few';
  if (lastTwo >= 3 && lastTwo <= 10) return '${arDigits(n)} $few';
  if (lastTwo == 0 || lastTwo == 1 || lastTwo == 2) {
    return '${arDigits(n)} ${overHundred ?? many}';
  }
  return '${arDigits(n)} $many';
}


/// A sentence written twice, with slots, filled after the language is chosen.
///
/// This is [trf] for a sentence the dictionary cannot hold because the engine
/// builds it - the two halves are written here, side by side, and the arguments
/// are filled in after the choice, so the Arabic order is the Arabic sentence's
/// own and not the English one's.
String tpl(String en, String ar, List<String> args) {
  var s = isArabic ? ar : en;
  for (var i = 0; i < args.length; i++) {
    s = s.replaceAll('{$i}', args[i]);
  }
  return s;
}

/// The template with its slots filled, and nothing translated.
///
/// [trf] is this plus the lookup. A row that carries both languages needs the
/// English side filled without being translated: trf answers in the page's
/// language whatever it is handed, so an English field built with it came back
/// Arabic and the row printed one sentence twice.
String fillSlots(String template, List<String> args) {
  var s = template;
  for (var i = 0; i < args.length; i++) {
    s = s.replaceAll('{$i}', args[i]);
  }
  return s;
}

String trf(String en, List<String> args) {
  var s = tr(en);
  for (var i = 0; i < args.length; i++) {
    s = s.replaceAll('{$i}', args[i]);
  }
  // The slots are filled after the lookup, so the numbers a caller passes in
  // are covered here rather than at every call site.
  return isArabic ? ltrRefs(s) : s;
}

/// The rule this function exists for: **a sentence composed once, stored, and
/// printed later must not be built in the page's language.**
///
/// A gate that stops a run builds its line when the run stops, and the plate
/// prints it minutes or days later, in a language chosen when the sheet is
/// made. A line built with [trf] is frozen in whatever language the page was in
/// at that moment, so an English plate prints an Arabic refusal - and the
/// reader sees a sentence he cannot read beside a number he must trust. Every
/// engine that stores text for a plate to print afterwards builds both sides
/// here: [arf] for the Arabic, [enf] for the English, and the plate picks.
///
/// The Arabic twin of a key, with its slots filled, whatever the page's
/// language is now.
///
/// [trf] answers in the reader's language, which is right for a screen and wrong
/// for a result row that carries both sides: a `Check` built while the page was
/// English would hold the English sentence in its Arabic field. A row that keeps
/// both languages asks this for the Arabic one and [enf] for the English one.
/// The Arabic list separator, kept out of the engines: an engine that joins
/// its own ranges writes the page's punctuation, and the page's punctuation is
/// the dictionary's to own.
String arListJoin(List<String> parts) => parts.join('، ');

String arf(String en, List<String> args) {
  var s = _ar[en] ?? en;
  for (var i = 0; i < args.length; i++) {
    s = s.replaceAll('{$i}', args[i]);
  }
  // Every Arabic sentence the engines build passes through here, and a clause
  // number inside one of them prints backwards without the isolate. Doing it at
  // this one seam covers the sentences already written and the ones nobody has
  // written yet; doing it at a call site covers the call site that was looked
  // at.
  return isolateLtrRuns(s);
}

/// The English side of a key with its slots filled: the key itself, since the
/// dictionary is keyed by the English sentence.
String enf(String en, List<String> args) {
  var s = en;
  for (var i = 0; i < args.length; i++) {
    s = s.replaceAll('{$i}', args[i]);
  }
  return s;
}

/// An Arabic name inside a Latin sentence.
///
/// Wrapped in a right-to-left isolate (U+2067 ... U+2069) with a left-to-right
/// mark before each number, to keep "جدول 2-25" from reversing inside a Latin
/// line. The marks drew as visible glyphs on the page, so they are gone: an
/// Arabic name now goes on its own line, and the marks that protected it are
/// not needed. See [ltrRefs].
String arName(String s) => s;

/// A size pair, width × depth, as one left-to-right run: inside an Arabic
/// sentence bidi would otherwise reverse the two numbers against each other and
/// print 450 × 250 for a 250 × 450 section.
/// A formula inside an Arabic sentence: `2R + T = 630 mm` is one
/// left-to-right run, wrapped so bidi cannot split it at a line break and hang
/// the "=" on the wrong side. A formula is read as one thing or not at all.
String expr(String s) => isArabic ? '\u2066$s\u2069' : s;

String sizePair(Object w, Object h) =>
    isArabic ? '\u2066$w × $h\u2069' : '$w × $h';

/// A number, unit or code symbol: kept as it is and isolated so a right-to-left
/// line cannot reorder it.
/// A symbol or equation inside a sentence.
///
/// This used to be wrapped in a bidi isolate (U+2068 ... U+2069). Rendered at
/// 220 dpi that isolate drew a visible mark before every equation, so it is
/// gone; an equation is set on its own line where it needs to stand apart. See
/// [ltrRefs].
String sym(String s) => s;

/// The Arabic twin of a dictionary key, whatever the page's language is now.
///
/// `tr` answers in the reader's language, which is right for a screen and wrong
/// for a result type that carries both sides: a `Check` built while the page was
/// English would hold the English string in its Arabic field and print English
/// on an Arabic screen. A row that stores both sides asks this instead.
String arOf(String en) => _ar[en] ?? en;

// ---------------------------------------------------------------------------
// The words of the app's own systems.
//
// The update notice and the fault report are not screens and are not part of a
// module, so their words live beside every other visible string instead of at
// the call site. They are read with [uiText], which takes the language the
// caller already holds: the deck's screens keep the language in the app's state
// (and pair the two languages at the call site), so a system that read the
// engine's own language would print English on an Arabic phone.
// ---------------------------------------------------------------------------
const Map<String, String> _system = {
};

/// A visible string in the language the caller is showing.
///
/// English is the key, so a missing entry is the English and never a blank.
String uiText(String en, {required bool ar}) {
  if (!ar) return en;
  return _system[en] ?? _ar[en] ?? en;
}

/// [uiText] with the sentence's slots filled.
String uiTextf(String en, List<String> args, {required bool ar}) {
  var s = uiText(en, ar: ar);
  for (var i = 0; i < args.length; i++) {
    s = s.replaceAll('{$i}', args[i]);
  }
  return s;
}


/// The same lookup with the slots filled, `{0}`, `{1}` in order: an engine
/// passes numbers and never builds a sentence of its own.
String arFill(String en, List<String> args) {
  var out = arOf(en);
  for (var i = 0; i < args.length; i++) {
    out = out.replaceAll('{$i}', args[i]);
  }
  return out;
}
