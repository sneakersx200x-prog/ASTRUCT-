// Wind loading on a building, from ECP 201 chapter 7, in the app.
//
// The chapter is a chain of four independent factors and one sum, and the app
// keeps them apart because a correction to one must not move the others:
//
//   q   depends on the site        - once for a project
//   k   depends on the height      - once per level
//   C   depends on the shape       - once per surface and per wind direction
//   the net on a wall is (C_e - C_i) k q, not a single coefficient
//
// Nothing here has a default. Every input is null until the engineer enters it,
// and an input that is missing is named in [WindRefusal] rather than filled in
// with a plausible number. The chapter's own worked example is a test: Cairo,
// V = 33 m/s, C_t = C_s = 1.00 gives q = 0.680625 kN/m2, the number the chapter
// prints as 0.68.
//
// The sign of the internal pressure is the rule that decides whether a facade
// is designed for 0.1 or 1.2, so it is written once, in [netOnSurface], and
// every surface goes through it.
//
// Every number in this file is characteristic. No load factor is applied
// anywhere: q, k, C_e, C_i and the pressures are the code's own values, and
// every factor belongs to the consumer, beside the equation that states it.

import '../../input/tools/wind_tables.dart';
import '../../input/project/wind_inputs.dart';
export '../../input/project/wind_inputs.dart';

/// The air density the chapter prints with Eq. (7-4).
const double windAirDensity = 1.25;

/// The one conversion from V to q, Eq. (7-4) p. 7-85.
double basicPressure({
  required double vMps,
  required double ct,
  required double cs,
}) => 0.5e-3 * windAirDensity * vMps * vMps * ct * cs;

class SurfacePressure {
  const SurfacePressure({
    required this.surface,
    required this.ceValues,
    required this.ciValues,
    required this.peValues,
    required this.piValues,
    required this.netValues,
    required this.note,
  });

  final WindSurface surface;

  /// One coefficient, or two when the surface is designed both ways: a pitched
  /// roof is taken once as suction and once as pressure, and a design takes the
  /// worse.
  final List<TableReading> ceValues;

  TableReading get ce => ceValues.first;

  /// One value, or two when the case prints two signs.
  final List<double> ciValues;
  final List<double> peValues;
  final List<double> piValues;

  /// (C_e - C_i) k q, one for every combination of a C_e and a C_i: a roof
  /// designed both ways against a case with two signs is four numbers, and the
  /// design takes the worst of them.
  final List<double> netValues;

  final String note;

  /// The net the surface is designed for: the largest magnitude of the values
  /// computed. A case with two signs is designed on the worse of the two.
  double get governingNet {
    var worst = 0.0;
    for (final v in netValues) {
      if (v.abs() > worst.abs()) worst = v;
    }
    return worst;
  }

  /// What the governing net does to the surface, in words: a positive net
  /// pushes the surface inward, a negative one pulls it outward.
  String get governingDirection => governingNet >= 0
      ? 'pressure, into the surface'
      : 'suction, away from it';

  /// True when this surface needed two calculations, which is the ±0.3 case.
  bool get hasTwoSigns => ciValues.length > 1;
}

/// The main path, every number with the page it came from.
class WindPath {
  const WindPath({
    required this.vMps,
    required this.vReading,
    required this.ct,
    required this.ctReading,
    required this.cs,
    required this.csBasis,
    required this.qKnm2,
    required this.kExternal,
    required this.kExternalReading,
    required this.kInternal,
    required this.kInternalReading,
    required this.internalHeightBasis,
    required this.surfaces,
    required this.totalForceKn,
    required this.exposedAreaM2,
    required this.cfNote,
    required this.notes,
    this.storeyForcesKN = const <double>[],
    this.storeyLevelsM = const <double>[],
  });

  final double vMps;
  final TableReading vReading;
  final double ct;
  final TableReading ctReading;
  final double cs;

  /// Which of the annex's three exemptions, or the equation, gave C_s. It is
  /// printed because "1.00" means two different things in this chapter.
  final String csBasis;

  final double qKnm2;
  final double kExternal;
  final TableReading kExternalReading;
  final double kInternal;
  final TableReading kInternalReading;

  /// Which of the four z rules set the internal k, in words.
  final String internalHeightBasis;

  final List<SurfacePressure> surfaces;
  final double totalForceKn;
  final double exposedAreaM2;
  final String cfNote;
  final List<String> notes;

