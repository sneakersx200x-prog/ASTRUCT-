// What a wind design is given.
//
// The route, the building kind, the direction, the roof bays, the material, the
// openings, the surface and the input object itself. They sat inside the
// engine, so the project object that holds them had to import a design to name
// its own fields. The engine re-exports them, so every reader resolves exactly
// where it did.

import '../tools/wind_tables.dart';

/// Who walks on the roof, and how it carries the wind: the two questions the
/// roof row of table (4-1) asks beside the slope.
enum RoofAccess { notStated, accessible, unreachable }

enum RoofRigidity { notStated, rigid, flexible }
/// Which method the building is designed by.
///
/// Clause 7-1-4 p. 7-81 sends an unusual shape or a roof that can vibrate -
/// a suspended or a non-rigid roof - to a different route: the hourly mean
/// wind speed from the nearest weather station over all its years of record,
/// not table (7-1). The two routes do not share a table, and the app does not
/// offer the table to a building that is not on its route.
enum WindRoute { ordinary, specialStructure }

/// The roof shape, which decides which figure of 7-6 gives C_e and which C_i
/// table applies.
enum WindBuildingKind {
  rectangular('Rectangular walls and a flat roof'),
  pitchedRoof('Walls with a roof pitched on both sides'),
  singleSlopeUp(
    'A roof that rises away from the wind: the wind meets the low edge',
  ),
  singleSlopeDown(
    'A roof that falls away from the wind: the wind meets the high edge',
  ),
  multiBayRoof('A single-storey roof over several bays');

  const WindBuildingKind(this.label);

  final String label;

  bool get isMultiBay => this == WindBuildingKind.multiBayRoof;
}

/// Which face the wind strikes. It decides which plan dimension is exposed and
/// which two walls are the side walls, so it is an input and not an inference.
enum WindDirection {
  onLongFace('Wind on the long face'),
  onShortFace('Wind on the short face');

  const WindDirection(this.label);

  final String label;
}

/// The three roof cases of figure (7-6) for a roof over several bays.
enum WindRoofBays {
  bothSlopes('Pitched on both sides'),
  up('Rising away from the wind, the wind meeting the low edge'),
  down('Falling away from the wind, the wind meeting the high edge');

  const WindRoofBays(this.label);

  final String label;
}

/// The structure's material, which is the only place the annex's equation
/// changes with anything but geometry: beta is 0.01 steel, 0.015 composite and
/// 0.02 concrete, and a concrete building gets half the resonant response of a
/// steel one.
enum WindStructureMaterial {
  steel('Steel', 0.01),
  composite('Composite', 0.015),
  concrete('Concrete', 0.02);

  const WindStructureMaterial(this.label, this.beta);

  final String label;
  final double beta;
}

/// One opening, for the area-weighted mean height of Eq. (7-5) p. 7-89.
///
/// The mean is weighted by area, not counted: a large low opening pulls the
/// mean down and a small high one barely moves it. It sets the height the
/// internal k is read at, which sets the internal pressure, so an opening with
/// no level is a refusal rather than a guess.
class WindOpening {
  const WindOpening({required this.levelM, required this.areaM2});

  final double levelM;
  final double areaM2;
}

/// The surfaces of the ordinary rectangular building, figure (7-2a) p. 7-90.
enum WindSurface {
  windward('Windward face'),
  leeward('Leeward face'),
  side('Side face'),
  roof('Roof'),
  roofRest('Roof, the bays after the first');

  const WindSurface(this.label);

  final String label;
}

/// A reason the engine will not produce a number.
///
/// A refusal is not a warning. It carries the input it is about, why the code
/// does not settle it, and what it stops - and the screen shows it in place of
/// the number rather than beside a number that was produced anyway.
class WindRefusal {
  const WindRefusal({
    required this.code,
    required this.what,
    required this.why,
    this.clause = '',
    this.page = '',
    this.effect = '',
  });

  /// A stable name for the refusal, so a test can assert which one fired.
  final String code;

  /// The input or check the refusal is about.
  final String what;

  /// Why the code does not give a value, in the code's own terms.
  final String why;

  final String clause;
  final String page;

  /// What the refusal stops. A refusal that blocks nothing is a warning
  /// wearing the wrong word.
  final String effect;

  String get line {
    final where = [
      if (clause.isNotEmpty) 'cl. $clause',
      if (page.isNotEmpty) 'p. $page',
    ].join(', ');
    final head = where.isEmpty ? what : '$what ($where)';
    final tail = effect.isEmpty ? '' : ' Stops: $effect';
    return '$code: $head. $why$tail';
  }
}

/// Everything the chapter needs to know, all of it null until it is entered.
class WindInputs {
  const WindInputs({
    this.route,
    this.site,
    this.vTyped,
    this.terrain,
    this.exposure,
    this.heightM,
    this.lengthM,
    this.widthM,
    this.direction,
    this.buildingKind,
    this.roofSlopeDeg,
    this.roofAccess,
    this.roofRigidity,
    this.roofBays,
    this.openings,
    this.csEntered,
    this.material,
    this.separatedStoreys = false,
    this.latticeTower = false,
    this.baseLevelM = 0,
    this.storeyLevelsM = const [],
    this.openingList = const [],
    this.internalHeightM,
  });

