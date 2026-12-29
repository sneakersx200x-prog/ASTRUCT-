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

/// Where one number in these tables came from.
///
/// The file's header says the whole table was read from `جداول Tables`, and that
/// is true of the file and false of every row: the row's own number is what an
/// engineer has to open, and until now it lived in a comment beside the row -
/// written by hand, tied to nothing, and never printed. A comment is not a
/// source: it cannot be read by a screen, it cannot be tested, and it does not
/// move when the row does.
///
/// So a row carries its source. A row from the workbook names the sheet row it
/// came from; a row the code decides names the clause and the page. There is no
/// third kind: a number with no source is a number nobody can check, and the
/// test in `test/engine/material_sources_test.dart` refuses one.
class MaterialSource {
  const MaterialSource.sheet(this.sheetRow, {this.conflictsWith})
      : clause = null,
        page = null;

  const MaterialSource.code(this.clause, this.page)
      : sheetRow = null,
        conflictsWith = null;

  /// The row in `جداول Tables`, when the number is the workbook's.
  final int? sheetRow;

  /// The clause and page, when the number is the code's.
  final String? clause;
  final String? page;

  /// What the code says when the workbook and the code disagree, written out so
  /// the disagreement reaches the screen instead of being resolved in silence.
  /// The number stays the workbook's: the app reports the sheet, it does not
  /// overrule the file the engineer is working from.
  final String? conflictsWith;

  bool get fromSheet => sheetRow != null;

  /// The words a screen prints beside the number.
  String get label => fromSheet
      ? 'Sheet row $sheetRow'
      : 'Cl $clause, p.$page';
}

/// A mortar mix from `جداول Tables` B155:D157.
class MortarMix {
  const MortarMix(this.id, this.label, this.cementKgM3, this.sandM3PerM3, this.source);

  /// The stable key a project stores.
  final String id;

  /// The ratio as the sheet writes it, 1:3. Not a word, so it is not translated.
  final String label;
  final double cementKgM3;
  final double sandM3PerM3;

  /// The sheet row this mix was read from.
  final MaterialSource source;

  /// 1:3, 445 kg/m3 cement and 0.953 m3 sand. Row 155.
  static const MortarMix oneToThree = MortarMix('1:3', '1:3', 445, 0.953, MaterialSource.sheet(155));

  /// 1:4, 356 kg/m3 and 1.016 m3. Row 156. His file's masonry mortar.
  static const MortarMix oneToFour = MortarMix('1:4', '1:4', 356, 1.016, MaterialSource.sheet(156));

  /// 1:6, 254 kg/m3 and 1.089 m3. Row 157.
  static const MortarMix oneToSix = MortarMix('1:6', '1:6', 254, 1.089, MaterialSource.sheet(157));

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
    required this.source,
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

  /// The sheet row this brick was read from.
  final MaterialSource source;

  /// Module volume in mm3, joint included.
  double get moduleMm3 =>
      (lengthMm + jointMm) * (widthMm + jointMm) * (heightMm + jointMm);

  /// Bricks in one cubic metre of wall, joint included, no waste.
  double get bricksPerM3 => 1e9 / moduleMm3;

  /// The brick's own solid volume over its module: what is brick, not mortar.
  double get solidFraction => lengthMm * widthMm * heightMm / moduleMm3;

  /// Row 146. His file's external wall brick.
  static const BrickType red25x12x6 = BrickType(
    id: 'red_25x12x6',
    label: 'Red brick 25x12x6',
    densityKnM3: 18,
    lengthMm: 250,
    widthMm: 120,
    heightMm: 60,
    jointMm: 10,
    source: MaterialSource.sheet(146,
        conflictsWith: 'ECP 201 p.19 gives 12-15 kN/m3 for hollow clay; the sheet says 18'),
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
    source: MaterialSource.sheet(147),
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
    source: MaterialSource.sheet(148),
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
    source: MaterialSource.sheet(149),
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
    source: MaterialSource.sheet(150),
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
    source: MaterialSource.sheet(151),
  );

  static const List<BrickType> all = <BrickType>[
    red25x12x6,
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
const MaterialSource cementBagSource = MaterialSource.sheet(105);

/// The brick waste the sheet applies. `جداول Tables`!C88.
const double brickWastePercentFromSheet = 5;
const MaterialSource brickWasteSource = MaterialSource.sheet(88);

/// The concrete waste the sheet applies inside V_conc_w. `جداول Tables`!C82.
const double concreteWastePercentFromSheet = 3;
const MaterialSource concreteWasteSource = MaterialSource.sheet(82);

/// The steel waste the sheet applies to its reinforcement total.
/// `جداول Tables`!C81 = 8 %, as the earlier steel pass read it off the sheet.
const double steelWastePercentFromSheet = 8;
const MaterialSource steelWasteSource = MaterialSource.sheet(81);

/// The length a bar is delivered in, m: a bar longer than this has to be
/// spliced, and the lap is a real length of steel that the bill has to carry.
///
/// 12 m is the trade length a reinforcement order is quoted in, and it is the
/// only reason a beam's bar would carry a lap at all - his own note on the
/// schedule is that a beam is carried in one length, so a 5 m span needs none.
const double barStockLengthM = 12;
