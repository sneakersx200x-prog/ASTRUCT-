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
  /// Drawn, composed, and carrying what it promises.
  done,

  /// Drawn, and short of something it names on its own face.
  partial,

  /// Nothing draws it yet.
  todo,
}

/// One plate of the set.
class PlateEntry {
  const PlateEntry({
    required this.number,
    required this.title,
    required this.titleAr,
    required this.state,
    this.paper = '',
    this.scale = '',
  });

  /// S-00, S-03a, S-11: the number on the sheet.
  final String number;
  final String title;
  final String titleAr;
  final PlateState state;

  /// What it prints on, and at what scale, once it has been drawn. Blank while
  /// the plate is a plan rather than a sheet.
  final String paper;
  final String scale;

  /// The ordinal the number carries: S-03a and S-03b are the third plate, in
  /// two parts, not the third and the fourth.
  int get ordinal => int.tryParse(
        RegExp(r'\d+').firstMatch(number)?.group(0) ?? '',
      ) ??
      0;

  /// The part letter, or '' when the plate is whole.
  String get part => RegExp(r'[a-z]$').firstMatch(number)?.group(0) ?? '';
}

/// The set.
class PlateRegister {
  const PlateRegister._();

  static const List<PlateEntry> plates = <PlateEntry>[
    PlateEntry(
      number: 'S-00',
      title: 'Cover and index',
      titleAr: 'الغلاف والفهرس',
      state: PlateState.done,
      paper: 'A1',
    ),
    PlateEntry(
      number: 'S-01',
      title: 'General notes',
      titleAr: 'ملاحظات عامة',
      state: PlateState.todo,
    ),
    PlateEntry(
      number: 'S-02',
      title: 'Foundation plan',
      titleAr: 'بلان الأساسات',
      state: PlateState.done,
      paper: 'A1',
      scale: '1:50',
    ),
    PlateEntry(
      number: 'S-03a',
      title: 'Combined footing details',
      titleAr: 'تفاصيل القاعدة المشتركة',
      state: PlateState.done,
      paper: 'A3',
      scale: '1:50',
    ),
    PlateEntry(
      number: 'S-03b',
      title: 'Pile cap details',
      titleAr: 'تفاصيل قاعدة الخازوق',
      state: PlateState.done,
      paper: 'A1',
      scale: '1:20',
    ),
    PlateEntry(
      number: 'S-04',
      title: 'Pile layout',
      titleAr: 'توزيع الخوازيق',
      state: PlateState.todo,
    ),
    PlateEntry(
      number: 'S-05',
      title: 'Column plan',
      titleAr: 'بلان الأعمدة',
      state: PlateState.done,
      paper: 'A1',
      scale: '1:50',
    ),
    PlateEntry(
      number: 'S-06',
      title: 'Column details',
      titleAr: 'تفاصيل الأعمدة',
      state: PlateState.done,
      paper: 'A2',
      scale: '1:5',
    ),
    PlateEntry(
      number: 'S-07',
      title: 'Beam plan',
      titleAr: 'بلان الكمرات',
      state: PlateState.todo,
    ),
    PlateEntry(
      number: 'S-08',
      title: 'Beam details',
      titleAr: 'تفاصيل الكمرات',
      state: PlateState.todo,
    ),
    PlateEntry(
      number: 'S-09',
      title: 'Slab plan',
      titleAr: 'بلان البلاطات',
      state: PlateState.partial,
      paper: 'A3',
      scale: '1:50',
    ),
    PlateEntry(
      number: 'S-10',
      title: 'Stair plan and section',
      titleAr: 'بلان وقطاع السلم',
      state: PlateState.done,
      paper: 'A3',
      scale: '1:50',
    ),
    PlateEntry(
      number: 'S-11',
      title: 'Wall details',
      titleAr: 'تفاصيل الحوائط',
      state: PlateState.done,
      paper: 'A3',
      scale: '1:50',
    ),
    PlateEntry(
      number: 'S-12',
      title: 'General bar schedule',
      titleAr: 'جدول حديد التسليح العام',
      state: PlateState.partial,
      paper: 'A2',
      scale: '1:20',
    ),
  ];

  /// The plate a number names, or null when the number is not in the set.
  static PlateEntry? byNumber(String number) {
    final n = number.trim();
    for (final p in plates) {
      if (p.number == n) return p;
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
  /// Only the number is checked here. Whether the plate has content is a
  /// question about the building, and the caller that knows the building asks
  /// it; a kernel that refused every plate its register marks todo would refuse
  /// the beam sheet it can already draw.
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
    if (p.state == PlateState.todo) {
      return '$number ${p.titleAr} has no content yet, so there is no sheet';
    }
    return null;
  }
}
