// A beam line's deflection, per span, and the row that carries it.
//
// `beam_deflection.dart` assembles the equations and has never been called from
// `lib/`: a beam in this app had a deflection page that computed nothing. The
// engine needs service loads per span, the section the design chose and the
// project's sustained share of the live load, and the place that holds all
// three is the beam's own load build - so the numbers are assembled here, where
// the caller can pass them, and carried on the line as data.
//
// The limits are cl. 4-3-1-2, printed p.4-63 (PDF 143), read at 900 dpi and
// recorded in `docs/references/ch4-page-reads.tsv` rows 87-88:
//
//   a/1 L/250 (Eq 4-74) total, beams and slabs
//   a/2 L/450 (Eq 4-75) total, cantilevers
//   b   L/360 (Eq 4-76) the instantaneous part under live load (Eq 4-77)
//   c   L/480 (Eq 4-78) / L/240 (Eq 4-79) the part added after the finishes
//
// No Arabic in this file: the row's sentences are dictionary keys.
import 'section_properties.dart';
import '../../../l10n/l10n.dart';
import '../../input/tools/concrete_modulus.dart';
import '../../results/check.dart';
import '../../results/source_ref.dart';
import '../slab/slab_deflection.dart'
    show
        DeflectionCheck,
        kLimitCantilever,
        kLimitLiveInstant,
        kLimitTotal,
        totalDeflectionMm;
import 'beam_deflection.dart';

/// The clause and page the limits are printed on.
const SourceRef kBeamDeflectionSource = SourceRef.code(
  '4-3-1-2',
  page: '4-63',
  note: 'the five limits read at 900 dpi; ch4-page-reads.tsv rows 87-88',
);

/// Why a line has no deflection at all: {0} the input that is not held.
const String kNoSpanNote =
    'no span of this line has a deflection: {0} is not held, and a deflection '
    'built on a stand-in number would be a number about another beam';

/// The elastic coefficient's basis, as the row states it.
const String kBeamElasticBasisNote =
    'elastic basis of the span: {0} - a stiffness coefficient for the span\'s '
    'share of w L^4/(E I), from the structural analysis and not printed in the '
    'code';

/// The modulus the calculation used, and where it came from.
const String kBeamEcNote = 'E_c is the code value 4400 sqrt(fcu), Eq 2-1 p.2-23';

/// What one span of a line needs, and where its numbers came from.
class BeamSpanDeflection {
  const BeamSpanDeflection({
    required this.spanIndex,
    required this.spanMm,
    required this.cantilever,
    required this.supportBasis,
    this.result,
    this.missing = '',
  });

  final int spanIndex;
  final double spanMm;
  final bool cantilever;

  /// Why this span has no number, as a key, or empty when it has one.
  final String missing;

  /// The elastic coefficient's basis, as a key: structural analysis, not a
  /// clause.
  final String supportBasis;

  final BeamDeflection? result;

  bool get computed => result != null;

  /// The total the L/250 is a limit on: the instantaneous dead-plus-live part
  /// plus the part added after the finishes (Eq 4-80).
  double? get totalMm {
    final r = result;
    if (r == null) return null;
    return totalDeflectionMm(
      deltaDeadLiveMm: r.deltaDeadLiveMm,
      deltaIncrementalMm: r.deltaIncrementalMm,
    );
  }

  /// The instantaneous part under live load alone, Eq 4-77.
  double? get liveInstantMm => result?.deltaLiveMm;
}

