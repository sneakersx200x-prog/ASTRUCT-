// ---------------------------------------------------------------------------
// بند ٨، ص.٦-٧، من 6-2-1-2-3 «التسليح»:
//
//   «أصغر قطر للأسياخ الرئيسية هو ٦ مم للأسياخ المستقيمة و٨ مم للأسياخ المكوسحة
//    ويمكن استعمال أسياخ ذات قطر أصغر في حالة استعمال الشبك أو في الوحدات سابقة
//    الصب.»
//
// Read at 400 dpi from PDF 198; the footer prints ٦-٧ (offset +191).
//
// Two floors, one bar list, and one exception. A straight bar is at least 6 mm,
// a deformed bar at least 8 mm, and the two forms where the clause allows
// smaller - welded mesh and precast units - are named rather than left to be
// inferred. The list this app chooses from starts at 10 mm, so nothing today is
// near the floor; the guard is here because the list is a constant someone will
// edit, and a 6 mm deformed bar in it would be a bar the clause does not allow.
// ---------------------------------------------------------------------------

/// The steel forms بند ٨ sorts, with the clause's two exceptions.
enum SlabBarForm {
  /// أسياخ مستقيمة: a straight bar, floor 6 mm.
  straight,

  /// أسياخ مكوسحة: a deformed bar, floor 8 mm.
  deformed,

  /// شبك التسليح: welded mesh, where the clause allows a smaller bar.
  weldedMesh,

  /// الوحدات سابقة الصب: a precast unit, where it allows one too.
  precastUnit,
}

/// The smallest main bar the clause allows for a form, mm. Null where the
/// clause allows a smaller bar than either floor.
double? slabMainBarFloorMm(SlabBarForm form) => switch (form) {
  SlabBarForm.straight => 6,
  SlabBarForm.deformed => 8,
  SlabBarForm.weldedMesh => null,
  SlabBarForm.precastUnit => null,
};

/// بند ٨ for one bar: does its diameter clear the floor for its form?
class SlabBarDiameterVerdict {
  const SlabBarDiameterVerdict({required this.diameterMm, required this.form});

  final double diameterMm;
  final SlabBarForm form;

  double? get floorMm => slabMainBarFloorMm(form);

  /// True where the clause's floor is met, and true where the clause names an
  /// exception - a smaller bar is allowed there, not required.
  bool get meets {
    final double? floor = floorMm;
    if (floor == null) return diameterMm > 0;
    return diameterMm + 1e-9 >= floor;
  }

  String get lineEn {
    final double? floor = floorMm;
    if (floor == null) {
      return 'item 8 (p.6-7): ${_f(diameterMm)} mm - a ${_name(form)}, where '
          'the clause allows a bar smaller than its 6 and 8 mm floors';
    }
    return meets
        ? 'item 8 (p.6-7): ${_f(diameterMm)} mm clears the ${_f(floor)} mm '
            'floor for a ${_name(form)}'
        : 'item 8 (p.6-7): ${_f(diameterMm)} mm is below the ${_f(floor)} mm '
            'floor for a ${_name(form)}';
  }

  static String _name(SlabBarForm f) => switch (f) {
    SlabBarForm.straight => 'straight bar',
    SlabBarForm.deformed => 'deformed bar',
    SlabBarForm.weldedMesh => 'welded mesh',
    SlabBarForm.precastUnit => 'precast unit',
  };

  static String _f(double v) => v.toStringAsFixed(v == v.roundToDouble() ? 0 : 1);
}

/// بند ٨ for one bar. A non-positive diameter is not a bar.
SlabBarDiameterVerdict slabBarDiameterVerdict({
  required double diameterMm,
  required SlabBarForm form,
}) {
  if (diameterMm <= 0) {
    throw ArgumentError.value(diameterMm, 'diameterMm', 'a bar has a diameter');
  }
  return SlabBarDiameterVerdict(diameterMm: diameterMm, form: form);
}

/// The bar list this app chooses from, with بند ٨'s floor applied. The list is
/// a constant; this is what stops an edit to it from putting a bar in a slab
/// that the clause does not allow there.
List<double> slabBarsAllowedByClause({
  required List<double> diameters,
  required SlabBarForm form,
}) => diameters
    .where((double d) => slabBarDiameterVerdict(diameterMm: d, form: form).meets)
    .toList(growable: false);
