import '../../design/slab/slab_self_weight.dart';
// What the areal load chain is given, and the code's own load factors.
//
// The engine reads this and nothing else: the project holds it, so the class it
// holds belongs with the inputs rather than inside the design that consumes it.
// The factors are not inputs - 1.4 and 1.6 are the same on every project
// designed to this code, and a box for them invites an accidental change - but
// they are what an input is multiplied by, so they travel with it.

/// The inputs his file takes for the areal loads, each with the cell it lives in.
// The load factors used to be two constants here - 1.4 and 1.6 - and they were
// a second source for a number the combinations table already holds. They are
// gone: the factors are the table's, and a caller that needs one asks
// gravity_combination.dart for the combination that governed, which carries
// them.

class LoadsInputs {
  const LoadsInputs({
    required this.gConc,
    required this.tSlab,
    this.finishes,
    this.plaster,
    this.partitions,
    this.extra,
    this.roofFinishes,
    this.live,
    this.roofLive,
    this.slabKind = SlabKind.solid,
    this.toppingMm,
    this.ribWidthMm,
    this.ribSpacingMm,
    this.ribDepthMm,
    this.blockKnm3,
  });

  final double gConc; // kN/m3  Inputs!C30
  /// The slab's thickness in mm. It is not an input of this screen: the model
  /// holds the slab's thickness once, and this is that number. Two homes for
  /// one thickness is two answers to the same question.
  final double tSlab; // mm     Slabs!I11, read from the model

  /// The seven that are his facts about his building, each null until he
  /// enters it. A load that was never entered is not zero: zero is a claim that
  /// the floor carries nothing, and everything downstream would inherit it.
  final double? finishes; // kN/m2  Loads!C23
  final double? plaster; // kN/m2  Loads!C24
  final double? partitions; // kN/m2  Inputs!C76
  final double? extra; // kN/m2  Inputs!C77
  final double? roofFinishes; // kN/m2  Inputs!C78
  final double? live; // kN/m2  Inputs!C135
  final double? roofLive; // kN/m2  Inputs!C79

  /// What the floor is made of. Solid when the project has not said, because a
  /// slab that has not been described as hollow is the one the drawing shows.
  final SlabKind slabKind;

  /// The ribbed floor's geometry, in mm, and the block's density in kN/m3.
  ///
  /// The block's density is the engineer's input and has no default: a hollow
  /// floor whose blocks are not described weighs nothing here rather than
  /// being weighed as solid concrete, which is 35 per cent heavier on a 300 mm
  /// floor with 200 mm blocks - a figure every beam, column and footing in the
  /// building would inherit.
  final double? toppingMm;
  final double? ribWidthMm;
  final double? ribSpacingMm;
  final double? ribDepthMm;
  final double? blockKnm3;

  static const Map<String, String> cells = {
    'gConc': 'C30',
    'tSlab': 'I11',
    'finishes': 'C23',
    'plaster': 'C24',
    'partitions': 'C76',
    'extra': 'C77',
    'roofFinishes': 'C78',
    'live': 'C135',
    'roofLive': 'C79',
  };

  /// The keys of the inputs that have not been entered, in the order the
  /// screen prints them, so a screen can say what is missing instead of
  /// showing nothing. Keys, not sentences: the page holds the label.
  List<String> get missing => <String>[
    if (finishes == null) 'finishes',
    if (plaster == null) 'plaster',
    if (partitions == null) 'partitions',
    if (extra == null) 'extra',
    if (roofFinishes == null) 'roofFinishes',
    if (live == null) 'live',
    if (roofLive == null) 'roofLive',
  ];

  bool get complete => missing.isEmpty;

  /// The floor's own weight, weighed from these inputs and from nothing else.
  ///
  /// One construction, so the chain, the model and the page that names what is
  /// missing cannot weigh three different floors. The page used to hold its own
  /// copy of these inputs and leave the floor out of it, which weighed every
  /// hollow floor as solid concrete on the one screen the engineer reads.
  SlabSelfWeight get slabWeight => slabSelfWeight(
    SlabSelfInputs(
      kind: slabKind,
      thicknessM: tSlab / 1000,
      concreteKnm3: gConc,
      toppingMm: toppingMm,
      ribWidthMm: ribWidthMm,
      ribSpacingMm: ribSpacingMm,
      depthMm: ribDepthMm,
      blockKnm3: blockKnm3,
    ),
  );

  /// Every field the chain is waiting for, by the key the screen holds it in:
  /// the areal loads, then the floor's own parts when the floor is ribbed.
  ///
  /// A refusal that does not name its field is a sentence, not an answer. A
  /// hollow floor with no block density stopped the chain and named nothing,
  /// because the page counted only the fields the page holds.
  List<String> get waitingFor => <String>[
    ...missing,
    for (final SlabSelfMissing m in slabWeight.missing)
      switch (m) {
        SlabSelfMissing.thickness => 'tSlab',
        SlabSelfMissing.topping => 'toppingMm',
        SlabSelfMissing.ribWidth => 'ribWidthMm',
        SlabSelfMissing.ribSpacing => 'ribSpacingMm',
        SlabSelfMissing.depth => 'ribDepthMm',
        SlabSelfMissing.blockDensity => 'blockKnm3',
        SlabSelfMissing.blockDensityAboveZero => 'blockKnm3',
        SlabSelfMissing.toppingNotThinnerThanDepth => 'toppingMm',
      },
  ];
}

/// His sheet's own reference set: the numbers the Loads sheet is built on.
///
/// It is a fixture, not a default - a design that needs an input he has not
/// entered still refuses - and it lives with the inputs because that is what it
/// returns.
LoadsInputs referenceLoadsInputs() => const LoadsInputs(
  gConc: 25,
  tSlab: 140,
  finishes: 1.995,
  plaster: 0.4,
  partitions: 1,
  extra: 0,
  roofFinishes: 2,
  live: 2,
  roofLive: 2,
);
