// The refusal, in words a failing test can print.
//
// Nine tests failed on `expect(inputs, isNotEmpty)` and printed `Actual: []`.
// The refusal was in the object the whole time - [FootingsDesign.refusalSaid]
// and [FootingsDesign.skipped] - and no test read it, so nine failures looked
// like one empty list and the cause had to be guessed from the code. One of
// them guessed in the fixture itself and wrote the guess down as the reason:
// "the columns were designed; it is the soil that was not stated", on a fixture
// whose columns were refused before a footing was ever built.
//
// So the sentence is not typed here. It is the engine's own refusal, read from
// the design that refused, prefixed with the one thing the test knows that the
// engine does not: that the set came back empty. A test that prints a reason it
// wrote itself can print a reason that is false; this one cannot.
import 'package:astruct/engine/design/foundation/footing_engine.dart';

/// Why [d] has no footing in it, as one sentence.
String whyNoFootings(FootingsDesign d) {
  if (d.inputs.isNotEmpty) return 'the set is not empty';
  final StringBuffer b = StringBuffer('الأعمدة مرفوضة: ');
  final String? said = d.refusalSaid ?? d.refusal;
  if (said != null && said.isNotEmpty) {
    b.write(said);
    b.write('. ');
  } else {
    b.write('the design states no refusal, and that is a defect. ');
  }
  if (d.skipped.isEmpty) {
    b.write('No column was skipped either, so the set was refused before a '
        'single column reached the footings.');
  } else {
    b.write('${d.skipped.length} column(s) skipped: ');
    b.write(d.skipped
        .map((FootingSkipped s) =>
            '${s.column}: ${s.reasons.map((FootingReason r) => r.en).join(', ')}')
        .join(' | '));
  }
  return b.toString();
}
