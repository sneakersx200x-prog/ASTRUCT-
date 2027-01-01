// The project's own loads, read once, for every builder of the building.
//
// The walls page built its model through `modelFor3D` while the rest of the app
// built it through `AppState.model`, and only one of the two read the loads:
// the walls page's building carried no loads, every beam line's design came
// back null for a missing design load, the frame was solved with its columns
// alone, and the failure surfaced as "the frame does not balance in x" - with
// the beam load, and the beams, missing. Two builders of one building is how
// that happens; this is the one reader both of them use.
import '../slab/slab_self_weight.dart' show SlabKind;
import '../../input/loads/load_model.dart';
import '../../input/loads/loads_inputs.dart';
import '../../input/project/project.dart';

/// The loads the project holds, in the model's own type.
///
/// Eight numbers under the `loads` module, the keys the loads screen writes. A
/// load the engineer has not entered is a gap: the model then carries no loads
/// at all, the design load is null, and each engine refuses by name. The
/// reference building is never substituted here - that substitution is why
/// every project used to design on 12.853 kN/m2 whatever its loads said.
/// The eight numbers the chain is made of, in the order the loads page prints
/// them. One list, so a reader that names what is missing and the page that
/// holds the field cannot disagree about what a load is.
const List<String> kLoadKeys = <String>[
  'gConc',
  'finishes',
  'plaster',
  'partitions',
  'extra',
  'roofFinishes',
  'live',
  'roofLive',
];

/// The loads the project does not hold, by the key that holds each.
///
/// A single missing load makes [loadsOfProject] return no loads at all, and
/// every engine then refuses by name - so the eight are asked one at a time
/// here. This is the list the card prints; the substitution the model refuses
/// to make is the reason there is nothing to count until they are in.
List<String> missingLoadsOf(Project? p) => <String>[
  for (final String key in kLoadKeys)
    if (p == null || p.maybeNumber('loads', key) == null) key,
];

/// The chain's inputs, read from the project in one place.
///
/// Every reader of the project's loads comes through here. Three of them used
/// to assemble a `LoadsInputs` of their own from the same nine cells, and not
/// one of the three passed the floor: the loads page, the service ratio and
/// this file each weighed the slab, and only this one weighed the floor the
/// project says it has. A hollow floor read 7.50 on the page the engineer looks
/// at and 5.56 in the design it fed.
///
/// The thickness is the caller's when it holds one - the design model may carry
/// a thickness the project cell does not - and the project's cell otherwise.
LoadsInputs? loadsInputsOf(Project? p, {double? tSlabMm}) {
  if (p == null) return null;
  final double? gConc = p.maybeNumber('loads', 'gConc');
  final double? t = tSlabMm ?? _thicknessMm(p);
  if (gConc == null || t == null || t <= 0) return null;
  return LoadsInputs(
    gConc: gConc,
    tSlab: t,
    finishes: p.maybeNumber('loads', 'finishes'),
    plaster: p.maybeNumber('loads', 'plaster'),
    partitions: p.maybeNumber('loads', 'partitions'),
    extra: p.maybeNumber('loads', 'extra'),
    roofFinishes: p.maybeNumber('loads', 'roofFinishes'),
    live: p.maybeNumber('loads', 'live'),
    roofLive: p.maybeNumber('loads', 'roofLive'),
    // The floor this building has. `slab.type` is the project's own cell: 1 is
    // a hollow-block floor, 2 a waffle, anything else - and nothing - a solid
    // slab. The rib geometry and the block's density travel with it; without
    // the density a hollow floor has no self weight, and the chain says so
    // instead of weighing the blocks as concrete.
    slabKind: switch (p.maybeNumber('slab', 'type')) {
      1 => SlabKind.hollowBlock,
      2 => SlabKind.waffle,
      _ => SlabKind.solid,
    },
    toppingMm: p.maybeNumber('slab', 'toppingMm'),
    ribWidthMm: p.maybeNumber('slab', 'ribWidthMm'),
    ribSpacingMm: p.maybeNumber('slab', 'ribSpacingMm'),
    ribDepthMm: p.maybeNumber('slab', 'ribDepthMm'),
    blockKnm3: p.maybeNumber('slab', 'blockKnm3'),
  );
}

double? _thicknessMm(Project p) {
  final double? m = p.maybeNumber('model', 'slabThicknessM');
  if (m == null || m <= 0) return null;
  return m * 1000;
}

LoadModel loadsOfProject(Project p, {required double slabThicknessM}) {
  final LoadsInputs? i = loadsInputsOf(p, tSlabMm: slabThicknessM * 1000);
  if (i == null || !i.complete) {
    return LoadModel.none(slabThicknessM: slabThicknessM);
  }
  return LoadModel.of(
    i,
    slabThicknessM: slabThicknessM,
    // The wall's line load and its clear height, from the project when it holds
    // them and the sheet's C43 numbers when it does not: the wall module has no
    // input of its own yet, and a wall nobody entered must not silently weigh
    // nothing.
    wallKnm2: p.maybeNumber('loads', 'wallKnm2') ?? 11.024 / 2.96,
    wallHeightM: p.maybeNumber('loads', 'wallHeightM') ?? 2.96,
  );
}
