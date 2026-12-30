// The project's own loads, read once, for every builder of the building.
//
// The walls page built its model through `modelFor3D` while the rest of the app
// built it through `AppState.model`, and only one of the two read the loads:
// the walls page's building carried no loads, every beam line's design came
// back null for a missing design load, the frame was solved with its columns
// alone, and the failure surfaced as "the frame does not balance in x" - with
// the beam load, and the beams, missing. Two builders of one building is how
// that happens; this is the one reader both of them use.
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
LoadModel loadsOfProject(Project p, {required double slabThicknessM}) {
  final double? gConc = p.maybeNumber('loads', 'gConc');
  final double? finishes = p.maybeNumber('loads', 'finishes');
  final double? plaster = p.maybeNumber('loads', 'plaster');
  final double? partitions = p.maybeNumber('loads', 'partitions');
  final double? extra = p.maybeNumber('loads', 'extra');
  final double? roofFinishes = p.maybeNumber('loads', 'roofFinishes');
  final double? live = p.maybeNumber('loads', 'live');
  final double? roofLive = p.maybeNumber('loads', 'roofLive');
  final bool everyLoadEntered = gConc != null &&
      finishes != null &&
      plaster != null &&
      partitions != null &&
      extra != null &&
      roofFinishes != null &&
      live != null &&
      roofLive != null;
  if (!everyLoadEntered) return LoadModel.none(slabThicknessM: slabThicknessM);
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
    // The wall's line load and its clear height, from the project when it holds
    // them and the sheet's C43 numbers when it does not: the wall module has no
    // input of its own yet, and a wall nobody entered must not silently weigh
    // nothing.
    wallKnm2: p.maybeNumber('loads', 'wallKnm2') ?? 11.024 / 2.96,
    wallHeightM: p.maybeNumber('loads', 'wallHeightM') ?? 2.96,
  );
}
