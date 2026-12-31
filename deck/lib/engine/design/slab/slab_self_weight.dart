// The slab's own weight, by the floor this building actually has.
//
// A solid slab weighs its thickness: t times the concrete's density, one line. A
// hollow-block floor (الهوردي) is a topping over ribs with blocks between them,
// so a square metre of it is the concrete in the topping, plus the concrete in
// its share of the ribs, plus its share of the blocks. That is lighter than the
// same total depth poured solid, and by an amount that depends on the block, so
// the two cannot share one formula.
//
// The block's density is not a code value and not a workbook cell: it is the
// engineer's input. A hollow-block floor whose block density is not entered has
// **no** self weight here rather than an invented one - a figure nobody gave is
// inherited by every beam, column and footing in the building, which is the
// defect this whole round is about.
//
// The concrete's own density is an input too: ECP 201 gives the unit weights in
// جدول (1-3), ص.17..23, and the project carries the value it read there.
import 'dart:math' as math;

/// The two floors this app can weigh. The name is about the construction, not
/// about a cover table's slab type, which is a different question about the same
/// word.
enum SlabKind {
  solid('Solid'),
  hollowBlock('Hollow block'),

  /// Ribs in both directions, so a square metre is more rib and less block
  /// than a hollow-block floor at the same depth. Weighed with the same
  /// ratio, taken both ways.
  waffle('Waffle');

  const SlabKind(this.labelEn);
  final String labelEn;
}

/// What the figure is missing when it cannot be produced. A key, not a sentence:
/// the screen translates it, and the engine carries no language.
enum SlabSelfMissing {
  thickness,
  topping,
  ribWidth,
  ribSpacing,
  depth,
  blockDensity,
  toppingNotThinnerThanDepth,
  blockDensityAboveZero,
}

/// What the self weight is computed from. The geometry is the ribbed panel's
/// own: e the clear space between ribs, b the rib width, so one rib carries a
/// strip S = e + b, and the blocks fill the rest of the depth under the topping.
class SlabSelfInputs {
  const SlabSelfInputs({
    required this.kind,
    required this.thicknessM,
    required this.concreteKnm3,
    this.toppingMm,
    this.ribWidthMm,
    this.ribSpacingMm,
    this.depthMm,
    this.blockKnm3,
  });

  final SlabKind kind;

  /// The solid slab's thickness. On a hollow-block floor the overall depth is
  /// [depthMm] and this is not read.
  final double thicknessM;

  /// kN/m3, from the project's reading of جدول (1-3), ص.17..23.
  final double concreteKnm3;

  /// The topping over the blocks, mm.
  final double? toppingMm;

  /// The rib's width, mm.
  final double? ribWidthMm;

  /// The clear space between two ribs, mm: e, not the centres S.
  final double? ribSpacingMm;

  /// The floor's overall depth, mm.
  final double? depthMm;

  /// The block's own density, kN/m3. The engineer's input.
  final double? blockKnm3;
}

/// The answer, with the arithmetic that produced it and what is missing when it
/// could not be produced.
class SlabSelfWeight {
  const SlabSelfWeight({
    required this.knm2,
    this.missing = const [],
    this.working = '',
  });

  /// kN/m2, or null when an input the slab needs is not entered.
  final double? knm2;

  /// The inputs the figure is missing, as keys.
  final List<SlabSelfMissing> missing;

  /// The arithmetic, so a reader can check it: the numbers, not only the total.
  final String working;

  bool get known => knm2 != null;
}

/// The self weight of one square metre of this floor.
SlabSelfWeight slabSelfWeight(SlabSelfInputs i) {
  final g = i.concreteKnm3;
  if (i.kind == SlabKind.solid) {
    final t = i.thicknessM;
    if (!(t > 0) || !(g > 0)) {
      return const SlabSelfWeight(
        knm2: null,
        missing: [SlabSelfMissing.thickness],
      );
    }
    return SlabSelfWeight(
      knm2: t * g,
      working:
          '${(t * 1000).toStringAsFixed(0)} mm x ${_n(g)} kN/m3 = '
          '${_n(t * g)} kN/m2',
    );
  }

  final missing = <SlabSelfMissing>[
    if (i.toppingMm == null) SlabSelfMissing.topping,
    if (i.ribWidthMm == null) SlabSelfMissing.ribWidth,
    if (i.ribSpacingMm == null) SlabSelfMissing.ribSpacing,
    if (i.depthMm == null) SlabSelfMissing.depth,
    if (i.blockKnm3 == null) SlabSelfMissing.blockDensity,
  ];
  if (missing.isNotEmpty) return SlabSelfWeight(knm2: null, missing: missing);

  final top = i.toppingMm! / 1000;
  final b = i.ribWidthMm!;
  final e = i.ribSpacingMm!;
  final s = e + b;
  final d = i.depthMm! / 1000;
  final below = d - top;
  if (!(top > 0) || !(below > 0) || !(b > 0) || !(e > 0) || !(g > 0)) {
    return const SlabSelfWeight(
      knm2: null,
      missing: [SlabSelfMissing.toppingNotThinnerThanDepth],
    );
  }
  if (!(i.blockKnm3! > 0)) {
    return const SlabSelfWeight(
      knm2: null,
      missing: [SlabSelfMissing.blockDensityAboveZero],
    );
  }

  // One ratio, one definition: r is the rib width over the centre spacing.
  //
  // The project's `ribSpacingMm` is two different numbers, and the screen says
  // so in its own label (slab_screen.dart:1409-1412): the clear space e for a
  // hollow-block floor, the centre spacing S for a waffle. So the centre
  // spacing is e + b for the one and the typed number itself for the other, and
  // r comes out the same shape either way.
  //
  // Across a hollow-block floor the ribs are r of it and the blocks the rest.
  // Across a waffle the ribs run both ways: two strips of width r overlap in
  // r * r, so the ribs are 2r - r^2 of the floor and the blocks (1 - r)^2.
  final double r = i.kind == SlabKind.waffle ? b / e : b / s;
  final double ribShare =
      i.kind == SlabKind.waffle ? 2 * r - r * r : r;
  final double blockShare =
      i.kind == SlabKind.waffle ? (1 - r) * (1 - r) : 1 - r;
  final topping = top * g;
  final ribs = ribShare * below * g;
  final blocks = blockShare * below * i.blockKnm3!;
  final total = topping + ribs + blocks;
  return SlabSelfWeight(
    knm2: total,
    working:
        'topping ${(top * 1000).toStringAsFixed(0)} mm x ${_n(g)} = '
        '${_n(topping)}; ribs ${_n(ribShare)} x '
        '${(below * 1000).toStringAsFixed(0)} mm x ${_n(g)} = ${_n(ribs)}; '
        'blocks ${_n(blockShare)} x '
        '${(below * 1000).toStringAsFixed(0)} mm x ${_n(i.blockKnm3!)} = '
        '${_n(blocks)}; total ${_n(total)} kN/m2',
  );
}

String _n(double v) => v.toStringAsFixed(3);