  /// The total force shared out over the storeys, kN, index 0 the first storey
  /// above the base. Empty when the storey levels are not entered: a frame
  /// cannot be loaded by a distribution nobody stated, and a list of zeros
  /// would read as a building that carries no wind.
  final List<double> storeyForcesKN;

  /// The level each storey's force acts at, m: the storey's mean height, which
  /// is where its k is read.
  final List<double> storeyLevelsM;

  SurfacePressure? surface(WindSurface s) {
    for (final x in surfaces) {
      if (x.surface == s) return x;
    }
    return null;
  }
}

/// The engine's answer: refusals, and the path only when nothing refused.
class WindResult {
  const WindResult({required this.refusals, this.path, this.notes = const []});

  final List<WindRefusal> refusals;
  final WindPath? path;
  final List<String> notes;

  bool get blocked => path == null;

  /// The refusals that stop the calculation, which is all of them: a refusal
  /// here is never a warning beside a number.
  List<WindRefusal> get blocking => refusals;
}

// ---------------------------------------------------------------------------
// The sign rule, written once.
// ---------------------------------------------------------------------------

/// The net pressure on a surface that has two faces.
///
/// Eq. (7-1) gives the outside: P_e = C_e k q. Eq. (7-2) gives the inside:
/// P_i = C_i k q. Clause 7-1-3 p. 7-81 makes the design load on such a part the
/// algebraic sum of the two faces, and p. 7-84 fixes the direction: a positive
/// P_i acts outward, toward the surface, and a negative one inward.
///
/// So the inside subtracts from the outside on every surface, which is the
/// whole point. On a windward wall with C_e = +0.8 and C_i = +0.7 the net is
/// 0.1; on the leeward wall with C_e = -0.5 and the same C_i it is -1.2. A code
/// that adds C_i to C_e instead gets 1.5 and 0.2 and designs a whole facade
/// against the wrong number.
double netOnSurface({
  required double ce,
  required double ci,
  required double k,
  required double q,
  /// The coefficient the internal pressure reads. Clause 7-5-5 gives the
  /// inside its own height, and on a building whose storeys are not all at the
  /// top of the table that height is not the building's: at 12 m with exposure
  /// A the outside reads 1.15 and the inside 1.00. Omitting it keeps the one-k
  /// form the special cases use, where the two heights are the same point.
  double? kInternal,
}) =>
    (ce * k - ci * (kInternal ?? k)) * q;

// ---------------------------------------------------------------------------
// The four heights the exposure coefficient is read at.
//
// Clause 7-5-4: an external pressure reads k at the height of the point.
// 7-5-5-a: an internal pressure in a building with separated storeys reads it
// at the mean level of the storey. 7-5-5-b: anywhere else, at the area-weighted
// mean height of the openings, Eq. (7-5). 7-5-6: a total force, at the height
// of the point. One coefficient for the whole building is wrong four ways.
// ---------------------------------------------------------------------------

/// The area-weighted mean height of the openings, Eq. (7-5) p. 7-89, or null
/// when an opening has no level or no area.
double? openingsMeanHeight(List<WindOpening> openings) {
  if (openings.isEmpty) return null;
  var weight = 0.0;
  var sum = 0.0;
  for (final o in openings) {
    if (o.areaM2 <= 0 || o.levelM.isNaN) return null;
    sum += o.levelM * o.areaM2;
    weight += o.areaM2;
  }
  if (weight <= 0) return null;
  return sum / weight;
}

/// The mean level of the top storey of a building with separated storeys, or
/// null when the levels are not entered.
double? topStoreyMeanLevel(List<double> storeyLevels) {
  if (storeyLevels.length < 2) return null;
  final sorted = [...storeyLevels]..sort();
  final top = sorted[sorted.length - 1];
  final below = sorted[sorted.length - 2];
  return (top + below) / 2;
}

// ---------------------------------------------------------------------------
// The annex's C_s.
//
// It is an input, and it is not computed here. The annex prints 1.00 for three
// classes of building, and the equation (a-1) for the rest. The equation is
// transcribed in docs/ but not implemented: its spectrum, Eq. (a-5a), is
// printed with the exponent 0.67, and the standard form of that spectrum
// carries 5/3. On an 80 m, 12 m-wide concrete building the printed exponent
// gives C_s = 2.12 and 5/3 gives about 1.03, so one of the two is wrong, the
// print says 0.67, and neither number can be defended from the page alone.
//
// A coefficient that cannot be defended is not computed and then hedged in a
// note. It is not computed. When the exponent is settled from another source
// the chain goes in with a number behind it.
// ---------------------------------------------------------------------------

