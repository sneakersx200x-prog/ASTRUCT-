// What a seismic design is given.
//
// The soil class, the spectral type, the importance group, the structural
// system and its ductility, the period source, the storeys and the input object
// itself. They sat inside the engine, so the project object that holds them had
// to import a design to name its own fields. The engine re-exports them, so
// every reader resolves exactly where it did.
/// Table (8-3) p.123: the soil class. The type (1) and type (2) rows of the
/// same class are different numbers - class C has T_C 0.25 in type (1) and 0.6
/// in type (2) - so the type is a key, not a detail.
enum SoilClass { a, b, c, d, e }

/// Clause 8-4-2-1-3 p.120: type (1) for the whole country, type (2) for the
/// Mediterranean coast within 40 km. The print says "both" for the coast and
/// the figure's title gives type (2) to the coast alone; a coastal site is run
/// on both and the worse one is reported.
enum SpectralType { type1, type2 }

/// Table (8-9) p.149. It sets the importance factor and, from table (8-10)
/// p.154, the drift multiplier - one answer, two numbers.
enum ImportanceGroup { i, ii, iii, iv }

/// The building's use. It sets psi_EI for the seismic mass (table 8-7 p.134)
/// and alpha for the combination (203 p.3-3). The two lists split the same way,
/// so one answer feeds both - and neither has a default: alpha 0.25 on a
/// hospital halves the live load in the seismic combination.
enum BuildingUse { residential, general, longTerm }

/// Table (8-8) p.155, one value per row of the table. Only the moment frames
/// row has two levels, and only that row asks the ductility question.
enum StructuralSystem {
  bearingWallsRcShearWalls(4.5, 'حوائط حاملة — حوائط قص خرسانة مسلحة'),
  bearingWallsReinforcedMasonry(3.5, 'حوائط حاملة — مباني مسلحة'),
  bearingWallsUnreinforcedMasonry(2.0, 'حوائط حاملة — مباني غير مسلحة'),
  simpleFramesRcShearFrames(5.0, 'إطارات بسيطة — إطارات قص خرسانة مسلحة'),
  simpleFramesReinforcedMasonryWalls(4.5, 'إطارات بسيطة — حوائط مباني مسلحة'),
  simpleFramesBracedFrames(4.5, 'إطارات بسيطة — إطارات بشكالات'),
  momentFrames(null, 'إطارات فراغية مقاومة للعزوم'),
  dualSystemRigidityShare(6.0, 'نظام مركب — حالة 1 (مشاركة بالجساءة)'),
  dualSystemWallsAloneOrFramesQuarter(5.0, 'نظام مركب — حالتا 2 و3'),
  latticeTowers(3.0, 'أبراج شبكية'),
  minaretsChimneysSilos(3.5, 'مآذن ومداخن وصوامع');

  const StructuralSystem(this.r, this.label);

  /// R from table (8-8) p.155, or null where the row has two levels and the
  /// ductility decides between them.
  final double? r;
  final String label;

  bool get hasDuctilityLevels => this == StructuralSystem.momentFrames;
}

/// The three states of a frame's detailing. 201's table (8-8) prints two
/// (adequate 7.0, limited 5.0); 203 6-8-2-1 p.6-81 adds the third, a frame
/// that meets neither set of rules, at 0.85 of the limited value.
enum DuctilityLevel { adequate, limited, belowLimited }

/// Where the fundamental period came from. A code formula (annex 8-b) carries
/// no modal mass; a period out of an analysis is only admissible with the
/// participating mass of clause 8-4-2-6 p.126.
enum PeriodSource { codeFormula, analysis }

/// Table (8-4) p.123: the damping correction and the construction type. η_v is
/// the column the vertical spectrum multiplies by (eqs 8-6 to 8-9, p.124), and
/// with the structural system it also picks C_t of annex (8-B) p.156.
///
/// It is an input and not a constant. Until 29 December the engine passed the
/// drift ν of table (8-10) - 0.40 - where this column prints 0.70 for
/// reinforced concrete, so E_v came out at 57% of its printed size and the
/// stability factors came out higher than the code's. A number whose row is a
/// property of the building is a question for the building.
enum StructuralMaterial {
  steelWelded(1.20, 1.00),
  steelBolted(1.05, 0.75),
  reinforcedConcrete(1.00, 0.70),
  prestressedConcrete(1.05, 0.75),
  reinforcedMasonryWalls(0.95, 0.65);

  const StructuralMaterial(this.eta, this.etaV);
  final double eta;
  final double etaV;
}

/// Table (8-3) p.123, one row.
class SoilFactors {
  const SoilFactors(this.s, this.tb, this.tc, this.td);
  final double s;
  final double tb;
  final double tc;
  final double td;

  @override
  String toString() => 'S = $s · T_B = $tb · T_C = $tc · T_D = $td';
}

/// One storey: its height, its permanent and live loads, and the elastic drift
/// the analysis gave it. The drift is nullable because the module does not run
/// an analysis: without it theta is not computed, and a run without theta is
/// not a seismic design (8-8-2-2 p.150-151).
class SeismicStorey {
  const SeismicStorey({
    required this.heightM,
    required this.deadKN,
    required this.liveKN,
    this.elasticDriftM,
  });

  final double heightM;
  final double deadKN;
  final double liveKN;

  /// d_e at this storey from the design spectrum analysis, clause 8-7-4
  /// p.146. The design displacement is 0.7 R d_e - eq (8-25).
  final double? elasticDriftM;
}

