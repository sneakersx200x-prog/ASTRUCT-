// The workbook's own material tables: the mortar mixes and the brick types the
// takeoff multiplies by.
//
// Read from `جداول Tables` B146:G157 of b501t1d4c_gk-fix.xlsx on 2026-12-25,
// through the old app's `engineering_core`. They are tables, not decisions: the
// density, the module and the cement content of a brick or a mortar are the
// sheet's numbers, and nothing here is recalled or rounded.
//
// A brick and a mortar are stored by [id], not by their label: a label is what
// a screen prints and can be translated, and a key that moves when the wording
// does is a project that loses its brick the first time a word changes.

/// A mortar mix from `جداول Tables` B155:D157.
class MortarMix {
  const MortarMix(this.id, this.label, this.cementKgM3, this.sandM3PerM3);

  /// The stable key a project stores.
  final String id;

  /// The ratio as the sheet writes it, 1:3. Not a word, so it is not translated.
  final String label;
  final double cementKgM3;
  final double sandM3PerM3;

  /// 1:3, 445 kg/m3 cement and 0.953 m3 sand. Row 155.
  static const MortarMix oneToThree = MortarMix('1:3', '1:3', 445, 0.953);

  /// 1:4, 356 kg/m3 and 1.016 m3. Row 156. His file's masonry mortar.
  static const MortarMix oneToFour = MortarMix('1:4', '1:4', 356, 1.016);

  /// 1:6, 254 kg/m3 and 1.089 m3. Row 157.
  static const MortarMix oneToSix = MortarMix('1:6', '1:6', 254, 1.089);

  static const List<MortarMix> all = <MortarMix>[
    oneToThree,
    oneToFour,
    oneToSix,
  ];

  static MortarMix? byId(String id) {
    for (final m in all) {
      if (m.id == id) return m;
    }
    return null;
  }
}

/// Cement mortar's density, kN/m3.
///
/// ECP 201/2012 table (1-3) «الأوزان النوعية للمواد المختلفة», printed p.20,
/// under «المونة»: مونة الأسمنت 21 kN/m3 (2100 kg/m3). The rows beside it are
/// lime 18, cement-and-lime 19, gypsum 14-18 and bitumen-with-sand 17, so the
/// cement figure is the one a wall's plaster and bedding are weighed with when
/// the mix is cement; a lime mix is 19 and a gypsum mix is 14-18.
///
/// Read on the page image, 2026-12-27. The PDF is a scan with no text layer,
/// so the row was read from the picture, not from extracted text.
const double kMortarDensityKnM3 = 21;

/// Reinforced concrete's density, kN/m3.
///
/// ECP 201/2012 table (1-3) «الأوزان النوعية للمواد المختلفة», printed p.17,
/// under «أولا: مواد البناء / الخرسانة المسلحة»: خرسانة مسلحة بركام سليسى 25
/// kN/m3 (2500 kg/m3), and the dolomite-aggregate row beside it also 25. The
/// plain concrete rows below them are 22 for both aggregates, so the reinforced
/// figure is the one a slab, beam, column or footing is weighed with.
///
/// Read on the page image, 2026-12-27. The PDF is a scan with no text layer, so
/// the row was read from the picture, not from extracted text. The table's first
/// page is printed p.17 (PDF 37); p.18 is aggregate and stone, p.19 masonry,
/// p.20 mortar and timber.
const double kReinforcedConcreteDensityKnM3 = 25;

/// A brick from `جداول Tables` B146:G151.
///
/// The sheet names its three size columns length, width and height and puts
/// them in D, E and F; the module is `(length+joint)*(width+joint)*(height+joint)`
/// whichever order they are multiplied in.
class BrickType {
  const BrickType({
    required this.id,
    required this.label,
    required this.densityKnM3,
    required this.lengthMm,
    required this.widthMm,
    required this.heightMm,
    required this.jointMm,
  });

  /// The stable key a project stores.
  final String id;

  /// The name a screen prints. English here; the dictionary carries the Arabic.
  final String label;

  final double densityKnM3;
  final double lengthMm;
  final double widthMm;
  final double heightMm;
  final double jointMm;

  /// Module volume in mm3, joint included.
  double get moduleMm3 =>
      (lengthMm + jointMm) * (widthMm + jointMm) * (heightMm + jointMm);

  /// Bricks in one cubic metre of wall, joint included, no waste.
  double get bricksPerM3 => 1e9 / moduleMm3;

