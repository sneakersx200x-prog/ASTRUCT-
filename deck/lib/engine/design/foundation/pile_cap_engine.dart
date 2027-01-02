import 'dart:math' as math;

import '../../input/project/element_fields.dart';
import '../../input/tools/foundation_steel.dart';
import '../../input/tools/spacing_requirement.dart';
import '../../input/project/project.dart';
import 'package:astruct/l10n/l10n.dart';

import '../strut_and_tie/strut_and_tie_engine.dart';
import '../../results/check_source.dart';

/// Pile cap design, ported from his `كاب خوازيق Pile Cap` sheet, block by
/// block, against ECP 203-2025. Every figure this engine produces is checked
/// in `test/pile_cap_parity_test.dart` against the cell his sheet computes it
/// in. Where his sheet leaves a value NOT COMPUTED, this engine does too.
/// Where the piles stand under a cap of [count] piles, as fractions of the
/// cap's length and width.
///
/// This is practice, not a clause. ECP 203 does not place piles: it fixes the
/// cover, the cap's thickness and the checks, and it leaves the arrangement to
/// the designer. The positions below are the ones a designer draws - one under
/// the column, a pair on the long centre line, three in a triangle, four at the
/// corners, and rows and columns for the rest - and the sheet prints the word
/// 'practice' beside them, so a reader never takes them for a clause number.
/// A count with no standard arrangement takes the nearest grid, which is what
/// would be drawn by hand.
List<(double, double)> pileLayout(int count) {
  if (count <= 0) return const <(double, double)>[];
  if (count == 1) return const <(double, double)>[(0.5, 0.5)];
  if (count == 2) return const <(double, double)>[(0.15, 0.5), (0.85, 0.5)];
  if (count == 3) {
    return const <(double, double)>[(0.15, 0.15), (0.85, 0.15), (0.5, 0.85)];
  }
  if (count == 5) {
    return const <(double, double)>[
      (0.15, 0.15),
      (0.85, 0.15),
      (0.15, 0.85),
      (0.85, 0.85),
      (0.5, 0.5),
    ];
  }
  // A grid: as square as the count allows, filled in rows.
  final int cols = math.sqrt(count).ceil();
  final int rows = (count / cols).ceil();
  final List<double> xs = _spread(cols);
  final List<double> ys = _spread(rows);
  return <(double, double)>[
    for (int k = 0; k < count; k++) (xs[k % cols], ys[k ~/ cols]),
  ];
}

/// [n] positions across 0.15 to 0.85 of the dimension, which leaves that much
/// of the cap outside the outer pile on each side: practice, the same as the
/// arrangement above, and the same margins his own cap sheet draws.
List<double> _spread(int n) {
  if (n <= 1) return const <double>[0.5];
  return <double>[for (int i = 0; i < n; i++) 0.15 + 0.7 * i / (n - 1)];
}

/// The keys a pile cap's numbers are stored under, one per field the screen
/// shows. The screen's fields and [PileCapInput.withProjectFields] are two ends
/// of one list: a key added on the page and not here is a number the sheet
/// never sees.
const List<String> kPileCapKeys = <String>[
  'length',
  'width',
  'thickness',
  'cover',
  'column',
  'pu',
  'ps',
  'pileDia',
  'pileCount',
  'pileCapacity',
  'bottomBar',
  'fcu',
  'fy',
  'aggregate',
];

class PileCapInput {
  const PileCapInput({
    this.lengthMm = 5200,
    this.widthMm = 5200,
    this.thicknessMm = 1500,
    this.coverMm = 75,
    this.coverSectionMissing = false,
    // No default. The cap's capacity goes with sqrt(fcu / gamma_c) in four
    // places and its steel with 1/fy, so a cap designed on the engine's own
    // 30/400 is a cap for another building - and until this change not one of
    // the eight call sites passed a project grade.
    this.fcu,
    this.fy,
    this.gammaC = 1.5,
    this.gammaS = 1.15,
    this.columnType = 1,
    this.columnXMm = 600,
    this.columnYMm = 600,
    this.columnCentreXMm,
    this.columnCentreYMm,
    this.puKn = 6000,
    this.mxKnm = 0,
    this.myKnm = 0,
    // The service load and moments, beside the ultimate ones. Null until the
    // engineer enters them: the allowable pile capacity is a service value, so
    // a comparison against it needs a service pile load, and converting the
    // ultimate one is a guess dressed as a number. This engine divided by 1.4
    // and the footing engine divides by 1.445, two answers to one physical
    // relationship, neither printed on any sheet.
    this.psKn,
    this.msXKnm,
    this.msYKnm,
    this.pileDiameterMm = 600,
    this.pileCapacityKn,
    this.pileCount,
    this.pileFractions,
    this.bottomBarMm = 20,
    this.topBarMm,
    this.maxAggregateMm,
    required this.exposureWmaxMm,
  });

  final double lengthMm, widthMm, thicknessMm, coverMm;

  /// Whether the project states no exposure section. Written where the cover is
  /// computed (the table returns null), never by a screen: one writer for the
  /// fact, so the refusal and the cover cannot disagree.
  final bool coverSectionMissing;

  /// The concrete and steel grades, from the project. Null when the project has
  /// not entered them, and then there is no design.
  final double? fcu;
  final double? fy;
  final double gammaC, gammaS;

  /// What this input is missing, named one at a time. Empty means a cap can be
  /// designed from it.
  List<String> get missing => [
    // The cap's cover is a table read by the project's exposure section. A
    // project with the cover typed and no section has a number nobody looked
    // up, so the cap refuses and names the section rather than designing on it.
    if (coverSectionMissing)
      'the exposure section (the cap\'s cover is read from Table 4-13 through '
          'it, and the app does not choose one)',
    if (fcu == null) 'the concrete grade f_cu',
    if (fy == null) 'the steel grade f_y',
    if (maxAggregateMm == null) 'the nominal maximum aggregate size',
    if (pileCapacityKn == null || pileCapacityKn! <= 0)
      'the allowable pile capacity in kN, from the soil report',
    if (pileCount == null || pileCount! < 1) 'the pile count',
  ];

  /// The column's position on the cap: 1 interior, 2 edge, 3 corner. It selects
  /// alpha in 4-46-a of 4-2-2-3, which 6-7-2-3-1 (printed 6-71) puts caps
  /// under by name. It was not an input before, and the engine hard-wired
  /// alpha = 4, so a corner column on a cap was given twice the capacity the
  /// clause allows.
  final int columnType;

  final double columnXMm, columnYMm;

  /// Where the column stands, mm. Null is the ordinary case: a column on the
  /// pile group's own centre. A column off it is a cap carrying a moment the
  /// load creates by itself, and it is entered only when the building has one.
  final double? columnCentreXMm, columnCentreYMm;
  final double puKn, mxKnm, myKnm;

  /// The service axial load and the service moments. Null when not entered.
  final double? psKn, msXKnm, msYKnm;
  final double pileDiameterMm;

  /// The allowable pile capacity, kN, at service. It comes from the pile test
  /// in the soil report and from nowhere else. It was 1500 here: a number the
  /// app chose standing where the site's own capacity belongs, and every cap
  /// designed on it looked computed. Null until the project states it, and a
  /// cap is not designed until it does.
  final double? pileCapacityKn;

  /// How many piles stand under this cap. It was 9, with a fixed 3x3 layout to
  /// match: a decision about the ground, made by the app, on every cap.
  final int? pileCount;

  /// The pile positions as fractions of the cap's length and width, when the
  /// engineer has his own layout. Null takes [pileLayout] of [pileCount].
  final List<(double, double)>? pileFractions;
  final double bottomBarMm, exposureWmaxMm;

  /// The nominal maximum aggregate size, mm. It comes from the project's cover
  /// inputs; it has no default here, because a floor computed on an invented
  /// 20 mm is an answer to a question nobody asked.
  final double? maxAggregateMm;

  /// The top bar diameter, when the engineer names one. Null otherwise, and the
  /// engine then chooses it from the area cl. 6-7-2-2-6 requires (0.10% of the
  /// gross section for shrinkage and temperature steel). It was a default of
  /// 16 mm: a requirement standing in for a value nobody computed.
  final double? topBarMm;

  // The names the plan drawing on the screen uses, so the screen and the sheet
  // read the same input and cannot drift apart.
  // b is the width and l is the length, the way a drawing and a bar cut both
  // name them. They were the other way round: b carried the length, so every
  // reader that took b for the short side read the long one.
  double get b => widthMm;
  double get l => lengthMm;
  double get colB => columnXMm;
  double get colH => columnYMm;
  double? get colX => columnCentreXMm;
  double? get colY => columnCentreYMm;
  double get pileDia => pileDiameterMm;
  double get t => thicknessMm;
  /// Null until the project states it, and the screen prints the row as not
  /// computed rather than as a capacity of nothing.
  double? get qAll => pileCapacityKn;

  /// The layout the cap is designed on: his own when he entered one, and
  /// otherwise the practice layout for the count. Never a number invented for a
  /// count nobody chose.
  List<(double, double)> get layout =>
      pileFractions ?? pileLayout(pileCount ?? 0);
  double get barDia => bottomBarMm;

  /// The same cap with some numbers replaced. The screen edits one field at a
  /// time and the engine takes a whole input, so every edit comes through here.
  PileCapInput copyWith({
    double? lengthMm,
    double? widthMm,
    double? thicknessMm,
    double? coverMm,
    bool? coverSectionMissing,
    double? fcu,
    double? fy,
    int? columnType,
    double? columnXMm,
    double? columnYMm,
    double? columnCentreXMm,
    double? columnCentreYMm,
    double? puKn,
    double? mxKnm,
    double? myKnm,
    double? pileDiameterMm,
    double? psKn,
    double? msXKnm,
    double? msYKnm,
    double? pileCapacityKn,
    int? pileCount,
    double? bottomBarMm,
    double? topBarMm,
    double? maxAggregateMm,
  }) => PileCapInput(
    lengthMm: lengthMm ?? this.lengthMm,
    widthMm: widthMm ?? this.widthMm,
    thicknessMm: thicknessMm ?? this.thicknessMm,
    coverMm: coverMm ?? this.coverMm,
    coverSectionMissing: coverSectionMissing ?? this.coverSectionMissing,
    fcu: fcu ?? this.fcu,
    fy: fy ?? this.fy,
    gammaC: gammaC,
    gammaS: gammaS,
    columnType: columnType ?? this.columnType,
    columnXMm: columnXMm ?? this.columnXMm,
    columnYMm: columnYMm ?? this.columnYMm,
    columnCentreXMm: columnCentreXMm ?? this.columnCentreXMm,
    columnCentreYMm: columnCentreYMm ?? this.columnCentreYMm,
    puKn: puKn ?? this.puKn,
    mxKnm: mxKnm ?? this.mxKnm,
    myKnm: myKnm ?? this.myKnm,
    pileDiameterMm: pileDiameterMm ?? this.pileDiameterMm,
    psKn: psKn ?? this.psKn,
    msXKnm: msXKnm ?? this.msXKnm,
    msYKnm: msYKnm ?? this.msYKnm,
    pileCapacityKn: pileCapacityKn ?? this.pileCapacityKn,
    pileCount: pileCount ?? this.pileCount,
    pileFractions: pileFractions ?? this.pileFractions,
    bottomBarMm: bottomBarMm ?? this.bottomBarMm,
    topBarMm: topBarMm ?? this.topBarMm,
    maxAggregateMm: maxAggregateMm ?? this.maxAggregateMm,
    exposureWmaxMm: exposureWmaxMm,
  );

