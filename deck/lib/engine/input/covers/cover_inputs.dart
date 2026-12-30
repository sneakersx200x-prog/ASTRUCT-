// Concrete cover, one value per element family, the fire check each one
// carries, and the two routes the code allows to close a gap.
//
// His Inputs sheet carries the four covers and they are the defaults here:
// slab 20 mm (Inputs C32), beam 25 (C33), column 25 (C34), footing 50 (C35).
// He types them; the app never raises one to make a check pass.
//
// The fire period is two hours, which he set. At two hours, from the 2025 print:
//   slabs    cover 25 mm, thickness 100 mm   (جدول ٢-٢٥, p 2-39)
//   beams    cover 30 mm, width at least 180 continuous or 250 simply supported
//                                            (جدول ٢-٢٦, p 2-39)
//   columns  cover 40 mm, least dimension 250 with carbonate or medium-weight
//            aggregate, 300 with siliceous (جدول ٢-٢٨, p 2-41)
//   footings no fire table applies
// Cover is measured to the outside of the links, not to the main bar.
//
// The note on p 2-41 to 2-42 gives the second route: a plaster layer counts as
// additional equivalent cover at 0.6 of its thickness for cement mortar, capped
// at 25 mm for lightweight insulating plaster. So 25 mm of concrete plus 25 mm
// of cement plaster reaches the 40 mm the column table asks for.

import 'durability_table.dart';

import '../dimensions.dart';
enum PlasterType {
  none,
  cementMortar,
  lightweightInsulating;

  String get label => switch (this) {
    PlasterType.none => 'no plaster',
    PlasterType.cementMortar => 'cement mortar',
    PlasterType.lightweightInsulating => 'lightweight insulating',
  };
}

enum AggregateType {
  carbonate,
  siliceous,
  mediumWeight;

  String get label => switch (this) {
    AggregateType.carbonate => 'carbonate',
    AggregateType.siliceous => 'siliceous',
    AggregateType.mediumWeight => 'medium weight',
  };

  /// The same three types in the interface's own language. The fire tables name
  /// them in Arabic, so a card titled 'carbonate' beside a row of «كربوناتي»
  /// reads as two different things.
  String get labelAr => switch (this) {
    AggregateType.carbonate => 'كربوناتي',
    AggregateType.siliceous => 'سيليسي',
    AggregateType.mediumWeight => 'متوسط الوزن',
  };
}

/// The exposure classes, with the cover range each one prints. The ranges are
/// the note's own, in mm, with the bracket for the more severe condition of the
/// pair. The class does not pick a number here: the table prints a range per
/// class, member and condition, so the value the check uses is the one read off
/// the table for this member.
///
/// The tables are 2-21 to 2-24, and the cover comes from 2-21 to 2-23 alone.
/// Where the clause number is printed matters: table 2-21 sits on printed p.2-32
/// and its clause, 2-4-4-3-2-10, is printed on p.2-31, so the number is not on
/// the table's own page and the reader has to be told where to look. The same
/// holds for 2-22 (2-4-4-3-2-11), 2-23 (2-4-4-3-2-12) and 2-24 (2-4-4-3-2-13).
/// The footnote under 2-21 refers to the parent clause 2-4-4-3-2, not to the
/// item, so a citation of the item is a citation from another page and says so.
/// 2-24 is not a cover table: its columns are sulphate
/// concentration, cement type, aggregate size and the water/cement ratio, so a
/// sulphate exposure takes its cover from 2-21 to 2-23 and only its mix
/// requirements from 2-24. The old citation, "Tables 2-1 to 2-3", pointed at
/// printed pages 2-1 to 2-5 - concrete, cement and aggregate - where there is no
/// cover table at all. The cells are transcribed in
/// docs/references/durability-cover.tsv, one row per exposure class and member.
enum ExposureClass {
  carbonation('carbonation', '20 to 40 (50) mm'),
  chlorides('chlorides', '45 (55) to 60 (70) mm'),
  seawater('seawater', '45 (55) to 60 (70) mm'),
  sulphates('sulphates', '45 (55) to 60 (70) mm');

  const ExposureClass(this.label, this.printedRange);
  final String label;
  final String printedRange;
}

class CoverField {
  const CoverField({
    required this.key,
    required this.label,
    required this.mm,
    required this.fireMinimumMm,
    required this.table,
    required this.absoluteMinimumMm,
    required this.sourceCell,
    this.durabilityMinimumMm = 0,
    this.fireValueTranscribed = true,
    this.fireNotPermitted = false,
    this.tableName = '',
    this.plasterMm = 0,
    this.plasterType = PlasterType.none,
    this.aggregate = AggregateType.carbonate,
    this.fireHours = 2,
    this.exposure,
  });

