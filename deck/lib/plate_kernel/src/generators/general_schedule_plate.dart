/// The general bar schedule: every bar in the building in one table.
///
/// The element plates each print their own bars beside their own drawing. This
/// is the one the buyer and the fixer count against: every bar, once, with its
/// mark, diameter, shape, cut length and count - so a delivery note can be
/// checked against a sheet instead of against a pile of details.
///
/// The rows are the engine's own ([BarRow] carries the engine's mark), so a bar
/// here and a bar on its element plate are the same bar with the same name.
library;

import '../../claude/bar_schedule_table.dart';
import '../entity.dart';
import '../geom.dart';
import '../layer.dart';
import '../plate_view.dart';

/// A general bar schedule on one plate.
class GeneralSchedulePlate {
  const GeneralSchedulePlate({
    required this.rows,
    this.title = 'GENERAL BAR SCHEDULE',
    this.scaleDenominator = 100,
    this.printedTextMm = 2.5,
    this.rowsPerPage = 40,
    this.notes = const <String>[],
  });

  final List<BarRow> rows;
  final String title;
  final double scaleDenominator;
  final double printedTextMm;

  /// The lines printed under the table: one per row the design could not count,
  /// with its mark and the engine's reason.
  ///
  /// A reason is a sentence, and a sentence in a column widens the table from
  /// 84 mm to 351 mm and wrecks the sheet. The shop drawing's own convention is
  /// the note under the table, keyed by the mark the row prints: the row stays
  /// the width it was, and the sentence is on the same sheet, where a reader
  /// looks for it.
  final List<String> notes;

  /// How many rows one page carries.
  ///
  /// A building's general schedule is longer than a sheet: 191 bars do not fit
  /// any standard size, and a table shrunk until they do is a table nobody can
  /// read a mark off. So the plate is pages, and the composer puts them on the
  /// sheets the set runs to.
  final int rowsPerPage;

  /// The printed size of a block of [rows] rows: the table's own width and
  /// height from its own numbers, plus the band the composer hangs above a view
  /// for its title and notes.
  ///
  /// The band is measured, not chosen: a block of 40 rows composes 286 mm tall
  /// on the sheet and the table itself is 7 + 40 x 6 + 2 = 249 mm, so the band
  /// is 37 mm. The number is here because the block count per sheet is computed
  /// from it, and a capacity that ignores the title is a capacity that refuses
  /// on the last row.
  static const double bandMm = 37;

  /// One block of [rows] rows as it prints, in paper millimetres.
  static ({double widthMm, double heightMm}) blockMm(List<BarRow> rows) {
    final BarScheduleTable table = BarScheduleTable(
      rows: rows,
      title: 'GENERAL BAR SCHEDULE',
      textHeightMm: 2.5,
      rowHeightMm: 6,
      headerHeightMm: 7,
      paddingMm: 1,
    );
    return (widthMm: table.widthMm, heightMm: table.heightMm + bandMm);
  }

  /// The table at the scale the composer is trying.
  ///
  /// The table is built in printed millimetres times the scale, so its text
  /// prints at [printedTextMm] whatever the sheet's scale - the same rule the
  /// element schedules follow.
  List<PlateView> viewsAt(double d) {
    final List<List<BarRow>> pages = <List<BarRow>>[
      for (var i = 0; i < rows.length; i += rowsPerPage)
        rows.sublist(i, i + rowsPerPage > rows.length ? rows.length : i + rowsPerPage),
    ];
    if (pages.isEmpty) pages.add(const <BarRow>[]);
    return <PlateView>[
      for (var i = 0; i < pages.length; i++)
        view(d,
            pageRows: pages[i],
            label: pages.length == 1
                ? title
                : '$title (${i + 1}/${pages.length})'),
    ];
  }

  PlateView view(double d, {List<BarRow>? pageRows, String? label}) {
    // A schedule is not drawn to scale: its rows are printed millimetres on any
    // sheet, and the scale in the block says so. Everything here is built at
    // 1:1 and the view says 1:1, so the composer never divides a table down to
    // a size where its words stop being readable.
    const double k = 1;
    final BarScheduleTable table = BarScheduleTable(
      rows: pageRows ?? rows,
      title: label ?? title,
      textHeightMm: printedTextMm,
      // The table's own numbers are printed millimetres; the plate is drawn in
      // model millimetres, so every length is multiplied by the denominator.
      rowHeightMm: 6 * k,
      headerHeightMm: 7 * k,
      paddingMm: 1 * k,
    );
    return PlateView(
      label: label ?? title,
      view: View(
        name: label ?? title,
        title: label ?? title,
        scaleDenominator: 1,
        entities: <Ent>[
          for (final Object e in table.entities(at: const Pt(0, 0)))
            if (e is Ent) e,
        ],
      ),
      notes: notes,
      notToScale: true,
      minScaleDenominator: 1,
      layerSet: LayerCatalog.standard,
    );
  }
}