  /// The same cap with the project's own service load filled in.
  ///
  /// The cap's two service rows - PILE CAPACITY against the allowable, and PILE
  /// IN UPLIFT - are the only checks that read it, and both stay not computed
  /// until it is entered: the ultimate load is not a service load, and the
  /// engine will not divide it by a factor to make one.
  /// Every number the screen saves, read back under the same key.
  ///
  /// It read one field, and under a key the screen never wrote, so a project's
  /// saved cap reached the sheet as the constructor's defaults - and a cap that
  /// is saved and not read is worse than one that is not saved, because the
  /// engineer who typed it believes it is in the drawing.
  PileCapInput withProjectFields(Project? project) {
    double? r(String key) => project?.maybeNumber(kPileCapModule, key);
    final double? column = r('column');
    return copyWith(
      lengthMm: r('length'),
      widthMm: r('width'),
      thicknessMm: r('thickness'),
      coverMm: r('cover'),
      // One field on the page: the column is square, so both directions carry
      // the number the engineer typed.
      columnXMm: column,
      columnYMm: column,
      puKn: r('pu'),
      psKn: r('ps'),
      pileDiameterMm: r('pileDia'),
      pileCount: r('pileCount')?.round(),
      pileCapacityKn: r('pileCapacity'),
      bottomBarMm: r('bottomBar'),
      fcu: r('fcu'),
      fy: r('fy'),
      maxAggregateMm: r('aggregate'),
    );
  }
  /// The least centre distance between two piles, mm. Null with one pile or
  /// none: a distance needs two.
  double? get minPileSpacingMm {
    final List<double> x = pileX;
    final List<double> y = pileY;
    if (x.length < 2) return null;
    var least = double.infinity;
    for (var a = 0; a < x.length; a++) {
      for (var b = a + 1; b < x.length; b++) {
        final double dx = x[a] - x[b];
        final double dy = y[a] - y[b];
        final double d = math.sqrt(dx * dx + dy * dy);
        if (d < least) least = d;
      }
    }
    return least.isFinite ? least : null;
  }

  /// The numbers on this cap that come from practice and not from a clause, so
  /// the screen and the sheet can print each one with the word beside it. The
  /// reader is owed that distinction: a spacing that looks like a clause value
  /// and is not one is the kind of number that gets quoted back as a rule.
  List<String> get practiceNotes => <String>[
    if (minPileSpacingMm != null)
      'pile spacing ${(minPileSpacingMm! / 1000).toStringAsFixed(2)} m - '
          'practice, not a clause',
    if (pileCount == 1 && (mxKnm != 0 || myKnm != 0))
      'one pile under a column that carries a moment - practice puts at least '
          'two here, not a clause',
  ];

  List<double> get pileX => [
    for (final f in layout.take(pileCount ?? 0)) f.$1 * lengthMm,
  ];
  List<double> get pileY => [
    for (final f in layout.take(pileCount ?? 0)) f.$2 * widthMm,
  ];

  /// The cap's own minimum thickness: cl. 6-7-1 item 5, p. 6-69, puts it at
  /// 400 mm or the smaller column dimension, whichever is larger. It is not
  /// 250 mm: a check against 250 passes a cap the code refuses, and the
  /// default cap here is thinner than the code's floor.
  double get minThicknessMm =>
      math.max(kPileCapMinThicknessMm, math.min(columnXMm, columnYMm));
}

/// One row of his diameter-selection table, C277 to C280: every diameter in
/// the library, with what the crack check and the flexure check each ask of it.
class PileCapBarOption {
  const PileCapBarOption({
    required this.diaMm,
    required this.depthMm,
    required this.aCefMm2,
    required this.asCrackMm2,
    required this.asGovernMm2,
    required this.bars,
    required this.spacingMm,
    required this.asProvidedMm2,
    required this.wkMm,
    required this.ldMm,
    required this.clearSpacingOk,
    required this.anchorageOk,
  });

  final double diaMm, depthMm, aCefMm2, asCrackMm2, asGovernMm2;
  final int bars;
  final double spacingMm, asProvidedMm2, wkMm, ldMm;
  final bool clearSpacingOk, anchorageOk;

  bool get crackOk => wkMm <= 0.2;

  /// The bar library, in the order it is tried.
  static const diameters = [16.0, 20.0, 25.0, 32.0];
}