  final String key;
  final String label;

  /// What he typed, in mm, measured to the outside of the links.
  final double mm;
  final double plasterMm;
  final PlasterType plasterType;

  /// The cover the table asks for at two hours. Zero means no fire table
  /// applies and no fire verdict is claimed.
  final double fireMinimumMm;
  final String table;

  /// The table's own name, kept out of the running sentence: a mixed
  /// Arabic-and-Latin line breaks inside the name, and the name is the one part
  /// that must stay whole.
  final String tableName;
  final double absoluteMinimumMm;

  /// The aggregate the fire row was read for, and the fire period. The slab
  /// table's cover is not one number for every aggregate: at 1.5 hours a
  /// siliceous slab asks 25 mm where the others ask 20, and at 4 hours 50
  /// against 40, so a row that printed one number for both would be wrong for
  /// half the buildings.
  final AggregateType aggregate;
  final double fireHours;

  /// The exposure class the durability value was read for, when one has been.
  final ExposureClass? exposure;

  /// The durability cover for this member's exposure class. Zero means the value
  /// has not been read off the table yet, and then no durability verdict is
  /// claimed rather than a guessed one. The table's number is not established in
  /// this tree - see [ExposureClass].
  final double durabilityMinimumMm;

  /// False where the fire row for this element at this period is not
  /// transcribed, so no fire value is claimed.
  final bool fireValueTranscribed;

  /// The workbook cell this default came from, printed on the card so the
  /// binding is visible rather than claimed.
  final String sourceCell;

  bool get fireApplies => fireMinimumMm > 0;

  /// The fire cover as a floor the design takes, mm: zero where no fire row
  /// applies. The cover is one number that has to satisfy the fire clause and
  /// جدول (٤-١٣) together, so the design reads this as a floor rather than
  /// leaving fire to a check beside it.
  double get fireCoverOrZero => fireApplies ? fireMinimumMm : 0;

  /// The table prints a dash here: the element and period are not a permitted
  /// combination at all. This is a verdict of its own, not a missing number —
  /// a bigger cover does not buy a rating the table does not grant.
  final bool fireNotPermitted;

  /// The equivalent cover the plaster adds, per the note: 0.6 of its thickness
  /// for cement mortar, capped at 25 mm for lightweight insulating plaster.
  double get plasterEquivalentMm => switch (plasterType) {
    PlasterType.none => 0,
    PlasterType.cementMortar => 0.6 * plasterMm,
    PlasterType.lightweightInsulating =>
      (0.6 * plasterMm).clamp(0, 25).toDouble(),
  };

  double get effectiveCoverMm => mm + plasterEquivalentMm;

  /// The cover that governs: the fire value and the durability value both have
  /// to be met, so the requirement is the greater of the two.
  double get governingCoverMm {
    final fire = fireApplies ? fireMinimumMm : 0.0;
    return fire > durabilityMinimumMm ? fire : durabilityMinimumMm;
  }

  bool get durabilitySet => durabilityMinimumMm > 0;
  bool get durabilityGoverns =>
      durabilitySet &&
      durabilityMinimumMm >= (fireApplies ? fireMinimumMm : 0.0);

  /// Note (أ) on p 2-41: where the cover outside the links exceeds 40 mm the
  /// cover may separate, and precautions are required, such as a plaster layer
  /// with a reduced cover or an added mesh 20 mm from the face.
  bool get meshRuleTriggered => governingCoverMm > 40;

  bool get meetsOnPlainCover => fireApplies && mm >= fireMinimumMm;
  bool get meetsWithPlaster =>
      fireApplies && !meetsOnPlainCover && effectiveCoverMm >= fireMinimumMm;
  bool get belowFireMinimum =>
      fireApplies && !meetsOnPlainCover && !meetsWithPlaster;
  bool get belowAbsoluteMinimum => mm < absoluteMinimumMm;
}

class CoverInputs {
  const CoverInputs({
    this.slabMm = 20,
    this.beamMm = 25,
    this.columnMm = 25,
    this.footingMm = 50,
    this.slabPlasterMm = 0,
    this.beamPlasterMm = 0,
    this.columnPlasterMm = 0,
    this.footingPlasterMm = 0,
    this.slabPlasterType = PlasterType.none,
    this.beamPlasterType = PlasterType.none,
    this.columnPlasterType = PlasterType.none,
    this.footingPlasterType = PlasterType.none,
    this.aggregate = AggregateType.carbonate,
    this.aggregateSizeMm,
    this.beamContinuous = true,
    this.aggregateKnown = true,
    this.beamSupportKnown = true,
    this.prestressedKnown = true,
    this.beamWidthMm = kBeamWidthMm,
    this.columnLeastDimensionMm = kColumnLeastDimensionMm,
    this.slabThicknessMm = kSlabThicknessMm,
    this.exposure = ExposureClass.carbonation,
    this.durabilityCoverMm = 0,
    this.durabilityCondition,
    this.fireHours = 2,
    this.prestressed = false,
    this.fireProtectivePaint = false,
  });

