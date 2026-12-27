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
import './ribbed_slab.dart';

/// The two floors this app can weigh. The name is about the construction, not
/// about a cover table's slab type, which is a different question about the same
/// word.
enum SlabKind {
  solid('Solid'),
  hollowBlock('Hollow block');

  const SlabKind(this.labelEn);
  final String labelEn;
}

/// What the figure is missing when it cannot be produced. A key, not a sentence:
/// the screen translates it, and the engine carries no language.
enum SlabSelfMissing {
  thickness,

  /// The ribbed panel's own dimensions: topping, rib width, spacing, depth.
  /// They are one input, because they are one thing - the panel - and because
  /// their conventions are the ones `ribbed_slab.dart` defines, not a second
  /// set invented here.
  ribGeometry,
  blockDensity,
  toppingNotThinnerThanDepth,
  blockDensityAboveZero,
}

/// What the self weight is computed from. The hollow-block floor's geometry is
/// `RibbedDimensions` from `ribbed_slab.dart`, not a second copy of the same
/// four numbers: e the clear space between ribs, b the rib width, so one rib
/// carries a strip S = e + b, and the blocks fill the rest of the depth under
/// the topping.
class SlabSelfInputs {
  const SlabSelfInputs({
    required this.kind,
    required this.thicknessM,
    required this.concreteKnm3,
    this.ribs,
    this.blockKnm3,
  });

  final SlabKind kind;

  /// The solid slab's thickness. On a hollow-block floor the overall depth is
  /// [depthMm] and this is not read.
  final double thicknessM;

  /// kN/m3, from the project's reading of جدول (1-3), ص.17..23.
  final double concreteKnm3;

  /// The ribbed panel's dimensions, as `ribbed_slab.dart` states them: one
  /// field, `ribSpacingMm`, that means the clear space e for a ribbed panel and
  /// the centre spacing S for a waffle, read here through its two getters
  /// (`clearSpaceMm`, `centreSpacingMm`) and never by this file's own reading
  /// of the field. That convention has caught this engine twice; it is not
  /// duplicated here.
  final RibbedDimensions? ribs;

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
    if (i.ribs == null) SlabSelfMissing.ribGeometry,
    if (i.blockKnm3 == null) SlabSelfMissing.blockDensity,
  ];
  if (missing.isNotEmpty) return SlabSelfWeight(knm2: null, missing: missing);

  final ribs = i.ribs!;
  final top = ribs.toppingMm / 1000;
  final b = ribs.ribWidthMm;
  final e = ribs.clearSpaceMm;
  final s = ribs.centreSpacingMm;
  final d = ribs.depthMm / 1000;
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

  // Per metre of floor, across the ribs: the topping is one full metre, the ribs
  // are b/S of it, and the blocks fill the e/S left over - all of them the depth
  // below the topping.
  final ribShare = b / s;
  final blockShare = e / s;
  final topping = top * g;
  final ribPart = ribShare * below * g;
  final blocks = blockShare * below * i.blockKnm3!;
  final total = topping + ribPart + blocks;
  return SlabSelfWeight(
    knm2: total,
    working:
        'topping ${(top * 1000).toStringAsFixed(0)} mm x ${_n(g)} = '
        '${_n(topping)}; ribs ${_n(ribShare)} x '
        '${(below * 1000).toStringAsFixed(0)} mm x ${_n(g)} = ${_n(ribPart)}; '
        'blocks ${_n(blockShare)} x '
        '${(below * 1000).toStringAsFixed(0)} mm x ${_n(i.blockKnm3!)} = '
        '${_n(blocks)}; total ${_n(total)} kN/m2',
  );
}

String _n(double v) => v.toStringAsFixed(3);