class PileCapDesign {
  /// Private on purpose: this object computes eighteen fields from the two
  /// grades in its constructor, so a cap without them cannot be a design. Every
  /// caller goes through [tryFrom], which refuses - a rule kept in the
  /// constructor cannot be broken by the seventh call site.
  PileCapDesign._(this.i) {
    // The effective depth, measured to the centre of the bottom steel: one
    // number for the punching, the shear and the flexure.
    //
    // It used to be taken to the bar's outer face here and to its centre at
    // `flexureDepth` below, so the cap was checked in punching at 1405 where
    // its steel was designed at 1415 on a 1500 mm cap with a phi20. Both are
    // the same d, so this is where it is computed and `flexureDepth` reads it.
    d = i.thicknessMm - i.coverMm - i.bottomBarMm / 2;
    pileX = [
      for (final f in i.layout.take(i.pileCount!)) f.$1 * i.lengthMm,
    ];
    pileY = [
      for (final f in i.layout.take(i.pileCount!)) f.$2 * i.widthMm,
    ];
    centroidX = pileX.reduce((a, b) => a + b) / pileX.length;
    centroidY = pileY.reduce((a, b) => a + b) / pileY.length;
    sumDx2 = pileX.fold<double>(
      0,
      (s, x) => s + (x - centroidX) * (x - centroidX),
    );
    sumDy2 = pileY.fold<double>(
      0,
      (s, y) => s + (y - centroidY) * (y - centroidY),
    );
    // A column off the group's centre carries its axial load at an arm, and
    // that arm is a moment about the centroid whatever the input says: a cap
    // whose column sits 1100 mm off centre and whose entered moments are zero
    // is not a cap with equal pile reactions, it is a cap with a moment nobody
    // wrote down. The eccentric moment is summed with the entered one - the
    // total about the centroid is both, never the larger of them - and its sign
    // is the sign of the offset itself.
    ex = colX - centroidX;
    ey = colY - centroidY;
    mxTotalKnm = i.mxKnm + i.puKn * ey / 1000;
    myTotalKnm = i.myKnm + i.puKn * ex / 1000;
    // A group whose piles all stand on one line has no second moment about
    // the other axis, and the formula above divides by it. That division is
    // how every cap in a two-pile group came out as a list of NaNs, which
    // turned every check into a fail and grew the section to its ceiling. With
    // no lever there is no term to add: the moment is not distributed to the
    // piles on that axis, and [momentsNotDistributed] says so by name.
    momentNotDistributedX = sumDy2.abs() < 1e-9;
    momentNotDistributedY = sumDx2.abs() < 1e-9;
    pileQ = [
      for (var k = 0; k < pileX.length; k++)
        i.puKn / i.pileCount! +
            (momentNotDistributedX
                ? 0.0
                : mxTotalKnm * 1000 * (pileY[k] - centroidY) / sumDy2) +
            (momentNotDistributedY
                ? 0.0
                : myTotalKnm * 1000 * (pileX[k] - centroidX) / sumDx2),
    ];
    pileLoadMaxKn = pileQ.reduce(math.max);
    pileLoadMinKn = pileQ.reduce(math.min);
    sumQ = pileQ.reduce((a, b) => a + b);

    // The same distribution at the service load, built only from numbers the
    // engineer entered. A zero ultimate moment is a zero service moment at
    // every load level, so it needs no second input; a non-zero one does, and
    // when it is missing the service pile load is unknown rather than derived.
    final smx = i.msXKnm ?? (i.mxKnm == 0 ? 0.0 : null);
    final smy = i.msYKnm ?? (i.myKnm == 0 ? 0.0 : null);
    pileQService = (i.psKn == null || smx == null || smy == null)
        ? null
        : [
            for (var k = 0; k < pileX.length; k++)
              i.psKn! / i.pileCount! +
                  (momentNotDistributedX
                      ? 0.0
                      : smx * 1000 * (pileY[k] - centroidY) / sumDy2) +
                  (momentNotDistributedY
                      ? 0.0
                      : smy * 1000 * (pileX[k] - centroidX) / sumDx2),
          ];
    pileLoadMaxServiceKn = pileQService?.reduce(math.max);
    pileLoadMinServiceKn = pileQService?.reduce(math.min);
    // The allowable capacity is a service value, so the ratio against it is
    // the service ratio. Null, not a converted ultimate: a converted service
    // load is a guessed service load.
    pileRatio = (pileLoadMaxServiceKn == null ||
            i.pileCapacityKn == null ||
            i.pileCapacityKn! <= 0)
        ? null
        : pileLoadMaxServiceKn! / i.pileCapacityKn!;

    // Punching at the column: his C77 to C89.
    criticalPerimeter = 2 * (i.columnXMm + i.columnYMm) + 4 * d;
    pileShare = [
      for (var k = 0; k < pileX.length; k++)
        _pileShareInPerimeter(pileX[k], pileY[k]),
    ];
    pilesDeducted = pileShare.reduce((a, b) => a + b);
    // The deduction is the fraction of each pile's own reaction.
    qUpColumn =
        i.puKn -
        List.generate(
          pileX.length,
          (k) => pileShare[k] * pileQ[k],
        ).fold<double>(0, (s, v) => s + v);
    qUpColumnStress = qUpColumn * 1000 / (criticalPerimeter * d);
    lambdaS = math.min(1, math.pow(1000 / d, 0.25).toDouble());
    final a = math.min(i.columnXMm, i.columnYMm);
    final b = math.max(i.columnXMm, i.columnYMm);
    // 4-46-a with alpha by column position, 4-46-b as printed, and the 1.70
    // ceiling of 4-46-c. 4-2-2-3 prints no sentence saying which of the two
    // equations governs, so both are computed and the smaller is taken; that
    // choice is the app's, not the code's.
    final alpha = switch (i.columnType) {
      1 => 4.0,
      2 => 3.0,
      _ => 2.0,
    };
    qCupA =
        0.8 *
        lambdaS *
        (alpha * d / criticalPerimeter + 0.2) *
        math.sqrt(i.fcu! / i.gammaC);
    qCupB = 0.316 * lambdaS * (0.5 + a / b) * math.sqrt(i.fcu! / i.gammaC);
    qCupCap = 1.70;
    qCup = math.min(qCupA, math.min(qCupB, qCupCap));
    punchingRatio = qCup == 0 ? 0 : qUpColumnStress / qCup;

    // Punching at the pile: his C94 to C102.
    pilePerimeter = math.pi * (i.pileDiameterMm + d);
    qUpPileStress = pileLoadMaxKn * 1000 / (pilePerimeter * d);
    qCupPileA =
        0.8 *
        lambdaS *
        (4 * d / pilePerimeter + 0.2) *
        math.sqrt(i.fcu! / i.gammaC);
    qCupPileB = 0.316 * lambdaS * (0.5 + 1) * math.sqrt(i.fcu! / i.gammaC);
    // The ceiling of 4-46-c is 1.70 N/mm2 and nothing else. It was written as
    // min(0.316 lambda_s sqrt(fcu/gamma_c), 1.7), which is 4-46-b at a/b = 0.5
    // and sits below both printed equations, so the resistance was under-stated
    // by 31 per cent at fcu 30. The pile's loaded area keeps the sheet's alpha
    // of 4: the clause's alpha is the column's position, and a pile is not one.
    qCupPileCap = 1.70;
    qCupPile = math.min(qCupPileA, math.min(qCupPileB, qCupPileCap));
    pilePunchingRatio = qCupPile == 0 ? 0 : qUpPileStress / qCupPile;

    // One-way shear: his C106 to C125.
    shearSectionRight = colX + i.columnXMm / 2 + d;
    shearSectionLeft = colX - i.columnXMm / 2 - d;
    shearSectionTop = colY + i.columnYMm / 2 + d;
    shearSectionBottom = colY - i.columnYMm / 2 - d;
    qRight = _shearAt(pileX, shearSectionRight, 1);
    qLeft = _shearAt(pileX, shearSectionLeft, -1);
    qTop = _shearAt(pileY, shearSectionTop, 1);
    qBottom = _shearAt(pileY, shearSectionBottom, -1);
    shearX = math.max(qRight, qLeft);
    shearY = math.max(qTop, qBottom);
    shearStressX = shearX * 1000 / (i.widthMm * d);
    shearStressY = shearY * 1000 / (i.lengthMm * d);
    qCu = 0.16 * math.sqrt(i.fcu! / i.gammaC);
    qUMax = 0.70 * math.sqrt(i.fcu! / i.gammaC);
    shearRatioX = qCu == 0 ? 0 : shearStressX / qCu;
    shearRatioY = qCu == 0 ? 0 : shearStressY / qCu;

    // Flexure: his C129 to C145.
    faceRight = colX + i.columnXMm / 2;
    faceLeft = colX - i.columnXMm / 2;
    faceTop = colY + i.columnYMm / 2;
    faceBottom = colY - i.columnYMm / 2;
    momentRight = _momentAt(pileX, pileQ, faceRight, 1);
    momentLeft = _momentAt(pileX, pileQ, faceLeft, -1);
    momentTop = _momentAt(pileY, pileQ, faceTop, 1);
    momentBottom = _momentAt(pileY, pileQ, faceBottom, -1);
    momentX = math.max(momentRight, momentLeft);
    momentY = math.max(momentTop, momentBottom);
    // The one depth the section has, read from the member that computed it.
    flexureDepth = d;
    k = 0.67 * i.fcu! / i.gammaC;
    asX = _asRequired(momentX, i.widthMm, flexureDepth);
    asY = _asRequired(momentY, i.lengthMm, flexureDepth);
    rMax = _rMax(i.fy!);
    muMaxX =
        rMax *
        i.fcu! *
        i.widthMm *
        flexureDepth *
        flexureDepth /
        i.gammaC /
        1e6;
    muMaxY =
        rMax *
        i.fcu! *
        i.lengthMm *
        flexureDepth *
        flexureDepth /
        i.gammaC /
        1e6;

    // Minimum steel, cl 6-7-1 item 2 on printed p.6-69: 0.25 percent for mild
    // steel, and for deformed steel 0.15 at fcu 30 rising on the clause's own
    // straight line to 0.18 at 40, and never less than five 12 mm bars per
    // metre. The figures and the line live in foundation_steel.dart, named,
    // because they were four literals here and a literal is not a clause.
    rhoMin = foundationSteelRatio(fcu: i.fcu!, deformed: !(i.fy! <= 350));
    asMinPerM = rhoMin * 1000 * i.thicknessMm;
    stripMinPerM = kFoundationStripMinBarsPerMetre *
        3.14159265358979 *
        kFoundationStripMinBarMm *
        kFoundationStripMinBarMm /
        4;
    asMinPerMetre = math.max(asMinPerM, stripMinPerM);

    // Crack requirement, his C265 and C267, and the diameter the cap adopts.
    asCrackX = _asForCrack(momentX);
    asCrackY = _asForCrack(momentY);
    // The minimum steel is a floor on what the mat gets, not only a row that
    // can fail: a cap with a moment near zero was given no bars at all, and
    // then failed CLEAR SPACING, MINIMUM TENSILE STEEL and the crack width for
    // the bars it never had. The floor is per metre of the strip it runs in.
    final double asMinStripX = asMinPerMetre * i.widthMm / 1000;
    final double asMinStripY = asMinPerMetre * i.lengthMm / 1000;
    // Which of the two asks for more per metre of the strip the bars run in:
    // the clause minimum, or the moment. The row prints it.
    final double flexurePerMetreX = math.max(asX, asCrackX) / i.widthMm * 1000;
    minimumGovernsBars = asMinPerMetre >= flexurePerMetreX;
    flexureAsPerMetre = flexurePerMetreX;
    asRequiredX = math.max(asX, math.max(asCrackX, asMinStripX));
    asRequiredY = math.max(asY, math.max(asCrackY, asMinStripY));
    // A cap whose moment is past its capacity has no area to divide: the
    // flexure row says so with an infinite demand, and asking a bar count of it
    // threw before the row could print. No bars is the honest count when there
    // is no section to put them in, and the row that matters is the one that
    // failed.
    barsX = asRequiredX.isFinite
        ? (asRequiredX / _barArea(i.bottomBarMm)).ceil()
        : 0;
    barsY = asRequiredY.isFinite
        ? (asRequiredY / _barArea(i.bottomBarMm)).ceil()
        : 0;
    // The pitch between bar centres, not between the bars' faces: the end bars
    // stand a cover and half a diameter in from the face, so the centres span
    // the side less two covers and one diameter. Measured to the cover instead,
    // the table's spacing was the sheet's plus a fraction of a millimetre and
    // the two printed different numbers for the same mat.
    spacingX = barsX <= 1
        ? 0
        : (i.widthMm - 2 * i.coverMm - i.bottomBarMm) / (barsX - 1);
    spacingY = barsY <= 1
        ? 0
        : (i.lengthMm - 2 * i.coverMm - i.bottomBarMm) / (barsY - 1);
    asProvidedX = barsX * _barArea(i.bottomBarMm);
    asProvidedY = barsY * _barArea(i.bottomBarMm);
    // cl 7-3-3-1 item ب: the clear distance comes from the bar's diameter and
    // the aggregate's size, not from a 25 mm floor. That 25 was a number nobody
    // printed: the clause's own floor is 1.5 D, and at a φ12 bar over 10 mm
    // aggregate it is 15 mm - a cap refused at 25 was refused for a rule that
    // does not exist.
    clearFloorMm = spacingRequirement(
      barDiaMm: i.bottomBarMm,
      nominalMaxAggMm: i.maxAggregateMm!,
    ).requiredMm;
    bottomMatClearOkX = barsX <= 1 || spacingX - i.bottomBarMm >= clearFloorMm;
    bottomMatClearOkY = barsY <= 1 || spacingY - i.bottomBarMm >= clearFloorMm;

    // Cracking, his C180 to C189.
    asPerMetre = asProvidedX / (i.widthMm / 1000);
    aCef =
        1000 *
        math.min(
          2.5 * (i.coverMm + i.bottomBarMm / 2),
          (i.thicknessMm - i.coverMm) / 3,
        );
    rhoR = asPerMetre / aCef;
    sRm = 50 + 0.25 * 0.8 * 0.5 * i.bottomBarMm / rhoR;
    momentService = momentX / 1.4;
    fs = momentService * 1e6 / (asProvidedX * 0.9 * flexureDepth);
    epsSm = fs / 200000;
    wk = 1.7 * sRm * epsSm;
    crackRatio = wk / i.exposureWmaxMm;

    // Strut and tie, his C150 to C156: geometry and statics only.
    strutArmX = math.max(
      pileX.reduce(math.max) - colX - i.columnXMm / 2,
      colX - i.columnXMm / 2 - pileX.reduce(math.min),
    );
    strutArmY = math.max(
      pileY.reduce(math.max) - colY - i.columnYMm / 2,
      colY - i.columnYMm / 2 - pileY.reduce(math.min),
    );
    strutArm = math.max(strutArmX, strutArmY);
    tanTheta = flexureDepth / strutArm;
    thetaDeg = math.atan(tanTheta) * 180 / math.pi;
    tensionKn = pileLoadMaxKn / tanTheta;
    compressionKn = pileLoadMaxKn / math.sin(thetaDeg * math.pi / 180);

    // cl 6-11-3-4 on printed p.6-107 (Eq [6-69], [6-71]) and cl 6-11-4-2 on
    // p.6-110 (Eq [6-73]): the strut's capacity is f_cd A_c at beta_s 0.60 for
    // a bottle-shaped strut at an angle to the cracks, and each node's is
    // A_cn f_cd at beta_n 0.8 for C-C-T. The demands are statics: the inclined
    // force, the column's own factored load, and the most loaded pile.
    strutBetaS = StrutShape.bottleInclinedToCracks.betaS;
    nodeBetaN = NodeType.cct.betaN;
    strutAreaMm2 = i.pileDiameterMm * i.widthMm;
    nodeColumnAreaMm2 = i.columnXMm * i.columnYMm;
    nodePileAreaMm2 =
        3.14159265358979 * i.pileDiameterMm * i.pileDiameterMm / 4;
    strutCapacityKn =
        strutCapacity(
          fcuNPerMm2: i.fcu!,
          shape: StrutShape.bottleInclinedToCracks,
          acMm2: strutAreaMm2,
          fcdAtNode: nodeConcreteStress(
            fcuNPerMm2: i.fcu!,
            nodeType: NodeType.cct,
          ),
        ) /
        1000;
    nodeColumnCapacityKn =
        nodeCapacity(
          fcuNPerMm2: i.fcu!,
          nodeType: NodeType.cct,
          acnMm2: nodeColumnAreaMm2,
        ) /
        1000;
    nodePileCapacityKn =
        nodeCapacity(
          fcuNPerMm2: i.fcu!,
          nodeType: NodeType.cct,
          acnMm2: nodePileAreaMm2,
        ) /
        1000;
    strutDemandKn = compressionKn;
    nodeColumnDemandKn = i.puKn;
    nodePileDemandKn = pileLoadMaxKn;

    // Bearing, his C161 to C165.
    bearingArea = i.columnXMm * i.columnYMm;
    bearingFactor = math.min(
      math.sqrt(i.widthMm * i.lengthMm / bearingArea),
      2,
    );
    bearingCapacityKn =
        0.67 * bearingArea * i.fcu! / i.gammaC * bearingFactor / 1000;
    bearingRatio = i.puKn / bearingCapacityKn;

    // Anchorage, his C170 to C175.
    fBu = 0.30 * math.sqrt(i.fcu! / i.gammaC);
    ld = 1.0 * 0.75 * 1.0 * (i.fy! / i.gammaS) / (4 * fBu) * i.bottomBarMm;
    ldMin = 40 * i.bottomBarMm;
    ldAdopted = math.max(ld, ldMin);
    availableAnchorage = colX - i.columnXMm / 2 - i.coverMm;
    anchorageRatio = ldAdopted / availableAnchorage;

    // Quantities, his C287 to C291.
    steelBottomKg =
        barsX *
        2 *
        (i.widthMm - 2 * i.coverMm) /
        1000 *
        (_barArea(i.bottomBarMm) / 1e6 * 7850);
    // cl. 6-7-2-2-6: 0.10% of the gross section, each way, for shrinkage and
    // temperature steel. The area is the clause's; the diameter is chosen from
    // it at the largest spacing that still provides it, so no bar size is
    // assumed.
    asTopPerMetre = kFoundationShrinkageSteel * 1000 * i.thicknessMm;
    topBarMmChosen = i.topBarMm ?? _chooseTopBar(asTopPerMetre);
    topSpacingMm = _topSpacing(asTopPerMetre, topBarMmChosen, i.widthMm);
    // The count is still the sheet's own 39 bars each way, and it is not
    // derived from the area: it is more than the shrinkage requirement asks
    // (φ16 at 250 already provides 804 mm2/m against the 800 an 800 mm cap
    // needs), so it may be his tension steel. Left as his number and named as
    // his, not replaced by a count this engine cannot justify.
    barsTopEachWay = 39;
    // The count the chosen bar and spacing would give, so the sheet can print
    // both when they disagree: a schedule where the count is the sheet's and
    // the diameter beside it is the engine's is a number with no single source.
    barsTopFromSpacing =
        ((i.widthMm - 2 * i.coverMm) / topSpacingMm).floor() + 1;
    steelTopKg =
        barsTopEachWay *
        2 *
        (i.widthMm - 2 * i.coverMm) /
        1000 *
        (_barArea(topBarMmChosen) / 1e6 * 7850);
    concreteM3 = i.lengthMm * i.widthMm * i.thicknessMm / 1e9;
    formworkM2 = 4 * i.lengthMm * i.thicknessMm / 1e6;

    // Validation block, his C47 to C60.
    minEdgeDistance = math.min(
      math.min(pileX.reduce(math.min), pileY.reduce(math.min)),
      math.min(
        i.lengthMm - pileX.reduce(math.max),
        i.widthMm - pileY.reduce(math.max),
      ),
    );
    minSpacing = _minSpacing();
    exMm = i.puKn == 0 ? 0 : i.myKnm / i.puKn * 1000;
    eyMm = i.puKn == 0 ? 0 : i.mxKnm / i.puKn * 1000;
  }

