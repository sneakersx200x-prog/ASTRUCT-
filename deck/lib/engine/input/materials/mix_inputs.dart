// The concrete mix's own input block, as values.
//
// Ported from `المدخلات Inputs` C108:C121 of his workbook through the old app's
// `engineering_core` mix design, which read every table below on 2026-12-25.
// The arithmetic is not here: this file holds what the project stores and
// nothing else, so a mix design can be handed its inputs and tested on its own.
//
// No value has a default. A project that has not entered its mix has no mix,
// and the reader says which of the keys it is missing rather than handing a
// design the numbers of somebody else's concrete.

/// The slump classes the workbook's water table carries, in its own order.
/// Source: `جداول Tables`!B172:B175.
enum SlumpClass {
  /// `25-50` mm, water 185 kg/m3 at 20 mm aggregate, 165 at 40 mm.
  s25to50('25-50', 185, 165),

  /// `50-100` mm, water 195 kg/m3 at 20 mm, 175 at 40 mm. His file's value.
  s50to100('50-100', 195, 175),

  /// `100-150` mm, water 205 kg/m3 at 20 mm, 185 at 40 mm.
  s100to150('100-150', 205, 185),

  /// `150-200` mm, water 215 kg/m3 at 20 mm, 195 at 40 mm.
  s150to200('150-200', 215, 195);

  const SlumpClass(this.label, this.water20Kg, this.water40Kg);

  final String label;
  final double water20Kg;
  final double water40Kg;

  /// The water the table gives for this slump and maximum aggregate size.
  ///
  /// `الخلطة Mix`!E28: `IF(mx_agg=40, INDEX(mx_wat40, MATCH(mx_slump, sl_names, 0)),
  /// INDEX(mx_wat20, MATCH(mx_slump, sl_names, 0)))`. The table only carries
  /// 20 mm and 40 mm, so any other size is refused rather than interpolated.
  double? waterFor(double maxAggregateMm) {
    if (maxAggregateMm == 20) return water20Kg;
    if (maxAggregateMm == 40) return water40Kg;
    return null;
  }

  static SlumpClass? fromLabel(String label) {
    for (final s in SlumpClass.values) {
      if (s.label == label) return s;
    }
    return null;
  }
}

/// The mix inputs, one for one with the workbook's input cells.
///
/// The field names carry the cell each value is read from, so a number on a
/// screen can always be traced back to the sheet it came from.
class MixInputs {
  const MixInputs({
    required this.fcuMpa,
    required this.slump,
    required this.maxAggregateMm,
    required this.stdDeviationMpa,
    required this.sandPercent,
    required this.minCementKgM3,
    required this.sgCement,
    required this.sgSand,
    required this.sgGravel,
    required this.sandBulkKgM3,
    required this.gravelBulkKgM3,
    required this.airPercent,
    required this.k,
    required this.maxWaterCement,
    required this.admixturePercent,
  });

  /// Characteristic cube strength, MPa. `المدخلات Inputs`!C27.
  final double fcuMpa;

  /// `المدخلات Inputs`!C108.
  final SlumpClass slump;

  /// `المدخلات Inputs`!C109. The water table carries 20 and 40 only.
  final double maxAggregateMm;

  /// `المدخلات Inputs`!C110, the standard deviation `s`.
  final double stdDeviationMpa;

  /// `المدخلات Inputs`!C111, sand as a percentage of total aggregate.
  final double sandPercent;

  /// `المدخلات Inputs`!C112.
  final double minCementKgM3;

  /// `المدخلات Inputs`!C113.
  final double sgCement;

  /// `المدخلات Inputs`!C114.
  final double sgSand;

  /// `المدخلات Inputs`!C115.
  final double sgGravel;

  /// `المدخلات Inputs`!C116.
  final double sandBulkKgM3;

  /// `المدخلات Inputs`!C117.
  final double gravelBulkKgM3;

  /// `المدخلات Inputs`!C118, entrapped air as a percentage.
  final double airPercent;

  /// `المدخلات Inputs`!C119: `fcm = fcu + k*s`.
  final double k;

  /// `المدخلات Inputs`!C120, the durability ceiling on w/c.
  final double maxWaterCement;

  /// `المدخلات Inputs`!C121, admixture as a percentage of cement mass.
  final double admixturePercent;

  /// The keys this block is stored under, in the order a screen shows them.
  static const List<String> keys = <String>[
    'fcuMpa',
    'slump',
    'maxAggregateMm',
    'stdDeviationMpa',
    'sandPercent',
    'minCementKgM3',
    'sgCement',
    'sgSand',
    'sgGravel',
    'sandBulkKgM3',
    'gravelBulkKgM3',
    'airPercent',
    'k',
    'maxWaterCement',
    'admixturePercent',
  ];

