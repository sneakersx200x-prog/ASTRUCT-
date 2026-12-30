// The step of a drawing loop, checked once.
//
// A loop that walks a drawing at a pitch has one failure mode that does not
// look like a failure: a step of zero. `x += 0` leaves x where it was, the
// condition stays true, and the loop does not run slowly - it never ends. On
// the phone the isolate dies on the way to the page and the screen says
// "computing" for ever; in a test the run times out and reads as a hang in
// whatever ran last.
//
// The step almost always comes from an input that may not have been entered:
// a bar spacing, a mesh pitch, a stirrup spacing, a page height. So the step is
// checked in one place, and a zero is an exception with a name instead of a
// loop with no end.
import 'package:astruct/l10n/l10n.dart';

/// The positions `from, from + step, ...` below [to], with the step checked.
///
/// Throws [ArgumentError] when [step] is not a positive finite number, and
/// [StateError] when the count would pass [cap] - a step small enough to
/// produce a hundred thousand marks is a step that will not draw either.
List<double> stepsAcross({
  required double from,
  required double to,
  required double step,
  int cap = 20000,
}) {
  if (!step.isFinite || step <= 0) {
    throw ArgumentError.value(
      step,
      'step',
      // A thrown message can reach the reader: report_action catches whatever
      // the build throws and prints the cause inside the failure, so an English
      // sentence here is English in an Arabic dialog.
      tr('a drawing step has to be greater than zero, and this one is not'),
    );
  }
  if (!to.isFinite) {
    throw ArgumentError.value(
      to,
      'to',
      tr('the end of a drawing run is not a number'),
    );
  }
  final List<double> out = <double>[];
  for (double x = from; x < to; x += step) {
    if (out.length >= cap) {
      throw StateError(
        'a drawing run from $from to $to at $step makes more than $cap marks',
      );
    }
    out.add(x);
  }
  return out;
}

/// The same walk, for a step that may legitimately be absent.
///
/// A stair with no bar marks has no spacing - the number is unknown, not zero -
/// and a section of it draws no bar circles. That is not a loop with a zero
/// step: it is no loop at all, and saying so here keeps the call site from
/// writing `if (spacing > 0)` around every drawing of it.
List<double> stepsAcrossOrNone({
  required double from,
  required double to,
  required double step,
  int cap = 20000,
}) {
  if (!step.isFinite || step <= 0) return const <double>[];
  return stepsAcross(from: from, to: to, step: step, cap: cap);
}
