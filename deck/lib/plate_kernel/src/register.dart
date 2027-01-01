/// The set's plates, as data the kernel carries.
///
/// One list, because the numbering has to be one thing. The numbers grew out
/// of the order the work was done in, which is why a note referred to a plate
/// before that plate existed. A register read by the plates, by the cover and
/// by the tests cannot drift from any of them.
///
/// It lives here rather than in `lib/dxf/` because that file had no consumer
/// left: the plates are composed by this kernel, and a register nothing in the
/// drawing path imports is not a register. The order is the order a reader
/// reads: cover, notes, foundations and their details, then the members, plan
/// and details together, and the general bar schedule last.
library;

/// What a plate is, as far as a reader of the set is concerned.
enum PlateState {
  /// A generator in this kernel draws it.
  built,

  /// Drawn, and short of something it names on its own face.
  partial,

  /// No generator draws it yet. It is still coming.
  todo,

  /// The building has nothing for it. It is not coming, and a sheet that never
  /// arrives because it was never meant to is not a missing sheet - which is
  /// why it is not [todo]: todo says a reader should wait.
  notApplicable,
}

/// One plate of the set.
class PlateEntry {
  const PlateEntry({
    required this.number,
    required this.title,
    required this.titleAr,
    required this.state,
    this.measuredPaper = '',
    this.measuredOn = '',
    this.measuredScale = '',
    this.measuredSheets = 0,
  });

  /// S-00, S-03a, S-11: the number on the sheet.
  final String number;
  final String title;
  final String titleAr;
  final PlateState state;

  /// The last measurement of what this plate printed on and at what scale.
  ///
  /// A record, not a demand. The paper is what the composer picks from the
  /// plate's own content at the moment it is drawn - the same content always
  /// gives the same paper - and the title block prints what was drawn, not
  /// what is written here. These two fields exist so a reader can see the last
  /// measured sheet beside the plate's title, and so a test can hold the record
  /// to the composer and fail when they part.
  ///
  /// A paper written here that the content does not fill is not a small error:
  /// the sheet still prints, and it reads as finished.
  final String measuredPaper;

  /// The commit the paper and scale were measured on, or empty when they were
  /// carried over from before. tool/measure_plates.dart did not compile on
  /// 76e32e9cb, so every number recorded before 25d703e98 was believed rather
  /// than measured; the empty string says which ones nobody has run.
  final String measuredOn;
  final String measuredScale;

  /// How many sheets the plate took on that paper at that scale. The composer
  /// counts the sheets; this records the count so a reader sees "S-08, three
  /// sheets on A2" beside the title, and so a test can hold the record to the
  /// composer. One sheet is not a goal - a plate squeezed onto one sheet until
  /// its words print at 0.25 mm is a plate nobody can build from.
  final int measuredSheets;

  /// The ordinal the number carries: S-03a and S-03b are the third plate, in
  /// two parts, not the third and the fourth.
  int get ordinal => int.tryParse(
        RegExp(r'\d+').firstMatch(number)?.group(0) ?? '',
      ) ??
      0;

  /// The part letter, or '' when the plate is whole.
  String get part => RegExp(r'[A-Z]$').firstMatch(number)?.group(0) ?? '';
}

/// The set.
class PlateRegister {
  const PlateRegister._();

  /// The numbers a caller names, spelled once.
  ///
  /// A lettered number typed into a screen, a dxf writer and a generator is the
  /// same name written in three places, and the three drift: the composer's own
  /// lettering (S-01A) and these (S-03A) were lower case in some files and
  /// upper in others, and a set printed two spellings of one plate. Callers
  /// take the number from here.
  static const String footingDetails = 'S-03A';
  static const String footingSchedule = 'S-03A-C';
  static const String pileCapDetail = 'S-03B';

  /// The number each builder in this app draws, kept here so a builder never
  /// types its own: a builder that types its number keeps printing the old one
  /// after this list is renumbered, and the cover lists a number no plate
  /// carries.
  static const String cover = 'S-00';
  static const String generalNotes = 'S-01';
  static const String foundationPlan = 'S-02';
  static const String pileLayout = 'S-04';
  static const String columnPlan = 'S-05';
  static const String columnSchedule = 'S-06';
  static const String generalPlan = 'S-07';
  static const String beamSchedule = 'S-08';
  static const String slabPlan = 'S-09';
  static const String stairPlan = 'S-10';
  static const String wallSchedule = 'S-11';
  static const String barSchedule = 'S-12';

  /// The title the register prints for [number]. A plate that needs a title
  /// reads it here, so the sheet and the index never carry two spellings of one
  /// plate. A number that is not in the list comes back as itself.
  static String titleOf(String number) {
    for (final PlateEntry e in plates) {
      if (e.number == number) return e.title;
    }
    return number;
  }

