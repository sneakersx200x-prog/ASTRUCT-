// The pile cap's inputs, read from the project.
//
// The screen built them in its own controllers and never wrote them down, so a
// cap designed this morning was gone by the afternoon and the drawing set could
// not read one. One writer, one reader: the screen writes the keys under
// [pileCapModule] as they are typed, and this reads the same keys back. A key
// the project does not hold comes back null - never zero - because a cleared
// field is a number nobody entered, and the engine names it in `missing`
// instead of designing on 0.
import '../../design/foundation/pile_cap_engine.dart';
import 'project.dart';

/// The project module the cap's numbers live in. The screen's own constant, and
/// this is the second half of it.
const String pileCapModule = 'pileCap';

/// The exposure section of table 4-11, when the engineer chose one. Stored
/// beside the numbers; the app chooses none.
const String kPileCapExposureKey = 'exposureWmax';

/// The cap the project holds, or a cap with nothing in it when it holds none.
///
/// Not null: [PileCapInput] already carries "not entered" as null fields and
/// names them in `missing`, and a caller that has to unwrap two kinds of empty
/// will get one of them wrong.
PileCapInput pileCapFromProject(Project? project) {
  if (project == null) return const PileCapInput(fcu: null, fy: null);

  double? num_(String key) => project.maybeNumber(pileCapModule, key);

  return PileCapInput(
    lengthMm: num_('length') ?? 0,
    widthMm: num_('width') ?? 0,
    thicknessMm: num_('thickness') ?? 0,
    coverMm: num_('cover') ?? 0,
    columnXMm: num_('column') ?? 0,
    columnYMm: num_('column') ?? 0,
    puKn: num_('pu') ?? 0,
    psKn: num_('ps'),
    pileDiameterMm: num_('pileDia') ?? 0,
    pileCount: num_('pileCount')?.round(),
    pileCapacityKn: num_('pileCapacity'),
    bottomBarMm: num_('bottomBar') ?? 0,
    fcu: num_('fcu'),
    fy: num_('fy'),
    maxAggregateMm: num_('aggregate'),
    exposureWmaxMm: num_(kPileCapExposureKey) ?? 0.2,
  );
}