  final double slabMm, beamMm, columnMm, footingMm;

  /// The project's environment, one choice for the building: tables (2-21) to
  /// (2-23) print a cover per condition, and this is where it comes from.
  /// Null means nobody has chosen one, and then the durability cover is not
  /// known - it is not zero.
  final DurabilityCondition? durabilityCondition;

  /// The cover tables (2-21) to (2-23) ask for this project, mm, or null when
  /// the environment is not stated. Prestressed concrete takes the print's
  /// bracketed value.
  double? get durabilityFromTableMm =>
      durabilityCondition?.coverMm(prestressed: prestressed);
  final double slabPlasterMm, beamPlasterMm, columnPlasterMm, footingPlasterMm;
  final PlasterType slabPlasterType,
      beamPlasterType,
      columnPlasterType,
      footingPlasterType;

  /// Columns: the aggregate moves the minimum least dimension, not the cover.
  final AggregateType aggregate;

  /// The maximum aggregate size the project states, mm, or null when it states
  /// none. Nothing in this class reads it: the clear-spacing checks of 7-3-3-1
  /// read `cover/aggregateSize` where they are made, and they say in words when
  /// it is absent. The 20 that stood here as a default was the app's own
  /// starting value dressed as the project's, which is the one thing this
  /// class's comments keep saying it does not do.
  final double? aggregateSizeMm;

  /// Beams: continuity and width are part of the table's own conditions.
  final bool beamContinuous;

  /// The three choices that move a fire row and were not asked for before:
  /// the aggregate (٢-٢٥ and ٢-٢٨ print a row per aggregate), the beam's
  /// support (٢-٢٦ prints a continuous row and a simply supported one) and
  /// whether the member is prestressed (٢-٢٥'s lower block). False means the
  /// engineer has not chosen, and then the row they move claims no number:
  /// the app's own default was carbonate, continuous and reinforced, and a
  /// default dressed as the building's own choice is the wrong direction.
  final bool aggregateKnown;
  final bool beamSupportKnown;
  final bool prestressedKnown;

  /// The names of the choices that are not set, in the order the card prints
  /// them. Empty when every one of them is the engineer's.
  /// The keys of the choices that are not set, in the order the card prints
  /// them. Keys, not sentences: an engine file carries no Arabic, and the
  /// screen is where a key becomes words.
  List<String> get unsetChoices => <String>[
    if (!aggregateKnown) 'Aggregate',
    if (!beamSupportKnown) 'Beam support',
    if (!prestressedKnown) 'Prestressing',
    // The environment is a third cover the code asks for. With no condition
    // chosen, tables (2-21) to (2-23) have no row to read, and a governing
    // cover printed anyway is a number the app made up by leaving a table out:
    // zero in silence. The row says the choice is missing and the verdict is
    // REVIEW, the same as the three above it.
    if (durabilityCondition == null) 'Durability condition',
  ];
  final double beamWidthMm;

  final double columnLeastDimensionMm;
  final double slabThicknessMm;

  /// The durability table: the class selects which range applies, and
  /// [durabilityCoverMm] is the value read off that table for this member.
  /// Zero means it has not been read yet.
  final ExposureClass exposure;
  final double durabilityCoverMm;

  /// The period the fire rows are checked at. Two hours is his default.
  final double fireHours;

  /// Prestressed members have their own rows, in the lower block of Table 2-5
  /// and in Table 2-7 on p 2-40. None of them is transcribed, so a prestressed
  /// member claims no fire verdict rather than borrowing the reinforced rows.
  final bool prestressed;

  /// Fire-protective paint is allowed by note 3 only subject to tests, with no
  /// tabulated figure, so it is recorded as an input and never computed as a
  /// reduction of the cover.
  final bool fireProtectivePaint;

  static const double firePeriodHours = 2;

  /// The durability cover the fields carry: the engineer's own number when he
  /// typed one, and otherwise what tables (2-21) to (2-23) ask for the
  /// project's environment. Zero means neither is known, and the field says so
  /// through [CoverField.durabilitySet] rather than reading as "nothing asked".
  double get _durabilityMm {
    if (durabilityCoverMm > 0) return durabilityCoverMm;
    return durabilityFromTableMm ?? 0;
  }

