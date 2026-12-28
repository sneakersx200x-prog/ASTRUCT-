// What a combined footing is designed from.
//
// It sat inside the engine that consumes it, which meant the project object
// that holds it had to import a design to name its own field. The class is an
// input, so it lives with the inputs.

class CombinedFootingInput {
  const CombinedFootingInput({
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
    // The two soil numbers are the site's and no project shares them. A default
    // here is not a starting point an engineer edits: it is a footing designed
    // on soil nobody measured, and the rigidity gate would print a verdict on
    // it. They are required, and a footing without them is not a design.
    this.eSoilKnm2,
    this.kSoilKnm3,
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
    // 6-7-3-2-ب compares 1.75/beta with «متوسط المسافة بين أي عمود والأعمدة
    // المجاورة له في الاتجاهين». That is not the spacing between this footing's
    // own two columns, which is `spacingMm`: one is a property of the grid, the
    // other of the pair. Null until the project holds it, and then the second
    // condition is undecided rather than answered with the wrong quantity.
    this.adjacentSpacingMm,
    this.concreteDensity = 25,
    this.ecKnm2 = 24100,
    this.a1MaxMm = 9000,
  });

  final double p1Kn, p2Kn, spacingMm;
  final double c1xMm, c1yMm, c2xMm, c2yMm;
  final double gammaF;
  /// The soil's own two numbers, and they are not interchangeable: E_soil,
  /// kN/m2, is the modulus of [6-60a], and K, kN/m3, is the Winkler modulus of
  /// [6-60b].
  final double? eSoilKnm2, kSoilKnm3;

  /// The average spacing from a column to its neighbours in both directions,
  /// mm. Null when the project does not hold it.
  final double? adjacentSpacingMm;

  /// The allowable bearing pressure from the soil report, and the two grades.
  /// Null when the project has not entered them, and then there is no design.
  final double? qAllKnm2;
  final double? fcu;
  final double? fy;

  /// What this input is missing, named one at a time.
  List<String> get missing => [
    if (qAllKnm2 == null) 'the allowable bearing pressure from the soil report',
    if (eSoilKnm2 == null) 'the soil modulus E_soil from the soil report',
    if (kSoilKnm3 == null) 'the Winkler modulus K from the soil report',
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
    double? p1Kn,
    double? p2Kn,
    double? spacingMm,
    double? c1xMm,
    double? c1yMm,
    double? c2xMm,
    double? c2yMm,
    double? qAllKnm2,
    double? eSoilKnm2,
    double? kSoilKnm3,
    double? fcu,
    double? fy,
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
    double? adjacentSpacingMm,
  }) => CombinedFootingInput(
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
    kSoilKnm3: kSoilKnm3 ?? this.kSoilKnm3,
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
    adjacentSpacingMm: adjacentSpacingMm ?? this.adjacentSpacingMm,
    concreteDensity: concreteDensity,
    ecKnm2: ecKnm2,
    a1MaxMm: a1MaxMm,
  );
}
