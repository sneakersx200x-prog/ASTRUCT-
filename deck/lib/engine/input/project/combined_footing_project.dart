// The combined footing the app designs, held by the app.
//
// One footing under two columns, and the strap beam when the resultant sits off
// the centroid far enough to need one. The engine takes the input and returns
// every number; what the app has to hold is the input, so the screen, the
// schedule and the report all design the same footing.
//
// The starter numbers are two 1500 kN columns five metres apart on 200 kN/m²
// soil - an ordinary pair, not a design. They are a starting point an engineer
// edits.
import 'combined_footing_input.dart';

class CombinedFootingProject {
  CombinedFootingProject({CombinedFootingInput? input})
    : input =
          input ??
          const CombinedFootingInput(
            // A starter pair with no dead: the page asks for it, and a starter
            // number here would be a dead load nobody stated.
            dead1Kn: null,
            dead2Kn: null,
          ),
      // Built with a footing in hand is a footing somebody chose.
      edited = input != null;

  // There was a `static CombinedFootingProject shared` here, and a
  // `resetShared()` beside it, on the theory that the screen, the schedule and
  // the report should design one footing. Nothing in lib ever read it and no
  // screen ever wrote it: the footing a project designs is the project's, and a
  // static is a second place for it to live that outlives the project the
  // reader has open. Deleted rather than wired - a page that needs this footing
  // builds one from the project's own module, the way the cap and the tie beams
  // do.

  CombinedFootingInput input;

  /// True once the footing has been written to. The same flag the cap carries,
  /// for the same reason: `identical(input, const CombinedFootingInput())` was
  /// a reference test standing in for «has he set this», and it answers yes for
  /// any equal footing built at run time.
  bool edited;

  void update(CombinedFootingInput next) {
    input = next;
    edited = true;
  }
}
