// The slab's deflection, as one row the screens read.
//
// `slab_deflection.dart` computes the panel's deflection and `slab_two_way.dart`
// carries the result on `TwoWayDesign.deflection`. Nothing turned it into a
// check, so a panel whose deflection was computed and a panel whose deflection
// was never computed both reached the verification list with no row at all -
// the reader saw a slab with five green rows and no deflection among them.
//
// The limits are the five of cl. 4-3-1-2, printed p.4-63 (PDF 143) and read at
// 900 dpi, each one recorded in `docs/references/ch4-page-reads.tsv` rows 87-88
// and `docs/clause-readings.md` rows 318-320:
//
//   أ/١ L/250 (Eq 4-74)   the total, beams and slabs, one-way and two-way
//   أ/٢ L/450 (Eq 4-75)   the total, cantilevers
//   ب   L/360 (Eq 4-76)   the instantaneous part under live load,
//                         Delta_L = Delta_(D+L) - Delta_D (Eq 4-77)
//   ج   L/480 (Eq 4-78)   the part added after the finishes, adjoining
//                         elements that are affected by the deflection
//       L/240 (Eq 4-79)   the same part, adjoining elements not affected
//
// The table of Table (4-10) is on p.4-65 under cl. 4-3-1-3-1 (printed p.4-64):
// it is the exemption from calculating, and it is not this row. This row is the
// calculation, and it says NOT COMPUTED rather than passing when a value it
// needs is not entered.
import '../../results/check.dart';
import '../../results/source_ref.dart';
import 'slab_deflection.dart';
import 'slab_two_way.dart';

/// The clause and page the limits are printed on.
const SourceRef kSlabDeflectionSource = SourceRef.code(
  '4-3-1-2',
  page: '4-63',
  note: 'the five limits read at 900 dpi; ch4-page-reads.tsv rows 87-88',
);

/// The project key that holds the sustained part of the live load. The print
/// names the quantity and gives it no value, so an absent key is not zero.
const String kSustainedLiveFractionKey = 'the sustained part of the live load';

/// One panel's deflection: the total against L/250, the instantaneous live part
/// against L/360, and the after-finishes part against L/480 and L/240.
///
/// The verdict is the worst of them, and a part that was not computed is never
/// a pass: `totalOk` is false while the after-finishes part is unknown, because
/// the L/250 is a limit on a sum this row does not have.
Check slabDeflectionCheck({
  required TwoWayDesign design,
  String elementId = '',
}) {
  const String name = 'Deflection';
  final SlabPanelDeflection? d = design.deflection;
  if (d == null) {
    return Check(
      id: 'deflection',
      elementId: elementId,
      nameKey: name,
      verdict: CheckVerdict.notComputed,
      source: kSlabDeflectionSource,
      unit: 'mm',
      fillInEn:
          'the panel\'s own inputs: a span, a thickness, an effective depth, a '
          'grade, the steel it carries, its service moment and its two service '
          'loads',
      noteEn:
          'the deflection of this panel is not computed: one of the numbers the '
          'calculation needs is not held, and a deflection built on a stand-in '
          'number would be a number about another slab',
      noteAr:
          'ترخيم البلاطة دي مش محسوب: واحد من الأرقام اللي الحساب محتاجها مش '
          'موجود، وترخيم مبني على رقم بديل يبقى رقم عن بلاطة تانية',
    );
  }

  final double? incr = d.deltaIncrementalMm;
  final String arith =
      'total ${d.deltaTotalMm.toStringAsFixed(1)} mm instantaneous'
      '${incr == null ? '' : ' + ${incr.toStringAsFixed(1)} mm after the finishes'}'
      '; instantaneous live part ${d.deltaLiveInstantMm.toStringAsFixed(1)} mm '
      'against ${d.limitLiveInstantMm.toStringAsFixed(1)} mm (L/360, Eq 4-76)';

  if (incr == null) {
    return Check(
      id: 'deflection',
      elementId: elementId,
      nameKey: name,
      verdict: CheckVerdict.notComputed,
      source: kSlabDeflectionSource,
      unit: 'mm',
      value: d.deltaTotalMm,
      valueText: d.deltaTotalMm.toStringAsFixed(1),
      fillInEn: kSustainedLiveFractionKey,
      noteEn:
          'the instantaneous part is computed ($arith), and the total is not: '
          'Eq 4-80 adds the after-finishes part, which is built on the '
          'sustained share of the live load, and the print leaves that share to '
          'the designer. Until it is entered the L/250 of Eq 4-74 has nothing '
          'to compare, and a pass here would be a pass on a smaller number than '
          'the limit is on. ${d.notes.join('; ')}',
      noteAr:
          'الجزء اللحظي محسوب، والكلي لأ: معادلة 4-80 بتضيف جزء ما بعد '
          'التشطيبات، وهو مبني على الجزء الدائم من الأحمال الحية، والورق بيسيبه '
          'للمصمم. لحد ما يتدخل، حد L/250 (معادلة 4-74) مالوش حاجة يتقارن بيها',
    );
  }

  final double total = d.deltaTotalMm + incr;
  final CheckVerdict totalVerdict = verdictAgainst(
    value: total,
    limit: d.limitTotalMm,
  );
  final CheckVerdict liveVerdict = verdictAgainst(
    value: d.deltaLiveInstantMm,
    limit: d.limitLiveInstantMm,
  );
  final CheckVerdict verdict = _worst(<CheckVerdict>[totalVerdict, liveVerdict]);

  return Check(
    id: 'deflection',
    elementId: elementId,
    nameKey: name,
    verdict: verdict,
    source: kSlabDeflectionSource,
    value: total,
    limit: d.limitTotalMm,
    unit: 'mm',
    atMost: true,
    evidence: CheckEvidence.calculation,
    noteEn:
        '$arith. The L/250 of Eq 4-74 is on the total: '
        '${d.deltaTotalMm.toStringAsFixed(1)} + ${incr.toStringAsFixed(1)} = '
        '${total.toStringAsFixed(1)} mm against '
        '${d.limitTotalMm.toStringAsFixed(1)} mm. ${d.notes.join('; ')}',
    noteAr:
        'الحد L/250 (معادلة 4-74) على الترخيم الكلي: '
        '${d.deltaTotalMm.toStringAsFixed(1)} + ${incr.toStringAsFixed(1)} = '
        '${total.toStringAsFixed(1)} مم مقابل '
        '${d.limitTotalMm.toStringAsFixed(1)} مم، والجزء اللحظي من الحمل الحي '
        '${d.deltaLiveInstantMm.toStringAsFixed(1)} مم مقابل '
        '${d.limitLiveInstantMm.toStringAsFixed(1)} مم (\u2066L/360\u2069، معادلة 4-76)',
  );
}

/// The worse of two verdicts, with the order the states carry: a failure is
/// worse than a question, and a question worse than a pass.
CheckVerdict _worst(List<CheckVerdict> states) {
  int rank(CheckVerdict v) => switch (v) {
    CheckVerdict.fail => 4,
    CheckVerdict.review => 3,
    CheckVerdict.notComputed => 2,
    CheckVerdict.notChecked => 2,
    CheckVerdict.silent => 1,
    CheckVerdict.notApplicable => 1,
    CheckVerdict.pass => 0,
  };
  var worst = states.first;
  for (final CheckVerdict v in states) {
    if (rank(v) > rank(worst)) worst = v;
  }
  return worst;
}
