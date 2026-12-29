// Table (4-1) of ECP 201/2011, "الأحمال الحية للمباني المختلفة" - imposed loads
// by occupancy - read off the printed pages 31 and 32 of the code itself.
//
// The app used to hold one live load: `liveKnm2`, a single number, so every
// building it designed was the residential building his sheet happened to be set
// to. The sheet read the table through a selector (`Inputs!C67`); the app lost
// the selector and kept the number. This file is the table, and it is read from
// the code rather than from the sheet: a number copied out of the sheet is a
// number nobody can trace, and the code is the copy the engineer answers to.
//
// Three of the table's rows are not a number, and each needs its own treatment
// rather than a default:
//
//   * a range ("0.20-0.60", "5-10"): the code gives the limits and leaves the
//     choice to the engineer. Taking the lower end as a default would be taking a
//     decision he did not make, and the lower end is the unsafe one.
//   * per metre of height ("2/m ارتفاع"): not a kN/m2 at all until a height is
//     given.
//   * "فأكثر" (at least): the table's figure is a floor, and §1-4 p.30 says the
//     loads of this chapter are minimums that may not be reduced.
//
// Pure Dart: no Flutter, no file.

/// How a row's load is stated.
enum LiveLoadKind {
  /// One number, kN/m2.
  single,

  /// A range, [min] to [max], the engineer picks inside it.
  range,

  /// kN/m2 per metre of height: needs a height before it is a load.
  perMetreHeight,

  /// A floor: the entered value may be greater, never less.
  atLeast,
}

/// One row of table (4-1): what it is, what it gives, and the page it is on.
class LiveLoadRow {
  const LiveLoadRow({
    required this.id,
    required this.en,
    required this.ar,
    required this.page,
    required this.kind,
    this.value,
    this.min,
    this.max,
    this.noteEn,
    this.noteAr,
  });

  /// Stable key, written into the project and never shown.
  final String id;
  final String en;
  final String ar;

  /// The printed page the row was read on, so the screen can print it beside the
  /// number.
  final String page;
  final LiveLoadKind kind;

  /// The row's figure for [LiveLoadKind.single] and [LiveLoadKind.atLeast].
  final double? value;

  /// The range's two ends, for [LiveLoadKind.range].
  final double? min, max;

  final String? noteEn;
  final String? noteAr;

  /// The floor the entered value may not go under, when the row has one.
  double? get floorKnm2 => kind == LiveLoadKind.single || kind == LiveLoadKind.atLeast
      ? value
      : (kind == LiveLoadKind.range ? min : null);
}

/// What an entered value means for its row.
enum LiveLoadVerdict {
  /// Inside the row: usable.
  ok,

  /// The row is a range and no value was picked inside it yet.
  rangeNotPicked,

  /// The row is per metre of height and no height was given.
  heightMissing,

  /// The value is below the table. §1-4 p.30: these are minimums.
  belowTable,

  /// The value is above a range's upper end, which the code does not allow.
  aboveRange,

  /// Nothing entered.
  notEntered,
}

/// The table, in the code's own order.
///
/// Every row carries the page it was read on. The roof rows are on printed p.31
/// and the floors on p.32; the footnote on both pages is kept in [footnoteEn].
class LiveLoadTable {
  const LiveLoadTable._();

  static const String sourceEn =
      'ECP 201/2011, table (4-1), printed p.31-32';
  static const String sourceAr = 'الكود المصري 201/2011، جدول (4-1)، ص.⁦31-32⁩';

  static const String footnoteEn =
      'For roofs, both the uniform and the concentrated cases of the actual '
      'loads are taken, so that the greatest effect on the structural elements '
      'is covered.';
  static const String footnoteAr =
      'عند حساب الأحمال على الأسقف، يتم أخذ حالات التحميل لكل من الأحمال '
      'المنتظمة والمركزة الناتجة عن الأحمال الفعلية بحيث تعطى أقصى تأثير على '
      'العناصر الإنشائية.';