  /// The brick's own solid volume over its module: what is brick, not mortar.
  double get solidFraction => lengthMm * widthMm * heightMm / moduleMm3;

  /// Row 146. His file's external wall brick, solid.
  ///
  /// 18 kN/m3 is the standard density of solid clay brickwork. It is NOT from
  /// table (1-3): that table has one clay row, «طوب طفلي مثقب (تبعاً لنسبة
  /// الفراغات) 12-15» printed p.19, and it is the perforated kind. A solid clay
  /// brick is not covered by the table at all, so this number says what it is -
  /// a trade figure, not a clause figure - rather than borrowing the lime-sand
  /// 18.5 printed beside the clay rows and pretending it came from the page.
  static const BrickType red25x12x6 = BrickType(
    id: 'red_25x12x6',
    label: 'Red brick 25x12x6',
    densityKnM3: 18,
    lengthMm: 250,
    widthMm: 120,
    heightMm: 60,
    jointMm: 10,
  );

  /// Row 147.
  static const BrickType solidCement20x10x6 = BrickType(
    id: 'solid_cement_20x10x6',
    label: 'Solid cement 20x10x6',
    densityKnM3: 20,
    lengthMm: 200,
    widthMm: 100,
    heightMm: 60,
    jointMm: 10,
  );

  /// Row 148.
  static const BrickType hollow40x20x20 = BrickType(
    id: 'hollow_40x20x20',
    label: 'Hollow 40x20x20',
    densityKnM3: 13,
    lengthMm: 400,
    widthMm: 200,
    heightMm: 200,
    jointMm: 10,
  );

  /// The perforated clay brick of table (1-3), printed p.19: «طوب طفلي مثقب
  /// (تبعاً لنسبة الفراغات) 12-15».
  ///
  /// The table gives a range because the density follows the void ratio, and
  /// the app does not ask for the void ratio. The top of the range is taken, so
  /// a wall weighed with this brick is never lighter than the table allows, and
  /// the fact that it is the top of a range is on the row rather than in
  /// somebody's head.
  static const BrickType perforatedClay25x12x6 = BrickType(
    id: 'perforated_clay_25x12x6',
    label: 'Perforated clay 25x12x6',
    densityKnM3: 15,
    lengthMm: 250,
    widthMm: 120,
    heightMm: 60,
    jointMm: 10,
  );

  /// Table (1-3) printed p.19, «طوب جيري رملي مصمت 18.5».
  static const BrickType limeSandSolid25x12x6 = BrickType(
    id: 'lime_sand_solid_25x12x6',
    label: 'Lime sand solid 25x12x6',
    densityKnM3: 18.5,
    lengthMm: 250,
    widthMm: 120,
    heightMm: 60,
    jointMm: 10,
  );

  /// Row 149.
  static const BrickType hollow40x10x20 = BrickType(
    id: 'hollow_40x10x20',
    label: 'Hollow 40x10x20',
    densityKnM3: 13,
    lengthMm: 400,
    widthMm: 100,
    heightMm: 200,
    jointMm: 10,
  );

  /// Row 150.
  static const BrickType aac60x20x25 = BrickType(
    id: 'aac_60x20x25',
    label: 'AAC 60x20x25',
    densityKnM3: 7,
    lengthMm: 600,
    widthMm: 250,
    heightMm: 200,
    jointMm: 3,
  );

  /// Row 151. His file's internal wall brick.
  static const BrickType hollowRed25x12x12 = BrickType(
    id: 'hollow_red_25x12x12',
    label: 'Hollow red 25x12x12',
    densityKnM3: 12,
    lengthMm: 250,
    widthMm: 120,
    heightMm: 120,
    jointMm: 10,
  );

  static const List<BrickType> all = <BrickType>[
    red25x12x6,
    perforatedClay25x12x6,
    limeSandSolid25x12x6,
    solidCement20x10x6,
    hollow40x20x20,
    hollow40x10x20,
    aac60x20x25,
    hollowRed25x12x12,
  ];

  static BrickType? byId(String id) {
    for (final b in all) {
      if (b.id == id) return b;
    }
    return null;
  }
}

/// Cement bag mass, kg. `جداول Tables`!C105. One bag is 50 kg everywhere in the
/// sheet, and the bill's bag count divides by it.
const double cementBagKg = 50;

/// The brick waste the sheet applies. `جداول Tables`!C88.
const double brickWastePercentFromSheet = 5;

/// The concrete waste the sheet applies inside V_conc_w. `جداول Tables`!C82.
const double concreteWastePercentFromSheet = 3;