  /// The cap's derived numbers, or null when the input is missing a grade.
  static PileCapDesign? tryFrom(PileCapInput input) {
    if (input.missing.isNotEmpty) return null;
    // The area decides how much steel, the steel decides how close the bars
    // stand, and cl 7-3-3-1 decides whether that distance can be built. When it
    // cannot, the answer is a larger bar, not more bars: more bars on the same
    // width stand closer, which is the one direction that makes it worse.
    for (final dia in PileCapBarOption.diameters) {
      if (dia < input.bottomBarMm) continue;
      final d = PileCapDesign._(input.copyWith(bottomBarMm: dia));
      if (d.bottomMatClearOk) return d;
    }
    return PileCapDesign._(input);
  }

  final PileCapInput i;

  late final double d;
  late final List<double> pileX, pileY, pileQ;
  late final double centroidX, centroidY, sumDx2, sumDy2;

  /// True when the piles all stand on one line, so the formula has no lever on
  /// that axis: the moment there is the cap's own flexure, not a pile reaction.
  late final bool momentNotDistributedX, momentNotDistributedY;

  /// Where the column stands, mm: the point the load is applied at. A cap
  /// whose input names no centre is a cap with its column on the group's own
  /// centre, which is the ordinary case and the one the default builds.
  double get colX => i.columnCentreXMm ?? centroidX;
  double get colY => i.columnCentreYMm ?? centroidY;

  /// How far the column stands off the pile group's centre, mm: the arm its
  /// axial load is carried at.
  late final double ex, ey;

  /// The moments about the centroid the piles are actually distributed by: the
  /// entered moment plus the eccentric one.
  late final double mxTotalKnm, myTotalKnm;
  late final double pileLoadMaxKn, pileLoadMinKn, sumQ;

  /// The pile loads at the service load, null when the service load or the
  /// service moments were not entered.
  late final List<double>? pileQService;
  late final double? pileLoadMaxServiceKn, pileLoadMinServiceKn;

  /// The governing pile against the allowable capacity. Null when there is no
  /// service pile load to compare, which is a stated gap and not a zero.
  late final double? pileRatio;

  late final double criticalPerimeter, pilesDeducted, qUpColumn;
  late final double qUpColumnStress, lambdaS;
  late final double qCupA, qCupB, qCupCap, qCup, punchingRatio;
  late final List<double> pileShare;

  late final double pilePerimeter, qUpPileStress;
  late final double qCupPileA,
      qCupPileB,
      qCupPileCap,
      qCupPile,
      pilePunchingRatio;

  late final double shearSectionRight,
      shearSectionLeft,
      shearSectionTop,
      shearSectionBottom;
  late final double qRight, qLeft, qTop, qBottom, shearX, shearY;
  late final double shearStressX,
      shearStressY,
      qCu,
      qUMax,
      shearRatioX,
      shearRatioY;

  late final double faceRight, faceLeft, faceTop, faceBottom;
  late final double momentRight,
      momentLeft,
      momentTop,
      momentBottom,
      momentX,
      momentY;
  late final double flexureDepth, k, asX, asY, rMax, muMaxX, muMaxY;
  late final double rhoMin, asMinPerM, stripMinPerM, asMinPerMetre;

  /// True when the clause's minimum, not the moment, is what the bottom bars
  /// are sized from - the two numbers the row compares, per metre.
  late final bool minimumGovernsBars;
  late final double flexureAsPerMetre;
  late final double asCrackX, asCrackY, asRequiredX, asRequiredY;
  late final int barsX, barsY;
  late final double spacingX, spacingY, asProvidedX, asProvidedY;

  /// Whether the bottom mat's spacing leaves the clear distance cl 7-3-3-1
  /// asks for. A count taken from the area alone can land on a spacing no one
  /// can place a bar at; [tryFrom] widens the bar until this holds.
  late final bool bottomMatClearOkX, bottomMatClearOkY;

  /// The clear distance cl 7-3-3-1 item ب asks for, in mm: the greater of the
  /// bar's diameter and 1.5 times the largest aggregate. It is on the result so
  /// the number the clause sets can be read and tested; a rule computed inside
  /// a method and never printed is a rule nobody can check.
  late final double clearFloorMm;
  bool get bottomMatClearOk => bottomMatClearOkX && bottomMatClearOkY;

  late final double asPerMetre,
      aCef,
      rhoR,
      sRm,
      momentService,
      fs,
      epsSm,
      wk,
      crackRatio;

  late final double strutArmX, strutArmY, strutArm, tanTheta, thetaDeg;
  late final double tensionKn, compressionKn;

  // The strut and the two nodes, from the strut-and-tie engine the deck
  // already had. The model is the app's and the row says so: one strut from the
  // column face to the pile face, bottle-shaped at an angle to the cracks; the
  // column node C-C-T over the column's own area, the pile node C-C-T over the
  // pile's area.
  late final double strutBetaS, nodeBetaN, strutAreaMm2;
  late final double nodeColumnAreaMm2, nodePileAreaMm2;
  late final double strutCapacityKn, nodeColumnCapacityKn, nodePileCapacityKn;
  late final double strutDemandKn, nodeColumnDemandKn, nodePileDemandKn;

  late final double bearingArea, bearingFactor, bearingCapacityKn, bearingRatio;
  late final double fBu,
      ld,
      ldMin,
      ldAdopted,
      availableAnchorage,
      anchorageRatio;
  late final double steelBottomKg, steelTopKg, concreteM3, formworkM2;

  /// The top mat: the area the clause asks for, the bar chosen to provide it,
  /// and the spacing it lands on.
  late final double asTopPerMetre, topBarMmChosen, topSpacingMm;
  late final int barsTopEachWay;
  late final int barsTopFromSpacing;
  late final double minEdgeDistance, minSpacing, exMm, eyMm;

