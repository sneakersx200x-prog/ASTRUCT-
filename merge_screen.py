import re

old = open('/workspace/ast/deck/lib/screens/results/quantities_screen_old.dart').read()
cur = open('/workspace/ast/deck/lib/screens/results/quantities_screen.dart').read()

# ---- the board's own widgets, taken from the ported board page
def grab(src, name):
    i = src.index('class %s extends StatelessWidget {' % name)
    # find the end: next "\nclass " after i
    j = src.index('\nclass ', i + 10)
    return src[i:j]

family_table = grab(cur, '_FamilyTable')
family_tile = grab(cur, '_FamilyTile')
bill_section = grab(cur, '_BillSection')

# ---- the merged page
merged = old

# 1. imports: the board's own data and the engine it reads
merged = merged.replace(
    "import '../widgets/kpi_card.dart';",
    "import '../widgets/kpi_card.dart';\n"
    "import '../../engine/design/quantities/concrete_rows.dart';\n"
    "import '../../engine/design/quantities/quantity_board.dart';\n"
    "import '../../widgets/concrete_bill_table.dart';\n"
    "import 'bill_lines.dart';\n"
    "import 'results_data.dart';",
    1,
)

# 2. the page becomes stateful: the board is expensive, read once per change
merged = merged.replace(
    """class QuantitiesScreen extends StatelessWidget {
  const QuantitiesScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(""",
    """class QuantitiesScreen extends StatefulWidget {
  const QuantitiesScreen({Key? key}) : super(key: key);

  @override
  State<QuantitiesScreen> createState() => _QuantitiesScreenState();
}

class _QuantitiesScreenState extends State<QuantitiesScreen> {
  ResultsData? _data;
  int? _key;

  /// The board's numbers, read once per set of values: the column design solves
  /// every beam line and the footings design runs the whole chain, so a rebuild
  /// - a theme, a language, a scroll - must not pay them again.
  ResultsData _dataFor(AppState app) {
    final int key = Object.hash(app.revision.value, app.valueRevision.value);
    if (_data == null || _key != key) {
      _data = ResultsData.read(app);
      _fillSnapshot(app, _data!);
      _key = key;
    }
    return _data!;
  }

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final ResultsData data = _dataFor(app);
    return LayoutBuilder(""",
    1,
)

# 3. after the five cards, the board's own tables
merged = merged.replace(
    """              _bottomSection(mode, gap),
              const SizedBox(height: 18),
              const _Footer(),""",
    """              _bottomSection(mode, gap),
              SizedBox(height: gap),
              // The board itself: the families, then the concrete member by
              // member. The five cards above are the drawings; these are the
              // numbers they are drawn from.
              _FamilyTable(
                rows: data.quantityFamilies,
                title: tr('Quantities'),
                narrow: inner < 640,
              ),
              SizedBox(height: gap),
              _FamilyTable(
                rows: data.checkFamilies,
                title: tr('Checks'),
                narrow: inner < 640,
              ),
              SizedBox(height: gap),
              _BillSection(
                board: data.board,
                rows: data.rows,
                reason: data.billReason,
                inner: inner,
              ),
              const SizedBox(height: 18),
              const _Footer(),""",
    1,
)

# 4. the widgets and the snapshot
extra = "\n" + family_table + "\n" + family_tile + "\n" + bill_section + """

/// The open project, in the shape the five cards read.
///
/// Every value here is the engine's own. The splits the engine does not produce
/// - steel by diameter, cement by use, sand by use, the bricks by wall, the
/// checks register and the indicators - are left empty, and the card that reads
/// one prints «مش محسوب» with the reason instead of a sample number.
void _fillSnapshot(AppState app, ResultsData data) {
  final ResultsSnapshot s = ResultsSnapshot.current;
  final QuantityBoard? board = data.board;

  s.projectAr = data.projectName;
  s.projectEn = data.projectName;
  s.dateValue = app.project?.modified;

  final BuildingModel? m = app.model;
  if (m != null) {
    s.floors = m.floors;
    s.maxFloors = m.floors;
    s.planW = m.widthM;
    s.planD = m.depthM;
    s.planArea = m.planAreaM2;
    s.baysX = m.xSpans;
    s.baysY = m.ySpans;
    s.builtArea = m.planAreaM2 * m.floors;
    s.slabMm = (m.slabThicknessM * 1000).round();
    s.columnMm = (m.columnSideM * 1000).round();
    s.beamMm = (m.beamDepthM * 1000).round();
    final List<double> heights = m.storeyHeights ?? const <double>[];
    final List<double> levels = <double>[0];
    if (heights.isEmpty) {
      for (int i = 0; i < m.floors; i++) {
        levels.add(levels.last + m.storeyHeightM);
      }
    } else {
      for (final double h in heights) {
        levels.add(levels.last + h);
      }
    }
    s.levels = levels;
  }

  if (board != null) {
    s.concreteM3 = board.concreteM3;
    s.steelT = board.steelKg / 1000;
    s.concreteByElement = <Slice>[
      for (final ConcretePart p in board.concrete.parts)
        if (p.volumeM3 != null) Slice(p.label, p.label, p.volumeM3!),
    ];
  } else {
    s.concreteM3 = null;
    s.steelT = null;
    s.concreteByElement = const <Slice>[];
  }

  final takeoff = data.materials?.takeoff;
  s.cementBags = takeoff?.cementBags;
  s.cementT = takeoff?.cementTotalT;
  s.sandM3 = takeoff?.sandTotalM3;
  s.gravelM3 = takeoff?.gravelM3;
  s.bricks = takeoff?.bricksTotal;

  // The engine does not produce these splits, and a split invented here would
  // be a number about another building.
  s.steelByDiameter = const <Slice>[];
  s.cementByUse = const <Slice>[];
  s.sandByUse = const <Slice>[];
  s.bricksSplit = const <Slice>[];
  s.aggregates = const <Slice>[];
  s.checks = const <CheckRow>[];
  s.indicators = const <Indicator>[];
  s.reviewCount = null;
  s.numericFailures = null;
  s.qa = null;
}
"""
merged = merged + extra

# 5. imports the snapshot needs
merged = merged.replace(
    "import '../../data/results_snapshot.dart';",
    "import '../../data/results_snapshot.dart';\n"
    "import '../../data/models.dart';\n"
    "import '../../engine/design/model/building_model.dart';\n"
    "import '../../engine/design/quantities/concrete_quantities.dart';\n"
    "import '../../engine/design/quantities/project_materials.dart';",
    1,
)
open('/workspace/ast/deck/lib/screens/results/quantities_screen.dart', 'w').write(merged)
print('merged', len(merged.splitlines()), 'lines')
