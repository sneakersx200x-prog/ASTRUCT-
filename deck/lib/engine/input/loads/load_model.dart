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

import 'loads_inputs.dart';
import '../project/project.dart';

class LoadModel {
  const LoadModel({
    required this.slabThicknessM,
    required this.concreteKnm3,
    required this.sdlKnm2,
    required this.liveKnm2,
    required this.deadFactor,
    required this.liveFactor,
    required this.wallKnm2,
    required this.wallHeightM,
  });

  /// The loads the open project holds, read from the keys the Loads screen
  /// writes.
  ///
  /// One reader for the two places that build a building from a project - the
  /// screen's model and the 3D's. Two copies of these eight reads are two
  /// answers to one question, and the day one of them gains a key the other
  /// keeps designing on the old set.
  ///
  /// A load the project has not entered is a gap and not a default: the model
  /// then carries [LoadModel.none] and every engine refuses by name, instead of
  /// designing another building's floor on the reference 12.853 kN/m2.
  factory LoadModel.ofProject(
    Project p, {
    required double slabThicknessM,
  }) {
    final double? gConc = p.maybeNumber('loads', 'gConc');
    final double? finishes = p.maybeNumber('loads', 'finishes');
    final double? plaster = p.maybeNumber('loads', 'plaster');
    final double? partitions = p.maybeNumber('loads', 'partitions');
    final double? extra = p.maybeNumber('loads', 'extra');
    final double? roofFinishes = p.maybeNumber('loads', 'roofFinishes');
    final double? live = p.maybeNumber('loads', 'live');
    final double? roofLive = p.maybeNumber('loads', 'roofLive');
    if (gConc == null ||
        finishes == null ||
        plaster == null ||
        partitions == null ||
        extra == null ||
        roofFinishes == null ||
        live == null ||
        roofLive == null) {
      return LoadModel.none(slabThicknessM: slabThicknessM);
    }
    return LoadModel.of(
      LoadsInputs(
        gConc: gConc,
        tSlab: slabThicknessM * 1000,
        finishes: finishes,
        plaster: plaster,
        partitions: partitions,
        extra: extra,
        roofFinishes: roofFinishes,
        live: live,
        roofLive: roofLive,
      ),
      slabThicknessM: slabThicknessM,
      // The wall's line load and its clear height, from the project when it
      // holds them and the sheet's C43 numbers when it does not: the wall
      // module has no input of its own yet, and a wall nobody entered must not
      // silently weigh nothing.
      wallKnm2: p.maybeNumber('loads', 'wallKnm2') ?? 11.024 / 2.96,
      wallHeightM: p.maybeNumber('loads', 'wallHeightM') ?? 2.96,
    );
  }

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
      deadFactor: kGammaDead,
      liveFactor: kGammaLive,
      wallKnm2: wallKnm2,
      wallHeightM: wallHeightM,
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
      deadFactor = kGammaDead,
      liveFactor = kGammaLive,
      wallKnm2 = 0,
      wallHeightM = 0;

  /// The slab's thickness, which is the input the self weight is computed
  /// from. It is the model's one number, read here rather than typed again.
  final double slabThicknessM;

  /// kN/m3, his Inputs C30, from the Loads screen.
  final double concreteKnm3;

  /// The slab's own weight: thickness x density.
  double get slabSelfKnm2 => slabThicknessM * concreteKnm3;

  /// His Loads C25: flooring, soffit plaster, partitions and extra, added.
  /// Null until all four are entered.
  final double? sdlKnm2;

  /// His Loads C30, the live load. Null until he enters it.
  final double? liveKnm2;

  /// The code's factors, his Tables C9 and C10.
  final double deadFactor;
  final double liveFactor;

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
    return sdl == null ? null : slabSelfKnm2 + sdl;
  }

  /// His Loads C32: the factored areal design load, kN/m2. 1.4 x 6.895 +
  /// 1.6 x 2.000 = 12.853, the number his sheet prints.
  ///
  /// Null while one of the two it needs is missing. A design load built on an
  /// unknown would be inherited by every element in the building, which is the
  /// defect this whole round is about.
  double? get factoredKnm2 {
    final dead = totalDeadKnm2;
    final live = liveKnm2;
    if (dead == null || live == null) return null;
    return deadFactor * dead + liveFactor * live;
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
    double? deadFactor,
    double? liveFactor,
    double? wallKnm2,
    double? wallHeightM,
  }) => LoadModel(
    slabThicknessM: slabThicknessM ?? this.slabThicknessM,
    concreteKnm3: concreteKnm3 ?? this.concreteKnm3,
    sdlKnm2: sdlKnm2 ?? this.sdlKnm2,
    liveKnm2: liveKnm2 ?? this.liveKnm2,
    deadFactor: deadFactor ?? this.deadFactor,
    liveFactor: liveFactor ?? this.liveFactor,
    wallKnm2: wallKnm2 ?? this.wallKnm2,
    wallHeightM: wallHeightM ?? this.wallHeightM,
  );
}