  /// The least cover the code allows this project at all.
  ///
  /// It was four numbers written in this file: 15 for a slab, 20 for a beam and
  /// a column, 40 for a footing. 15 is under every cell tables (2-21) to (2-23)
  /// print, and 40 is the value of one condition in (2-21) rather than a floor.
  /// The floor is now the environment's own number from the tables, and zero
  /// when the project has not stated one - a floor invented here would pass a
  /// cover the code does not allow, which is the defect the floor exists to
  /// catch.
  // The sheet's own slab cover, 25 mm, sits inside the range table (2-21)
  // prints for carbonation, 20 to 35 (40) mm, so it is a number the code
  // allows and its source is the sheet. There is no table that prints a cover
  // per member type - slab, beam, column, footing - which is why the four
  // numbers that used to sit here had no printed line under them.
  double get _absoluteMinMm => _durabilityMm;

  List<CoverField> get fields => [
    CoverField(
      key: 'slab',
      aggregate: aggregate,
      fireHours: fireHours,
      exposure: exposure,
      sourceCell: 'Inputs!C32',
      label: 'Slab cover',
      mm: slabMm,
      plasterMm: slabPlasterMm,
      plasterType: slabPlasterType,
      fireMinimumMm: _slabFireCoverMm,
      fireValueTranscribed: slabPeriodInTable && aggregateKnown && prestressedKnown,
      durabilityMinimumMm: _durabilityMm,
      table: _slabTableText,
      tableName: _slabTableName,
      absoluteMinimumMm: _absoluteMinMm,
    ),
    CoverField(
      key: 'beam',
      aggregate: aggregate,
      fireHours: fireHours,
      exposure: exposure,
      sourceCell: 'Inputs!C33',
      label: 'Beam cover',
      mm: beamMm,
      plasterMm: beamPlasterMm,
      plasterType: beamPlasterType,
      fireMinimumMm: _beamFireCoverMm,
      fireNotPermitted: beamFireDashAtPeriod,
      fireValueTranscribed: beamPeriodInTable && beamSupportKnown,
      durabilityMinimumMm: _durabilityMm,
      table: _beamTableText,
      tableName: _beamTableName,
      absoluteMinimumMm: _absoluteMinMm,
    ),
    CoverField(
      key: 'column',
      aggregate: aggregate,
      fireHours: fireHours,
      exposure: exposure,
      sourceCell: 'Inputs!C34',
      label: 'Column cover',
      mm: columnMm,
      plasterMm: columnPlasterMm,
      plasterType: columnPlasterType,
      fireMinimumMm: _columnFireCoverMm,
      fireValueTranscribed: columnPeriodInTable,
      durabilityMinimumMm: _durabilityMm,
      table: _columnTableText,
      tableName: _columnTableName,
      absoluteMinimumMm: _absoluteMinMm,
    ),
    CoverField(
      key: 'footing',
      aggregate: aggregate,
      fireHours: fireHours,
      exposure: exposure,
      sourceCell: 'Inputs!C35',
      label: 'Footing cover',
      mm: footingMm,
      plasterMm: footingPlasterMm,
      plasterType: footingPlasterType,
      fireMinimumMm: 0,
      fireValueTranscribed: false,
      durabilityMinimumMm: _durabilityMm,
      table: 'no fire table applies to a footing',
      absoluteMinimumMm: _absoluteMinMm,
    ),
  ];

  /// The period as the tables print it: 2 h, not 2.0 h.
  String get periodText => fireHours == fireHours.roundToDouble()
      ? fireHours.toStringAsFixed(0)
      : fireHours.toStringAsFixed(1);

  // The fire rows, by period. Only the rows that were read off the print are
  // here; where a row is not transcribed the value is zero and the card claims
  // no fire verdict for that element rather than borrowing another row.
  //
  // جدول ٢-٢٥ (slab, p 2-39): 100 mm of thickness covers 1 h and 1.5 h; from
  // 2 h the table asks 150 mm. The 2 h cell is in the 150 row, not the 100 one:
  // a slab of 100 mm at two hours is under the minimum whatever its cover is.
  //
  // جدول ٢-٢٥ p.2-39 reads, at 1, 1.5, 2, 3 and 4 hours: siliceous 20, 25, 30,
  // 40, 50; carbonate or medium weight 20, 20, 25, 30, 40. Read off the page,
  // not carried from the workbook: his Fire sheet, headed ECP 203-2018, held
  // the carbonate row 20, 20, 25, 30, 40 at 0.5, 1, 1.5, 2 and 3 hours, which
  // is the same five numbers one column early.
  //
  // The two rows therefore agree at one hour only (20 for all three) and
  // separate at every period after it: 1.5 h 25 against 20, 2 h 30 against 25,
  // 3 h 40 against 30, 4 h 50 against 40.
  /// The slab row of جدول ٢-٢٥ by period, in mm. Siliceous needs more cover
  /// than carbonate or medium weight at every period after the first.
  double get _slabFireCoverMm {
    final siliceous = aggregate == AggregateType.siliceous;
    return switch (fireHours) {
      1 => 20,
      1.5 => siliceous ? 25 : 20,
      2 => siliceous ? 30 : 25,
      3 => siliceous ? 40 : 30,
      4 => siliceous ? 50 : 40,
      _ => 0,
    };
  }