/// The three classes of building the annex exempts, in the annex's own words,
/// for a refusal that has to say what the page does give.
String annexExemptions(WindInputs i) {
  final out = <String>[
    'case 1: a building under 60 m',
    'case 2: a lattice tower at any height',
    'case 3: a building whose height is under four times its least plan '
        'dimension',
  ];
  final h = i.heightM;
  final least = i.leastPlanDimensionM;
  final applying = <String>[];
  if (h != null && h < 60) applying.add(out[0]);
  if (i.latticeTower) applying.add(out[1]);
  if (h != null && least != null && h < 4 * least) applying.add(out[2]);
  if (applying.isEmpty) {
    return 'the page prints three: ${out.join('; ')}; none of them is met by '
        'the values entered so far';
  }
  return 'the page prints three: ${out.join('; ')}; ${applying.join(' and ')} '
      'is met by the values entered';
}

// ---------------------------------------------------------------------------
// The total force, shared out over the storeys.
// ---------------------------------------------------------------------------

/// The total force distributed over the storeys by table (7-3)'s own profile.
///
/// Clause 7-5-4 reads k at the height of the point, so what a storey carries is
/// its mean height's k times its own height: the same pressure the chapter
/// gives at that level, summed. The shares are then normalised to the total the
/// chapter's own total force gives - and that total is read at the building's
/// height, which is the largest k on the building. A distribution that added up
/// to the integral of k would be smaller than the total, and a frame designed
/// on it would carry less wind than the chapter asks for.
///
/// A level whose mean height is above the table's 240 m has no k, and the
/// distribution is not computed: half a profile is not a profile.
///
/// [levelsM] is the storey levels, ascending, the ground being 0. The list is
/// the same one the internal k reads for a building with separated storeys -
/// the levels are the building's, and a second copy of them would drift.
({List<double> forces, List<double> levels}) windStoreyForces({
  required double totalKN,
  required List<double> levelsM,
  required WindExposure exposure,
}) {
  const empty = (forces: <double>[], levels: <double>[]);
  if (levelsM.length < 2) return empty;
  final sorted = [...levelsM]..sort();
  final levels = <double>[];
  final weights = <double>[];
  for (int i = 1; i < sorted.length; i++) {
    final double bottom = sorted[i - 1];
    final double top = sorted[i];
    final double height = top - bottom;
    if (height <= 0) return empty;
    final double mean = (top + bottom) / 2;
    final TableReading? k = kAt(zM: mean, exposure: exposure);
    if (k == null) return empty;
    levels.add(mean);
    weights.add(k.low * height);
  }
  var sum = 0.0;
  for (final w in weights) {
    sum += w;
  }
  if (sum <= 0) return empty;
  return (
    forces: <double>[for (final w in weights) totalKN * w / sum],
    levels: levels,
  );
}

// ---------------------------------------------------------------------------
// The main path.
// ---------------------------------------------------------------------------

/// One line for a missing input: what it is, why the chapter needs it, and what
/// it stops. A missing input is not a zero and not a default.
WindRefusal _missing(String code, String what, String why, String effect) =>
    WindRefusal(code: code, what: what, why: why, effect: effect);