  /// أ- الأسطح النهائية, printed p.31. The row that applies is chosen by the
  /// slope: tan(alpha) = 0.60 is the break in the table, and whether the roof can
  /// be reached decides between the "can be reached" and "cannot" rows.
  static const List<LiveLoadRow> roofs = <LiveLoadRow>[
    LiveLoadRow(
      id: 'roof.flat.unreachable.flexible',
      en: 'Roof, horizontal, not accessible: flexible',
      ar: 'سطح أفقي لا يمكن الوصول إليه: مرن',
      page: 'p.31',
      kind: LiveLoadKind.single,
      value: 0.6,
    ),
    LiveLoadRow(
      id: 'roof.flat.unreachable.rigid',
      en: 'Roof, horizontal, not accessible: rigid',
      ar: 'سطح أفقي لا يمكن الوصول إليه: جاسئ',
      page: 'p.31',
      kind: LiveLoadKind.single,
      value: 1.0,
    ),
    LiveLoadRow(
      id: 'roof.sloped.to06.unreachable.flexible',
      en: 'Roof, slope up to tan a = 0.60, not accessible: flexible',
      ar: 'سطح ميل حتى ظا أ = 0.60 وغير مستخدم: مرن',
      page: 'p.31',
      kind: LiveLoadKind.range,
      min: 0.20,
      max: 0.60,
      noteEn: 'The table gives the range and leaves the value to the engineer.',
      noteAr: 'الجدول بيدي المدى ويسيب القيمة للمهندس.',
    ),
    LiveLoadRow(
      id: 'roof.sloped.to06.unreachable.rigid',
      en: 'Roof, slope up to tan a = 0.60, not accessible: rigid',
      ar: 'سطح ميل حتى ظا أ = 0.60 وغير مستخدم: جاسئ',
      page: 'p.31',
      kind: LiveLoadKind.range,
      min: 0.50,
      max: 1.0,
    ),
    LiveLoadRow(
      id: 'roof.sloped.over06.unreachable.flexible',
      en: 'Roof, slope over tan a = 0.60, not accessible: flexible',
      ar: 'سطح ميل أكبر من ظا أ = 0.60 وغير مستخدم: مرن',
      page: 'p.31',
      kind: LiveLoadKind.single,
      value: 0.20,
    ),
    LiveLoadRow(
      id: 'roof.sloped.over06.unreachable.rigid',
      en: 'Roof, slope over tan a = 0.60, not accessible: rigid',
      ar: 'سطح ميل أكبر من ظا أ = 0.60 وغير مستخدم: جاسئ',
      page: 'p.31',
      kind: LiveLoadKind.single,
      value: 0.50,
    ),
    LiveLoadRow(
      id: 'roof.flat.accessible',
      en: 'Roof, horizontal, accessible',
      ar: 'سطح أفقي يمكن الوصول إليه (مستخدم)',
      page: 'p.31',
      kind: LiveLoadKind.atLeast,
      value: 2.0,
      noteEn: 'The table allows the prevailing live load of the repeated floor '
          'instead, where that is greater.',
      noteAr: 'الجدول بيسمح بحمل الدور المتكرر الغالب بدلها لو كان أكبر.',
    ),
    LiveLoadRow(
      id: 'roof.sloped.to06.accessible',
      en: 'Roof, slope up to tan a = 0.60, accessible',
      ar: 'سطح ميل حتى ظا أ = 0.60 ويمكن الوصول إليه (مستخدم)',
      page: 'p.31',
      kind: LiveLoadKind.range,
      min: 0.50,
      max: 2.0,
      noteEn: 'Determined by the slope, per the table.',
      noteAr: 'تحدد تبعًا للميل، حسب الجدول.',
    ),
    LiveLoadRow(
      id: 'roof.sloped.over06.accessible',
      en: 'Roof, slope over tan a = 0.60, accessible',
      ar: 'سطح ميل أكبر من ظا أ = 0.60 ويمكن الوصول إليه',
      page: 'p.31',
      kind: LiveLoadKind.single,
      value: 0.50,
    ),
  ];

  /// ب- المباني السكنية, printed p.32.
  static const List<LiveLoadRow> residential = <LiveLoadRow>[
    LiveLoadRow(
      id: 'residential.rooms',
      en: 'Residential: rooms',
      ar: 'مباني سكنية: غرف سكنية',
      page: 'p.32',
      kind: LiveLoadKind.atLeast,
      value: 2.0,
    ),
    LiveLoadRow(
      id: 'residential.stairs.kitchens.baths',
      en: 'Residential: stairs, kitchens, bathrooms',
      ar: 'مباني سكنية: سلالم، مطابخ، حمامات',
      page: 'p.32',
      kind: LiveLoadKind.atLeast,
      value: 3.0,
    ),
    LiveLoadRow(
      id: 'residential.balconies',
      en: 'Residential: balconies',
      ar: 'مباني سكنية: بلكونات',
      page: 'p.32',
      kind: LiveLoadKind.atLeast,
      value: 3.0,
    ),
  ];