/// One span of a beam, through the engine, from numbers the caller holds.
///
/// [deadKnm] and [liveKnm] are the SERVICE loads of the span, unfactored: the
/// engine's own numbers are built on the factored design load, and a deflection
/// computed on that is a deflection at a load the member never sees.
BeamSpanDeflection beamSpanDeflection({
  required int spanIndex,
  required double spanMm,
  required bool cantilever,
  required double supportFactor,
  required String supportBasis,
  required double widthMm,
  required double depthMm,
  required double effectiveDepthMm,
  required double asMm2,
  required double asDashMm2,
  required double fcu,
  required double fy,
  required double deadKnm,
  required double liveKnm,
  required double? sustainedLiveFraction,
  required double? zeta1,
  required double? zeta2,
  /// cl. 4-3-1-2's answer: true where the adjoining elements are affected by
  /// the deflection (L/480, Eq 4-78), false where they are not (L/240,
  /// Eq 4-79), null where the project has not said. Null is not a limb.
  bool? adjoiningAffected,
  /// The section the span actually is: I_g and y_t from `teeSection`, for the
  /// face the moment puts in tension. Null is a rectangle, and the engine says
  /// so rather than guessing a flange.
  double? igMm4,
  double? ytMm,
}) {
  if (sustainedLiveFraction == null || zeta1 == null || zeta2 == null) {
    return BeamSpanDeflection(
      spanIndex: spanIndex,
      spanMm: spanMm,
      cantilever: cantilever,
      supportBasis: supportBasis,
      missing: sustainedLiveFraction == null
          ? 'the sustained part of the live load'
          : 'the creep factor at the end or when the finishes go on',
    );
  }
  if (spanMm <= 0 || widthMm <= 0 || depthMm <= 0 || effectiveDepthMm <= 0) {
    return BeamSpanDeflection(
      spanIndex: spanIndex,
      spanMm: spanMm,
      cantilever: cantilever,
      supportBasis: supportBasis,
      missing: 'the section of the beam',
    );
  }
  final double ec = ecMpaFromCode(fcu: fcu);
  if (ec <= 0) {
    return BeamSpanDeflection(
      spanIndex: spanIndex,
      spanMm: spanMm,
      cantilever: cantilever,
      supportBasis: supportBasis,
      missing: 'the concrete grade',
    );
  }
  return BeamSpanDeflection(
    spanIndex: spanIndex,
    spanMm: spanMm,
    cantilever: cantilever,
    supportBasis: supportBasis,
    result: beamDeflection(
      BeamDeflectionInputs(
        widthMm: widthMm,
        depthMm: depthMm,
        effectiveDepthMm: effectiveDepthMm,
        spanMm: spanMm,
        asMm2: asMm2,
        asDashMm2: asDashMm2,
        fcu: fcu,
        fy: fy,
        eNmm2: ec,
        modularRatio: 200000 / ec,
        wDeadKnm: deadKnm,
        wLiveKnm: liveKnm,
        igMm4: igMm4,
        ytMm: ytMm,
        sustainedLiveFraction: sustainedLiveFraction,
        zeta1: zeta1,
        zeta2: zeta2,
        adjoiningAffected: adjoiningAffected,
        supportFactor: supportFactor,
        // A cantilever bends the other way: its tension face is the top, and
        // y_t is measured to it. Every other span here is in sagging.
        tensionFace: cantilever ? TensionFace.top : TensionFace.bottom,
      ),
    ),
  );
}

/// The field the row waits for when cl. 4-3-1-2's limb has not been answered,
/// with the page that asks it: a reader who sees a beam line waiting and does
/// not know where the answer lives has a name and no door.
const String kBeamAdjoiningFillIn =
    'whether the adjoining elements are affected by the deflection - answered '
    'on the slab page: L/480 (Eq 4-78) if they are, L/240 (Eq 4-79) if they '
    'are not, p.4-63';

/// The note's first three lines, as the dictionary holds them.
///
/// The entry in `l10n.dart` is keyed by this text and not by the whole note:
/// the note grew a fourth line and the key went with it, so the lookup missed.
/// The head is a key again and the fourth line is read on its own.
const String kBeamDeflectionHead =
    'span {0} of {1} governs.\n'
    'the total: {2} mm against {3} mm (L/{4}, Eq {5})\n'
    'the instantaneous part under live load: {6} mm against {7} mm (L/360, '
    'Eq 4-76)';

/// The answered after-line in Arabic: {8} the part, {9} its limit, {10} the
/// divisor, {11} the equation.
const String kBeamAfterFinishesAnsweredAr =
    'الجزء المضاف بعد التشطيبات: {8} مم مقابل {9} مم (حد L/{10}، '
    'معادلة {11})';

/// The open after-line in Arabic: the two limits cl. 4-3-1-2 prints and the
/// page the choice is made on.
const String kBeamAfterFinishesOpenAr =
    'الجزء المضاف بعد التشطيبات: {8} مم، وحدّه لسه مش متحدد: البند 4-3-1-2 '
    'بيطبع L/480 (معادلة 4-78) لما العناصر الملاصقة بتتأثر بالترخيم، وL/240 '
    '(معادلة 4-79) لما ما بتتأثرش، ص.4-63، والإجابة على صفحة البلاطة';