/// Everything the module reads. Every field the user must answer is nullable:
/// a null is a question the screen still has to ask, and the run stops on it
/// with the clause that asked it. Nothing here defaults to zero or false.
class SeismicInput {
  const SeismicInput({
    this.place,
    this.agG,
    this.spectralType,
    this.nearMediterraneanCoast = false,
    this.southOfSafagaWithin40Km = false,
    this.soil,
    this.importance,
    this.use,
    this.system,
    this.ductility,
    this.material = StructuralMaterial.reinforcedConcrete,
    this.flatSlabInSystem = false,
    this.storeys = const [],
    this.storeyRowsGap,
    this.storeyRowsGapEn,
    this.storeysDropped = const [],
    this.planLengthM,
    this.planWidthM,
    this.regularInPlan,
    this.regularInElevation,
    this.periodSource = PeriodSource.codeFormula,
    this.analysisPeriodS,
    this.participatingMassRatio,
    this.baseIsolated = false,
    this.frictionCoefficient,
    this.requiredOverturningFactor,
    this.requiredSlidingFactor,
    this.separateModels = false,
    this.driftLimitFixedElements = false,
  });

  /// A place the table (8-2-b) p.119 names. Null with [agG] null is a stop.
  final String? place;

  /// a_g in g, when the place is not in the table and the user read the map
  /// (figure 8-1 p.118). The table's value wins when [place] is found.
  final double? agG;

  final SpectralType? spectralType;
  final bool nearMediterraneanCoast;
  final bool southOfSafagaWithin40Km;
  final SoilClass? soil;
  final ImportanceGroup? importance;
  final BuildingUse? use;
  final StructuralSystem? system;
  final DuctilityLevel? ductility;

  /// Table (8-4) p.123: the construction type. It sets eta_v of the vertical
  /// spectrum (0.70 reinforced concrete, 1.00 welded steel, 0.75 riveted or
  /// bolted steel and prestressed concrete, 0.65 reinforced masonry) and, with
  /// [system], C_t of annex (8-B) p.156.
  ///
  /// The default is reinforced concrete, the type this app designs - a default
  /// that is a printed row of the table, not a zero and not a guess.
  final StructuralMaterial material;

  /// A flat slab inside a frame of adequate ductility is refused by 6-8-2-3
  /// p.6-86: "not permitted", not "less preferred".
  final bool flatSlabInSystem;

  final List<SeismicStorey> storeys;

  /// Why the storey table cannot be read as it stands: a row whose height, dead
  /// load or live load was never entered. A missing number is not a zero - a
  /// dead load of zero is a storey that does not exist, and the weight and the
  /// base shear come out short - so the run refuses instead of summing it. A
  /// row that says 0 in so many words is a stated zero and passes.
  final String? storeyRowsGap;

  /// The same sentence in English, carried beside the Arabic rather than
  /// translated when it is printed.
  ///
  /// The line is built when the input is read and printed by the plate that
  /// comes later, in a language that plate chose. A line built in the page's
  /// language would print Arabic on an English sheet.
  final String? storeyRowsGapEn;

  /// The rows [storeyRowsGap] is about, as they were read: height, dead, live,
  /// drift, each null where nothing was entered. They stay out of [storeys] so
  /// no sum ever carries a zero, but the page puts them back on screen to be
  /// completed instead of losing what was typed in them.
  final List<List<double?>> storeysDropped;

  /// L in the direction of the analysis, for the accidental eccentricity
  /// e_ai = 0.05 L (eq 8-15 p.135).
  final double? planLengthM;

  /// B in the direction of the force, the lever arm of the resisting moment in
  /// the overturning check.
  final double? planWidthM;

  /// Clause 8-6-3-2 and 8-6-3-3 pp.129-131. Unknown is not "regular": the
  /// simplified method is forbidden on an irregular building (8-7-3-2-1 p.136).
  final bool? regularInPlan;
  final bool? regularInElevation;

  final PeriodSource periodSource;
  final double? analysisPeriodS;

  /// Clause 8-4-2-6 p.126: the period used in the design spectrum must carry
  /// more than 90% of the mass. Required when the period comes from an
  /// analysis, because that is the only case where the number can be checked.
  final double? participatingMassRatio;

  /// Clause 8-4-2-5 item 3 p.126: the design spectrum is not sufficient for a
  /// base-isolated or damped structure.
  final bool baseIsolated;

  /// Sliding: the friction coefficient between the base and the soil. The code
  /// asks for the check (8-8-2-4 p.151) and does not print a value.
  final double? frictionCoefficient;

  /// The acceptance factors. The code requires equilibrium under the 8-5
  /// combinations and prints no factor in the pages read, so a factor is the
  /// user's, and a check without one is not a pass.
  final double? requiredOverturningFactor;
  final double? requiredSlidingFactor;

  /// Clause 8-7-3-2-4 item 4 p.139: 1.2 instead of 0.6 in the torsional
  /// amplification when the two directions are modelled separately.
  final bool separateModels;

  /// Clause 8-8-3-2 p.154: 0.010 h for structures whose non-structural
  /// elements are fixed so they cannot interact, 0.0075 h otherwise.
  final bool driftLimitFixedElements;
}

/// A gate: a limit the chapter states, the clause and page that state it, and
/// what the screen says. A gate stops the run; it is not a warning.