  /// True when no pile is in uplift, false when one is, null when the service
  /// pile load is unknown. It was defined and never read: the engine knew the
  /// answer and nobody asked it, so a cap with a pile in uplift passed.
  bool? get noTension =>
      pileLoadMinServiceKn == null ? null : pileLoadMinServiceKn! >= 0;

  /// The smallest diameter in the bar library whose 250 mm spacing provides
  /// [requiredMm2], or the largest if none does. The same library the bottom mat
  /// is chosen from, so both mats draw from one list.
  double _chooseTopBar(double requiredMm2) {
    // The smallest diameter that can still provide the area at the tightest
    // spacing a top mat is built at, 100 mm. Testing at 250 mm instead chose a
    // 25 mm bar on a 1400 mm cap, where φ16 at 125 mm provides the same area:
    // the test has to be whether the bar CAN provide it, and the spacing is
    // then set by [_topSpacing].
    for (final d in PileCapBarOption.diameters) {
      if (1000 / 100 * _barArea(d) >= requiredMm2) return d;
    }
    return PileCapBarOption.diameters.last;
  }

  /// The spacing that provides [requiredMm2] with [dia] across [widthMm].
  ///
  /// No grid. The workbook derives the cap's spacing from the bar COUNT -
  /// PileCap!C142 is ROUNDUP(MAX(As, min)/(pi/4 phi^2)) and C144 is
  /// (width - 2 cover)/(count - 1) - so the spacing is a consequence of the
  /// count, not a number rounded to a grid. Rounding it to 25 mm printed a
  /// spacing the sheet never shows. The 100 and 250 mm bounds are the engine's
  /// own buildable limits and stay as limits, not as a grid.
  double _topSpacing(double requiredMm2, double dia, double widthMm) {
    if (requiredMm2 <= 0 || widthMm <= 0) return 250;
    final areaBar = _barArea(dia);
    final count = (requiredMm2 * widthMm / 1000 / areaBar).ceil();
    if (count < 2) return 250;
    final s = (widthMm - 2 * i.coverMm) / (count - 1);
    return s.clamp(100.0, 250.0);
  }

  /// Null when there is no service pile load to compare, which is a gap and
  /// not a pass: false would have said the cap failed a check it never ran.
  bool? get pilesWithinCapacity => pileLoadMaxServiceKn == null ||
          i.pileCapacityKn == null
      ? null
      : pileLoadMaxServiceKn! <= i.pileCapacityKn!;
  bool get insideKern =>
      exMm.abs() <= i.lengthMm / 6 && eyMm.abs() <= i.widthMm / 6;
  bool get spacingOk => minSpacing >= i.pileDiameterMm * 3;
  double get minThicknessMm => i.minThicknessMm;

  bool get thicknessOk => i.thicknessMm >= minThicknessMm;
  bool get edgeOk => minEdgeDistance >= i.pileDiameterMm / 2 + 100;
  bool get flexureOk => momentX <= muMaxX && momentY <= muMaxY;
  bool get punchingOk => punchingRatio <= 1 && pilePunchingRatio <= 1;
  bool get bearingOk => bearingRatio <= 1;
  bool get anchorageOk => anchorageRatio <= 1;
  bool get crackOk => crackRatio <= 1;
  bool get clearSpacingOk =>
      spacingX - i.bottomBarMm >=
      math.max(i.bottomBarMm, 1.5 * i.maxAggregateMm!);

  /// His C277 to C280, recomputed here so the page can print the path to the
  /// adopted diameter and not only its result.
  List<PileCapBarOption> barOptions() => [
    for (final dia in PileCapBarOption.diameters) _barOption(dia),
  ];

  PileCapBarOption _barOption(double dia) {
    final depth = i.thicknessMm - i.coverMm - dia / 2;
    final acef =
        1000.0 *
        math.min<double>(
          2.5 * (i.coverMm + dia / 2),
          (i.thicknessMm - i.coverMm) / 3,
        );
    final a = 1.7 * momentService * 1e6 / (200000 * 0.9 * depth);
    final disc =
        2500 * a * a +
        4 * i.exposureWmaxMm * a * (0.1 * dia * acef * i.lengthMm / 1000);
    final asCrack = (50 * a + math.sqrt(disc)) / (2 * i.exposureWmaxMm);
    final asGovern = math.max(asX, asCrack);
    final bars = (asGovern / _barArea(dia)).ceil();
    final spacing = bars <= 1 ? 0.0 : (i.lengthMm - 2 * i.coverMm) / (bars - 1);
    final provided = bars * _barArea(dia);
    final wk =
        1.7 *
        (50 +
            0.25 * 0.8 * 0.5 * dia / ((provided / i.lengthMm * 1000) / acef)) *
        ((momentService * 1e6) / (provided * 0.9 * depth)) /
        200000;
    final ld = 1.0 * 0.75 * 1.0 * (i.fy! / i.gammaS) / (4 * fBu) * dia;
    final ldAdopted = math.max(ld, 40 * dia);
    return PileCapBarOption(
      diaMm: dia,
      depthMm: depth,
      aCefMm2: acef,
      asCrackMm2: asCrack,
      asGovernMm2: asGovern,
      bars: bars,
      spacingMm: spacing,
      asProvidedMm2: provided,
      wkMm: wk,
      ldMm: ld,
      clearSpacingOk:
          spacing - dia >=
          math.max(25.0, math.max(dia, 1.5 * i.maxAggregateMm!)),
      anchorageOk: ldAdopted <= availableAnchorage,
    );
  }

  double _pileShareInPerimeter(double x, double y) {
    final dx = (x - colX).abs() - i.columnXMm / 2;
    final dy = (y - colY).abs() - i.columnYMm / 2;
    final dist = (dx > 0 && dy > 0)
        ? math.sqrt(dx * dx + dy * dy)
        : math.max(dx, dy);
    final raw = (i.pileDiameterMm / 2 - (dist - d / 2)) / i.pileDiameterMm;
    return raw.clamp(0.0, 1.0);
  }

  /// [side] is +1 for piles beyond the section in +x (or +y), -1 for -x.
  /// The pile load a section carries, from the piles that push.
  ///
  /// A pile in uplift is not a pile pulling the cap down: it is a pile that has
  /// stopped working, and the cap is not resisting a smaller shear because of
  /// it. Netting a negative reaction against the positive ones understates the
  /// shear by as much as the eccentric moment is large - a column 1100 mm off
  /// the group's centre took the demand to a tenth of the centred case - and
  /// the understatement is in the unsafe direction: the cap is designed on a
  /// load that no single combination carries.
  ///
  /// So the sum takes the compressive reaction and nothing below it. The
  /// governing shear is the largest one over the combinations, not the one
  /// combination that happens to put a pile in tension.
  double _shearAt(List<double> coords, double section, int side) {
    var q = 0.0;
    for (var k = 0; k < coords.length; k++) {
      final f = (side * (coords[k] - section) / i.pileDiameterMm + 0.5).clamp(
        0.0,
        1.0,
      );
      q += f * math.max(0.0, pileQ[k]);
    }
    return q;
  }

  /// Moment at a column face from the piles on the side that face looks to.
  double _momentAt(List<double> coords, List<double> q, double face, int side) {
    var m = 0.0;
    for (var k = 0; k < coords.length; k++) {
      m += math.max(0, side * q[k] * (coords[k] - face)) / 1000;
    }
    return m;
  }

  double _asRequired(double momentKnm, double breadth, double depth) {
    final ratio = 2 * momentKnm * 1e6 / (k * breadth * depth * depth);
    if (ratio >= 1) return double.nan;
    return (k * breadth * depth / (i.fy! / i.gammaS)) *
        (1 - math.sqrt(1 - ratio));
  }

  double _asForCrack(double momentKnm) {
    final ms = momentKnm / 1.4;
    final a = 1.7 * ms * 1e6 / (200000 * 0.9 * flexureDepth);
    final wmax = i.exposureWmaxMm;
    final acef =
        1000 *
        math.min(
          2.5 * (i.coverMm + i.bottomBarMm / 2),
          (i.thicknessMm - i.coverMm) / 3,
        );
    final disc =
        2500 * a * a +
        4 * wmax * a * (0.1 * i.bottomBarMm * acef * i.widthMm / 1000);
    return (50 * a + math.sqrt(disc)) / (2 * wmax);
  }

  double _minSpacing() {
    var best = double.infinity;
    for (var a = 0; a < pileX.length; a++) {
      for (var b = a + 1; b < pileX.length; b++) {
        final dist = math.sqrt(
          math.pow(pileX[a] - pileX[b], 2) + math.pow(pileY[a] - pileY[b], 2),
        );
        best = math.min(best, dist.toDouble());
      }
    }
    return best;
  }

  static double _barArea(double diaMm) => math.pi * diaMm * diaMm / 4;

  static double _rMax(double fy) {
    const points = [
      (240.0, 0.214),
      (350.0, 0.196),
      (400.0, 0.189),
      (420.0, 0.186),
      (500.0, 0.176),
      (600.0, 0.165),
      (700.0, 0.155),
    ];
    var value = points.first.$2;
    for (final p in points) {
      if (fy >= p.$1) value = p.$2;
    }
    return value;
  }
}

/// The checks a thicker cap can answer, by name.
///
/// The thickness loop turns on these and only these. CLEAR SPACING, the
/// minimum steel, the anchorage, the pile capacity and the bearing are not
/// questions of depth: growing the cap to 1.45 m to chase them is a section
/// nobody designed, and it stops the loop from ever closing.
List<String> thicknessDrivenCapChecks() => <String>[
  tr('PUNCHING AT COLUMN'),
  tr('PUNCHING AT PILE'),
  tr('ONE-WAY SHEAR X'),
  tr('ONE-WAY SHEAR Y'),
  tr('FLEXURE X'),
  tr('FLEXURE Y'),
];

/// The word a check earns, in four classes.
enum CapVerdict {
  withinLimit,
  overLimit,
  notComputed,
  notApplicable,

  /// Computed, and the answer is a question for the detail rather than a
  /// verdict on the section: a bar that has to be bent is not a failed cap.
  review,

  /// The code does not cover the case. Not a pass, not a failure and not a gap
  /// in the app: a printed edition that says nothing about the load path the
  /// row would have to follow, so the engineer decides and the app says so.
  notCovered,
}

