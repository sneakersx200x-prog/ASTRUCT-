p = '/workspace/ast/deck/lib/screens/results/results_data.dart'
s = open(p).read()

# imports
s = s.replace(
    "import '../../engine/design/column/column_engine.dart';",
    "import '../../engine/design/column/column_engine.dart';\n"
    "import '../../engine/design/column/effective_length.dart';\n"
    "import '../../engine/design/model/footings_for_3d.dart' show kFootingsModule;",
    1,
)

old = """    if (noGrades == null) {
      columns = modelColumnDesign(
        model,
        ColumnsConfig(fcu: grades.fcu, fy: grades.fy),
      );
      footings = footingsForModel(
        model,
        config: FootingsConfig(fcu: grades.fcu, fy: grades.fy),
      );"""

new = """    if (noGrades == null) {
      // The building's own config, assembled the way the Columns page and the
      // Footings page assemble theirs: the cover, the floor count, the two
      // heights and the deepest beam come from the model, the ends from the
      // project's own cell, and the soil from the footing fields. Nothing here
      // is a default the app chose: a config without its cover designs nothing,
      // and a footing designed on a bearing pressure nobody entered is a footing
      // for another site.
      final List<double> heights = model.storeyHeights;
      final double beamMaxDepthMm = model.beamDepthPerLine.isEmpty
          ? 0
          : model.beamDepthPerLine.values.reduce(
                  (double a, double b) => a > b ? a : b,
                ) *
                1000;
      final ColumnEndCase? endCase = _endCase(project);
      final ColumnsConfig columnsConfig = ColumnsConfig(
        fcu: grades.fcu,
        fy: grades.fy,
        keManual: columnKeManual(inputs),
        coverMm: coverInputs(inputs).columnMm,
        nFloors: model.floors,
        hGroundM: heights.isEmpty ? 3.5 : heights.first,
        hTypicalM: heights.length > 1 ? heights[1] : 3.0,
        beamMaxDepthMm: beamMaxDepthMm,
        topEndCase: endCase,
        bottomEndCase: endCase,
      );
      columns = modelColumnDesign(model, columnsConfig);
      footings = footingsForModel(
        model,
        config: _footingsConfig(project, grades) ??
            FootingsConfig(fcu: grades.fcu, fy: grades.fy),
      );"""

assert old in s
s = s.replace(old, new, 1)

# helpers, appended before the _subtitle helper
anchor = "  /// `5 floors · 15.0 × 12.0 m · saved 2026-12-26 09:12`, from the project."
helpers = """  /// The column end case the project holds, or null when it holds none: a
  /// column whose ends nobody stated is refused, not designed on a guessed
  /// slenderness.
  static ColumnEndCase? _endCase(Project project) {
    final int? n = project.maybeNumber('model', 'columnEndCase')?.round();
    if (n == null) return null;
    for (final ColumnEndCase c in ColumnEndCase.values) {
      if (c.number == n) return c;
    }
    return null;
  }

  /// The soil the footings are designed on, from the project's own fields.
  ///
  /// Null when any of them is empty: the six are the report's numbers and the
  /// screen is not the place to stand in for one. A design refused here leaves
  /// the footing lines saying no footing has been designed, which is what the
  /// bill's own sentences then print.
  static FootingsConfig? _footingsConfig(Project project, MaterialsReadiness grades) {
    final double? qAllow = project.maybeNumber(kFootingsModule, 'qAllow');
    final double? foundingDepth = project.maybeNumber(kFootingsModule, 'foundingDepth');
    final double? cover = project.maybeNumber(kFootingsModule, 'cover');
    final double? fcu = project.maybeNumber(kFootingsModule, 'fcu') ?? grades.fcu;
    final double? fy = project.maybeNumber(kFootingsModule, 'fy') ?? grades.fy;
    final double? serviceRatio = project.maybeNumber(kFootingsModule, 'serviceRatio');
    if (qAllow == null ||
        foundingDepth == null ||
        cover == null ||
        fcu == null ||
        fy == null ||
        serviceRatio == null) {
      return null;
    }
    return FootingsConfig(
      qAllow: qAllow,
      foundingDepth: foundingDepth,
      coverOverrideMm: cover,
      correctedCover: true,
      fcu: fcu,
      fy: fy,
      serviceRatio: serviceRatio,
    );
  }

"""
assert anchor in s
s = s.replace(anchor, helpers + anchor, 1)
open(p, 'w').write(s)
print('patched')