  // The periods the tables print. A period outside these sets is a period the
  // table has no column for at all - six hours, say - and that is a different
  // sentence from a cell the table prints as a dash: one says the code does not
  // cover the case, the other says the case is not permitted.
  static const List<double> _slabPeriods = <double>[1, 1.5, 2, 3, 4];
  static const List<double> _beamPeriods = <double>[1, 1.5, 2, 3, 4];
  static const List<double> _columnPeriods = <double>[0.5, 1, 1.5, 2, 3, 4];

  bool get slabPeriodInTable => _slabPeriods.contains(fireHours);
  bool get beamPeriodInTable => _beamPeriods.contains(fireHours);
  bool get columnPeriodInTable => _columnPeriods.contains(fireHours);

  /// جدول ٢-٢٦ (beam, p 2-39), read in full: every period, by continuity and by
  /// the width band. A null cell is the table's dash, and it is the table's
  /// verdict on that beam at that period, not a row the app failed to read.
  ///
  /// The band picks the block (120, 180, 250 and up), continuity picks the row
  /// inside it: a continuous beam reaches two hours at 180 mm, a simply
  /// supported one prints a dash there, and at 250 and up the simply supported
  /// beam asks more than the continuous one at every period from two hours on.
  double? get _beamFireCell {
    final double band = beamBandMm;
    final bool cont = beamContinuous;
    return switch (fireHours) {
      1 => 25,
      1.5 => band == 120 && !cont ? null : 25,
      2 => band == 120
          ? null
          : band == 180
          ? (cont ? 30 : null)
          : (cont ? 30 : 35),
      3 => band == 250 ? (cont ? 40 : 45) : null,
      4 => band == 250 ? (cont ? 50 : 60) : null,
      _ => null,
    };
  }

  double get _beamFireCoverMm => _beamFireCell ?? 0;

  /// The table prints a dash for this beam at this period: the width and the
  /// continuity are not a combination it grants a rating to.
  bool get beamFireDashAtPeriod => beamPeriodInTable && _beamFireCell == null;

  /// جدول ٢-٢٨ (column, p 2-41), read in full: the cover row is one row for
  /// every aggregate, 20 mm at half an hour through 50 mm at four hours.
  double get _columnFireCoverMm => switch (fireHours) {
    0.5 => 20,
    1 => 25,
    1.5 => 35,
    2 => 40,
    3 => 45,
    4 => 50,
    _ => 0,
  };

  String get _slabTableText => slabPeriodInTable
      ? 'بند 2-4-4-3-2-1، جدول \u2068(٢-٢٥)\u2069 ص.\u2068٢-٣٩\u2069 · \u2066$periodText\u2069 \u2066h\u2069'
      : 'the table prints no row for $periodText h';

  String get _slabTableName => '\u2068جدول 2-25\u2069 · \u2066p. 2-39\u2069';

  String get _beamTableText => beamFireDashAtPeriod
      ? 'بند 2-4-4-3-2-2، جدول \u2068(٢-٢٦)\u2069 ص.\u2068٢-٣٩\u2069: \u2066the\u2069 \u2066$periodText\u2069 \u2066h\u2069 \u2066cell\u2069 \u2066of\u2069 \u2066the\u2069 '
            '${beamBandMm.toStringAsFixed(0)} mm '
            '${beamContinuous ? 'continuous' : 'simply supported'} row prints a dash'
      : beamPeriodInTable
      ? 'بند 2-4-4-3-2-2، جدول \u2068(٢-٢٦)\u2069 ص.\u2068٢-٣٩\u2069 · \u2066$periodText\u2069 \u2066h\u2069'
      : 'the table prints no row for $periodText h';

  String get _beamTableName => '\u2068جدول 2-26\u2069 · \u2066p. 2-39\u2069';