/// One row of the screen's check list: a demand against a capacity, the unit
/// they share, and the word it earns.
class CapCheck {
  const CapCheck({
    required this.name,
    required this.verdict,
    this.demand,
    this.capacity,
    this.unit = '-',
    this.note,
    this.id = '',
    this.source,
  });

  /// A row that states where its number comes from.
  ///
  /// The strut and the two node rows reached the screen with a name and no
  /// citation; this is the constructor they take, and it is the shape every
  /// row of this engine is moving to. [id] is the row's identity on the checks
  /// list and [source] is its clause with its page, or the app's own decision
  /// stated as one.
  const CapCheck.cited({
    required this.id,
    required this.source,
    required this.name,
    required this.verdict,
    this.demand,
    this.capacity,
    this.unit = '-',
    this.note,
  });

  /// The row's identity on the checks list. Empty on a row that has not been
  /// given one yet; the strut and the node rows have.
  final String id;

  /// Where the number comes from, or null on a row that has not been cited
  /// yet. Never a free sentence: a clause with its page, or an app decision
  /// with its reason.
  final CheckSource? source;

  final String name;
  final CapVerdict verdict;
  final double? demand;
  final double? capacity;
  final String unit;
  final String? note;

  /// Demand over capacity, or null where the check has no capacity to divide.
  double? get ratio => (demand == null || capacity == null || capacity == 0)
      ? null
      : demand! / capacity!;
}

/// Everything the pile cap screen and the sheet read, computed once from
/// [PileCapDesign] so the screen, the sheet and the tests cannot disagree.
class PileCapResult {
  const PileCapResult({
    this.momentNotDistributedX = false,
    this.momentNotDistributedY = false,
    this.minimumGovernsBars = false,
    this.flexureAsPerMetre = 0,
    required this.clearFloorMm,
    required this.topSpacingMm,
    required this.centroidX,
    required this.centroidY,
    required this.sumX2,
    required this.sumY2,
    required this.pileLoads,
    required this.pileLoadMaxKn,
    required this.pileLoadMinKn,
    required this.pileLoadMaxServiceKn,
    required this.pileLoadMinServiceKn,
    required this.pileRatio,
    required this.sumQ,
    required this.dPunch,
    required this.boColumn,
    required this.pilesDeducted,
    required this.qUpColumn,
    required this.lambdaS,
    required this.qCupColumn,
    required this.qUpPile,
    required this.boPile,
    required this.qCupPile,
    required this.shearSectionX,
    required this.shearSectionY,
    required this.vX,
    required this.vY,
    required this.qUx,
    required this.qUy,
    required this.qCu,
    required this.mX,
    required this.mY,
    required this.dFlex,
    required this.asFlexure,
    required this.muMax,
    required this.asCrack,
    required this.asMin,
    required this.asTop,
    required this.barCount,
    required this.barSpacing,
    required this.asProvidedPerM,
    required this.clearSpacing,
    required this.sRm,
    required this.fs,
    required this.wk,
    required this.wMax,
    required this.wkFlexureOnly,
    required this.bearingCapacity,
    required this.ld,
    required this.ldAvailable,
    required this.strutArm,
    required this.strutTan,
    required this.strutTension,
    required this.minEdge,
    required this.minSpacing,
    required this.checks,
  });

  /// The top mat's spacing, mm. The cap's own bar count sets it -
  /// (width - 2 cover) / (bars - 1), as PileCap!C144 prints it - so it is not a
  /// number rounded to a grid.
  /// The clear distance the clause asks for, in mm.
  final double clearFloorMm;
  final double topSpacingMm;
  final double centroidX, centroidY, sumX2, sumY2;
  final List<double> pileLoads;
  final double pileLoadMaxKn, pileLoadMinKn, sumQ;

  /// The service pile loads and the ratio against the allowable capacity. All
  /// null when no service load was entered.
  final double? pileLoadMaxServiceKn, pileLoadMinServiceKn, pileRatio;

  /// True when no pile is in uplift at the service load, null when that load
  /// was not entered. The engine's own answer, now read by the uplift row.
  bool? get noTension =>
      pileLoadMinServiceKn == null ? null : pileLoadMinServiceKn! >= 0;
  final double dPunch, boColumn, pilesDeducted, qUpColumn, lambdaS, qCupColumn;
  final double qUpPile, boPile, qCupPile;
  final double shearSectionX, shearSectionY, vX, vY, qUx, qUy, qCu;
  final double mX, mY, dFlex, asFlexure, muMax, asCrack, asMin, asTop;
  final int barCount;
  final double barSpacing, asProvidedPerM, clearSpacing;
  final double sRm, fs, wk, wMax, wkFlexureOnly;
  final double bearingCapacity, ld, ldAvailable;

  /// What a bent bar has to make up: L_d less the straight length the section
  /// gives, and the bottom bar's total cut length with that tail at both ends.
  /// Arithmetic on the two numbers above - no clause gives the bend's allowance,
  /// so none is added here.
  double get anchorTailMm => math.max(0.0, ld - ldAvailable);
  double get barTotalLengthMm => ldAvailable + 2 * anchorTailMm;
  final double strutArm, strutTan, strutTension;
  final double minEdge, minSpacing;

  /// True when the clause minimum, not the moment, sized the bottom bars.
  final bool minimumGovernsBars;

  /// What the moment asked for per metre of the strip, beside the minimum the
  /// row compares it with.
  final double flexureAsPerMetre;

  /// The piles all stand on one line on that axis, so the moment there has no
  /// lever to the piles: the cap carries it, and the note says so.
  final bool momentNotDistributedX, momentNotDistributedY;

  final List<CapCheck> checks;

  int get overLimit =>
      checks.where((c) => c.verdict == CapVerdict.overLimit).length;
  int get notComputed =>
      checks.where((c) => c.verdict == CapVerdict.notComputed).length;

  /// Rows computed and left open for the detail or the engineer: not a pass,
  /// and not a failure of the section.
  int get reviewCount =>
      checks.where((c) => c.verdict == CapVerdict.review).length;

  /// How many of the over-limit rows a thicker cap could still answer. The
  /// thickness loop reads this, not [overLimit]: a bar spacing does not close
  /// because the section got deeper.
  int get overLimitDrivenByThickness {
    final Set<String> driven = thicknessDrivenCapChecks().toSet();
    return checks
        .where(
          (c) =>
              c.verdict == CapVerdict.overLimit && driven.contains(c.name),
        )
        .length;
  }

  /// FAIL when anything is over, REVIEW while anything is uncomputed, PASS
  /// only when every check on the list is computed and within.
  /// The rows whose case the printed edition does not cover.
  int get notCoveredCount => checks
      .where((CapCheck c) => c.verdict == CapVerdict.notCovered)
      .length;

  /// The card's headline: every state the checks are in, counted, not ranked.
  ///
  /// It used to return the first state that held, so a cap with one failing row
  /// and four not computed was headed «FAIL» and the four uncomputed rows read
  /// as part of the failure. A check that was never computed is not a check
  /// that failed: the first asks the engineer for a number, the second asks him
  /// to look at a design. A reader who is told «fail» goes looking for a fault
  /// in a cap whose only problem is a missing input.
  String get overall {
    final List<String> parts = <String>[];
    // Counts in a sentence are Arabic digits; a measurement stays Latin. A
    // reader counts «فشل ١ · ناقص مدخل ٢» in his own numerals and compares a
    // 5200 on the drawing with the sheet in the same ones.
    if (overLimit > 0) {
      parts.add(trf('FAIL {0}', <String>[_countDigits('$overLimit')]));
    }
    if (notComputed > 0) {
      parts.add(trf('MISSING AN INPUT {0}', <String>[_countDigits('$notComputed')]));
    }
    // The code's silence is not the app's gap and it is not a pass: it is the
    // one case where the engineer has to answer, so it is counted before the
    // cap can be called closed.
    if (notCoveredCount > 0) {
      parts.add(trf(
        'THE CODE DOES NOT COVER {0} CHECK(S) ON THIS CAP',
        <String>[_countDigits('$notCoveredCount')],
      ));
    }
    if (parts.isEmpty) {
      return tr('PASS: every check computed and within limit');
    }
    return parts.join(' \u00b7 ');
  }
}

/// A count in the engineer's own numerals: a number inside a sentence, not a
/// measurement he carries to the sheet.
String _countDigits(String s) {
  const String latin = '0123456789';
  const String arabic = '\u0660\u0661\u0662\u0663\u0664\u0665\u0666\u0667'
      '\u0668\u0669';
  final StringBuffer out = StringBuffer();
  for (final int r in s.runes) {
    final int i = latin.indexOf(String.fromCharCode(r));
    out.write(i < 0 ? String.fromCharCode(r) : arabic[i]);
  }
  return out.toString();
}

/// The cl 7-3-3-1 clear-spacing floor: the greater of the bar and 1.5 times
/// the largest aggregate. No code maximum applies to a cap bar; the crack
/// check holds the upper side.
bool clearSpacingOk(PileCapResult r, PileCapInput input) {
  final floor = math.max(
    25.0,
    math.max(input.bottomBarMm, 1.5 * input.maxAggregateMm!),
  );
  return r.clearSpacing >= floor;
}

