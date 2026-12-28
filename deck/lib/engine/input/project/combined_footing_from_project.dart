// The combined footing's inputs, read from the project.
//
// There is no screen for a combined footing yet, so this reader finds nothing
// today and says so by returning null: a footing that was never entered is not
// a footing of zero span. It exists now so that the day the screen writes the
// keys, the drawing set reads them from the same place as every other element -
// and so the plate can name what it is waiting for instead of "not built".
import '../../design/foundation/combined_footing_engine.dart';
import 'combined_footing_input.dart';
import 'project.dart';

/// The project module a combined footing's numbers would live in.
const String combinedFootingModule = 'combinedFooting';

/// The combined footing the project holds, or null when it holds none.
///
/// Null and not an empty input: [CombinedFootingInput] requires the two dead
/// loads, and a required field filled with zero is a load nobody measured. The
/// four numbers below are the ones a design cannot run without; if any is
/// absent there is no footing.
CombinedFootingInput? combinedFootingFromProject(Project? project) {
  if (project == null) return null;
  double? num_(String key) => project.maybeNumber(combinedFootingModule, key);

  final double? dead1 = num_('dead1');
  final double? dead2 = num_('dead2');
  final double? qAll = num_('qAll');
  final double? eSoil = num_('eSoil');
  if (dead1 == null || dead2 == null || qAll == null || eSoil == null) {
    return null;
  }
  return CombinedFootingInput(
    dead1Kn: dead1,
    dead2Kn: dead2,
    p1Kn: num_('p1') ?? 1500,
    p2Kn: num_('p2') ?? 1500,
    spacingMm: num_('spacing') ?? 5000,
    c1xMm: num_('c1x') ?? 500,
    c1yMm: num_('c1y') ?? 500,
    c2xMm: num_('c2x') ?? 500,
    c2yMm: num_('c2y') ?? 500,
    qAllKnm2: qAll,
    eSoilKnm2: eSoil,
    fcu: num_('fcu'),
    fy: num_('fy'),
    thicknessMm: num_('thickness') ?? 800,
    widthMm: num_('width') ?? 2000,
    coverMm: num_('cover') ?? 75,
    bottomBarMm: num_('bottomBar') ?? 16,
    topBarMm: num_('topBar') ?? 16,
  );
}