  String get _columnTableText => columnPeriodInTable
      ? 'بند 2-4-4-3-2-4، جدول \u2068(٢-٢٨)\u2069 ص.\u2068٢-٤١\u2069 · \u2066$periodText\u2069 \u2066h\u2069'
      : 'the table prints no row for $periodText h';

  String get _columnTableName => '\u2068جدول 2-28\u2069 · \u2066p. 2-41\u2069';

  /// The beam width bands of جدول 2-26, no interpolation between them: a 150 mm
  /// beam sits in the 120 row, whose 2 h cell is a dash.
  /// The width band جدول ٢-٢٦ prints: 120, 180 or 250 and up. The band is the
  /// section's own width, not its continuity; continuity picks the row inside
  /// the band (continuous beams have a 2 h cell at 180, simply supported ones
  /// print a dash there).
  double get beamBandMm =>
      beamWidthMm < 180 ? 120 : (beamWidthMm < 250 ? 180 : 250);

  /// جدول 2-25, its note: the slab is not thinner than 100 mm for one to two
  /// hours and not thinner than 150 mm for three to four. The note puts two
  /// hours in the 100 mm band, so the app was asking 150 mm at two hours for a
  /// period the table lets 100 mm carry.
  double get slabMinimumThicknessMm => switch (fireHours) {
    1 || 1.5 || 2 => 100,
    3 || 4 => 150,
    _ => 0,
  };

  /// Prestressed members use their own rows, which are not transcribed.
  bool get fireVerdictAvailable => !prestressed;

  /// The fire cover the tables ask of the members this project holds: the
  /// largest of the rows, because one entered cover has to satisfy all of them.
  /// The screen reads this, not a member's entered cover — the entered value is
  /// what the engineer typed, not what the table asks.
  double get governingFireMinimumMm {
    if (fireHours <= 0) return 0;
    var mm = 0.0;
    for (final f in fields) {
      if (f.fireMinimumMm > mm) mm = f.fireMinimumMm;
    }
    return mm;
  }

  /// True where the table prints a dash for a member this project holds: the
  /// member and the period are not a combination the table permits.
  bool get anyFireNotPermitted => fields.any((f) => f.fireNotPermitted);

  CoverField get slab => fields[0];
  CoverField get beam => fields[1];
  CoverField get column => fields[2];
  CoverField get footing => fields[3];

  /// جدول ٢-٢٨'s second block: the least dimension the column table allows, by
  /// aggregate and period, in mm. Siliceous asks more from two hours on.
  double get columnMinimumLeastDimensionMm {
    final bool siliceous = aggregate == AggregateType.siliceous;
    return switch (fireHours) {
      0.5 || 1 => 200,
      1.5 => 250,
      2 => siliceous ? 300 : 250,
      3 => siliceous ? 400 : 300,
      4 => siliceous ? 450 : 400,
      _ => 0,
    };
  }

  /// The beam width the table allows, by continuity.
  double get beamMinimumWidthMm => beamContinuous ? 180 : 250;

  bool get beamWidthOk => beamWidthMm >= beamMinimumWidthMm;
  bool get columnDimensionOk =>
      columnLeastDimensionMm >= columnMinimumLeastDimensionMm;
  bool get slabThicknessOk =>
      slabMinimumThicknessMm > 0 && slabThicknessMm >= slabMinimumThicknessMm;

  /// The citation for the lines that carry it.
  ///
  /// The clause and the table it sends the reader to are one sentence now, not
  /// a clause here and a table name in another column: the value is in the
  /// table and the clause only points at it, so a reader who meets
  /// «بند 2-4-4-3-2-1» on its own is left to find out that جدول (٢-٢٥) ص.٢-٣٩ is
  /// where the number lives. [CoverField.tableName] still names the table for
  /// the fire line below, which has no room for the clause.
  String _cite(CoverField f) => f.table;