/// The cap's design, or null when the project has not given the grades.
PileCapResult? designPileCap(PileCapInput input) {
  final d = PileCapDesign.tryFrom(input);
  if (d == null) return null;
  double barArea(double dia) => 3.14159265358979 * dia * dia / 4;

  // His C271: the crack width this cap would have had if it were sized on the
  // flexure alone, which is the reason the crack check governs the bar size.
  //
  // A cap whose moment is past its own capacity has no flexural area at all -
  // the row says so with an infinite demand - and asking a bar count of it used
  // to throw before any row could print. No bars is the honest count, and the
  // crack width of a section with no steel is not a number to compare: it is
  // infinite, and the row fails on it rather than the engine crashing.
  final bool hasFlexuralSection = d.asX.isFinite;
  final flexBars = hasFlexuralSection
      ? (d.asX / barArea(input.bottomBarMm)).ceil()
      : 0;
  final flexProvided = flexBars * barArea(input.bottomBarMm);
  final flexPerM = flexProvided > 0
      ? flexProvided / input.lengthMm * 1000
      : 0.0;
  final flexRhoTerm = flexPerM > 0
      ? 0.1 * input.bottomBarMm / (flexPerM / d.aCef)
      : 0.0;
  final wkFlexureOnly = flexProvided > 0
      ? 1.7 *
            (50 + flexRhoTerm) *
            ((d.momentService * 1e6) /
                (flexProvided * 0.9 * d.flexureDepth)) /
            200000
      : double.infinity;

  final asTop = kFoundationShrinkageSteel * 1000 * input.thicknessMm;

  CapCheck check(
    String id,
    String name,
    double demand,
    double capacity,
    String unit, {
    String? note,
  }) => CapCheck(
    id: id,
    name: name,
    verdict: demand <= capacity ? CapVerdict.withinLimit : CapVerdict.overLimit,
    demand: demand,
    capacity: capacity,
    unit: unit,
    note: note,
  );

  return PileCapResult(
    momentNotDistributedX: d.momentNotDistributedX,
    momentNotDistributedY: d.momentNotDistributedY,
    clearFloorMm: d.clearFloorMm,
    topSpacingMm: d.topSpacingMm,
    centroidX: d.centroidX,
    centroidY: d.centroidY,
    sumX2: d.sumDx2,
    sumY2: d.sumDy2,
    pileLoads: d.pileQ,
    pileLoadMaxKn: d.pileLoadMaxKn,
    pileLoadMinKn: d.pileLoadMinKn,
    pileLoadMaxServiceKn: d.pileLoadMaxServiceKn,
    pileLoadMinServiceKn: d.pileLoadMinServiceKn,
    pileRatio: d.pileRatio,
    sumQ: d.sumQ,
    dPunch: d.d,
    boColumn: d.criticalPerimeter,
    pilesDeducted: d.pilesDeducted,
    qUpColumn: d.qUpColumnStress,
    lambdaS: d.lambdaS,
    qCupColumn: d.qCup,
    qUpPile: d.qUpPileStress,
    boPile: d.pilePerimeter,
    qCupPile: d.qCupPile,
    shearSectionX: d.shearSectionRight,
    shearSectionY: d.shearSectionTop,
    vX: d.shearX,
    vY: d.shearY,
    qUx: d.shearStressX,
    qUy: d.shearStressY,
    qCu: d.qCu,
    mX: d.momentX,
    mY: d.momentY,
    dFlex: d.flexureDepth,
    asFlexure: d.asX,
    muMax: d.muMaxX,
    asCrack: d.asCrackX,
    asMin: d.asMinPerMetre,
    minimumGovernsBars: d.minimumGovernsBars,
    flexureAsPerMetre: d.flexureAsPerMetre,
    asTop: asTop,
    barCount: d.barsX,
    barSpacing: d.spacingX,
    asProvidedPerM: d.asPerMetre,
    clearSpacing: d.spacingX - input.bottomBarMm,
    sRm: d.sRm,
    fs: d.fs,
    wk: d.wk,
    wMax: input.exposureWmaxMm,
    wkFlexureOnly: wkFlexureOnly,
    bearingCapacity: d.bearingCapacityKn,
    ld: d.ldAdopted,
    ldAvailable: d.availableAnchorage,
    strutArm: d.strutArm,
    strutTan: d.tanTheta,
    strutTension: d.tensionKn,
    minEdge: d.minEdgeDistance,
    minSpacing: d.minSpacing,
    checks: [
      // The allowable capacity is a service value, so this row is the service
      // pile load against it. When the service load has not been entered the
      // row is not computed and says which input is missing: the ultimate load
      // is not a service load, and dividing it by a factor is a guess.
      if (d.pileLoadMaxServiceKn != null && input.pileCapacityKn != null)
        check(
          'cap.pileCapacity',
          tr('PILE CAPACITY'),
          d.pileLoadMaxServiceKn!,
          input.pileCapacityKn!,
          'kN',
          note: tr(
            'Q max at the service load against Q allowable. The allowable is a '
            'geotechnical input and the service load is an input, so nothing '
            'here is converted.',
          ),
        )
      else
        CapCheck(
          id: 'cap.pileCapacity',
          name: tr('PILE CAPACITY'),
          verdict: CapVerdict.notComputed,
          unit: 'kN',
          capacity: input.pileCapacityKn,
          demand: d.pileLoadMaxKn,
          note: trf(
            'No {0} ({1}): the allowable capacity is a service value and the '
            'ultimate load is not one. Q max is {2} kN at the ultimate load. '
            'Enter it on the cap screen; converting P_u is a guessed service '
            'load.',
            [
              kCapServiceLoadKN.label,
              kCapServiceLoadKN.unit,
              d.pileLoadMaxKn.toStringAsFixed(1),
            ],
          ),
        ),
      // cl. 6-7-5-1-3: a pile in uplift needs top steel for the tension moment.
      // The engine has never designed that steel, and this row is where it
      // stops passing silently.
      if (d.pileLoadMinServiceKn == null)
        CapCheck(
          id: 'cap.uplift',
          name: tr('PILE IN UPLIFT'),
          verdict: CapVerdict.notComputed,
          unit: 'kN',
          note: trf(
            'No {0} ({1}), so uplift cannot be read. The ultimate load does not '
            'settle it either: uplift is a service phenomenon.',
            [kCapServiceLoadKN.label, kCapServiceLoadKN.unit],
          ),
        )
      else if (d.noTension == true)
        CapCheck(
          id: 'cap.uplift',
          name: tr('PILE IN UPLIFT'),
          verdict: CapVerdict.notApplicable,
          demand: 0,
          unit: 'kN',
          note: trf(
            'Every pile is in compression; the least loaded is {0} kN.',
            [d.pileLoadMinServiceKn!.toStringAsFixed(1)],
          ),
        )
      else
        CapCheck(
          id: 'cap.uplift',
          name: tr('PILE IN UPLIFT'),
          verdict: CapVerdict.overLimit,
          demand: -d.pileLoadMinServiceKn!,
          unit: 'kN',
          note: trf(
            'A pile is in uplift by {0} kN. cl. 6-7-5-1-3 requires top steel '
            'for the tension moment, and this engine does not design it: the '
            'cap is not checked until that steel is designed or the uplift is '
            'removed.',
            [(-d.pileLoadMinServiceKn!).toStringAsFixed(1)],
          ),
        ),
      check(
        'cap.punchingColumn',
        tr('PUNCHING AT COLUMN'),
        d.qUpColumnStress,
        d.qCup,
        'N/mm²',
        note: trf('b_o {0} mm, {1} piles deducted; demand against capacity.', [
          d.criticalPerimeter.toStringAsFixed(0),
          d.pilesDeducted.toStringAsFixed(4),
        ]),
      ),
      check(
        'cap.punchingPile',
        tr('PUNCHING AT PILE'),
        d.qUpPileStress,
        d.qCupPile,
        'N/mm²',
        note: trf('b_o π(φ + d) = {0} mm; demand against capacity.', [
          d.pilePerimeter.toStringAsFixed(1),
        ]),
      ),
      // One-way shear is two sections, not one: the plane at right angles to X
      // carries the piles beyond it on the cap's width, and the plane at right
      // angles to Y carries its own on the cap's length. One row printing
      // shearStressX and saying "the cap is square so both axes give the same
      // figure" was a sentence that stopped being true the moment the cap was
      // not square - and the row was the only verdict on the screen.
      ...oneWayShear(d, input),
      check(
        'cap.flexureX',
        tr('FLEXURE X'),
        d.momentX,
        d.muMaxX,
        'kN·m',
        note: trf('As {0} mm², against Mu,max of Table 4-1.', [
          d.asX.toStringAsFixed(0),
        ]),
      ),
      check(
        'cap.flexureY',
        tr('FLEXURE Y'),
        d.momentY,
        d.muMaxY,
        'kN·m',
        note: trf('As {0} mm² in the other direction.', [
          d.asY.toStringAsFixed(0),
        ]),
      ),
      check(
        'cap.clearSpacing',
        tr('CLEAR SPACING'),
        math.max(
          25.0,
          math.max(input.bottomBarMm, 1.5 * input.maxAggregateMm!),
        ),
        d.spacingX - input.bottomBarMm,
        'mm',
        note: tr(
          'cl 7-3-3-1 floor against the clear spacing provided, and the spacing clears it. No code maximum applies; the crack check holds the upper side.',
        ),
      ),
      check(
        'cap.crackWidth',
        tr('CRACK WIDTH'),
        d.wk,
        input.exposureWmaxMm,
        'mm',
        note: tr(
          'The tightest number on this cap, and what decides the bar size. '
          'The margin to the limit is what is left above it.',
        ),
      ),
      check(
        'cap.bearing',
        tr('BEARING'),
        input.puKn,
        d.bearingCapacityKn,
        'kN',
        note: tr('cl 4-2-4-1 with the factor of 2.'),
      ),
      // A bar that cannot be straight is not a failed cap: it is a bar with a
      // hook. The row keeps both numbers and says what the detail has to do,
      // and it is REVIEW - not PASS, because the straight length is genuinely
      // short, and not FAIL, because nothing about the concrete is wrong.
      CapCheck(
        id: 'cap.anchorage',
        name: tr('ANCHORAGE'),
        verdict: d.ldAdopted <= d.availableAnchorage
            ? CapVerdict.withinLimit
            : CapVerdict.review,
        demand: d.ldAdopted,
        capacity: d.availableAnchorage,
        unit: 'mm',
        note: d.ldAdopted <= d.availableAnchorage
            ? tr('L_d against the length from the column face to the cap edge less the cover.')
            : trf(
                'The straight length available is {0} mm and L_d is {1} mm: the '
                'bar cannot be straight, it is bent. The tail the detail has to '
                'state is {2} mm.',
                <String>[
                  d.availableAnchorage.toStringAsFixed(0),
                  d.ldAdopted.toStringAsFixed(0),
                  (d.ldAdopted - d.availableAnchorage).toStringAsFixed(0),
                ],
              ),
      ),
      // cl 6-11-3-4 on printed p.6-107 and cl 6-11-4-2 on p.6-110 print the
      // strut and the node rules, and the row that used to say this edition
      // printed none of them stopped the reader looking. The model is the
      // app's, and it is named on the row so it can be argued with.
      d.strutArm <= 0
          ? CapCheck.cited(
              id: 'cap.strut',
              source: const AppDecision(
                'no strut on this cap: the pile stands under the column, so '
                'there is no arm for a strut to run down and the load goes into '
                'the pile in bearing',
              ),
              name: tr('STRUT'),
              verdict: CapVerdict.notApplicable,
              unit: 'kN',
              note: tr(
                'No strut on this cap: the pile stands under the column, so '
                'there is no arm between the column face and the pile for a '
                'strut to run down, and the load goes into the pile in bearing.',
              ),
            )
          : CapCheck.cited(
              id: 'cap.strut',
              source: const ClauseSource('6-11-3-4', 'p.6-107'),
              name: tr('STRUT'),
              verdict: d.strutCapacityKn <= 0
                  ? CapVerdict.notComputed
                  : (d.strutDemandKn <= d.strutCapacityKn
                        ? CapVerdict.withinLimit
                        : CapVerdict.overLimit),
              demand: d.strutDemandKn,
              capacity: d.strutCapacityKn,
              unit: 'kN',
              // Every formula sits in its own LTR isolate: in an Arabic line
              // the bidi algorithm turns "F_c = f_cd x A_c" into
              // "A_c x f_cd = F_c", and a reader who trusts the row computes
              // the wrong number.
              note: trf(
                'cl 6-11-3-4 on printed p.6-107, Eq [6-69] and [6-71]: '
                '\u2066F_c = f_cd × A_c\u2069 with '
                '\u2066f_cd = 0.67 beta_s f_cu / gamma_c\u2069, '
                '\u2066beta_s = {0}\u2069 for a bottle-shaped strut at an '
                'angle to the cracks, and \u2066A_c = {1} mm²\u2069, the pile '
                'diameter by the cap width. The model is this app\'s, and it '
                'is named here so it can be argued with.',
                <String>[
                  d.strutBetaS.toStringAsFixed(2),
                  d.strutAreaMm2.toStringAsFixed(0),
                ],
              ),
            ),
      CapCheck.cited(
        id: 'cap.nodeAtColumn',
        source: const ClauseSource('6-11-4-2', 'p.6-110'),
        name: tr('NODE AT COLUMN'),
        verdict: d.nodeColumnCapacityKn <= 0
            ? CapVerdict.notComputed
            : (d.nodeColumnDemandKn <= d.nodeColumnCapacityKn
                  ? CapVerdict.withinLimit
                  : CapVerdict.overLimit),
        demand: d.nodeColumnDemandKn,
        capacity: d.nodeColumnCapacityKn,
        unit: 'kN',
        note: trf(
                  'cl 6-11-4-2 on printed p.6-110, Eq [6-73] and [6-74]: '
                  '\u2066F_cn = A_cn × f_cd\u2069 with '
                  '\u2066beta_n = {0}\u2069 for a C-C-T node, over the '
                  'column\'s own area of {1} mm².',
                  <String>[
                    d.nodeBetaN.toStringAsFixed(1),
                    d.nodeColumnAreaMm2.toStringAsFixed(0),
                  ],
                ) +
                // When the node is over, the row says whose section failed:
                // A_cn is the column's own area, so no cap dimension changes
                // this number, and a reader told only "over" would go and
                // thicken a cap that cannot answer it.
                (d.nodeColumnCapacityKn > 0 &&
                        d.nodeColumnDemandKn > d.nodeColumnCapacityKn
                    ? ' ' +
                        tr(
                          'The node is over on the column\'s own section, not '
                          'the cap\'s: A_cn is the column area, so a longer or '
                          'thicker cap does not change this number. The column '
                          'is what needs re-designing, or the node checking at '
                          'its own section, before the cap is called sound.',
                        )
                    : ''),
      ),
      CapCheck.cited(
        id: 'cap.nodeAtPile',
        source: const ClauseSource('6-11-4-2', 'p.6-110'),
        name: tr('NODE AT PILE'),
        verdict: d.nodePileCapacityKn <= 0
            ? CapVerdict.notComputed
            : (d.nodePileDemandKn <= d.nodePileCapacityKn
                  ? CapVerdict.withinLimit
                  : CapVerdict.overLimit),
        demand: d.nodePileDemandKn,
        capacity: d.nodePileCapacityKn,
        unit: 'kN',
        note: trf(
          'cl 6-11-4-2 on printed p.6-110: the same node clause over the '
          'pile\'s area of {0} mm², with the most loaded pile of the group as '
          'its demand.',
          <String>[d.nodePileAreaMm2.toStringAsFixed(0)],
        ),
      ),
      check(
        'cap.pileSpacing',
        tr('PILE SPACING'),
        input.pileDiameterMm * 3,
        d.minSpacing,
        'mm',
        // The numbers are this row's. The sentence used to print "1820 over
        // 1800" on every cap, which was another cap's row: a note that carries
        // numbers must carry the ones beside it or say none.
        note: trf('3 φ = {0} mm between pile centres; {1} mm available.', <
          String
        >[
          (input.pileDiameterMm * 3).toStringAsFixed(0),
          d.minSpacing.toStringAsFixed(0),
        ]),
      ),
      // cl 6-7-1 item 2, printed p.6-69: the least tensile steel, against what
      // the bottom of this cap actually carries. The minimum is the larger of
      // the clause's percentage and its five-bar floor, and which of the two
      // governs is on the row: a reader comparing a number has to know what he
      // is comparing against.
      // The two numbers here are a requirement and a provision, not a demand
      // and a capacity: `demand` is what the clause asks of the section and
      // `capacity` is what the cap actually carries. They were named the other
      // way round and a test read the row backwards because of it.
      check(
        'cap.minimumTensileSteel',
        tr('MINIMUM TENSILE STEEL'),
        d.asMinPerMetre, // required by cl 6-7-1 item 2
        // What the cap carries, not what its flexure alone asked for: the mat
        // is now floored at the minimum, and reading the flexure area here
        // failed a cap that carried 795 mm2/m against a 675 mm2/m minimum.
        d.asPerMetre,
        'mm2/m',
        // And which of the two set the bars. A row that only says the
        // minimum was compared leaves the reader guessing why the mat carries
        // two bars on one cap and thirteen on the next: the answer is that the
        // minimum decided one and the flexure decided the other, and the row
        // says which.
        note: trf(
          'The least tensile steel of cl 6-7-1 item 2 (printed p.6-69) against '
          'the bottom steel this cap carries: {0} percent of Ac governs here, '
          'and the five 12 mm bars per metre floor {1}. {2} set the bars: the '
          'flexure asked for {3} mm2/m against the minimum {4} mm2/m.',
          [
            (d.rhoMin * 100).toStringAsFixed(3),
            // The two halves of the sentence are keys like the sentence
            // itself: an English fragment dropped into the Arabic text printed
            // "… وحد الخمس أسياخ 12 مم في المتر it. is under" on the Arabic page.
            d.asMinPerM >= d.stripMinPerM
                ? tr('is under it')
                : tr('is the larger of the two'),
            d.minimumGovernsBars ? tr('the minimum') : tr('the flexure'),
            // One decimal, both of them: a cap whose moment asks 2250.4
            // against a minimum of 2250 printed "2250 against 2250" and then
            // said the flexure set the bars, which reads as a mistake.
            d.flexureAsPerMetre.toStringAsFixed(1),
            d.asMinPerMetre.toStringAsFixed(1),
          ],
        ),
      ),
      // cl 6-7-1 item 5, printed p.6-69: a pile cap is at least 400 mm thick and
      // never less than the smaller column dimension. The engine sized on this
      // floor and never said on the row whether the cap it designed met it.
      check(
        'cap.minimumThickness',
        tr('MINIMUM THICKNESS'),
        input.minThicknessMm,
        input.thicknessMm,
        'mm',
        note: tr(
          'cl 6-7-1 item 5 (printed p.6-69): 400 mm or the smaller column '
          'dimension, whichever is larger, against the thickness designed.',
        ),
      ),
    ],
  );
}