/// The whole path for these inputs, or the refusals that stop it.
///
/// The order of the refusals is the order of the chain: the method, the site,
/// the ground, the exposure, the dimensions, the openings, the shape, and C_s
/// last because it is the one the engineer brings from outside.
WindResult windFor(WindInputs i) {
  final refusals = <WindRefusal>[];
  final notes = <String>[];

  if (i.route == null) {
    refusals.add(
      _missing(
        'WIND_ROUTE_NOT_SET',
        'the design method',
        'the chapter has two routes: an ordinary building, and a special '
            'route for an unusual shape or a roof that can vibrate, which '
            'reads the hourly mean from the nearest weather station instead '
            'of table (7-1)',
        'every number on the page',
      ),
    );
  } else if (i.route == WindRoute.specialStructure) {
    refusals.add(
      const WindRefusal(
        code: 'WIND_ROUTE_SPECIAL_STRUCTURE',
        what: 'the design method',
        why:
            'the special route sends an unusual shape, a suspended roof or a '
            'non-rigid roof to the hourly mean wind speed at the nearest '
            'weather station over all its years of record; table (7-1) is not '
            'its source and this app does not offer it as one',
        effect: 'the ordinary path, which is the only one this page computes',
      ),
    );
  }

  if (i.site == null && i.vTyped == null) {
    refusals.add(
      _missing(
        'WIND_SPEED_NOT_SET',
        'the basic wind speed',
        'table (7-1) prints V against a site, and clause 7-4-2 gives a '
            'location the table does not list the value of the nearest site it '
            'does list; the app says which site it took rather than choosing '
            'silently',
        'q, and every pressure under it',
      ),
    );
  }
  if (i.terrain == null) {
    refusals.add(
      _missing(
        'WIND_TERRAIN_NOT_SET',
        'the ground topography',
        'table (7-2) reads C_t from the ground: flat is 1.00, a 5 to 10 '
            'percent slope 1.20, and a mountain slope is 1.00 against 1.80 on '
            'the peak, so the question is which of the two the site is on',
        'q',
      ),
    );
  }
  if (i.exposure == null) {
    refusals.add(
      _missing(
        'WIND_EXPOSURE_NOT_SET',
        'the exposure',
        'table (7-3) reads k from the exposure and the height, and the open '
            'exposure is the highest coefficient and the city centre the '
            'lowest: at 50 to 80 m, 1.85 against 1.00',
        'k, and every pressure under it',
      ),
    );
  }
  if (i.heightM == null) {
    refusals.add(
      _missing(
        'WIND_HEIGHT_NOT_SET',
        'the building height',
        'the height sets k, and the annex compares it with 60 m and with four '
            'times the least plan dimension',
        'k, the annex cases, and the exposed area',
      ),
    );
  }
  if (i.lengthM == null || i.widthM == null) {
    refusals.add(
      _missing(
        'WIND_DIMENSIONS_NOT_SET',
        'the plan dimensions',
        'the exposed face is the width across the wind times the height, and '
            'the annex compares the height with four times the least plan '
            'dimension',
        'the exposed area, the total force, and the annex cases',
      ),
    );
  }
  if (i.direction == null) {
    refusals.add(
      _missing(
        'WIND_DIRECTION_NOT_SET',
        'the wind direction',
        'which face the wind strikes decides which two walls are the side '
            'walls and which dimension is the exposed width; the same building '
            'has a different load on each of its two axes',
        'the exposed area and the surfaces',
      ),
    );
  }
  if (i.openings == null) {
    refusals.add(
      _missing(
        'WIND_OPENINGS_NOT_SET',
        'where most of the openings are',
        'table (7-4) reads C_i from where most of the openings sit, and its '
            'five cases run from +0.70 to -0.70; the openings include doors, '
            'not windows only',
        'the internal pressure, and the net on every surface',
      ),
    );
  }
  if (i.buildingKind == null) {
    refusals.add(
      _missing(
        'WIND_ROOF_NOT_SET',
        'the roof shape',
        'the shape decides which figure gives C_e and which of the two C_i '
            'tables applies: table (7-4) for an ordinary building, table (7-5) '
            'for a single-storey roof over several bays, and they differ in '
            'four of five cases',
        'C_e, C_i, and the net',
      ),
    );
  }
  final kind = i.buildingKind;
  // Which shapes cannot be read without the slope. A several-bay roof reads
  // it only when its first bay rises with the wind: figure (7-6) prints -0.80
  // for a first bay falling with the wind, a constant that is not a function
  // of the slope. So the several-bay roof is asked for the slope in two of its
  // three cases, and a missing slope is a named refusal in all of them rather
  // than a null reaching the surface list.
  final slopeNeeded = kind != null &&
      kind != WindBuildingKind.rectangular &&
      (kind != WindBuildingKind.multiBayRoof ||
          i.roofBays == WindRoofBays.up ||
          i.roofBays == WindRoofBays.bothSlopes);
  if (slopeNeeded && i.roofSlopeDeg == null) {
    refusals.add(
      _missing(
        'WIND_ROOF_SLOPE_NOT_SET',
        'the roof slope',
        'a pitched, single-slope or several-bay roof whose first bay rises '
            'with the wind reads C_e off figure (7-3b) against tan(alpha), and '
            'the slope is what puts it on that curve',
        'the roof coefficient and the net on the roof',
      ),
    );
  }
  if (kind == WindBuildingKind.multiBayRoof && i.roofBays == null) {
    refusals.add(
      _missing(
        'WIND_BAY_CASE_NOT_SET',
        'which of the three several-bay cases the roof is',
        'figure (7-6) prints three: pitched both ways and sloping up both read '
            'the first bay from figure (7-3b), and sloping down reads -0.80 '
            'there; the bays after the first are -0.50 in all three',
        'the roof coefficient and the net on the roof',
      ),
    );
  }
  if (i.csEntered != null && i.csEntered! <= 0) {
    refusals.add(
      const WindRefusal(
        code: 'CS_NOT_POSITIVE',
        what: 'C_s, the structure coefficient',
        why:
            'C_s multiplies the pressure. A value of zero or less is not a '
            'small coefficient, it is not a coefficient: it would delete the '
            'wind from the design',
        clause: 'annex 7-A',
        page: '7-104',
        effect: 'q, and every pressure under it',
      ),
    );
  }
  if (i.csEntered == null) {
    refusals.add(
      WindRefusal(
        code: 'WIND_CS_NOT_ENTERED',
        what: 'C_s, the structure coefficient',
        why:
            'C_s is an input in this app and it is not computed. The annex '
            'prints 1.00 for three classes of building - ${annexExemptions(i)} '
            '- and the equation (a-1) for anything else, and the equation is '
            'not implemented here: its spectrum, Eq. (a-5a), is printed with '
            'the exponent 0.67, which on an 80 m concrete building gives '
            'C_s = 2.12, where the standard form of the same spectrum carries '
            '5/3 and gives about 1.03. One of the two is wrong and the print '
            'says 0.67, and a number that cannot be defended is not computed '
            'and then hedged: it is not computed. Enter the C_s the annex '
            'gives, and the page prints it as entered',
        clause: 'annex 7-A',
        page: '7-104 to 7-107',
        effect: 'q, and every pressure under it',
      ),
    );
  }
  if (i.exposure != null && i.heightM != null && i.heightM! > kTableTopM) {
    refusals.add(
      WindRefusal(
        code: 'K_ABOVE_TABLE',
        what: 'the exposure coefficient above 240 m',
        why:
            'table (7-3) stops at 240 m and the code prints no k above it. The '
            'app stops with it instead of carrying the last value upward, '
            'because a coefficient carried upward is a value nobody printed',
        clause: '7-5-3',
        page: '7-88',
        effect: 'k, and every pressure under it',
      ),
    );
  }

  if (refusals.isNotEmpty) {
    return WindResult(refusals: refusals, notes: notes);
  }

  // The chain, now that every input is in hand.
  final terrain = i.terrain!;
  final exposure = i.exposure!;
  final height = i.heightM!;
  // A typed speed governs where it is given; otherwise V is the table's row,
  // and the run says so. A number the engineer typed and a number the table
  // printed are two different claims, and a page that shows the second as if it
  // were the first is a page that hides which one the design used.
  final double? typedV = i.vTyped;
  if (typedV == null) {
    notes.add(
      'No speed is written: the run uses the speed table (7-1) prints, '
      '${i.site!.speedMps.toStringAsFixed(0)} m/s for ${i.site!.label}. Type '
      'the speed of the site on the site page to replace it.',
    );
  }
  final v = typedV ?? i.site!.speedMps;
  final ct = terrain.ct;
  var cs = i.csEntered!;
  if (cs < 1.0 - 1e-9) {
    notes.add(
      'C_s was entered as ${cs.toStringAsFixed(3)}. The annex prints '
      'C_s >= 1.00: the coefficient adds to the pressure or matches it and '
      'never reduces it, so the calculation uses 1.00 and the entered value is '
      'not used.',
    );
    cs = 1.0;
  }
  final q = basicPressure(vMps: v, ct: ct, cs: cs);

  final kExternalReading = kAt(zM: height, exposure: exposure);
  if (kExternalReading == null) {
    return WindResult(
      refusals: [
        _missing(
          'K_ABOVE_TABLE',
          'the exposure coefficient above 240 m',
          'table (7-3) stops at 240 m and prints no k above it',
          'k, and every pressure under it',
        ),
      ],
    );
  }
  final kExternal = kExternalReading.low;

  // The internal k, by one of the three routes 7-5-5 gives.
  double? zInternal;
  var internalBasis = '';
  if (i.internalHeightM != null) {
    zInternal = i.internalHeightM;
    internalBasis = 'entered directly';
  } else if (i.separatedStoreys) {
    final mean = topStoreyMeanLevel(i.storeyLevelsM);
    if (mean != null) {
      zInternal = mean;
      internalBasis =
          'the mean level of the top storey, 7-5-5-a: '
          '${mean.toStringAsFixed(2)} m';
    }
  } else {
    final mean = openingsMeanHeight(i.openingList);
    if (mean != null) {
      zInternal = mean;
      internalBasis =
          'the area-weighted mean height of the openings, Eq. (7-5): '
          '${mean.toStringAsFixed(2)} m';
    }
  }
  if (zInternal == null) {
    refusals.add(
      _missing(
        'WIND_INTERNAL_HEIGHT_NOT_SET',
        'the height the internal k is read at',
        'clause 7-5-5 reads the internal coefficient at the mean level of the '
            'storey for separated storeys, and elsewhere at the area-weighted '
            'mean height of the openings, Eq. (7-5). None of the three routes '
            'is filled in: no internal height, no storey levels, no opening '
            'areas',
        'the internal pressure, and the net on every surface',
      ),
    );
  }
  final kInternalReading = zInternal == null
      ? null
      : kAt(zM: zInternal, exposure: exposure);
  if (zInternal != null && kInternalReading == null) {
    refusals.add(
      _missing(
        'K_INTERNAL_ABOVE_TABLE',
        'the internal k at ${zInternal.toStringAsFixed(2)} m',
        'table (7-3) stops at 240 m and the internal height is above it',
        'the internal pressure, and the net on every surface',
      ),
    );
  }
  if (refusals.isNotEmpty) {
    return WindResult(refusals: refusals, notes: notes);
  }
  final kInternal = kInternalReading!.low;

  // C_i for the shape's own table.
  final ciValues = <double>[];
  final openings = i.openings!;
  final ciValue = kind!.isMultiBay ? openings.multiBay : openings.rectangular;
  if (ciValue == null) {
    refusals.add(
      WindRefusal(
        code: 'CI_CASE_NOT_IN_TABLE',
        what: 'the opening case on a several-bay roof',
        why:
            'table (7-5) prints four cases and the fifth - most openings on '
            'the windward and leeward faces together, -0.20 in table (7-4) - '
            'does not exist there. Applying it would be inventing a case the '
            'code does not hold for this roof',
        clause: 'table (7-5)',
        page: '7-92',
        effect: 'the internal pressure and the net',
      ),
    );
    return WindResult(refusals: refusals, notes: notes);
  }
  ciValues.add(ciValue);
  if (openings.hasBothSigns) ciValues.add(-ciValue);

  final surfaces = _surfacesFor(
    kind: kind,
    slopeDeg: i.roofSlopeDeg,
    roofBays: i.roofBays,
    ciValues: ciValues,
    kExternal: kExternal,
    kInternal: kInternal,
    q: q,
  );
  if (surfaces.isEmpty) {
    return WindResult(refusals: refusals, notes: notes);
  }

  // The total force on the building as a whole: the two external faces, and
  // the internal pressure cancels between them because it pushes on both.
  final area = i.exposedAreaM2!;
  final ward = surfaces.firstWhere((s) => s.surface == WindSurface.windward);
  final lee = surfaces.firstWhere((s) => s.surface == WindSurface.leeward);
  final drag = (ward.ce.low - lee.ce.low) * kExternal * q;
  final totalForce = drag.abs() * area;

  notes.add(
    'The internal pressure cancels in the total force on a closed building and '
    'does not cancel on a single surface. That is why the net on each face is '
    'computed with its own sign and the total is computed from the two '
    'external faces.',
  );
  notes.add(
    'Every number on this page is in kN and kN/m2. Chapter 7 is in kilonewtons '
    'throughout; the 1 kgf = 10 N simplification of annex 2-4 belongs to '
    'another chapter and is not used here.',
  );
  notes.add(
    'Clause 7-1 item 5, p. 7-82: whatever method a design uses, wind tunnel, '
    'dynamic analysis or this one, its effect on the building is never less '
    'than the load this code gives. The floor is on the total effect, not on '
    'one coefficient.',
  );

  // The total, shared out over the storeys the building has: a frame is solved
  // on these, and a page that printed the total alone left it a number.
  final distribution = windStoreyForces(
    totalKN: totalForce,
    levelsM: i.storeyLevelsM,
    exposure: exposure,
  );

  return WindResult(
    refusals: const [],
    notes: notes,
    path: WindPath(
      vMps: v,
      vReading: i.vTyped != null
          ? TableReading(
              low: v,
              high: v,
              table: 'typed by you',
              row: i.site?.label ?? '',
              column: 'V, m/s',
              note: i.site == null
                  ? 'no table row was picked'
                  : 'table (7-1) p.7-86 prints '
                        '${i.site!.speedMps.toStringAsFixed(0)} for '
                        '${i.site!.label}',
            )
          : i.site!.reading,
      ct: ct,
      ctReading: terrain.reading,
      cs: cs,
      csBasis: i.csEntered! < 1.0
          ? 'entered as ${i.csEntered!.toStringAsFixed(3)}, raised to 1.00 by '
                'the annex floor'
          : 'entered as ${i.csEntered!.toStringAsFixed(3)}',
      qKnm2: q,
      kExternal: kExternal,
      kExternalReading: kExternalReading,
      kInternal: kInternal,
      kInternalReading: kInternalReading,
      internalHeightBasis: internalBasis,
      surfaces: surfaces,
      totalForceKn: totalForce,
      exposedAreaM2: area,
      cfNote:
          'the total force is read from the two external faces, not from a C_f: '
          'the chapter prints a total-force coefficient for a fence, a chimney, '
          'a tower and a canopy, and none for an ordinary building',
      storeyForcesKN: distribution.forces,
      storeyLevelsM: distribution.levels,
      notes: notes,
    ),
  );
}

