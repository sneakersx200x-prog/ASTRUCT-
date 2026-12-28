// The column seismic rows, in both languages.
//
// The engine returns ids, not sentences: a sentence in the engine has to match
// a dictionary entry letter for letter, and a wrapped literal that gains a
// space loses its translation silently. The ids are the engine's contract, and
// these two maps are the page's half of it.

import '../engine/input/text/language.dart';

/// The requirement a row is held to, in the reader's language.
String columnSeismicText(String key) =>
    currentLanguage == 'ar' ? (_ar[key] ?? key) : (_en[key] ?? key);

const Map<String, String> _en = <String, String>{
  'column_seismic.fcu_min': 'the concrete grade is not below 25 N/mm2',
  'column_seismic.no_plain_bars': 'plain round bars are not allowed in the longitudinal steel: ribbed bars are required, mild or high grade',
  'column_seismic.effective_stiffness': 'the effective stiffness (effective moment of inertia) of the seismic system is taken as cl 6-1-7 states',
  'column_seismic.h_not_stated': 'Seismic detailing: not stated',
  'column_seismic.n_not_stated': 'Nobody has said whether these columns are in a seismic frame, so neither cl 6-8-2-2-3 nor cl 6-8-2-3-2 is claimed. The rows carry the ordinary stirrup rule, and the tie spacing on them is not the seismic one. Stating the frame is what brings the checks in.',
  'column_seismic.h_not_seismic': 'Seismic detailing: not a seismic frame',
  'column_seismic.n_not_seismic': 'Stated as not seismic: cl 6-8-2-2-3 and cl 6-8-2-3-2 do not apply, and the ordinary stirrup spacing is the rule on these rows. A column that joins a seismic frame later needs the checks back.',
  'column_seismic.h_grade_not_stated': 'Seismic detailing: the ductility grade is not stated',
  'column_seismic.n_grade_not_stated': 'The columns are stated as seismic and the frame ductility grade is not: cl 6-8-2-2-3 (limited) and cl 6-8-2-3-2 (adequate) ask for different things, and this screen will not pick one of two clauses for the reader. The seismic screen is where the grade is set.',
  'column_seismic.h_below_limited': 'Seismic detailing: below limited ductility',
  'column_seismic.n_below_limited': 'The frame is detailed below limited ductility, so neither column clause applies: cl 6-8-2-2-3 is written for limited-ductility frames and cl 6-8-2-3-2 for adequate ones. cl 6-8-2-1, p.6-81 takes 85 per cent of the limited grade\'s R for such a frame, and that discount is what the design carries.',
  'column_seismic.tie_spacing_s0': 'the tie spacing in the critical region, s0: the least of 8 d_b at f_y 420, 6 d_b at f_y 500, 24 d_s, half the smaller section dimension, and 150 mm',
  'column_seismic.first_tie': 'the first tie sits at s0/2 from the face of the beam-column connection',
  'column_seismic.tie_spacing_outside': 'the spacing outside the critical region: 2 s0, capped at 200 mm',
  'column_seismic.critical_region': 'the critical region at each end: the largest of a sixth of the clear height, the largest section dimension, and 500 mm',
  'column_seismic.three_bars_face': 'at least three longitudinal bars on every face',
  'column_seismic.column_shear_signs': 'the column shear is taken with two opposite signs of the moment, at the axial load that gives the largest capacity',
  'column_seismic.min_dimension_300': 'the least dimension of the column section is not below 300 mm',
  'column_seismic.dimension_ratio_040': 'the ratio of the smaller section dimension to the larger is preferably not below 0.40',
  'column_seismic.beam_direction_dimension': 'the column dimension in the direction of the beam is not below 20 times the largest beam bar extending through the joint',
  'column_seismic.strong_column_ratio': 'where the axial compression is above 0.04 A_g f_cu, the columns at the joint resist Σ M_c ≥ 1.2 Σ M_g',
  'column_seismic.adequate_tie_spacing': 'the tie spacing of a column of adequate ductility',
  'column_seismic.n_adequate_scope': 'item (و) on p.6-87 sends the column\'s tie requirements to the clause it numbers 6-8-2-3-2 - the page itself. The requirements it names are the ones printed in cl 6-8-2-2-3, so that is the rule this row is held to; the print\'s self-reference is recorded here rather than read as a second clause.',
  'column_seismic.m_not_stated_ribbed': 'not stated: the project does not say whether its longitudinal steel is ribbed',
  'column_seismic.m_not_applicable_gross': 'not applicable: the frame analysis this screen designs on takes the gross section, and no effective stiffness is applied',
  'column_seismic.m_not_computed_first_tie': 'not computed: the tie detail counts the ties and does not place the first one',
  'column_seismic.m_not_computed_reversed_shear': 'not computed: the engine sizes the ties from the spacing rules and takes no shear with a reversed sign of the moment',
  'column_seismic.m_not_stated_beam_bar': 'not stated: the largest beam bar through this joint is not on this screen',
  'column_seismic.m_not_computed_joint_moments': 'not computed: the moments either side of the joint are not on this screen',
  'column_seismic.m_not_triggered': 'not triggered: the axial compression is below the clause\'s threshold, so the joint is not held to it',
  'column_seismic.gov_8db': 'the tie spacing is set by 8 d_b',
  'column_seismic.gov_6db': 'the tie spacing is set by 6 d_b',
  'column_seismic.gov_24ds': 'the tie spacing is set by 24 d_s',
  'column_seismic.gov_half_side': 'the tie spacing is set by half the smaller side',
  'column_seismic.gov_150': 'the tie spacing is set by the 150 mm term',
  'column_seismic.gov_other': 'the tie spacing is set by the term the clause names',
  'column_seismic.n_fy_500_6db': 'f_y is 500 N/mm2 or above, so the 6 d_b term applies, not 8 d_b',
};