  /// One line per element: his value, the requirement, and which route closes
  /// it, if any.
  String verdictLine(CoverField f) {
    if (prestressed) {
      return '${f.label}: prestressed member. The reinforced rows do not apply: '
          'its fire rows are the lower block of \u2068جدول 2-25\u2069 and \u2068جدول 2-7\u2069, '
          'read into docs/references/cover-tables.tsv but not wired into this '
          'app, so no fire verdict is claimed';
    }
    if (!f.fireValueTranscribed && f.key != 'footing') {
      return '${f.label} ${f.mm.toStringAsFixed(0)} mm: the fire table prints no row '
          'for ${periodText} h, so no fire verdict is claimed (${f.table})';
    }
    if (!f.fireApplies) {
      return '${f.label} ${f.mm.toStringAsFixed(0)} mm: no fire requirement applies, '
          'and no fire verdict is claimed';
    }
    final req = f.fireMinimumMm.toStringAsFixed(0);
    final got = f.mm.toStringAsFixed(0);
    if (f.meetsOnPlainCover) {
      return '${f.label} $got mm meets the $req mm required at 2 h on plain cover (${_cite(f)})';
    }
    if (f.meetsWithPlaster) {
      return '${f.label} $got mm is below the $req mm required at 2 h, and closes only through plaster: '
          '${f.plasterMm.toStringAsFixed(0)} mm of ${f.plasterType.label} adds '
          '${f.plasterEquivalentMm.toStringAsFixed(1)} mm, so ${f.effectiveCoverMm.toStringAsFixed(1)} mm '
          'equivalent against $req mm (${_cite(f)})';
    }
    return '${f.label} $got mm is below the $req mm required at 2 h, and plaster does not close it: '
        '${f.effectiveCoverMm.toStringAsFixed(1)} mm equivalent against $req mm (${_cite(f)})';
  }

  CoverInputs withValue(String key, double mm) => _copy(key: key, mm: mm);

  CoverInputs withPlaster(String key, double mm, PlasterType type) =>
      _copy(key: key, plasterMm: mm, plasterType: type);

  CoverInputs _copy({
    String? key,
    double? mm,
    double? plasterMm,
    PlasterType? plasterType,
  }) => CoverInputs(
    slabMm: key == 'slab' && mm != null ? mm : slabMm,
    beamMm: key == 'beam' && mm != null ? mm : beamMm,
    columnMm: key == 'column' && mm != null ? mm : columnMm,
    footingMm: key == 'footing' && mm != null ? mm : footingMm,
    slabPlasterMm: key == 'slab' && plasterMm != null
        ? plasterMm
        : slabPlasterMm,
    beamPlasterMm: key == 'beam' && plasterMm != null
        ? plasterMm
        : beamPlasterMm,
    columnPlasterMm: key == 'column' && plasterMm != null
        ? plasterMm
        : columnPlasterMm,
    footingPlasterMm: key == 'footing' && plasterMm != null
        ? plasterMm
        : footingPlasterMm,
    slabPlasterType: key == 'slab' && plasterType != null
        ? plasterType
        : slabPlasterType,
    beamPlasterType: key == 'beam' && plasterType != null
        ? plasterType
        : beamPlasterType,
    columnPlasterType: key == 'column' && plasterType != null
        ? plasterType
        : columnPlasterType,
    footingPlasterType: key == 'footing' && plasterType != null
        ? plasterType
        : footingPlasterType,
    aggregate: aggregate,
    aggregateSizeMm: aggregateSizeMm,
    beamContinuous: beamContinuous,
    beamWidthMm: beamWidthMm,
    columnLeastDimensionMm: columnLeastDimensionMm,
    slabThicknessMm: slabThicknessMm,
    exposure: exposure,
    durabilityCoverMm: durabilityCoverMm,
    fireHours: fireHours,
    prestressed: prestressed,
    fireProtectivePaint: fireProtectivePaint,
  );

  CoverInputs withGeometry({
    AggregateType? aggregate,
    double? aggregateSizeMm,
    bool? beamContinuous,
    double? beamWidthMm,
    double? columnLeastDimensionMm,
    double? slabThicknessMm,
  }) => CoverInputs(
    slabMm: slabMm,
    beamMm: beamMm,
    columnMm: columnMm,
    footingMm: footingMm,
    slabPlasterMm: slabPlasterMm,
    beamPlasterMm: beamPlasterMm,
    columnPlasterMm: columnPlasterMm,
    footingPlasterMm: footingPlasterMm,
    slabPlasterType: slabPlasterType,
    beamPlasterType: beamPlasterType,
    columnPlasterType: columnPlasterType,
    footingPlasterType: footingPlasterType,
    aggregate: aggregate ?? this.aggregate,
    aggregateSizeMm: aggregateSizeMm ?? this.aggregateSizeMm,
    beamContinuous: beamContinuous ?? this.beamContinuous,
    beamWidthMm: beamWidthMm ?? this.beamWidthMm,
    columnLeastDimensionMm:
        columnLeastDimensionMm ?? this.columnLeastDimensionMm,
    slabThicknessMm: slabThicknessMm ?? this.slabThicknessMm,
    exposure: exposure,
    durabilityCoverMm: durabilityCoverMm,
    fireHours: fireHours,
    prestressed: prestressed,
    fireProtectivePaint: fireProtectivePaint,
  );