/// The row's last line when the limb has been answered: {8} the part added
/// after the finishes, {9} its limit, {10} the divisor, {11} the equation.
const String kBeamAfterFinishesAnswered =
    'the part added after the finishes: {8} mm against {9} mm (L/{10}, '
    'Eq {11})';

/// The same line while the project has not said which limb applies: {8} the
/// part, and the clause that prints both limits.
const String kBeamAfterFinishesOpen =
    'the part added after the finishes: {8} mm, and its limit is not chosen: '
    'cl. 4-3-1-2 prints L/480 (Eq 4-78) where the adjoining elements are '
    'affected by the deflection and L/240 (Eq 4-79) where they are not, p.4-63 '
    '- the answer is on the slab page, and until it is given the numbers above '
    'are not a verdict';

/// The line's row: the span that deflects most, against its own limit.
///
/// One row per line, because the screens and the schedule name a beam by its
/// line. The span that governs is the one whose total is the largest, and the
/// row says which span that is: a line whose middle span governs is not the
/// same beam as one whose cantilever does.
Check beamDeflectionCheck({
  required List<BeamSpanDeflection> spans,
  String elementId = '',
}) {
  const String name = 'Deflection';
  if (spans.isEmpty) {
    return Check(
      id: 'deflection',
      elementId: elementId,
      nameKey: name,
      verdict: CheckVerdict.notComputed,
      source: kBeamDeflectionSource,
      unit: 'mm',
      fillInEn: 'a span on this line: a beam needs two supports',
      fillInAr: arOf('a span on this line: a beam needs two supports'),
      noteEn: 'the line carries no span, so no deflection is computed',
      noteAr: arOf('the line carries no span, so no deflection is computed'),
    );
  }
  final List<BeamSpanDeflection> withNumbers = <BeamSpanDeflection>[
    for (final BeamSpanDeflection s in spans)
      if (s.computed) s,
  ];
  if (withNumbers.isEmpty) {
    return Check(
      id: 'deflection',
      elementId: elementId,
      nameKey: name,
      verdict: CheckVerdict.notComputed,
      source: kBeamDeflectionSource,
      unit: 'mm',
      fillInEn: spans.first.missing,
      fillInAr: arOf(spans.first.missing),
      noteEn: _fill(kNoSpanNote, <String>[spans.first.missing]),
      noteAr: arFill(kNoSpanNote, <String>[arOf(spans.first.missing)]),
    );
  }
  BeamSpanDeflection governing = withNumbers.first;
  for (final BeamSpanDeflection s in withNumbers) {
    if ((s.totalMm ?? 0) > (governing.totalMm ?? 0)) governing = s;
  }
  final double total = governing.totalMm!;
  final double limitMm =
      (governing.cantilever ? kLimitCantilever : kLimitTotal).of(
    governing.spanMm,
  );
  final double liveInstant = governing.liveInstantMm!;
  final double liveLimitMm = kLimitLiveInstant.of(governing.spanMm);
  final CheckVerdict totalVerdict = verdictAgainst(
    value: total,
    limit: limitMm,
  );
  final CheckVerdict liveVerdict = verdictAgainst(
    value: liveInstant,
    limit: liveLimitMm,
  );
  // The part added after the finishes: Eq 4-80's number, and cl. 4-3-1-2's
  // limit - L/480 (Eq 4-78) where the adjoining elements are affected by the
  // deflection, L/240 (Eq 4-79) where they are not, p.4-63. Which of the two
  // applies is the engineer's answer, so an unanswered project is NOT COMPUTED
  // and names the field; it is not held to the stricter limb in silence.
  final DeflectionCheck? after = governing.result?.incrementalCheck;
  final CheckVerdict afterVerdict = after == null
      ? CheckVerdict.notComputed
      : verdictAgainst(value: after.deltaMm, limit: after.allowedMm);
  final List<CheckVerdict> limbs = <CheckVerdict>[
    totalVerdict,
    liveVerdict,
    afterVerdict,
  ];
  // A question is worse than a pass: a row cannot read PASS while one of its
  // three limbs was never answered.
  final CheckVerdict verdict = limbs.contains(CheckVerdict.fail)
      ? CheckVerdict.fail
      : (limbs.contains(CheckVerdict.review)
          ? CheckVerdict.review
          : (limbs.contains(CheckVerdict.notComputed)
              ? CheckVerdict.notComputed
              : CheckVerdict.pass));
  final String spanNo = '${governing.spanIndex + 1}';
  final String totalTxt = total.toStringAsFixed(1);
  final String limitTxt = limitMm.toStringAsFixed(1);
  final String liveTxt = liveInstant.toStringAsFixed(1);
  final String liveLimitTxt = liveLimitMm.toStringAsFixed(1);
  final String eq = governing.cantilever ? '4-75' : '4-74';
  final String divisor = governing.cantilever ? '450' : '250';
  // Two lines, one subject each: a single sentence carrying both limits let a
  // reader take the L/250 for the limit on the live part.
  // The number is Eq 4-80's whether or not the limb has been answered: an
  // unanswered limb is a missing limit, not a missing deflection.
  final String afterTxt = (after?.deltaMm ?? governing.result?.deltaIncrementalMm)
          ?.toStringAsFixed(1) ??
      '';
  final String afterLine =
      after == null ? kBeamAfterFinishesOpen : kBeamAfterFinishesAnswered;
  final String en = '$kBeamDeflectionHead\n$afterLine';
  final List<String> args = <String>[
    spanNo,
    '${spans.length}',
    totalTxt,
    limitTxt,
    divisor,
    eq,
    liveTxt,
    liveLimitTxt,
    afterTxt,
    if (after != null) after.allowedMm.toStringAsFixed(1),
    if (after != null) after.limit.divisor.toStringAsFixed(0),
    if (after != null) after.limit.eq,
  ];
  return Check(
    id: 'deflection',
    elementId: elementId,
    nameKey: name,
    verdict: verdict,
    source: kBeamDeflectionSource,
    value: total,
    limit: limitMm,
    unit: 'mm',
    // One decimal in the cell and in the sentence: the same number printed
    // 7.39 above and 7.4 below reads as two different numbers.
    valueText: '${total.toStringAsFixed(1)} mm',
    limitText: '${limitMm.toStringAsFixed(1)} mm',
    atMost: true,
    evidence: CheckEvidence.calculation,
    // The field the row waits for, in the structured slot the screen lists and
    // not only in the sentence.
    fillInEn: after == null ? kBeamAdjoiningFillIn : '',
    fillInAr: after == null ? arOf(kBeamAdjoiningFillIn) : '',
    // The same fact as an id the required-inputs card can count and open. The
    // sentence above says what is missing and where; this says which input it
    // is, so the card can hold one row for the seven beam lines that wait on
    // the one answer on the slab page instead of seven sentences.
    needsInput: after == null ? 'slab.deflectionAdjoining' : '',
    noteEn: _fill(en, args),
    // The head is a dictionary key and the after-line is a constant, and the
    // two are looked up apart: the entry is written for the three lines that
    // were the whole note, so the moment a fourth line was appended the key
    // stopped matching and `arFill` fell back to the English it was handed.
    // Every deflection row of every beam printed English inside an Arabic page
    // for that reason, and the entry was in the dictionary the whole time.
    noteAr: '${arFill(kBeamDeflectionHead, args)}\n'
        '${arFill(after == null ? kBeamAfterFinishesOpenAr : kBeamAfterFinishesAnsweredAr, args)}',
    assumptionsEn: <String>[
      _fill(kBeamElasticBasisNote, <String>[governing.supportBasis]),
      kBeamEcNote,
    ],
    assumptionsAr: <String>[
      arFill(kBeamElasticBasisNote, <String>[arOf(governing.supportBasis)]),
      arOf(kBeamEcNote),
    ],
  );
}

/// The English side with its slots filled; the Arabic side is [arFill], the
/// same key out of the dictionary.
String _fill(String key, List<String> args) {
  var out = key;
  for (var i = 0; i < args.length; i++) {
    out = out.replaceAll('{$i}', args[i]);
  }
  return out;
}
