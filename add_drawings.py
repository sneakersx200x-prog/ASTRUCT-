p = '/workspace/ast/deck/lib/screens/results/quantities_screen.dart'
s = open(p).read()

# imports for the two drawings
s = s.replace(
    "import '../../widgets/plan_drawing.dart';",
    "import '../../painters/donut_painter.dart';\n"
    "import '../../painters/elevation_painter.dart';\n"
    "import '../../widgets/plan_drawing.dart';",
    1,
)

# place the two cards after the plan section in the page's column
old = """                  _PlanSection(model: app.model, inner: inner),"""
new = """                  _PlanSection(model: app.model, inner: inner),
                  SizedBox(height: gap),
                  // The elevation and the chart the old board carried, drawn by
                  // this tree's own painters and fed by the project's model and
                  // the bill it produced.
                  _ElevationSection(model: app.model, inner: inner),
                  SizedBox(height: gap),
                  _ChartSection(board: data.board, inner: inner),"""
assert old in s
s = s.replace(old, new, 1)

anchor = "class _Pill extends StatelessWidget {"

extra = '''/// The building's elevation, drawn by `ElevationPainter` from the project's own
/// levels and column lines.
///
/// The painter draws a generic member set at fixed proportions - a slab, a beam
/// depth, a column width, a pad - and says so on the drawing's own tag: it is
/// not to scale. What comes from the project is the shape a reader checks: the
/// number of storeys, their heights and the column lines.
class _ElevationSection extends StatelessWidget {
  const _ElevationSection({Key? key, required this.model, required this.inner})
      : super(key: key);

  final BuildingModel? model;
  final double inner;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final BuildingModel? m = model;
    final List<double> heights = m?.storeyHeights ?? const <double>[];
    final List<double> levels = <double>[0];
    if (heights.isEmpty) {
      if (m != null) {
        for (int i = 0; i < m.floors; i++) {
          levels.add(levels.last + m.storeyHeightM);
        }
      }
    } else {
      for (final double h in heights) {
        levels.add(levels.last + h);
      }
    }
    final List<String> storeys = <String>[
      tr('Ground floor'),
      for (int i = 1; i < levels.length - 1; i++) trf('Floor {0}', <String>['$i']),
    ];

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  tr('Elevation'),
                  style: ts(context, size: 13, weight: FontWeight.w700, color: t.text),
                ),
              ),
              Text(
                tr('Not to scale'),
                style: ts(context, size: 11, color: t.muted),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (m == null || levels.length < 2)
            Text(
              tr('the project has no grid yet: no spans are entered'),
              style: ts(context, size: 11.5, color: t.warn, height: 1.4),
            )
          else
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: t.border),
              ),
              padding: const EdgeInsets.all(6),
              child: SizedBox(
                height: inner < 640 ? 260 : 340,
                child: CustomPaint(
                  size: Size.infinite,
                  painter: ElevationPainter(
                    t: t,
                    label: ts(context, size: 10.5, color: t.muted),
                    levels: levels,
                    xs: m.xLines,
                    storeyLabels: storeys,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The quantities as a ring: the concrete split by member, from the bill's own
/// parts.
///
/// A ring and not a bar over the six cards: the six are m3, tonnes, pieces and
/// bags, and one axis over four units is a picture of nothing. The concrete's
/// parts are one unit and add up to the figure the concrete card prints, so the
/// ring is the card broken into what made it.
class _ChartSection extends StatelessWidget {
  const _ChartSection({Key? key, required this.board, required this.inner})
      : super(key: key);

  final QuantityBoard? board;
  final double inner;

  static const List<Color> _palette = <Color>[
    Color(0xFF2F6FED),
    Color(0xFF12A594),
    Color(0xFFE8A33D),
    Color(0xFF8E5BE8),
    Color(0xFFD9544D),
    Color(0xFF6B7A8F),
  ];

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final List<ConcretePart> parts = board?.concrete.parts ?? const <ConcretePart>[];
    final List<ConcretePart> measured =
        parts.where((ConcretePart p) => p.volumeM3 != null).toList();
    final double total = measured.fold<double>(
      0.0,
      (double a, ConcretePart p) => a + (p.volumeM3 ?? 0),
    );

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            tr('Concrete by member'),
            style: ts(context, size: 13, weight: FontWeight.w700, color: t.text),
          ),
          const SizedBox(height: 8),
          if (measured.isEmpty)
            Text(
              tr('the bill has no member: nothing in the model is designed yet'),
              style: ts(context, size: 11.5, color: t.warn, height: 1.4),
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                SizedBox(
                  width: inner < 640 ? 140 : 180,
                  height: inner < 640 ? 140 : 180,
                  child: CustomPaint(
                    painter: DonutPainter(
                      values: <double>[
                        for (int i = 0; i < measured.length; i++)
                          measured[i].volumeM3 ?? 0,
                      ],
                      colors: <Color>[
                        for (int i = 0; i < measured.length; i++)
                          _palette[i % _palette.length],
                      ],
                      track: t.border,
                    ),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            total.toStringAsFixed(1),
                            style: ts(context, size: 16, weight: FontWeight.w700, color: t.text),
                          ),
                          Text(
                            unitOf('m3'),
                            style: ts(context, size: 11, color: t.muted),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      for (int i = 0; i < measured.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 5),
                          child: Row(
                            children: <Widget>[
                              Container(
                                width: 9,
                                height: 9,
                                decoration: BoxDecoration(
                                  color: _palette[i % _palette.length],
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                              const SizedBox(width: 7),
                              Expanded(
                                child: Text(
                                  measured[i].label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: ts(context, size: 11.5, color: t.text),
                                ),
                              ),
                              Text(
                                (measured[i].volumeM3 ?? 0).toStringAsFixed(1),
                                style: ts(context, size: 11.5, weight: FontWeight.w600, color: t.muted),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                total <= 0
                                    ? ''
                                    : '${((measured[i].volumeM3 ?? 0) / total * 100).round()}%',
                                style: ts(context, size: 10.5, color: t.faint),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

'''

assert anchor in s
s = s.replace(anchor, extra + anchor, 1)
open(p, 'w').write(s)
print('ok')
