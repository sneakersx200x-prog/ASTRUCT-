// The share of the lateral force one wall takes, by its own stiffness.
//
// ECP 201-2012 8-7-3-2-3 item 5, p.138: «توزع القوى الأفقية ... على عناصر
// مقاومة الأحمال الأفقية حسب جساءتها الفعلية» - the storey forces are
// distributed over the elements that resist them by their actual stiffness, not
// by their count. 8-7-3-2-4, p.138-139 adds the torsional amplification
// d = 1.0 + 0.6 (x / L_e), both signs, the same sign at every storey.
//
// The engine has been quoting that sentence since the footing's sliding row
// refused an equal share, and nothing computed a stiffness: an equal share drops
// the torsion, which is on the unsafe side by up to 30 per cent at the edge of
// the plan (|x| <= L_e/2 gives d = 1.3).
// This file is the missing arithmetic, and only that: the bending and shear
// flexibility of a cantilever, and the division of a force by it.
//
// Pure Dart, no Flutter.
import 'dart:math' as math;

import '../../input/tools/ec_modulus.dart' show ecMpa;
// The torsional factor is the seismic engine's own (Eq 8-20), not a second
// version of it: two implementations of one clause are two truths about one
// force.
import '../seismic/seismic_engine.dart' show SeismicElements;

/// One wall, as the stiffness needs it: its section and its height.
class LateralWall {
  const LateralWall({
    required this.id,
    required this.thicknessMm,
    required this.lengthMm,
    this.heightMm,
    this.centrePerpM,
    this.level = 0,
  });

  final String id;
  final double thicknessMm;
  final double lengthMm;

  /// The clear height the wall bends over, mm. Null when the wall was drawn and
  /// its height not stated - and then the division is refused, not the wall
  /// given a height.
  final double? heightMm;

  /// The storey the wall stands on, 0 for the ground storey. A wall on the
  /// fifth storey is not designed on the ground storey's shear: the shear at a
  /// storey is the sum of the forces at and above it, and it falls as the
  /// building rises.
  final int level;

  /// Where the wall's own centre sits across the direction of the force, m -
  /// the lever arm the torsion acts on. For a force along X it is the wall's Y
  /// centre, and L_e is the plan's extent in Y: torsion is the moment about the
  /// vertical axis, so both are measured across the force and not along it.
  ///
  /// Null when the plan was not read, and then the torsion is not applied - and
  /// the share says so rather than carrying a factor nobody computed.
  final double? centrePerpM;
}

/// A wall's in-plane stiffness, kN/m: the force that moves its top one metre.
///
/// A cantilever in bending and in shear:
///
///   1 / K = H^3 / (3 E I) + H / (G A)
///   I = t L^3 / 12,  A = t L,  G = 0.4 E
///
/// E is the app's own concrete modulus, 4400 sqrt(f_cu) (Eq 2-1), so the number
/// has one source and not two. Null when a number it needs is not held: a
/// stiffness from a default is a share from a default.
double? wallStiffnessKnPerM({
  required double? fcuMpa,
  required double? thicknessMm,
  required double? lengthMm,
  required double? heightMm,
}) {
  if (fcuMpa == null || thicknessMm == null || lengthMm == null) return null;
  if (heightMm == null) return null;
  if (fcuMpa <= 0 || thicknessMm <= 0 || lengthMm <= 0 || heightMm <= 0) {
    return null;
  }
  final double e = ecMpa(fcuMpa); // MPa = N/mm2
  final double t = thicknessMm, l = lengthMm, h = heightMm;
  final double i = t * l * l * l / 12.0; // mm4
  final double a = t * l; // mm2
  final double g = 0.4 * e; // MPa
  final double bending = h * h * h / (3.0 * e * i); // mm/N
  final double shear = h / (g * a); // mm/N
  final double flexibility = bending + shear; // mm/N
  if (flexibility <= 0) return null;
  // N/mm -> kN/m: 1 N/mm = 1000 N/m = 1 kN/m.
  return 1.0 / flexibility;
}