/// The four surfaces of the building, each with its coefficients and its net.
List<SurfacePressure> _surfacesFor({
  required WindBuildingKind kind,
  required double? slopeDeg,
  required WindRoofBays? roofBays,
  required List<double> ciValues,
  required double kExternal,
  required double kInternal,
  required double q,
}) {
  final out = <SurfacePressure>[];
  out.add(
    _pressures(
      surface: WindSurface.windward,
      ceValues: [ceReading('windward face', ceWindward)],
      ciValues: ciValues,
      k: kExternal,
      kInternal: kInternal,
      q: q,
      note: 'figure (7-2a) p. 7-90',
    ),
  );
  out.add(
    _pressures(
      surface: WindSurface.leeward,
      ceValues: [ceReading('leeward face', ceLeeward)],
      ciValues: ciValues,
      k: kExternal,
      kInternal: kInternal,
      q: q,
      note: 'figure (7-2a) p. 7-90',
    ),
  );
  out.add(
    _pressures(
      surface: WindSurface.side,
      ceValues: [
        ceReading(
          'side faces',
          ceSide,
          note:
              'the two faces parallel to the wind, not -0.50: a reader who '
              'uses the leeward value for a side face under-reads the suction '
              'by 28 percent',
        ),
      ],
      ciValues: ciValues,
      k: kExternal,
      kInternal: kInternal,
      q: q,
      note: 'figure (7-2a) p. 7-90',
    ),
  );

  switch (kind) {
    case WindBuildingKind.rectangular:
      out.add(
        _pressures(
          surface: WindSurface.roof,
          ceValues: [
            ceReading(
              'flat roof',
              ceRoofFlat,
              note:
                  'the largest suction on the building, and the figure draws '
                  'it rather than tabulating it',
            ),
          ],
          ciValues: ciValues,
          k: kExternal,
      kInternal: kInternal,
          q: q,
          note: 'figure (7-2a) p. 7-90',
        ),
      );
    case WindBuildingKind.pitchedRoof:
      final reading = pitchedRoofCe(slopeDeg: slopeDeg!);
      out.add(
        _pressures(
          surface: WindSurface.roof,
          ceValues: [reading, _flipped(reading)],
          ciValues: ciValues,
          k: kExternal,
      kInternal: kInternal,
          q: q,
          note:
              'the windward slope: the load is taken once as suction and '
              'once as pressure and the design is on the worse',
        ),
      );
      out.add(
        _pressures(
          surface: WindSurface.roofRest,
          ceValues: [
            ceReading(
              'leeward slope',
              -0.50,
              table: 'figure (7-3a)',
              page: '7-93',
              note:
                  'the leeward slope is a constant -0.50 and is not a '
                  'function of the slope',
            ),
          ],
          ciValues: ciValues,
          k: kExternal,
      kInternal: kInternal,
          q: q,
          note: 'figure (7-3a) p. 7-93',
        ),
      );
    case WindBuildingKind.singleSlopeUp:
      final reading = pitchedRoofCe(slopeDeg: slopeDeg!);
      out.add(
        _pressures(
          surface: WindSurface.roof,
          ceValues: [reading, _flipped(reading)],
          ciValues: ciValues,
          k: kExternal,
      kInternal: kInternal,
          q: q,
          note:
              'figure (7-4) p. 7-94: the roof that rises with the wind reads '
              'C_e from figure (7-3b) and is taken both ways',
        ),
      );
    case WindBuildingKind.singleSlopeDown:
      out.add(
        _pressures(
          surface: WindSurface.roof,
          ceValues: [
            ceReading(
              'roof falling with the wind',
              -0.80,
              table: 'figure (7-5)',
              page: '7-94',
              note:
                  'a constant on the figure, not a function of the slope: '
                  'the same slope gives -0.80 here and a curve on a roof that '
                  'rises with the wind',
            ),
          ],
          ciValues: ciValues,
          k: kExternal,
      kInternal: kInternal,
          q: q,
          note: 'figure (7-5) p. 7-94',
        ),
      );
    case WindBuildingKind.multiBayRoof:
      final first = switch (roofBays!) {
        WindRoofBays.bothSlopes ||
        // No `?? 0`: a roof whose slope nobody stated is not a flat roof. The
        // slope moves C_e in both directions on figure (7-3b), so zero is wrong
        // in a direction nobody chose. Refused by name, like the two slopes
        // above, which already read the value without a fallback.
        // Guarded above: a several-bay roof whose first bay rises with the
        // wind is refused by name before it reaches here when the slope is not
        // stated. No `?? 0`: a roof whose slope nobody stated is not a flat
        // roof, and the coefficient moves both ways with it.
        WindRoofBays.up => pitchedRoofCe(slopeDeg: slopeDeg!),
        WindRoofBays.down => ceReading(
          'first bay, roof falling',
          -0.80,
          table: 'figure (7-6)',
          page: '7-95',
        ),
      };
      out.add(
        _pressures(
          surface: WindSurface.roof,
          ceValues: roofBays == WindRoofBays.down
              ? [first]
              : [first, _flipped(first)],
          ciValues: ciValues,
          k: kExternal,
      kInternal: kInternal,
          q: q,
          note:
              'figure (7-6) p. 7-95: the first bay is the only one that '
              'varies',
        ),
      );
      out.add(
        _pressures(
          surface: WindSurface.roofRest,
          ceValues: [
            ceReading(
              'every bay after the first',
              -0.50,
              table: 'figure (7-6)',
              page: '7-95',
              note:
                  'a constant -0.50 whatever the bays are and whatever their '
                  'slope: a reader who designs every bay on the first one '
                  'overloads the inner bays',
            ),
          ],
          ciValues: ciValues,
          k: kExternal,
      kInternal: kInternal,
          q: q,
          note: 'figure (7-6) p. 7-95',
        ),
      );
  }
  return out;
}

