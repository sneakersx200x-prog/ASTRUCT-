// What a combined footing is designed from.
//
// It sat inside the engine that consumes it, which meant the project object
// that holds it had to import a design to name its own field. The class is an
// input, so it lives with the inputs.

class CombinedFootingInput {
  const CombinedFootingInput({
    required this.dead1Kn,
    required this.dead2Kn,
    this.p1Kn = 1500,
    this.p2Kn = 1500,
    this.spacingMm = 5000,
    this.c1xMm = 500,
    this.c1yMm = 500,
    this.c2xMm = 500,
    this.c2yMm = 500,
    this.gammaF = 1.4,
    // No defaults for the three the project holds. 200 kN/m² was the app's own
    // bearing pressure and it sized and drew the footing: a combined footing is
    // a drawn element, so an assumed capacity here is an assumption a man will
    // build from. 30 and 400 were one project's grades.
    this.qAllKnm2,
    // E_soil had 20000 kN/m2 written into it, the app's own number. It is the
    // number that decides whether the footing is rigid or flexible - which
    // analysis the whole design then runs - so a default here is an assumption a
    // man builds from, the same as an assumed bearing pressure. Null is "not
    // measured", and the design refuses and names it.
    this.eSoilKnm2,
    // The subgrade modulus of the spring model. It is this engine's own model
    // and not a symbol of 6-7-3: the clause's [6-60b] is written on E_soil, and
    // nothing in the printed clause is a k_s.
    this.kSoilKnm3 = 20000,
    this.fcu,
    this.fy,
    this.gammaC = 1.5,
    this.columnType = 1,
    this.thicknessMm = 800,
    this.widthMm = 2000,
    this.coverMm = 75,
    this.bottomBarMm = 16,
    this.topBarMm = 16,
    this.strap = false,
    this.strapWidthMm = 400,
    this.strapDepthMm = 900,
    this.minThicknessMm = 300,
    this.concreteDensity = 25,
    this.ecKnm2 = 24100,
    this.a1MaxMm = 9000,
  });

  /// Each column's service dead axial at its base, kN, positive downwards: the
  /// number the seismic combination 0.90 D - Ev needs for that column, and the
  /// one the footing's own equilibrium was missing.
  ///
  /// Required and nullable, like the single footing's: null is "not held", never
  /// zero. The combined footing's input is typed on a screen and not read from a
  /// column design, so a project that has not entered them says so instead of
  /// carrying two zeros that pass for a dead load.
  final double? dead1Kn;
  final double? dead2Kn;

  final double p1Kn, p2Kn, spacingMm;
  final double c1xMm, c1yMm, c2xMm, c2yMm;
  final double gammaF;
  /// The soil's modulus of elasticity, kN/m2, from a plate load test or the
  /// soil report. Null when it was not measured, and then there is no
  /// classification of rigid against flexible and no design.
  final double? eSoilKnm2;

  /// The subgrade modulus of the spring model, kN/m3. This engine's own model,
  /// not a symbol the clause prints.
  final double kSoilKnm3;

  /// The allowable bearing pressure from the soil report, and the two grades.
  /// Null when the project has not entered them, and then there is no design.
  final double? qAllKnm2;
  final double? fcu;
  final double? fy;

  /// What this input is missing, named one at a time.
  List<String> get missing => [
    if (qAllKnm2 == null) 'the allowable bearing pressure from the soil report',
    if (eSoilKnm2 == null)
      'the soil modulus E_soil, measured by a plate load test or read off the '
          'soil report',
    if (fcu == null) 'the concrete grade f_cu',
    if (fy == null) 'the steel grade f_y',
  ];

  /// The concrete partial factor, gamma_c of the resistance equations. It was
  /// 1.5 written into each expression.
  final double gammaC;

  /// The column's position on the footing: 1 interior, 2 edge, 3 corner. It
  /// selects alpha in 4-46-a of 4-2-2-3, which was a const 4 before.
  final int columnType;
  final double thicknessMm, widthMm, coverMm, bottomBarMm, topBarMm;
  final bool strap;
  final double strapWidthMm, strapDepthMm, minThicknessMm;
  final double concreteDensity, ecKnm2, a1MaxMm;

  /// The same footing with some numbers replaced. The screen edits one field at
  /// a time and the engine takes a whole input, so every edit comes through
  /// here.
  CombinedFootingInput copyWith({
    double? dead1Kn,
    double? dead2Kn,
    double? p1Kn,
    double? p2Kn,
    double? spacingMm,
    double? c1xMm,
    double? c1yMm,
    double? c2xMm,
    double? c2yMm,
    double? qAllKnm2,
    double? fcu,
    double? fy,
    double? eSoilKnm2,
    int? columnType,
    double? thicknessMm,
    double? widthMm,
    double? minThicknessMm,
    double? coverMm,
    double? bottomBarMm,
    double? topBarMm,
    bool? strap,
    double? strapWidthMm,
    double? strapDepthMm,
  }) => CombinedFootingInput(
    dead1Kn: dead1Kn ?? this.dead1Kn,
    dead2Kn: dead2Kn ?? this.dead2Kn,
    p1Kn: p1Kn ?? this.p1Kn,
    p2Kn: p2Kn ?? this.p2Kn,
    spacingMm: spacingMm ?? this.spacingMm,
    c1xMm: c1xMm ?? this.c1xMm,
    c1yMm: c1yMm ?? this.c1yMm,
    c2xMm: c2xMm ?? this.c2xMm,
    c2yMm: c2yMm ?? this.c2yMm,
    gammaF: gammaF,
    qAllKnm2: qAllKnm2 ?? this.qAllKnm2,
    eSoilKnm2: eSoilKnm2 ?? this.eSoilKnm2,
    kSoilKnm3: kSoilKnm3,
    fcu: fcu ?? this.fcu,
    fy: fy ?? this.fy,
    gammaC: gammaC,
    columnType: columnType ?? this.columnType,
    thicknessMm: thicknessMm ?? this.thicknessMm,
    widthMm: widthMm ?? this.widthMm,
    coverMm: coverMm ?? this.coverMm,
    bottomBarMm: bottomBarMm ?? this.bottomBarMm,
    topBarMm: topBarMm ?? this.topBarMm,
    strap: strap ?? this.strap,
    strapWidthMm: strapWidthMm ?? this.strapWidthMm,
    strapDepthMm: strapDepthMm ?? this.strapDepthMm,
    minThicknessMm: minThicknessMm ?? this.minThicknessMm,
    concreteDensity: concreteDensity,
    ecKnm2: ecKnm2,
    a1MaxMm: a1MaxMm,
  );
}
