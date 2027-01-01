// The one load model of the project, derived from the loads he entered.
//
// Every screen that needs a load takes it from here: the beam design's areal
// figure, the frame's per-line dead and live, the slabs, the columns and the
// footings.
//
// This class used to carry its own copy of the numbers - 3.395 dead, 2.000
// live, 1.4 and 1.6, 25 kN/m3 - beside a Loads screen that carried the same
// facts under different keys, and the two could disagree. There are no numbers
// here any more: [LoadModel.of] builds it from [LoadsInputs], and a value he has
// not entered is null, so a design that needs it refuses instead of inheriting
// a figure nobody gave.
//
// Pure Dart: no Flutter, no file.

import '../../design/slab/slab_self_weight.dart';
import '../../design/loads/gravity_combination.dart';
import 'loads_inputs.dart';

class LoadModel {
  const LoadModel({
    required this.slabThicknessM,
    required this.concreteKnm3,
    required this.sdlKnm2,
    required this.liveKnm2,
    required this.wallKnm2,
    required this.wallHeightM,
    this.slabKind = SlabKind.solid,
    this.toppingMm,
    this.ribWidthMm,
    this.ribSpacingMm,
    this.ribDepthMm,
    this.blockKnm3,
  });

  /// The project's loads: the seven inputs of the Loads screen, the slab's
  /// thickness from the model, and the code's two factors.
  ///
  /// [sdlKnm2] is the four dead inputs added, so it is null until all four are
  /// entered: a sum with an unknown in it is not a sum. [liveKnm2] is his live
  /// load, null until he enters it.
  factory LoadModel.of(
    LoadsInputs i, {
    required double slabThicknessM,
    required double wallKnm2,
    required double wallHeightM,
  }) {
    final f = i.finishes;
    final p = i.plaster;
    final pa = i.partitions;
    final e = i.extra;
    final sdl = (f == null || p == null || pa == null || e == null)
        ? null
        : f + p + pa + e;
    return LoadModel(
      slabThicknessM: slabThicknessM,
      concreteKnm3: i.gConc,
      sdlKnm2: sdl,
      liveKnm2: i.live,
      wallKnm2: wallKnm2,
      wallHeightM: wallHeightM,
      slabKind: i.slabKind,
      toppingMm: i.toppingMm,
      ribWidthMm: i.ribWidthMm,
      ribSpacingMm: i.ribSpacingMm,
      ribDepthMm: i.ribDepthMm,
      blockKnm3: i.blockKnm3,
    );
  }

  /// His workbook's numbers, for a model that is built with nothing given.
  ///
  /// They live in one place - the reference inputs the Loads screen is checked
  /// against - so a model built for a test or a demo reads the same numbers the
  /// sheet does instead of a second copy of them inside this class.
  factory LoadModel.reference({double slabThicknessM = 0.14}) => LoadModel.of(
    referenceLoadsInputs(),
    slabThicknessM: slabThicknessM,
    // His Loads C43 is 11.024 kN/m over a 2.96 m clear height. Until the
    // wall's own weight is confirmed the app holds that line load as a weight
    // and a height, so nothing designed before this input existed moves.
    wallKnm2: 11.024 / 2.96,
    wallHeightM: 2.96,
  );

  /// No loads at all: what a project that has not entered its loads carries.
  ///
  /// Not a default and not the reference building. Every number derived from
  /// the inputs is null, so [factoredKnm2] is null and each engine refuses by
  /// name instead of designing every building on the sheet's 12.853 kN/m2.
  const LoadModel.none({required this.slabThicknessM})
    : concreteKnm3 = 0,
      sdlKnm2 = null,
      liveKnm2 = null,
      wallKnm2 = 0,
      wallHeightM = 0,
      slabKind = SlabKind.solid,
      toppingMm = null,
      ribWidthMm = null,
      ribSpacingMm = null,
      ribDepthMm = null,
      blockKnm3 = null;

  /// The slab's thickness, which is the input the self weight is computed
  /// from. It is the model's one number, read here rather than typed again.
  final double slabThicknessM;

  /// kN/m3, his Inputs C30, from the Loads screen.
  final double concreteKnm3;

  /// What the floor is made of, and the ribbed floor's geometry and block
  /// density. Solid when the project has not said otherwise.
  final SlabKind slabKind;
  final double? toppingMm, ribWidthMm, ribSpacingMm, ribDepthMm, blockKnm3;