  static const List<PlateEntry> plates = <PlateEntry>[
    PlateEntry(
      number: 'S-00',
      title: 'Cover and index',
      titleAr: 'الغلاف والفهرس',
      state: PlateState.built,
      measuredPaper: 'A4',
      measuredOn: '25d703e98',
      measuredScale: 'NTS',
    ),
    PlateEntry(
      number: 'S-01',
      title: 'General notes',
      titleAr: 'ملاحظات عامة',
      // Measured, not assumed: A4 was the convention for a notes sheet, and an
      // 811 mm table cannot be an A4 notes sheet. On 25d703e98 the plate
      // composes on A1 at 10 per cent fill and is refused on A4 (783 x 82 mm of
      // table in a 277 x 150 mm drawing area). Main's decision, 1 Jan.
      state: PlateState.built,
      measuredPaper: 'A1',
      measuredOn: '25d703e98',
      measuredScale: 'NTS',
    ),
    PlateEntry(
      number: 'S-02',
      title: 'Foundation plan',
      titleAr: 'مخطط الأساسات',
      // The pads are drawn with a small square in each and a leader out of the
      // grid to the call: a number written inside a pad lands on the column or
      // on a grid centre line at one scale or another, and the plate's own
      // check refuses a drawing whose numbers lie on lines.
      state: PlateState.built,
      measuredPaper: 'A1',
      measuredOn: '25d703e98',
      measuredScale: '1:50',
    ),
    PlateEntry(
      number: 'S-03A',
      title: 'Combined footing details',
      titleAr: 'تفاصيل القاعدة المشتركة',
      // The pads design (12 on the reference building). The detail refused on
      // every paper until the bridge was fixed: the design states a pad in
      // metres and the plate draws millimetres, so a 2 m pad was drawn 2 mm and
      // its smallest word printed at 0.25 mm. Read in millimetres it composes.
      state: PlateState.built,
      measuredPaper: 'A1',
      measuredOn: '25d703e98',
      measuredScale: '1:20',
    ),
    PlateEntry(
      number: 'S-03A-C',
      title: 'Footing schedule - follows S-03a',
      titleAr: 'جدول القواعد - تابع لـ⁦S-03a⁩',
      // The schedule composes (A4, not to scale, 28 per cent) and the detail it
      // belongs to composes too, so the pair come in together.
      state: PlateState.built,
      measuredPaper: 'A4',
      measuredOn: '25d703e98',
      measuredScale: 'NTS',
    ),
    PlateEntry(
      number: 'S-03B',
      title: 'Pile cap details',
      titleAr: 'تفاصيل قاعدة الخازوق',
      // The caps engine designs a cap per column on the soil's own capacity,
      // and the detail plate composes it: one cap's plan and section, 2 views,
      // no refusal, and the kernel's own check passes on the sheet that came
      // out. Measured on the reference building's C1.
      state: PlateState.built,
      // A3 at 1:5: the composer took the biggest scale that holds, which is
      // what a cap 790 mm square is read at. A2 was one size more paper than
      // the plate needs.
      measuredPaper: 'A3',
      measuredScale: '1:5',
    ),
    PlateEntry(
      number: 'S-04',
      title: 'Pile layout',
      titleAr: 'توزيع الخوازيق',
      // The layout composes too: the grid, every cap the design made, every
      // pile at the centre it was checked at, and the schedule. A2 at 1:50
      // with 2 views, no refusal and no failed check.
      state: PlateState.built,
      measuredPaper: 'A2',
      measuredScale: '1:50',
    ),
    PlateEntry(
      number: 'S-05',
      title: 'Column plan',
      titleAr: 'مخطط الأعمدة',
      state: PlateState.built,
      // Measured on the reference building: 12 columns on the grid, with the
      // 24 design groups in the schedule. At 1:50 - the scale a plan is read at
      // on site - A2 holds it with a 49 per cent fill, so A1 was one size more
      // paper than the plate needs.
      measuredPaper: 'A2',
      // 1:50 on A2 again: the notes under each view had made the band taller
      // and the plan lost the sheet it held, and the composer was packing the
      // widest view into a row with another drawing. With the widest view alone
      // on its first row the plan holds 1:50 on A2 with one sheet, and a plan
      // read on site is read at 1:50.
      measuredOn: '25d703e98',
      measuredScale: '1:50',
    ),
    PlateEntry(
      number: 'S-06',
      title: 'Column details',
      titleAr: 'تفاصيل الأعمدة',
      state: PlateState.built,
      // Measured on the reference building, not on one column: the design
      // reaches 24 groups on 12 columns, and A3 at 1:5 holds all of them as one
      // sheet with a 34 per cent fill and a 2.50 mm smallest word. A4 was
      // measured first and was wrong: the composer had placed the views that
      // fitted and named the rest, and the tool read the sheet it got without
      // reading the refusal beside it. A4 is refused at every scale.
      // The notes under each view are printed now, and the band they need made
      // the sheet taller: three views of a column with their ties, their main
      // bars and their cover print on A2 at 1:10, and on A3 they would run to
      // two sheets.
      measuredPaper: 'A2',
      measuredOn: '25d703e98',
      measuredScale: '1:10',
    ),
    PlateEntry(
      number: 'S-07',
      title: 'Beam plan',
      titleAr: 'مخطط الكمرات',
      state: PlateState.built,
      measuredPaper: 'A2',
      measuredOn: '25d703e98',
      measuredScale: '1:100',
    ),
    PlateEntry(
      number: 'S-08',
      title: 'Beam details',
      titleAr: 'تفاصيل الكمرات',
      state: PlateState.built,
      // Measured on the reference building: 17 spans, 4 views. A3 holds them
      // only by splitting the plate into two sheets, so the answer is A2 at
      // 1:20 with a 13 per cent fill. This entry carried no measurement at all
      // before, and an empty record reads as a plate nobody measured.
      //
      // Re-measured after the plate became one sheet (schedule, elevation and
      // sections together) and after the composer learned to put the widest
      // view alone on the first row: the reference building designs four beam
      // sections, and its schedule, four elevations and four sections compose
      // on FIVE A2 sheets, smallest word 2.50 mm. The first sheet carries the
      // table (not to scale) beside an elevation at 1:10. The count and the scale are
      // the composer's, recorded - not a target. Squeezing the plate further
      // would print its words under 2.5 mm, which is the one thing a plate may
      // not do.
      measuredPaper: 'A1',
      // Every scale the plate prints, not the first sheet's. A five-sheet
      // plate carries 1:5 sections, 1:10 elevations and 1:20 details, and a
      // single number here would be a claim about four sheets it does not
      // describe - the reader who measures an elevation off the record's
      // "1:10" is right by luck, and the one who measures a section off it is
      // wrong by a factor of two.
      // Re-measured 31 Dec 2026, after every drawing declared the coarsest
      // scale it may print at: a beam detail may not go below 1:20, so the
      // sheet that carried details at 1:100 on A3 is gone, and the schedule now
      // gets a sheet of its own instead of sharing one with a drawing. Five
      // sheets still, and one of them is the schedule at NOT TO SCALE - a scale
      // the record has to hold, because the sheet prints it.
      // Re-measured 31 Dec 2026, after the plate became two: S-08 carries the
      // schedule and the elevations, S-08B the sections, because one plate is
      // built at one scale and the sections may not print coarser than 1:20
      // while the elevations need 1:50. On A1 the set is two sheets - the
      // elevations at 1:20 and the sections at 1:5 - and every word prints at
      // 2.50 mm. A2 splits the same set over four sheets and A4 refuses the
      // elevations by name, so A1 is the paper the building measures on.
      measuredOn: '25d703e98',
      measuredScale: '1:5, 1:20',
      measuredSheets: 2,
    ),
    // The beam plates are split by the kind of drawing, not by the section: a
    // building's four beam sections are four rows of one schedule, four
    // elevations on one sheet, and the details of a typical beam on one sheet.
    // A sheet per section was eight sheets for the same steel, and a man
    // comparing two sections had to turn a page between them.
    PlateEntry(
      number: 'S-09',
      title: 'Slab plan',
      titleAr: 'مخطط البلاطات',
      state: PlateState.built,
      // Measured on the reference building: six panels, 5 x 6 m, 130 mm at the
      // edges and 120 inside. The smallest sheet that holds the plan as one
      // sheet is A3, but at 1:200 - and a slab plan at 1:200 is not a drawing
      // anybody takes a dimension off on site. A2 at 1:50 is the sheet it is
      // read from, at a 40 per cent fill: the larger sheet is cheaper than a
      // plate nobody can use.
      measuredPaper: 'A2',
      measuredOn: '25d703e98',
      measuredScale: '1:50',
    ),
    // One slab, one plate. S-09 is the building's plan; this is the plate a
    // single panel is drawn on, and it needs its own number because
    // [PlateRegister.refusalFor] refuses a number the register does not hold -
    // a plate that borrowed S-09 would either duplicate it or be refused.
    //
    // Measured, not chosen: the plate of one 5 x 6 m panel, 180 mm thick, at
    // 1:20 prints its smallest word at 2.50 mm on A1 at a 59 per cent fill, its
    // four views (plan, section, detail, bar schedule) on one sheet. A2 holds
    // the same views on two sheets at 49 per cent, A3 on two at 25 per cent.
    PlateEntry(
      number: 'S-09B',
      title: 'Slab plate - one panel',
      titleAr: 'لوحة بلاطة - بلاطة واحدة',
      state: PlateState.built,
      measuredPaper: 'A1',
      measuredScale: '1:20',
    ),
    PlateEntry(
      number: 'S-10',
      title: 'Stair plan and section',
      titleAr: 'مخطط وقطاع السلم',
      state: PlateState.built,
      // Measured, not chosen: the plate's four views need 538 x 297 mm at
      // 1:20, which is 77 per cent of an A2 and 53 per cent of the height of
      // an A1. On A3 the plate cannot hold 1:20 at all - it comes back as two
      // sheets whose smallest word is 2.0 mm - so the register said a paper
      // the drawing cannot be read on.
      measuredPaper: 'A2',
      measuredOn: '25d703e98',
      measuredScale: '1:20',
    ),
    PlateEntry(
      number: 'S-11',
      title: 'Wall details',
      titleAr: 'تفاصيل الحوائط',
      // Two walls of the sample building, designed: the face and the section
      // of each. The reference building's model carries no wall, so this is
      // measured on the sample the tool states.
      //
      // A1, not A2: the elevation now carries what a fixer needs - the first
      // bar's set-out, the splice zone at the floor with its lap, the starters
      // below it, the axis, and the notes - and those took the room A2 had
      // left. Measured again after the detailing went in: A2 refuses the plate
      // at 2.00 mm, A1 holds it at 1:20.
      state: PlateState.built,
      measuredPaper: 'A1',
      measuredScale: '1:20',
    ),
    PlateEntry(
      number: 'S-12',
      title: 'General bar schedule',
      titleAr: 'جدول حديد التسليح العام',
      // Not to scale: 191 bars of the reference building, paged, and the sheet
      // prints «بدون مقياس» / NOT TO SCALE. A bar schedule is not a drawing
      // anybody measures off, and a scale on it would be a claim about a
      // drawing that does not exist. A1 holds every page on one sheet at a 28
      // per cent fill with its words at 2.5 mm; A2 needs two sheets.
      state: PlateState.built,
      measuredPaper: 'A1',
      measuredOn: '25d703e98',
      measuredScale: 'NTS',
    ),
  ];

