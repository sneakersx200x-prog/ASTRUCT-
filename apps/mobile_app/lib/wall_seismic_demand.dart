// The seismic design shear a wall is designed for, and what that number is not.
//
// The wall engine has carried a Q_u input since the shear clause was read, and
// nothing ever filled it: the walls sheet has no shear column, so the step said
// «محتاج: Q_u» and the wall stayed detailed-but-not-designed.
//
// **It is the ground storey's shear, which is the largest, and it is not this
// wall's share.** Two conservatisms, both stated: the storey (the base carries
// every storey above it) and the distribution (the level's force is not split
// between the walls that resist it). A man who sees four walls each designed for
// the full base shear must not read that as the design.

import 'seismic_engine.dart';

/// The wall's seismic shear, or why there is none.
({double? shearKN, String? note, String? gap}) wallSeismicDemand({
  required SeismicInput? input,
}) {
  const note =
      'القص التصميمي = قص الدور الأرضي كامل (أكبر قص في المبنى) — كود ٢٠١ · '
      '8-7-3-2-2 و8-7-3-2-3. مفيش توزيع بين الحوائط: لو فيه أكتر من حائط مقاوم '
      'في نفس المنسب، الحائط ده متصمّم على أكتر من نصيبه.';
  if (input == null) {
    return (
      shearKN: null,
      note: null,
      gap: 'مفيش إدخال زلزالي محفوظ في المشروع، فقص الزلازل مش محسوب للحائط',
    );
  }
  final report = SeismicActions.run(input);
  if (report.refused) {
    return (
      shearKN: null,
      note: null,
      gap: 'الموديول رفض الحالة الزلزالية، فقص الزلازل مش محسوب للحائط',
    );
  }
  final forces = report.values?.designForces ?? const <SeismicStoreyForce>[];
  if (forces.isEmpty) {
    return (shearKN: null, note: null, gap: 'الموديول ماطلّعش قوى أدوار');
  }
  return (shearKN: forces.first.shearKN, note: note, gap: null);
}