  /// The slab's own weight, from the floor this building has - not thickness
  /// times density, which weighed a hollow-block floor as solid concrete. Null
  /// when a ribbed floor's block density is not entered: an unknown weight is
  /// not a lighter slab, and the chain that needs it says so.
  double? get slabSelfKnm2 => slabSelfWeight(
    SlabSelfInputs(
      kind: slabKind,
      thicknessM: slabThicknessM,
      concreteKnm3: concreteKnm3,
      toppingMm: toppingMm,
      ribWidthMm: ribWidthMm,
      ribSpacingMm: ribSpacingMm,
      depthMm: ribDepthMm,
      blockKnm3: blockKnm3,
    ),
  ).knm2;

  /// His Loads C25: flooring, soffit plaster, partitions and extra, added.
  /// Null until all four are entered.
  final double? sdlKnm2;

  /// His Loads C30, the live load. Null until he enters it.
  final double? liveKnm2;

  /// The code's factors, his Tables C9 and C10.
  /// The wall on the exterior beam lines: what a square metre of it weighs, and
  /// the clear height it stands in. One input and one product, so the beams,
  /// the frame and the load chain cannot weigh the same wall three ways.
  final double wallKnm2;
  final double wallHeightM;

  /// The wall line load on an exterior beam line, kN/m: his C43, computed.
  double get wallKnm => wallKnm2 * wallHeightM;

  /// The total dead load, kN/m2: the slab's own weight and the four inputs.
  double? get totalDeadKnm2 {
    final sdl = sdlKnm2;
    final self = slabSelfKnm2;
    return sdl == null || self == null ? null : self + sdl;
  }

  /// The design load, kN/m2: the governing gravity combination of the table,
  /// asked of [governingGravityCombination] - not 1.40 D + 1.60 L typed here a
  /// second time.
  ///
  /// This getter used to write the factors itself, so the one number every
  /// slab, beam, column and footing is designed on was a second source for
  /// them, and the beam quantities in panelled_beams.dart wrote the same two
  /// factors a third and a fourth time. On a building whose live is under 75 %
  /// of its dead the table's (3-2) governs and gives 1.50 (D + L), which is
  /// heavier than 1.40 D + 1.60 L: the design was on the smaller equation while
  /// the quantities beside it were on the larger one. The equations live in
  /// combination_engine.dart and the choice lives in gravity_combination.dart;
  /// neither is repeated here.
  ///
  /// Where the equation stands: clause 3-2-1-1 on p.3-2 (PDF 76), which prints
  /// Eq (3-1) 1.40 D.L + 1.60 L.L and Eq (3-2) 1.50 (D.L + L.L) for a live at
  /// most 75 % of the dead. [BuildingModel.designLoadSource] prints the clause
  /// and the page beside the number.
  ///
  /// Null while one of the two it needs is missing. A design load built on an
  /// unknown would be inherited by every element in the building, which is the
  /// defect this whole round is about.
  double? get factoredKnm2 => gravity?.knm2;

  /// The dead and live factors of the combination that governs, so a caller
  /// that has to factor a second load by the same equation - a beam's self
  /// weight, a wall line load - does not write 1.50 beside it.
  ///
  /// Null-asserted on purpose: [gravity] is null only while a load is missing,
  /// and every caller of these two has already refused on a null [factoredKnm2]
  /// before it reaches here. A fallback number would be a second source of the
  /// factor for exactly the path nobody exercises.
  double get deadFactor => gravity!.deadFactor;
  double get liveFactor => gravity!.liveFactor;

  /// The governing gravity combination itself, so the row that prints the
  /// design load can name the equation that produced it.
  GravityCombination? get gravity {
    final dead = totalDeadKnm2;
    final live = liveKnm2;
    if (dead == null || live == null) return null;
    return governingGravityCombination(deadKnm2: dead, liveKnm2: live);
  }

  /// The inputs this model is still missing, in the screen's own words.
  List<String> get missing => [
    if (sdlKnm2 == null) 'the dead load (finishes, plaster, partitions, extra)',
    if (liveKnm2 == null) 'the live load',
  ];

  bool get complete => missing.isEmpty;

  LoadModel copyWith({
    double? slabThicknessM,
    double? concreteKnm3,
    double? sdlKnm2,
    double? liveKnm2,
    double? wallKnm2,
    double? wallHeightM,
  }) => LoadModel(
    slabThicknessM: slabThicknessM ?? this.slabThicknessM,
    concreteKnm3: concreteKnm3 ?? this.concreteKnm3,
    sdlKnm2: sdlKnm2 ?? this.sdlKnm2,
    liveKnm2: liveKnm2 ?? this.liveKnm2,
    wallKnm2: wallKnm2 ?? this.wallKnm2,
    wallHeightM: wallHeightM ?? this.wallHeightM,
  );
}
