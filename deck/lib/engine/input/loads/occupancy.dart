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
