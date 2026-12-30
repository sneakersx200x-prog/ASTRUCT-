// The project's wind run, as the number another page reads.
//
// The wind page computes q, k, the coefficients and the total force, and every
// one of those numbers died with the screen: the blob was written to the
// project and nothing in lib read it back, so the seismic page could not say
// what the wind pushes with and the report had nothing to print. This file is
// that read path, and it computes nothing of its own - a second q here would be
// a second answer to one question, and the two pages would print different
// buildings.
//
// It lives in `results` because it runs a design engine: an input file may not
// import one.

import '../design/wind/wind_engine.dart';
import '../input/project/project.dart';
import '../input/project/storage_keys.dart';
import '../input/project/wind_project.dart';

/// What the project's wind page holds, run.
///
/// [page] is null when the engineer has never opened the wind page for this
/// project, and that is one thing only: no design. It is not "the run stopped" -
/// that answer is a [WindResult] whose refusals name the inputs that are
/// missing, and a caller that wants a number has to look at both.
class WindRun {
  const WindRun({required this.page, required this.result});

  final WindPage? page;
  final WindResult result;

  /// No wind page has been opened for this project.
  bool get neverOpened => page == null;

  /// The run produced numbers. A refusal is not a warning beside a number: the
  /// engine returns a path or the refusals that stopped it, never both.
  bool get hasNumbers => result.path != null;

  WindPath? get path => result.path;

  /// The refusals that stopped the run, in the order the chapter asks its
  /// questions. Empty when the run produced a number.
  List<WindRefusal> get refusals => result.refusals;

  /// The notes the run prints beside the numbers.
  List<String> get notes => result.notes;

  /// The total force on the building as a whole, kN, or null when the run
  /// stopped. It is the two external faces only: the internal pressure cancels
  /// between them.
  double? get totalForceKn => result.path?.totalForceKn;

  /// The velocity pressure q, kN/m2, or null.
  double? get qKnm2 => result.path?.qKnm2;

  /// The exposure coefficient at the building's height, or null.
  double? get kExternal => result.path?.kExternal;

  /// The area the total force acts on, m2, or null.
  double? get exposedAreaM2 => result.path?.exposedAreaM2;
}

/// The project's wind page, run. Never null: a project with no wind page gets a
/// [WindRun] whose page is null, so a caller cannot mistake "not opened" for a
/// zero force.
WindRun windRunOf(Project? project) {
  if (project == null) {
    return const WindRun(page: null, result: WindResult(refusals: <WindRefusal>[]));
  }
  final WindPage? page = decodeWindPage(
    project.get<String>(StorageKey.windInput),
  );
  if (page == null) {
    return const WindRun(page: null, result: WindResult(refusals: <WindRefusal>[]));
  }
  return WindRun(page: page, result: windFor(page.inputs));
}

/// The project's wind total force, kN, or null when the page was never opened
/// or the run stopped.
///
/// Null is not zero: a building with no wind design has no wind force, and a
/// caller that prints 0.0 kN beside the seismic base shear prints a comparison
/// nobody made.
double? windTotalForceKNOf(Project? project) => windRunOf(project).totalForceKn;
