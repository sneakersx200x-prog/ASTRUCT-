// The deck's structural-plan card, fed by the project's own plan.
//
// The drawing is the plan editor's own painter over a document built from the
// model's spans - a column at every intersection and a wall along every grid
// line - so the picture on the card is the picture the editor would draw, not a
// second drawing made for a dashboard. A card drawn by anything other than the
// thing that edits the plan is a picture of a plan.
//
// The figures under the drawing are the model's: the bays, the columns the
// geometry placed, the slab the project set and the largest section the column
// design produced. A figure the model does not hold is null, and the row prints
// the dash: a plan card that prints 500 mm because 500 mm is the model's
// opening size would be claiming a design nobody ran.
import 'package:material_ui/material_ui.dart';

import '../building_model.dart';
import '../plan_editor/plan_canvas.dart';
import '../plan_editor/plan_doc.dart';
import '../plan_editor/plan_geometry.dart';
import '../plan_editor/plan_layers.dart';
import 'deck_format.dart';
import 'deck_panel.dart';
import 'system/tokens.dart';
import 'tokens.dart' show SheetPalette;

/// The numbers the card prints beside the drawing.
class DeckPlanFigures {
  const DeckPlanFigures({
    required this.xSpans,
    required this.ySpans,
    required this.floors,
    required this.columnsPerFloor,
    required this.slabMm,
    required this.columnSideM,
    required this.largestColumnMm,
  });

  final List<double> xSpans;
  final List<double> ySpans;
  final int floors;

  /// The columns the model's own geometry placed, not a count typed here.
  final int columnsPerFloor;

  /// The slab thickness the project holds, mm.
  final double slabMm;

  /// The column side the drawing is drawn at, m: the model's own opening size,
  /// which is a drawing size and not a designed section.
  final double columnSideM;

  /// The largest side of the largest column section the design produced, mm.
  /// Null when no column has been designed - the model's opening size is not a
  /// designed section and is not printed as one.
  final double? largestColumnMm;

  double get widthM => xSpans.fold<double>(0, (double a, double b) => a + b);
  double get depthM => ySpans.fold<double>(0, (double a, double b) => a + b);

  static DeckPlanFigures of(BuildingModel m) {
    double? largest;
    for (final (double b, double l) in m.columnSectionsMm.values) {
      final double side = b > l ? b : l;
      if (largest == null || side > largest) largest = side;
    }
    return DeckPlanFigures(
      xSpans: m.xSpans,
      ySpans: m.ySpans,
      floors: m.floors,
      columnsPerFloor: m.columns.length,
      slabMm: m.slabThicknessM * 1000,
      columnSideM: m.columnSideM,
      largestColumnMm: largest,
    );
  }
}

/// The plan card's data: the drawing and its figures, or neither.
class DeckPlan {
  const DeckPlan({this.doc, this.figures});

  /// The plan as a document the editor's painter draws. Null when no project is
  /// open: there is no plan to draw, and the card says so.
  final PlanDoc? doc;

  /// Null exactly when [doc] is null.
  final DeckPlanFigures? figures;

  bool get hasDrawing => doc != null && doc!.isNotEmpty;

  static const DeckPlan none = DeckPlan();

  /// The plan of [model], or [none] when no project is open.
  ///
  /// The model is the project's own - the caller passes null when the app has
  /// no project, because [BuildingModel]'s constructor has a default building
  /// and a default building drawn on a dashboard is a sample on the user's page.
  static DeckPlan of(BuildingModel? model) {
    if (model == null) return none;
    return DeckPlan(doc: planDocOf(model), figures: DeckPlanFigures.of(model));
  }
}

/// The model as the plan editor's document: a column at every intersection and
/// a wall along every grid line, taken from the model's own spans.
PlanDoc planDocOf(BuildingModel m) {
  final List<double> xs = <double>[0];
  for (final double s in m.xSpans) {
    xs.add(xs.last + s);
  }
  final List<double> ys = <double>[0];
  for (final double s in m.ySpans) {
    ys.add(ys.last + s);
  }
  PlanDoc doc = PlanDoc.empty;
  for (final double x in xs) {
    for (final double y in ys) {
      doc = doc.addColumn(Offset(x, y), sizeM: m.columnSideM);
    }
  }
  for (final double y in ys) {
    doc = doc.addWall(Offset(xs.first, y), Offset(xs.last, y), thicknessM: 0.25);
  }
  for (final double x in xs) {
    doc = doc.addWall(Offset(x, ys.first), Offset(x, ys.last), thicknessM: 0.25);
  }
  return doc;
}

/// The card: the drawing, four layer switches, and the figures under it.
class DeckPlanCard extends StatefulWidget {
  const DeckPlanCard({
    super.key,
    required this.plan,
    required this.isAr,
    this.drawingHeight = 236,
  });

  final DeckPlan plan;
  final bool isAr;
  final double drawingHeight;

  @override
  State<DeckPlanCard> createState() => _DeckPlanCardState();
}

class _DeckPlanCardState extends State<DeckPlanCard> {
  /// The layers switched off, by the plan editor's own names. Empty is every
  /// layer on: a card that opens with the columns hidden is a plan with no
  /// columns in it.
  final Set<PlanLayer> _hidden = <PlanLayer>{};
  bool _grid = true;

  void _toggle(PlanLayer layer) => setState(() {
        if (!_hidden.remove(layer)) _hidden.add(layer);
      });