/// The same coefficient taken the other way: the other sign of the same
/// number, which is what "once suction and once pressure" means.
TableReading _flipped(TableReading r) => TableReading(
  low: -r.high,
  high: -r.low,
  table: r.table,
  row: r.row,
  column: '${r.column}, taken the other way',
  page: r.page,
  note:
      'the same roof read as pressure instead of suction; the design takes '
      'the worse of the two',
);

/// One surface, with a net for every combination of its C_e and its C_i.
SurfacePressure _pressures({
  required WindSurface surface,
  required List<TableReading> ceValues,
  required List<double> ciValues,
  required double k,
  required double kInternal,
  required double q,
  required String note,
}) {
  final pe = [for (final c in ceValues) c.low * k * q];
  // The inside reads its own height: 7-5-5, and the coefficient the run
  // computed for it. Using the outside's here made the windward net 7.3 per
  // cent low on a 12 m building in exposure A, which is the unsafe side.
  final pi = [for (final c in ciValues) c * kInternal * q];
  final nets = <double>[
    for (final c in ceValues)
      for (final ci in ciValues)
        netOnSurface(ce: c.low, ci: ci, k: k, kInternal: kInternal, q: q),
  ];
  return SurfacePressure(
    surface: surface,
    ceValues: ceValues,
    ciValues: ciValues,
    peValues: pe,
    piValues: pi,
    netValues: nets,
    note: note,
  );
}