  /// ج- المباني الإدارية, printed p.32.
  static const List<LiveLoadRow> administrative = <LiveLoadRow>[
    LiveLoadRow(
      id: 'admin.offices',
      en: 'Administrative: office rooms',
      ar: 'مباني إدارية: غرف مكاتب',
      page: 'p.32',
      kind: LiveLoadKind.atLeast,
      value: 2.5,
    ),
    LiveLoadRow(
      id: 'admin.file.rooms',
      en: 'Administrative: file rooms in offices',
      ar: 'مباني إدارية: غرف حفظ الملفات في المكاتب',
      page: 'p.32',
      kind: LiveLoadKind.perMetreHeight,
      value: 2.0,
      noteEn: '2 kN/m2 per metre of storage height: not a load until the height '
          'is given.',
      noteAr: '٢ كن/م² لكل متر ارتفاع تخزين: مش حمل قبل ما الارتفاع يتحدد.',
    ),
    LiveLoadRow(
      id: 'admin.archive',
      en: 'Administrative: archive',
      ar: 'مباني إدارية: أرشيف',
      page: 'p.32',
      kind: LiveLoadKind.range,
      min: 5.0,
      max: 10.0,
    ),
    LiveLoadRow(
      id: 'admin.stairs',
      en: 'Administrative: stairs',
      ar: 'مباني إدارية: سلالم',
      page: 'p.32',
      kind: LiveLoadKind.atLeast,
      value: 4.0,
    ),
    LiveLoadRow(
      id: 'admin.balconies',
      en: 'Administrative: balconies',
      ar: 'مباني إدارية: بلكونات',
      page: 'p.32',
      kind: LiveLoadKind.atLeast,
      value: 4.0,
    ),
  ];

  /// د- المستشفيات, printed p.32.
  static const List<LiveLoadRow> hospitals = <LiveLoadRow>[
    LiveLoadRow(
      id: 'hospital.patient.rooms',
      en: 'Hospitals: patient treatment rooms',
      ar: 'مستشفيات: غرف علاج المرضى',
      page: 'p.32',
      kind: LiveLoadKind.atLeast,
      value: 2.5,
    ),
    LiveLoadRow(
      id: 'hospital.wards',
      en: 'Hospitals: patient wards',
      ar: 'مستشفيات: عنابر علاج المرضى',
      page: 'p.32',
      kind: LiveLoadKind.atLeast,
      value: 2.5,
    ),
    LiveLoadRow(
      id: 'hospital.operating',
      en: 'Hospitals: operating rooms',
      ar: 'مستشفيات: غرف الجراحة',
      page: 'p.32',
      kind: LiveLoadKind.atLeast,
      value: 4.0,
    ),
    LiveLoadRow(
      id: 'hospital.xray',
      en: 'Hospitals: X-ray rooms',
      ar: 'مستشفيات: غرف الأشعة',
      page: 'p.32',
      kind: LiveLoadKind.atLeast,
      value: 4.0,
    ),
    LiveLoadRow(
      id: 'hospital.stairs.corridors',
      en: 'Hospitals: stairs and corridors',
      ar: 'مستشفيات: سلالم وطرقات',
      page: 'p.32',
      kind: LiveLoadKind.atLeast,
      value: 4.0,
    ),
    LiveLoadRow(
      id: 'hospital.balconies',
      en: 'Hospitals: balconies',
      ar: 'مستشفيات: بلكونات',
      page: 'p.32',
      kind: LiveLoadKind.atLeast,
      value: 4.0,
    ),
  ];