/// The torsional amplification of ECP 201-2012 8-7-3-2-4, Eq (8-20), printed
/// p.139: d = 1.0 + k (x / L_e), k = 0.6, or 1.2 by item 4 where the two
/// directions are modelled separately.
///
/// The arithmetic is the seismic engine's [SeismicElements.torsionalAmplification]
/// and not a copy of it. The two symbols were read on the print on 29 December
/// 2026, printed p.139 / PDF 164: x is «بعد العنصر الإنشائي عن مركز المبنى في
/// المسقط الأفقي مقاسًا في اتجاه متعامد على الاتجاه الذي يتم فيه حساب الأحمال
/// الناتجة عن الزلازل», and L_e is «المسافة بين العنصرين الإنشائيين الخارجيين
/// المقاومين للأحمال الأفقية مقاسًا في نفس الاتجاه المتعامد». So both are
/// measured across the direction of the seismic action, x from the BUILDING's
/// centre and not from the centre of stiffness, and L_e between the outermost
/// resisting elements. Item 3 puts the signs on the element's shear, not on x,
/// and takes the same sign at every storey: the magnitude is what enters the
/// factor. Recorded in docs/references/seismic-201-readings.md. What this adds is the two refusals: the factor is not
/// 1.0 for a plan nobody read, it is unknown, and a distance is a magnitude -
/// the clause amplifies both sides of the centre of stiffness with the same
/// sign at every storey, so the sign of x does not change the factor.
double? torsionalAmplification({
  required double? xM,
  required double? planExtentM,
  bool separateModels = false,
}) {
  if (xM == null || planExtentM == null || planExtentM <= 0) return null;
  return SeismicElements.torsionalAmplification(
    xM: xM.abs(),
    leM: planExtentM,
    separateModels: separateModels,
  );
}

/// One wall's share of the storey shear.
class LateralShare {
  const LateralShare({
    required this.id,
    required this.stiffnessKnPerM,
    required this.share,
    required this.amplification,
    required this.qUKn,
    this.level = 0,
    this.storeyShearKN = 0,
  });

  final String id;
  final double stiffnessKnPerM;

  /// The wall's stiffness over the sum of the resisting walls', before torsion.
  final double share;

  /// d from 8-7-3-2-4, or null when the plan's extent or the wall's position is
  /// not held - and then [qUKn] carries the unamplified force and this says so.
  final double? amplification;

  final double qUKn;

  /// The storey this share belongs to, and the shear of that storey - the sum
  /// of the forces at and above it, which is the force this division divided.
  final int level;
  final double storeyShearKN;
}

/// One storey's division: the force, the walls that resist it, and what each
/// takes.
///
/// The force is the design base shear of the storey the walls are on, and the
/// walls are the ones stated as part of the seismic-resisting system: a wall
/// that is not is not in the division, and its row says the analysis does not
/// carry it rather than handing it a zero.
class LateralDivision {
  const LateralDivision({
    required this.baseShearKN,
    required this.walls,
    required this.planExtentM,
    required this.torsionApplied,
  });

  final double baseShearKN;
  final List<LateralShare> walls;

  /// The plan's extent in the direction of the force, m. Null when nobody read
  /// it, and then no wall carries the torsion.
  final double? planExtentM;
  final bool torsionApplied;

  double get sumKN => walls.fold(0.0, (double a, LateralShare s) => a + s.qUKn);
}