  CoverInputs withFireHours(double hours) => CoverInputs(
    slabMm: slabMm,
    beamMm: beamMm,
    columnMm: columnMm,
    footingMm: footingMm,
    slabPlasterMm: slabPlasterMm,
    beamPlasterMm: beamPlasterMm,
    columnPlasterMm: columnPlasterMm,
    footingPlasterMm: footingPlasterMm,
    slabPlasterType: slabPlasterType,
    beamPlasterType: beamPlasterType,
    columnPlasterType: columnPlasterType,
    footingPlasterType: footingPlasterType,
    aggregate: aggregate,
    beamContinuous: beamContinuous,
    beamWidthMm: beamWidthMm,
    columnLeastDimensionMm: columnLeastDimensionMm,
    slabThicknessMm: slabThicknessMm,
    exposure: exposure,
    durabilityCoverMm: durabilityCoverMm,
    fireHours: hours,
    prestressed: prestressed,
    fireProtectivePaint: fireProtectivePaint,
  );

  CoverInputs withDurability(ExposureClass cls, double mm) => CoverInputs(
    slabMm: slabMm,
    beamMm: beamMm,
    columnMm: columnMm,
    footingMm: footingMm,
    slabPlasterMm: slabPlasterMm,
    beamPlasterMm: beamPlasterMm,
    columnPlasterMm: columnPlasterMm,
    footingPlasterMm: footingPlasterMm,
    slabPlasterType: slabPlasterType,
    beamPlasterType: beamPlasterType,
    columnPlasterType: columnPlasterType,
    footingPlasterType: footingPlasterType,
    aggregate: aggregate,
    beamContinuous: beamContinuous,
    beamWidthMm: beamWidthMm,
    columnLeastDimensionMm: columnLeastDimensionMm,
    slabThicknessMm: slabThicknessMm,
    exposure: cls,
    durabilityCoverMm: mm,
    fireHours: fireHours,
    prestressed: prestressed,
    fireProtectivePaint: fireProtectivePaint,
  );

  /// One table reference in an English sentence: the Arabic word in its own
  /// right-to-left run, the number in its own left-to-right one.
  ///
  /// Both together in one run is what scrambled the sentence: the word and the
  /// digits share a run, the hyphen in '2-21' is a neutral between two numbers
  /// and the bidi algorithm lays it out as '21-2', and the reader gets
  /// '21-2 دجـة' - a clause reference that reads as noise, in a note whose
  /// whole point is that 25 mm is short of 40 mm at 2 hours.
  static String _tableRef(String number) =>
      '\u2066جدول\u2069 \u2066\u2066$number\u2069\u2069';

  /// The durability line for one element: the class, the range the table
  /// prints, the value the user read off it, and which of the two requirements
  /// governs.
  String durabilityLine(CoverField f) {
    if (!f.durabilitySet) {
      return '${f.label} durability: not set. The durability table prints '
          '${exposure.label} ${exposure.printedRange}, and its own number is not '
          'established in this tree yet, so the value is read off the printed copy '
          'and no durability verdict is claimed until it is';
    }
    final fire = f.fireApplies ? f.fireMinimumMm : 0.0;
    final governing = f.durabilityGoverns ? 'durability' : 'fire';
    return '${f.label} durability ${f.durabilityMinimumMm.toStringAsFixed(0)} mm '
        '(${exposure.label}, ${exposure.printedRange}) '
        'against fire ${fire.toStringAsFixed(0)} mm '
        '(${f.fireApplies ? f.tableName : 'no fire table applies to this member'}), '
        'so $governing governs at ${f.governingCoverMm.toStringAsFixed(0)} mm';
  }

  /// The measurement point, from the code's own sentence rather than the table,
  /// which does not name it.
  String get coverMeasurementPoint =>
      'Cover is measured to the outside of the links: the code says '
      '\u2068الغطاء الخرساني خارج الكانات\u2069.';

  /// Note (أ) on p 2-41, carried as a requirement rather than accepted silently.
  String? meshRuleLine(CoverField f) => f.meshRuleTriggered
      ? '${f.label}: cover ${f.mm.toStringAsFixed(0)} mm is more than 40 mm outside the links, so '
            'note (أ) applies: the cover may separate, and precautions are required, such as a plaster '
            'layer with a reduced cover or an added mesh 20 mm from the face'
      : null;

  /// Fire-protective paint is note 3's route, allowed only subject to tests.
  String get paintNote => fireProtectivePaint
      ? 'Fire-protective paint is recorded as applied. Note 3 allows it only subject to tests and '
            'prints no tabulated figure, so it is not counted as a reduction of the cover here'
      : '';

  /// The element families whose own cover, with or without plaster, still falls
  /// short of their own table.
  int get failingElements => fields.where((f) => f.belowFireMinimum).length;
}