  /// What each key is called when it is missing, for a screen that has to name
  /// it: a field labelled "sand percent" and a sentence that says the sand
  /// percentage is missing are the same question asked once.
  static const Map<String, String> keyLabels = <String, String>{
    'fcuMpa': 'the concrete grade f_cu',
    'slump': 'the slump class',
    'maxAggregateMm': 'the maximum aggregate size',
    'stdDeviationMpa': 'the standard deviation',
    'sandPercent': 'the sand percentage',
    'minCementKgM3': 'the minimum cement content',
    'sgCement': 'the cement specific gravity',
    'sgSand': 'the sand specific gravity',
    'sgGravel': 'the gravel specific gravity',
    'sandBulkKgM3': 'the sand bulk density',
    'gravelBulkKgM3': 'the gravel bulk density',
    'airPercent': 'the entrapped air',
    'k': 'the k of f_cm',
    'maxWaterCement': 'the maximum water/cement ratio',
    'admixturePercent': 'the admixture percentage',
  };

  /// The block as the project file stores it. One place builds it, so the
  /// inputs screen and a whole-project save cannot disagree about a key.
  Map<String, dynamic> toMap() => <String, dynamic>{
    'fcuMpa': fcuMpa,
    'slump': slump.label,
    'maxAggregateMm': maxAggregateMm,
    'stdDeviationMpa': stdDeviationMpa,
    'sandPercent': sandPercent,
    'minCementKgM3': minCementKgM3,
    'sgCement': sgCement,
    'sgSand': sgSand,
    'sgGravel': sgGravel,
    'sandBulkKgM3': sandBulkKgM3,
    'gravelBulkKgM3': gravelBulkKgM3,
    'airPercent': airPercent,
    'k': k,
    'maxWaterCement': maxWaterCement,
    'admixturePercent': admixturePercent,
  };

  /// The block a project holds, or the keys it does not hold.
  ///
  /// A half-filled block is not a mix: every number the absolute-volume
  /// calculation uses comes out of this block, so a block missing its sand
  /// percentage gives no mix at all, and the keys that are absent are named.
  static MixInputsRead read(Object? stored) {
    if (stored is! Map) {
      return MixInputsRead(null, <String>[
        for (final k in keys) keyLabels[k] ?? k,
      ]);
    }
    final missing = <String>[];
    double num_(String k) {
      final v = stored[k];
      if (v is num) return v.toDouble();
      missing.add(keyLabels[k] ?? k);
      return 0;
    }

    final slumpLabel = stored['slump'];
    final slump = slumpLabel is String
        ? SlumpClass.fromLabel(slumpLabel)
        : null;
    if (slump == null) missing.add(keyLabels['slump'] ?? 'slump');

    final out = MixInputs(
      fcuMpa: num_('fcuMpa'),
      slump: slump ?? SlumpClass.s50to100,
      maxAggregateMm: num_('maxAggregateMm'),
      stdDeviationMpa: num_('stdDeviationMpa'),
      sandPercent: num_('sandPercent'),
      minCementKgM3: num_('minCementKgM3'),
      sgCement: num_('sgCement'),
      sgSand: num_('sgSand'),
      sgGravel: num_('sgGravel'),
      sandBulkKgM3: num_('sandBulkKgM3'),
      gravelBulkKgM3: num_('gravelBulkKgM3'),
      airPercent: num_('airPercent'),
      k: num_('k'),
      maxWaterCement: num_('maxWaterCement'),
      admixturePercent: num_('admixturePercent'),
    );
    return MixInputsRead(missing.isEmpty ? out : null, missing);
  }

  MixInputs copyWith({
    double? fcuMpa,
    SlumpClass? slump,
    double? maxAggregateMm,
    double? stdDeviationMpa,
    double? sandPercent,
    double? minCementKgM3,
    double? sgCement,
    double? sgSand,
    double? sgGravel,
    double? sandBulkKgM3,
    double? gravelBulkKgM3,
    double? airPercent,
    double? k,
    double? maxWaterCement,
    double? admixturePercent,
  }) => MixInputs(
    fcuMpa: fcuMpa ?? this.fcuMpa,
    slump: slump ?? this.slump,
    maxAggregateMm: maxAggregateMm ?? this.maxAggregateMm,
    stdDeviationMpa: stdDeviationMpa ?? this.stdDeviationMpa,
    sandPercent: sandPercent ?? this.sandPercent,
    minCementKgM3: minCementKgM3 ?? this.minCementKgM3,
    sgCement: sgCement ?? this.sgCement,
    sgSand: sgSand ?? this.sgSand,
    sgGravel: sgGravel ?? this.sgGravel,
    sandBulkKgM3: sandBulkKgM3 ?? this.sandBulkKgM3,
    gravelBulkKgM3: gravelBulkKgM3 ?? this.gravelBulkKgM3,
    airPercent: airPercent ?? this.airPercent,
    k: k ?? this.k,
    maxWaterCement: maxWaterCement ?? this.maxWaterCement,
    admixturePercent: admixturePercent ?? this.admixturePercent,
  );
}

/// A mix block, or the keys the project does not hold.
class MixInputsRead {
  const MixInputsRead(this.inputs, this.missing);

  /// Null when any key is missing: a mix built from a half block is a mix of
  /// numbers nobody entered.
  final MixInputs? inputs;

  /// The keys that are absent, in words.
  final List<String> missing;

  bool get complete => inputs != null;
}