const Map<String, String> _ar = <String, String>{
  'column_seismic.fcu_min': 'رتبة الخرسانة مش أقل من ٢٥ نيوتن/مم²',
  'column_seismic.no_plain_bars': 'الحديد الملس مش مسموح في التسليح الطولي: مطلوب حديد ملحّم، عادي أو عالي',
  'column_seismic.effective_stiffness': 'الجساءة الفعالة (عزم القصور الذاتي الفعال) للنظام الزلزالي بتتاخد زي ما البند ٦-١-٧ بيقول',
  'column_seismic.tie_spacing_s0': 'تباعد الكانات في المنطقة الحرجة s0: الأقل من ٨ d_b عند f_y 420، و٦ d_b عند f_y 500، و٢٤ d_s، ونص أصغر بُعد للقطاع، و١٥٠ مم',
  'column_seismic.first_tie': 'أول كانة على مسافة s0/2 من وش وصلة الكمرة بالعمود',
  'column_seismic.tie_spacing_outside': 'التباعد بره المنطقة الحرجة: ٢ s0، وبحد أقصى ٢٠٠ مم',
  'column_seismic.critical_region': 'المنطقة الحرجة عند كل طرف: الأكبر من سُدس الارتفاع الحر، وأكبر بُعد للقطاع، و٥٠٠ مم',
  'column_seismic.three_bars_face': '٣ أسياخ طولية على الأقل في كل وش',
  'column_seismic.column_shear_signs': 'قص العمود بيتاخد بإشارتين متعاكستين للعزم، عند الحمل المحوري اللي بيدي أكبر مقاومة',
  'column_seismic.min_dimension_300': 'أصغر بُعد لقطاع العمود مش أقل من ٣٠٠ مم',
  'column_seismic.dimension_ratio_040': 'نسبة أصغر بُعد للقطاع لأكبره يُفضّل ألا تقل عن ٠.٤٠',
  'column_seismic.beam_direction_dimension': 'بُعد العمود في اتجاه الكمرة مش أقل من ٢٠ ضعف أكبر سيخ كمرة بيدخل في الوصلة',
  'column_seismic.strong_column_ratio': 'لو الضغط المحوري أعلى من 0.04 A_g f_cu، أعمدة الوصلة تقاوم Σ M_c ≥ 1.2 Σ M_g',
  'column_seismic.adequate_tie_spacing': 'تباعد الكانات لعمود بليونة كافية',
  'column_seismic.h_not_stated': 'التفريد الزلزالي: مش متحدد',
  'column_seismic.h_not_seismic': 'التفريد الزلزالي: مش إطار زلزالي',
  'column_seismic.h_grade_not_stated': 'التفريد الزلزالي: رتبة اللونة مش متحددة',
  'column_seismic.h_below_limited': 'التفريد الزلزالي: أقل من اللونة المحدودة',
  'column_seismic.n_not_stated': 'محدش قال إن الأعمدة دي في إطار زلزالي، فمفيش بند من ٦-٨-٢-٢-٣ أو ٦-٨-٢-٣-٢ بيتطالب. الصفوف شايلة قاعدة الكانة العادية، والتباعد اللي عليها مش الزلزالي. تحديد الإطار هو اللي بيدخّل الشيكات.',
  'column_seismic.n_not_seismic': 'محدد إنه مش زلزالي: البندين ٦-٨-٢-٢-٣ و٦-٨-٢-٣-٢ مش منطبقين، والتباعد العادي هو القاعدة على الصفوف دي. عمود بيدخل إطار زلزالي بعد كده محتاج الشيكات ترجع.',
  'column_seismic.n_grade_not_stated': 'الأعمدة محددة زلزالية ورتبة لونة الإطار مش محددة: البند ٦-٨-٢-٢-٣ (محدودة) والبند ٦-٨-٢-٣-٢ (كافية) بيطلبوا حاجات مختلفة، والشاشة مش هتختار بند من اتنين بدل القارئ. شاشة الزلازل هي مكان تحديد الرتبة.',
  'column_seismic.n_below_limited': 'الإطار مفصّل بأقل من اللونة المحدودة، فمفيش بند من بنود العمود بينطبق: ٦-٨-٢-٢-٣ مكتوب لإطارات اللونة المحدودة و٦-٨-٢-٣-٢ للكافية. البند ٦-٨-٢-١ ص.٦-٨١ بياخد ٨٥ في المية من R بتاع الرتبة المحدودة للإطار ده، والخصم ده هو اللي التصميم شايله.',
  'column_seismic.n_adequate_scope': 'البند (و) ص.٦-٨٧ بيحوّل متطلبات كانات العمود للبند اللي بيرقّمه ٦-٨-٢-٣-٢ — الصفحة نفسها. المتطلبات اللي بيسّمّيها هي نفسها المطبوعة في ٦-٨-٢-٢-٣، فده البند اللي الصف محاسب عليه؛ والإحالة الذاتية في المطبوع مسجّلة هنا بدل ما تتقرا بند تاني.',
  'column_seismic.m_not_stated_ribbed': 'مش متحدد: المشروع مابيقولش إذا كان حديده الطولي ملحّم',
  'column_seismic.m_not_applicable_gross': 'مش منطبق: تحليل الإطار اللي الشاشة بتصمم عليه بياخد القطاع الكامل، ومفيش جساءة فعالة مطبّقة',
  'column_seismic.m_not_computed_first_tie': 'مش محسوب: تفصيل الكانات بيعدّ الكانات ومابيحددش مكان الأولى',
  'column_seismic.m_not_computed_reversed_shear': 'مش محسوب: المحرك بيحسب الكانات من قواعد التباعد ومابياخدش قص بإشارة معكوسة للعزم',
  'column_seismic.m_not_stated_beam_bar': 'مش متحدد: أكبر سيخ كمرة بيدخل الوصلة مش على الشاشة دي',
  'column_seismic.m_not_computed_joint_moments': 'مش محسوب: العزوم على جنبي الوصلة مش على الشاشة دي',
  'column_seismic.m_not_triggered': 'مش متحقّق: الضغط المحوري أقل من حد البند، فالوصلة مش محاسب عليها',
  'column_seismic.gov_8db': 'تباعد الكانات محدَّد بـ 8 d_b',
  'column_seismic.gov_6db': 'تباعد الكانات محدَّد بـ 6 d_b',
  'column_seismic.gov_24ds': 'تباعد الكانات محدَّد بـ 24 d_s',
  'column_seismic.gov_half_side': 'تباعد الكانات محدَّد بنص أصغر بُعد',
  'column_seismic.gov_150': 'تباعد الكانات محدَّد بحد الـ١٥٠ مم',
  'column_seismic.gov_other': 'تباعد الكانات محدَّد بالحاكم اللي البند بيسمّيه',
  'column_seismic.n_fy_500_6db': 'f_y بـ٥٠٠ نيوتن/مم² أو أكتر، فبيتطبق حد 6 d_b مش 8 d_b',
};
