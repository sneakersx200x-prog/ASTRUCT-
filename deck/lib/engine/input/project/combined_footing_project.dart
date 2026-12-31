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
import 'project.dart';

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

  /// The project module this footing's numbers live in.
  ///
  /// The input sat in memory only, so the screen, the schedule and the report
  /// each built their own footing from the starter numbers and the one a man
  /// typed was gone when the page closed. One module, one set of keys.
  static const String module = 'combinedFootings';

  /// The key this footing was saved under before the module was named in the
  /// plural. Read as a fallback so a project saved yesterday still opens with
  /// its footing in it; written only under [module], so the old key empties as
  /// each project is saved again.
  static const String legacyModule = 'combinedFooting';

  /// The keys, and what each one is called when the project does not hold it.
  /// A missing number is named, never filled: `eSoilKnm2` decides whether the
  /// footing is rigid or flexible, and a default there is an assumption a man
  /// builds from.
  static const Map<String, String> keyLabels = <String, String>{
    'dead1': 'the dead load on the first column',
    'dead2': 'the dead load on the second column',
    'qAll': 'the allowable bearing pressure from the soil report',
    'eSoil': 'the soil modulus E_soil',
    'fcu': 'the concrete grade f_cu',
    'fy': 'the steel grade f_y',
  };

  /// The footing the project holds, or a starter with nothing invented.
  ///
  /// The four soil and grade numbers and the two dead loads come back null
  /// when the project holds none, so `CombinedFootingInput.missing` can name
  /// them and `tryFrom` can refuse.
  static CombinedFootingProject read(Project? project) {
    final CombinedFootingInput starter = const CombinedFootingInput(
      dead1Kn: null,
      dead2Kn: null,
    );
    if (project == null) return CombinedFootingProject();
    double? n(String key) =>
        project.maybeNumber(module, key) ??
        project.maybeNumber(legacyModule, key);
    bool? b(String key) =>
        project.maybeBool(module, key) ?? project.maybeBool(legacyModule, key);
    final CombinedFootingProject footing = CombinedFootingProject(
      input: starter.copyWith(
        dead1Kn: n('dead1'),
        dead2Kn: n('dead2'),
        p1Kn: n('p1'),
        p2Kn: n('p2'),
        spacingMm: n('spacing'),
        c1xMm: n('c1x'),
        c1yMm: n('c1y'),
        c2xMm: n('c2x'),
        c2yMm: n('c2y'),
        qAllKnm2: n('qAll'),
        eSoilKnm2: n('eSoil'),
        fcu: n('fcu'),
        fy: n('fy'),
        thicknessMm: n('thickness'),
        widthMm: n('width'),
        coverMm: n('cover'),
        bottomBarMm: n('bottomBar'),
        topBarMm: n('topBar'),
        minThicknessMm: n('minThickness'),
        strapWidthMm: n('strapWidth'),
        strapDepthMm: n('strapDepth'),
        columnType: n('columnType')?.round(),
        strap: b('strap'),
      ),
    );
    // Read is not written. The constructor marks a footing edited when it is
    // handed one, and this one is always handed a copy - so every project, with
    // or without a combined footing, came back edited and the schedule printed
    // a footing nobody had entered. The flag follows the project's own module.
    footing.edited = (project.modules[module]?.isNotEmpty ?? false) ||
        (project.modules[legacyModule]?.isNotEmpty ?? false);
    return footing;
  }

  /// Writes the footing to the project. A number that is not held is cleared
  /// rather than written as a zero: a zero bearing pressure is not a pressure
  /// nobody entered, and the next reader would size a footing on it.
  void saveTo(Project project) {
    void put(String key, double? v) {
      if (v == null) {
        project.clear(module, key);
      } else {
        project.setValue(module, key, v);
      }
    }

    put('dead1', input.dead1Kn);
    put('dead2', input.dead2Kn);
    put('p1', input.p1Kn);
    put('p2', input.p2Kn);
    put('spacing', input.spacingMm);
    put('c1x', input.c1xMm);
    put('c1y', input.c1yMm);
    put('c2x', input.c2xMm);
    put('c2y', input.c2yMm);
    put('qAll', input.qAllKnm2);
    put('eSoil', input.eSoilKnm2);
    put('fcu', input.fcu);
    put('fy', input.fy);
    put('thickness', input.thicknessMm);
    put('width', input.widthMm);
    put('cover', input.coverMm);
    put('bottomBar', input.bottomBarMm);
    put('topBar', input.topBarMm);
    put('minThickness', input.minThicknessMm);
    put('strapWidth', input.strapWidthMm);
    put('strapDepth', input.strapDepthMm);
    put('columnType', input.columnType.toDouble());
    project.setValue(module, 'strap', input.strap);
  }
}