/// Divides [baseShearKN] - one storey's shear, the sum of the forces at and
/// above it - over [walls] by their stiffness. The walls handed in are the ones
/// on that storey: two storeys are two divisions of two forces, not one.
///
/// Null when the force is not held, when no wall resists, or when any wall's
/// stiffness cannot be computed: a division that leaves one wall out is a
/// division that gives the others its share, which is the unsafe direction. The
/// caller says NOT COMPUTED and names the field, the way every row in this
/// engine does.
LateralDivision? divideLateralForce({
  required double? baseShearKN,
  required List<LateralWall> walls,
  double? fcuMpa,
  double? planExtentM,
  double? centreM,
  bool separateModels = false,
  int level = 0,
}) {
  if (baseShearKN == null || baseShearKN <= 0) return null;
  if (walls.isEmpty) return null;
  final List<double> k = <double>[];
  for (final LateralWall w in walls) {
    final double? one = wallStiffnessKnPerM(
      fcuMpa: fcuMpa,
      thicknessMm: w.thicknessMm,
      lengthMm: w.lengthMm,
      heightMm: w.heightMm,
    );
    if (one == null) return null;
    k.add(one);
  }
  final double total = k.fold(0.0, (double a, double b) => a + b);
  if (total <= 0) return null;
  final List<LateralShare> shares = <LateralShare>[];
  bool torsion = true;
  for (int i = 0; i < walls.length; i++) {
    final LateralWall w = walls[i];
    final double share = k[i] / total;
    final double? d = torsionalAmplification(
      // x is the element's distance from the BUILDING's centre (8-20, p.139),
      // not from the centre of stiffness.
      xM: (w.centrePerpM == null || centreM == null)
          ? null
          : w.centrePerpM! - centreM,
      planExtentM: planExtentM,
      separateModels: separateModels,
    );
    if (d == null) torsion = false;
    shares.add(
      LateralShare(
        id: w.id,
        stiffnessKnPerM: k[i],
        share: share,
        amplification: d,
        qUKn: baseShearKN * share * (d ?? 1.0),
        level: level,
        storeyShearKN: baseShearKN,
      ),
    );
  }
  return LateralDivision(
    baseShearKN: baseShearKN,
    walls: shares,
    planExtentM: planExtentM,
    torsionApplied: torsion,
  );
}

/// The centre of stiffness, m, in the direction the walls' centres are measured
/// in: the stiffness-weighted mean of those centres. Null when any wall's centre
/// is not held.
///
/// Not the point Eq (8-20) measures x from - that is the building's centre - so
/// this is a property a reader can ask for, not the reference the torsion uses.
double? centreOfStiffnessM({
  required List<LateralWall> walls,
  double? fcuMpa,
}) {
  if (walls.isEmpty) return null;
  double sumK = 0, sumKX = 0;
  for (final LateralWall w in walls) {
    if (w.centrePerpM == null) return null;
    final double? k = wallStiffnessKnPerM(
      fcuMpa: fcuMpa,
      thicknessMm: w.thicknessMm,
      lengthMm: w.lengthMm,
      heightMm: w.heightMm,
    );
    if (k == null) return null;
    sumK += k;
    sumKX += k * w.centrePerpM!;
  }
  if (sumK <= 0) return null;
  return sumKX / sumK;
}

/// The largest amplification in a division, for a row that has to state the
/// worst wall.
double? worstAmplification(LateralDivision d) {
  double? worst;
  for (final LateralShare s in d.walls) {
    if (s.amplification == null) return null;
    if (worst == null || s.amplification! > worst) worst = s.amplification;
  }
  return worst;
}

/// The walls' stiffnesses over a height, in kN/m, for a row that prints them.
List<double> stiffnesses(List<LateralWall> walls, {double? fcuMpa}) => <double>[
      for (final LateralWall w in walls)
        wallStiffnessKnPerM(
              fcuMpa: fcuMpa,
              thicknessMm: w.thicknessMm,
              lengthMm: w.lengthMm,
              heightMm: w.heightMm,
            ) ??
            double.nan,
    ];

/// A share, rounded for printing, and 'not computed' when there is none.
String shareText(LateralShare s) => '${s.qUKn.toStringAsFixed(1)} kN '
    '(${(s.share * 100).toStringAsFixed(1)} %, '
    'K ${s.stiffnessKnPerM.toStringAsFixed(0)} kN/m'
    '${s.amplification == null ? ', torsion not applied' : ', d ${s.amplification!.toStringAsFixed(2)}'})';

/// The stiffness of a rectangle in bending only, kN/m - the number a hand check
/// uses, kept beside the full one so the two can be compared.
double? bendingOnlyStiffnessKnPerM({
  required double? fcuMpa,
  required double? thicknessMm,
  required double? lengthMm,
  required double? heightMm,
}) {
  if (fcuMpa == null || thicknessMm == null || lengthMm == null) return null;
  if (heightMm == null || fcuMpa <= 0 || thicknessMm <= 0 || lengthMm <= 0) {
    return null;
  }
  final double e = ecMpa(fcuMpa);
  final double i = thicknessMm * math.pow(lengthMm, 3).toDouble() / 12.0;
  return 3.0 * e * i / (heightMm * heightMm * heightMm);
}
