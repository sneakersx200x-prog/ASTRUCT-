import 'package:astruct/engine/input/project/climate_project.dart';
import 'package:astruct/engine/input/project/project.dart';

/// The cover a test fixture is pinned at.
///
/// fixture: the cover is pinned so the test measures the steel and not the
/// cover. It is not a default and it is not the app's number: the engine takes
/// the cover as a required argument now, and a test that wrote 25 as a bare
/// literal would read as a default the engine still carries.
const double testCoverMm = 25;

/// The cells every fixture has to state, written once.
///
/// A fixture that writes these by hand writes them again in the next file, and
/// the third time one of them goes stale the two copies argue: the same five
/// lines arrived in three fixtures on one evening, and a patch that added them
/// twice refused to apply. One call instead.
///
/// * the cover of each element - `cover/column` is what `columnsConfigOf`
///   reads, and `footings/cover` is the pad's own, not the column's;
/// * the bracing - unbraced in both directions for a moment frame (cl 6-4-2,
///   p.6-41), and absent means nobody said, which refuses every column;
/// * the place - the seismic pages refuse to design without one, because the
///   zone, the exposure and the wind speed all come from it.
void stateDesignCells(
  Project p, {
  double coverMm = testCoverMm,
  bool unbraced = true,
  bool withPlace = true,
  String placeId = 'cairo',
}) {
  p.setValue('cover', 'column', coverMm);
  p.setValue('cover', 'beam', coverMm);
  p.setValue('cover', 'crackSection', 'second');
  if (unbraced) {
    p.setValue('model', 'columnBraceX', 2);
    p.setValue('model', 'columnBraceY', 2);
  }
  if (withPlace) {
    p.modules[kClimateModule] = <String, dynamic>{
      kClimateInputKey: encodeClimateInput(
        ClimateInput(placeId: placeId, windSite: placeId),
      ),
    };
  }
}