  /// هـ- المدارس والجامعات, printed p.32.
  static const List<LiveLoadRow> schools = <LiveLoadRow>[
    LiveLoadRow(
      id: 'school.classrooms',
      en: 'Schools and universities: classrooms',
      ar: 'مدارس وجامعات: فصول',
      page: 'p.32',
      kind: LiveLoadKind.atLeast,
      value: 3.0,
    ),
    LiveLoadRow(
      id: 'school.labs',
      en: 'Schools and universities: laboratories',
      ar: 'مدارس وجامعات: معامل',
      page: 'p.32',
      kind: LiveLoadKind.atLeast,
      value: 4.0,
    ),
    LiveLoadRow(
      id: 'school.gyms',
      en: 'Schools and universities: gymnasiums',
      ar: 'مدارس وجامعات: صالات رياضية',
      page: 'p.32',
      kind: LiveLoadKind.atLeast,
      value: 5.0,
    ),
    LiveLoadRow(
      id: 'school.book.stacks',
      en: 'Schools and universities: book rooms with shelves and aisles',
      ar: 'مدارس وجامعات: غرف حفظ الكتب ذات أرفف وممرات',
      page: 'p.32',
      kind: LiveLoadKind.atLeast,
      value: 10.0,
    ),
    LiveLoadRow(
      id: 'school.book.store',
      en: 'Schools and universities: book storage rooms',
      ar: 'مدارس وجامعات: غرف تخزين الكتب',
      page: 'p.32',
      kind: LiveLoadKind.perMetreHeight,
      value: 4.0,
      noteEn: '4 kN/m2 per metre of height: not a load until the height is given.',
      noteAr: '٤ كن/م² لكل متر ارتفاع: مش حمل قبل ما الارتفاع يتحدد.',
    ),
    LiveLoadRow(
      id: 'school.lecture.halls',
      en: 'Schools and universities: lecture halls',
      ar: 'مدارس وجامعات: مدرجات',
      page: 'p.32',
      kind: LiveLoadKind.atLeast,
      value: 4.0,
    ),
    LiveLoadRow(
      id: 'school.stairs.corridors',
      en: 'Schools and universities: stairs and corridors',
      ar: 'مدارس وجامعات: سلالم وطرقات',
      page: 'p.32',
      kind: LiveLoadKind.atLeast,
      value: 4.0,
    ),
  ];

  /// Every row, roofs first, in the table's own order.
  static const List<LiveLoadRow> all = <LiveLoadRow>[
    ...roofs,
    ...residential,
    ...administrative,
    ...hospitals,
    ...schools,
  ];

  static LiveLoadRow? byId(String id) {
    for (final LiveLoadRow r in all) {
      if (r.id == id) return r;
    }
    return null;
  }

  /// The roof row the slope picks, or null when the slope is not stated.
  ///
  /// The table's break is tan(alpha) = 0.60. Null in, null out: a roof whose
  /// slope nobody stated is not a flat roof, it is an unstated roof - the slope
  /// changes the row in both directions, so no default is the safe one.
  static LiveLoadRow? roofRow({required double? tanSlope, required bool accessible, required bool rigid}) {
    if (tanSlope == null) return null;
    final String s;
    if (tanSlope < 0.60 - 1e-9) {
      s = 'flat';
    } else if ((tanSlope - 0.60).abs() <= 1e-9) {
      s = 'to06';
    } else {
      s = 'over06';
    }
    final String kind = rigid ? 'rigid' : 'flexible';
    final String id = s == 'flat'
        ? (accessible ? 'roof.flat.accessible' : 'roof.flat.unreachable.$kind')
        : (accessible
              ? 'roof.sloped.$s.accessible'
              : 'roof.sloped.$s.unreachable.$kind');
    return byId(id);
  }

  /// What the entered value means for the row.
  ///
  /// A value below the table is refused, not accepted: §1-4 of printed p.30 says
  /// the loads of this chapter are minimums that may not be reduced.
  static LiveLoadVerdict check(
    LiveLoadRow row,
    double? entered, {
    double? heightM,
  }) {
    if (row.kind == LiveLoadKind.perMetreHeight) {
      if (heightM == null || heightM <= 0) return LiveLoadVerdict.heightMissing;
      if (entered == null) return LiveLoadVerdict.notEntered;
      final double floor = row.value! * heightM;
      return entered < floor - 1e-9
          ? LiveLoadVerdict.belowTable
          : LiveLoadVerdict.ok;
    }
    if (entered == null) {
      return row.kind == LiveLoadKind.range
          ? LiveLoadVerdict.rangeNotPicked
          : LiveLoadVerdict.notEntered;
    }
    switch (row.kind) {
      case LiveLoadKind.single:
        // A single figure is what the code states, not a floor to go over: the
        // engineer may still raise it under §1-4, and that is his decision to
        // record, so it is accepted and shown against the table's figure.
        return entered < row.value! - 1e-9
            ? LiveLoadVerdict.belowTable
            : LiveLoadVerdict.ok;
      case LiveLoadKind.atLeast:
        return entered < row.value! - 1e-9
            ? LiveLoadVerdict.belowTable
            : LiveLoadVerdict.ok;
      case LiveLoadKind.range:
        if (entered < row.min! - 1e-9) return LiveLoadVerdict.belowTable;
        if (entered > row.max! + 1e-9) return LiveLoadVerdict.aboveRange;
        return LiveLoadVerdict.ok;
      case LiveLoadKind.perMetreHeight:
        return LiveLoadVerdict.ok; // handled above
    }
  }
}