  /// The plate a number names, or null when the number is not in the set.
  static PlateEntry? byNumber(String number) {
    final n = number.trim();
    for (final p in plates) {
      if (p.number == n) return p;
    }
    // A plate that needs more than one sheet takes a letter - S-08A, S-03A-C -
    // counted from the sheets it took, so it cannot be registered in advance: a
    // plate that takes five sheets today takes three tomorrow. A lettered
    // number inherits its base plate's entry; the part is the plate, printed in
    // parts.
    final m = RegExp(r'^(S-\d+)(?:-?[A-Z])+$').firstMatch(n);
    if (m != null) {
      for (final p in plates) {
        if (p.number == m.group(1)) return p;
      }
    }
    return null;
  }

  /// Every plate number a sentence mentions, in the order they appear: the
  /// numbers a note carries, so a test can hold each of them to the register.
  static List<String> referencesIn(String text) {
    final out = <String>[];
    for (final m in RegExp(r'\bS-\d{2}[a-z]?\b').allMatches(text)) {
      final n = m.group(0)!;
      if (!out.contains(n)) out.add(n);
    }
    return out;
  }

  /// Why a number cannot be printed on a sheet, or null when it can.
  ///
  /// Only the number is checked here.
  static String? unknownNumber(String number) {
    final p = byNumber(number);
    if (p == null) {
      return '$number is not in the register: no plate carries that number';
    }
    return null;
  }

  /// Why a plate cannot be drawn, or null when it can.
  ///
  /// A plate with no content is refused by name. An empty sheet carrying a
  /// number is worse than no sheet: the reader who receives the set cannot
  /// tell it is missing.
  static String? refusalFor(String number) {
    final p = byNumber(number);
    if (p == null) return '$number is not in the register: no such plate';
    switch (p.state) {
      case PlateState.todo:
        return '$number ${p.titleAr} has no content yet, so there is no sheet';
      case PlateState.notApplicable:
        return '$number ${p.titleAr} does not apply to this building, so there '
            'is no sheet';
      case PlateState.built:
      case PlateState.partial:
        return null;
    }
  }
}