  /// Ordinary building or the special route of 7-1-4. Null is not ordinary.
  final WindRoute? route;

  /// The site the basic wind speed is read for, from table (7-1).
  final WindSite? site;

  /// A basic wind speed the engineer typed himself, m/s.
  ///
  /// The site page reads V from table (7-1) and lets him replace it, because
  /// the table prints twenty-two sites and the code sends a place it does not
  /// list to the nearest one - which is the table's reading, not necessarily
  /// his site's. A typed speed governs where it is given, and every surface
  /// that prints it says it was typed rather than read, because a number the
  /// engineer entered and a number the page printed are two different claims.
  final double? vTyped;

  /// The ground topography, from table (7-2).
  final WindTerrain? terrain;

  /// The exposure, from table (7-3).
  final WindExposure? exposure;

  /// The building's height above ground, in metres.
  final double? heightM;

  /// The plan dimension along the long face, in metres.
  final double? lengthM;

  /// The plan dimension along the short face, in metres.
  final double? widthM;

  /// Which face the wind strikes.
  final WindDirection? direction;

  /// The roof shape.
  final WindBuildingKind? buildingKind;

  /// The roof's slope in degrees, where the shape has one.
  final double? roofSlopeDeg;

  /// The two questions table (4-1)'s roof row asks beside the slope: who walks
  /// on the roof, and whether it is rigid. Null is "not stated", which is not a
  /// "no": the row changes with each of them, so a roof nobody described has no
  /// row.
  final RoofAccess? roofAccess;
  final RoofRigidity? roofRigidity;

  /// Which of figure (7-6)'s three cases a several-bay roof is.
  final WindRoofBays? roofBays;

  /// Where most of the openings are, from table (7-4) or (7-5).
  final WindOpenings? openings;

  /// C_s as the engineer enters it. The annex says 1.00 for three classes of
  /// building, and the screen offers that as the annex's own answer - but it
  /// is entered, not assumed, so an empty field is a named refusal.
  final double? csEntered;

  /// The structure's material, which the annex's equation needs for beta.
  final WindStructureMaterial? material;

  /// True when the building has separated storeys, which is the annex's own
  /// reason for reading the internal k at a storey's mean level rather than at
  /// the area-weighted mean of the openings (7-5-5-a).
  final bool separatedStoreys;

  /// True for a lattice tower, which the annex puts at C_s = 1.00 whatever its
  /// height. A structure the engineer names, not a hidden default.
  final bool latticeTower;

  /// The base level of the building above the ground, h1 in figure (7-a).
  final double baseLevelM;

  /// The storey levels, for the internal k of a building with separated
  /// storeys.
  final List<double> storeyLevelsM;

  /// The openings, for the area-weighted mean height of Eq. (7-5).
  final List<WindOpening> openingList;

  /// The internal reference height, entered directly when the engineer has it.
  /// It is the third route to the same number, beside the storey mean and the
  /// area-weighted mean of the openings.
  final double? internalHeightM;

  /// The least plan dimension, which the annex's third exemption compares with
  /// the height.
  double? get leastPlanDimensionM {
    final a = lengthM;
    final b = widthM;
    if (a == null || b == null) return null;
    return a < b ? a : b;
  }

  /// The plan dimension across the wind, which is the width of the exposed
  /// face for the total force.
  double? get acrossWindM {
    final l = lengthM;
    final w = widthM;
    if (l == null || w == null || direction == null) return null;
    return direction == WindDirection.onLongFace ? w : l;
  }

  /// The area of the face the wind strikes: its width times the height.
  double? get exposedAreaM2 {
    final b = acrossWindM;
    final h = heightM;
    if (b == null || h == null) return null;
    return b * h;
  }

  /// The same inputs with the typed speed replaced, and nothing else touched.
  ///
  /// The speed has one home in the project, `climate/vManual`, and the wind page
  /// does not keep a second copy: the read path takes the page as stored and
  /// puts the site record's speed into it here, so the number the engine runs on
  /// is the number the engineer typed, not a copy that can drift from it.
  WindInputs withTypedSpeed(double? v) => WindInputs(
    route: route,
    site: site,
    vTyped: v,
    terrain: terrain,
    exposure: exposure,
    heightM: heightM,
    lengthM: lengthM,
    widthM: widthM,
    direction: direction,
    buildingKind: buildingKind,
    roofSlopeDeg: roofSlopeDeg,
    roofAccess: roofAccess,
    roofRigidity: roofRigidity,
    roofBays: roofBays,
    openings: openings,
    csEntered: csEntered,
    material: material,
    separatedStoreys: separatedStoreys,
    latticeTower: latticeTower,
    baseLevelM: baseLevelM,
    storeyLevelsM: storeyLevelsM,
    openingList: openingList,
    internalHeightM: internalHeightM,
  );
}

/// One surface's coefficients and pressures.