  @override
  Widget build(BuildContext context) {
    final Palette p = Palette.of(Theme.of(context).brightness);
    final bool ar = widget.isAr;
    final DeckPlanFigures? f = widget.plan.figures;

    final String subtitle = f == null
        ? (ar ? 'مفيش مشروع مفتوح' : 'no project is open')
        : (ar
            ? 'دور متكرر · ${ltr('${deckNum(f.widthM, 1)} × ${deckNum(f.depthM, 1)} م')}'
            : 'Typical floor · ${deckNum(f.widthM, 1)} × ${deckNum(f.depthM, 1)} m');

    // The drawing, or the sentence that says why there is none. The figures
    // under it are printed either way: a card whose rows disappear with the
    // project looks like a card that has nothing to say, and the dash says
    // exactly which numbers are missing.
    final List<Widget> parts = <Widget>[];
    if (!widget.plan.hasDrawing) {
      parts.add(
        DeckEmptyBody(
          text: ar
              ? 'المسقط بيتترسم من مشروع مفتوح. مفيش مشروع مفتوح دلوقتي، فالكارت مفيهوش رسمة.'
              : 'The plan is drawn from an open project. No project is open, so the card carries no drawing.',
        ),
      );
      parts.add(const SizedBox(height: Space.sm));
    } else {
      final PlanDoc doc = widget.plan.doc!;
      parts.addAll(<Widget>[
          SizedBox(
            height: widget.drawingHeight,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(Radii.control),
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints box) {
                  final Size size = Size(
                    box.maxWidth.isFinite ? box.maxWidth : 320,
                    widget.drawingHeight,
                  );
                  return CustomPaint(
                    size: size,
                    painter: PlanPainter(
                      doc: doc,
                      viewport: PlanViewport.fit(
                        doc.bounds ?? const PlanBox(minX: 0, minY: 0, maxX: 12, maxY: 8),
                        size,
                      ),
                      settings: const SnapSettings(),
                      tool: PlanTool.select,
                      // The sheet the card is drawn on: the blueprint ground on
                      // the dark theme and paper on the light one, the same pair
                      // the deck's own sheet uses. The editor's own screen keeps
                      // the black CAD ground; a card on paper is paper.
                      palette: Theme.of(context).brightness == Brightness.dark
                          ? SheetPalette.dark
                          : SheetPalette.light,
                      wallThicknessM: 0.25,
                      columnSizeM: f == null ? 0.4 : f.columnSideM,
                      hidden: _hidden,
                      showGrid: _grid,
                      thumbnail: true,
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: Space.sm),
          // The deck's layer chips, wired to the painter's own layer set. A
          // chip that switches nothing is a control that lies about what it
          // does, so every chip here is a switch the drawing reads.
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              _LayerChip(
                label: ar ? 'المحاور' : 'Grid',
                on: _grid,
                onTap: () => setState(() => _grid = !_grid),
                p: p,
              ),
              for (final (PlanLayer, String, String) e in <(PlanLayer, String, String)>[
                (PlanLayer.columns, 'Columns', 'الأعمدة'),
                (PlanLayer.walls, 'Walls', 'الحوائط'),
                (PlanLayer.dimensions, 'Dimensions', 'الأبعاد'),
              ])
                _LayerChip(
                  label: ar ? e.$3 : e.$2,
                  on: !_hidden.contains(e.$1),
                  onTap: () => _toggle(e.$1),
                  p: p,
                ),
            ],
          ),
          const SizedBox(height: Space.sm),
      ]);
    }

    // The figures, printed whether or not the drawing is: a card whose rows
    // vanish with the project looks like a card with nothing to say, and the
    // dash says exactly which numbers are missing.
    if (parts.isNotEmpty) parts.add(const SizedBox(height: Space.sm));
    parts.addAll(<Widget>[
          DeckFigureRow(
            label: ar ? 'بحور X' : 'Bays X',
            value: f == null || f.xSpans.isEmpty
                ? null
                : ltr('${f.xSpans.length} × ${deckNum(f.xSpans.first, 2)} ${ar ? 'م' : 'm'}'),
          ),
          DeckFigureRow(
            label: ar ? 'بحور Y' : 'Bays Y',
            value: f == null || f.ySpans.isEmpty
                ? null
                : ltr('${f.ySpans.length} × ${deckNum(f.ySpans.first, 2)} ${ar ? 'م' : 'm'}'),
          ),
          DeckFigureRow(
            label: ar ? 'أعمدة الدور' : 'Columns / floor',
            value: f == null ? null : '${f.columnsPerFloor}',
          ),
          DeckFigureRow(
            label: ar ? 'البلاطة' : 'Slab',
            value: f == null
                ? null
                : ltr('${deckNum(f.slabMm, 0)} ${ar ? 'مم' : 'mm'}'),
          ),
          DeckFigureRow(
            label: ar ? 'أكبر عمود' : 'Largest column',
            value: f?.largestColumnMm == null
                ? null
                : ltr('${deckNum(f!.largestColumnMm!, 0)} ${ar ? 'مم' : 'mm'}'),
          ),
    ]);

    final Widget body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: parts,
    );

    return DeckPanel(
      title: ar ? 'المسقط الإنشائي' : 'Structural plan',
      subtitle: subtitle,
      tag: 'N.T.S.',
      child: body,
    );
  }
}

class _LayerChip extends StatelessWidget {
  const _LayerChip({
    required this.label,
    required this.on,
    required this.onTap,
    required this.p,
  });

  final String label;
  final bool on;
  final VoidCallback onTap;
  final Palette p;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: 26,
        padding: const EdgeInsetsDirectional.only(start: 7, end: 9),
        decoration: BoxDecoration(
          color: on ? p.surfaceAlt : Colors.transparent,
          borderRadius: BorderRadius.circular(Radii.control),
          border: Border.all(color: on ? p.border : p.border.withValues(alpha: 0.6)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              on ? Icons.check_rounded : Icons.add_rounded,
              size: 12,
              color: on ? p.textPrimary : p.textSecondary,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: Type.caption(p).copyWith(
                fontSize: 11,
                color: on ? p.textPrimary : p.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