/// The two one-way shear rows, or the refusal that stands in their place.
///
/// A pile the eccentric moment pushed into tension is not a pile carrying less
/// shear - it is a pile that has stopped working, and a group with a lifting
/// side cannot be designed by reading the shear off the piles that remain. The
/// engine used to print the smaller number (a column 1100 mm off the group's
/// centre took the demand to a tenth of the centred case), which is the unsafe
/// direction. The state is refused by name instead, with the numbers that
/// produced it.
List<CapCheck> oneWayShear(PileCapDesign d, PileCapInput input) {
  final double least = d.pileQ.reduce(math.min);
  if (least < 0) {
    final int lifting = d.pileQ.where((double q) => q < 0).length;
    return <CapCheck>[
      CapCheck(
        id: 'cap.oneWayShearX',
        name: tr('ONE-WAY SHEAR X'),
        verdict: CapVerdict.notComputed,
        unit: 'N/mm²',
        note: trf(
          'The group lifts on one side: the eccentric moment leaves {0} pile(s) '
          'in tension and the least reaction is {1} kN. A pile in uplift is not '
          'carrying less shear, so the shear on this section has no answer here. '
          'The cap is not designed for a lifting group: change the layout, or '
          'design the piles for tension in their own module.',
          [lifting.toString(), least.toStringAsFixed(1)],
        ),
      ),
      CapCheck(
        id: 'cap.oneWayShearY',
        name: tr('ONE-WAY SHEAR Y'),
        verdict: CapVerdict.notComputed,
        unit: 'N/mm²',
        note: tr(
          'Refused with the X row: the same lifting group.',
        ),
      ),
    ];
  }
  return <CapCheck>[
      _capCheck(
        'cap.oneWayShearX',
        tr('ONE-WAY SHEAR X'),
        d.shearStressX,
        d.qCu,
        'N/mm²',
        note: trf(
          'Section at {0} mm from the column face in X, carrying {1} kN of pile '
          'on a width of {2} mm; the capacity is the concrete shear of cl '
          '4-2-2-2.',
          [
            d.shearSectionRight.toStringAsFixed(0),
            d.shearX.toStringAsFixed(0),
            input.widthMm.toStringAsFixed(0),
          ],
        ),
      ),
      _capCheck(
        'cap.oneWayShearY',
        tr('ONE-WAY SHEAR Y'),
        d.shearStressY,
        d.qCu,
        'N/mm²',
        note: trf(
          'Section at {0} mm from the column face in Y, carrying {1} kN of pile '
          'on a length of {2} mm; the same clause, the other direction.',
          [
            d.shearSectionTop.toStringAsFixed(0),
            d.shearY.toStringAsFixed(0),
            input.lengthMm.toStringAsFixed(0),
          ],
        ),
      ),
  ];
}

CapCheck _capCheck(
  String id,
  String name,
  double demand,
  double capacity,
  String unit, {
  String? note,
}) => CapCheck(
  id: id,
  name: name,
  verdict: demand <= capacity ? CapVerdict.withinLimit : CapVerdict.overLimit,
  demand: demand,
  capacity: capacity,
  unit: unit,
  note: note,
);
