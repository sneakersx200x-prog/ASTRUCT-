// What the building is used for, as table (4-1) states it.
//
// A new project asks one question about use instead of eight numbers about
// loads: nobody knows his finishes load before he has drawn anything, and the
// code already states the live load for the occupancy. This is the bridge
// between the two: the use he picks, and the row of table (4-1) that answers it.
//
// Only the floor's live load is stated by the table. The dead-load components -
// finishes, soffit plaster, partitions, other dead - are not in table (4-1) at
// all: they are built up from the layers of the floor, and a number invented for
// them here would be the app designing a building nobody described. So this
// answers for `live` and says so for the rest, and the card names what is left.
import 'live_load_table.dart';

/// The uses the code's table states a floor row for.
///
/// Table (4-1) prints five sections: roofs, residential, administrative,
/// hospitals, and schools and universities. Retail and storage are not rows of
/// this table, and an occupancy invented to fill the list would be a row the
/// engineer cannot find in the code he answers to.
enum Occupancy {
  residential('Residential', 'residential.rooms'),
  office('Office', 'admin.offices'),
  school('School', 'school.classrooms'),
  hospital('Hospital', 'hospital.patient.rooms');

  const Occupancy(this.labelKey, this.floorRowId);

  /// The name in the reader's language, as a dictionary key.
  final String labelKey;

  /// The row of table (4-1) this use is designed on.
  final String floorRowId;

  LiveLoadRow? get floorRow => LiveLoadTable.byId(floorRowId);

  /// The floor's live load the table states, or null when its row is a range or
  /// per metre of height - a figure the engineer has to choose, not one the app
  /// can take for him.
  double? get floorKnm2 {
    final LiveLoadRow? row = floorRow;
    if (row == null) return null;
    if (row.kind == LiveLoadKind.single || row.kind == LiveLoadKind.atLeast) {
      return row.value;
    }
    return null;
  }

  /// The row as the form prints it: the code's own words, and the page.
  String get source => floorRow == null
      ? ''
      : '${floorRow!.en} · ${floorRow!.page}';
}

/// The roof's slope, as table (4-1) divides it.
///
/// The table's break is tan(alpha) = 0.60 and it prints three cases. The band is
/// what the engineer answers; the number itself stays on the wind page, where
/// the slope is a fact about the building rather than a choice about a load.
enum RoofSlope {
  flat('Flat', 0.0),
  upTo06('Slope up to tan a = 0.60', 0.60),
  over06('Slope over tan a = 0.60', 0.75);

  const RoofSlope(this.labelKey, this.representativeTan);

  final String labelKey;

  /// A value inside the band, used only to pick the table's row. It is never
  /// written into the project: the slope is the wind page's number.
  final double representativeTan;
}

/// The roof's three answers, and the row of table (4-1) they pick.
///
/// A roof load is not one question: the table divides by whether the roof can
/// be reached, whether it is rigid or flexible, and its slope. Answered
/// together, they pick a row; answered partly, they pick nothing - and the form
/// says which answer is missing rather than creating a project with no roof
/// load in it.
class RoofAnswers {
  const RoofAnswers({
    required this.accessible,
    required this.rigid,
    required this.slope,
  });

  final bool accessible;
  final bool rigid;
  final RoofSlope slope;

  /// The row these three pick, or null when the table has none for them.
  LiveLoadRow? get row => LiveLoadTable.roofRow(
        tanSlope: slope.representativeTan,
        accessible: accessible,
        rigid: rigid,
      );

  /// The roof's live load the table states, or null when the row gives a range
  /// or per-metre figure: the table then leaves the number to the engineer, and
  /// the app does not choose it.
  double? get liveKnm2 {
    final LiveLoadRow? r = row;
    if (r == null) return null;
    if (r.kind == LiveLoadKind.single || r.kind == LiveLoadKind.atLeast) {
      return r.value;
    }
    return null;
  }
}
