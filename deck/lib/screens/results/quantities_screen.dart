import 'package:flutter/material.dart';

import '../../data/results_snapshot.dart';
import '../../data/models.dart';
import '../../engine/design/model/building_model.dart';
import '../../engine/design/quantities/concrete_quantities.dart';
import '../../engine/design/quantities/project_materials.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/kpi_card.dart';
import '../dashboard/checks_card.dart';
import '../dashboard/donut_card.dart';
import '../dashboard/elevation_card.dart';
import '../dashboard/indicators_card.dart';
import '../dashboard/plan_card.dart';
import '../../engine/design/quantities/concrete_rows.dart';
import '../../engine/design/quantities/quantity_board.dart';
import '../../widgets/concrete_bill_table.dart';
import 'package:astruct/l10n/l10n.dart';
import 'bill_lines.dart';
import 'results_data.dart';

enum _Mode { wide, medium, narrow }

/// Project dashboard. Layout adapts to the width of the content area:
/// wide (>= 1100) fixed-height rows, medium (>= 860) two rows + stacked tables,
/// narrow everything stacked.
class QuantitiesScreen extends StatefulWidget {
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
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final double w = box.maxWidth;
        final double padH = w >= 1100 ? 28 : (w >= 640 ? 20 : 16);
        final double inner = w - padH * 2;
        final _Mode mode = inner >= 1100 ? _Mode.wide : (inner >= 860 ? _Mode.medium : _Mode.narrow);
        final double gap = mode == _Mode.narrow && inner < 640 ? 12 : 18;

        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(padH, inner < 640 ? 16 : 22, padH, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _TitleRow(narrow: mode == _Mode.narrow, wide: mode == _Mode.wide),
              SizedBox(height: gap),
              _kpiSection(context, mode, inner, gap),
              SizedBox(height: gap),
              _midSection(mode, inner, gap),
              SizedBox(height: gap),
              _bottomSection(mode, gap),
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
              const _Footer(),
            ],
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------- sections

Widget _grid(List<Widget> items, int cols, double gap, double height) {
  final List<Widget> rows = <Widget>[];
  for (int i = 0; i < items.length; i += cols) {
    final List<Widget> cells = <Widget>[];
    for (int j = 0; j < cols; j++) {
      if (j > 0) cells.add(SizedBox(width: gap));
      final int idx = i + j;
      cells.add(Expanded(child: idx < items.length ? items[idx] : const SizedBox.shrink()));
    }
    if (rows.isNotEmpty) rows.add(SizedBox(height: gap));
    rows.add(
      SizedBox(
        height: height,
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: cells),
      ),
    );
  }
  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
}

Widget _kpiSection(BuildContext context, _Mode mode, double inner, double gap) {
  final List<Widget> k = _kpis(context);
  if (mode == _Mode.wide) return _grid(k, 6, gap, 128);
  if (mode == _Mode.medium) return _grid(k, 3, gap, 128);
  if (inner >= 600) return _grid(k, 3, gap, 128);
  return _grid(k, 2, gap, 124);
}

Widget _midSection(_Mode mode, double inner, double gap) {
  if (mode == _Mode.wide) {
    return SizedBox(
      height: 344,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const Expanded(flex: 10, child: PlanCard()),
          SizedBox(width: gap),
          const Expanded(flex: 6, child: DonutCard()),
          SizedBox(width: gap),
          const Expanded(flex: 6, child: ElevationCard()),
        ],
      ),
    );
  }
  if (mode == _Mode.medium) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SizedBox(height: 344, child: PlanCard()),
        SizedBox(height: gap),
        SizedBox(
          height: 344,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const Expanded(child: DonutCard()),
              SizedBox(width: gap),
              const Expanded(child: ElevationCard()),
            ],
          ),
        ),
      ],
    );
  }
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      PlanCard(fill: false, drawingHeight: inner < 640 ? 250 : 300),
      SizedBox(height: gap),
      const DonutCard(fill: false),
      SizedBox(height: gap),
      const ElevationCard(fill: false, drawingHeight: 290),
    ],
  );
}

Widget _bottomSection(_Mode mode, double gap) {
  if (mode == _Mode.wide) {
    return SizedBox(
      height: 344,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const Expanded(flex: 14, child: ChecksCard()),
          SizedBox(width: gap),
          const Expanded(flex: 8, child: IndicatorsCard()),
        ],
      ),
    );
  }
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      const ChecksCard(fill: false),
      SizedBox(height: gap),
      const IndicatorsCard(fill: false),
    ],
  );
}

// -------------------------------------------------------------------- KPIs

List<Widget> _kpis(BuildContext context) {
  final AppTokens t = context.tokens;
  final bool ar = context.isAr;
  final ResultsSnapshot s = ResultsSnapshot.current;

  List<double> vals(List<Slice> v) => v.map((Slice e) => e.value).toList();

  // A figure the engine did not produce is the word, not a zero and not the
  // sample the card used to print.
  String figure(double? v, int d) =>
      v == null ? context.tr('not computed', 'مش محسوب') : fmtNum(v, d);
  String rate(double? v, int d, String en, String arText) => v == null
      ? context.tr('the rate needs a figure the engine did not produce',
          'النسبة محتاجة رقم المحرك مطلعوش')
      : (ar ? arText : en).replaceAll('{0}', v.toStringAsFixed(d));

  final double? gravelRatio = s.gravelM3 == null ||
          s.sandByUse.isEmpty ||
          s.sandByUse.first.value <= 0
      ? null
      : s.gravelM3! / s.sandByUse.first.value;
  final int? extPct = s.bricksSplit.isEmpty || s.bricks == null || s.bricks == 0
      ? null
      : (s.bricksSplit.first.value / s.bricks! * 100).round();
  final int? intPct = s.bricksSplit.isEmpty || s.bricks == null || s.bricks == 0
      ? null
      : (s.bricksSplit.last.value / s.bricks! * 100).round();

  return <Widget>[
    KpiCard(
      color: t.concrete,
      icon: Icons.view_in_ar_outlined,
      label: ar ? 'الخرسانة المسلحة' : 'RC concrete',
      value: figure(s.concreteM3, 1),
      unit: ar ? 'م³' : 'm³',
      sub: rate(s.concretePerM2, 3, '{0} m³ per built m²',
          '{0} م³ لكل م² مبني'),
      parts: vals(s.concreteByElement),
    ),
    KpiCard(
      color: t.steel,
      icon: Icons.grid_4x4,
      label: ar ? 'حديد التسليح' : 'Reinforcing steel',
      value: figure(s.steelT, 2),
      unit: ar ? 'طن' : 't',
      sub: s.steelPerM3 == null || s.steelPerM2 == null
          ? context.tr('the rate needs a figure the engine did not produce',
              'النسبة محتاجة رقم المحرك مطلعوش')
          : (ar
              ? '${s.steelPerM3!.toStringAsFixed(1)} كجم/م³ · ${s.steelPerM2!.toStringAsFixed(1)} كجم/م²'
              : '${s.steelPerM3!.toStringAsFixed(1)} kg/m³ · ${s.steelPerM2!.toStringAsFixed(1)} kg/m²'),
      parts: vals(s.steelByDiameter),
    ),
    KpiCard(
      color: t.cement,
      icon: Icons.inventory_2_outlined,
      label: ar ? 'الأسمنت' : 'Cement',
      value: figure(s.cementBags, 0),
      unit: ar ? 'شيكارة' : 'bags',
      sub: s.cementT == null
          ? context.tr('not computed', 'مش محسوب')
          : (ar
              ? '${s.cementT!.toStringAsFixed(1)} طن · شيكارة 50 كجم'
              : '${s.cementT!.toStringAsFixed(1)} t · 50 kg bags'),
      parts: vals(s.cementByUse),
    ),
    KpiCard(
      color: t.sand,
      icon: Icons.terrain,
      label: ar ? 'الرمل' : 'Sand',
      value: figure(s.sandM3, 1),
      unit: ar ? 'م³' : 'm³',
      sub: s.sandByUse.isEmpty
          ? context.tr('the engine does not split the sand by use',
              'المحرك مابيقسّمش الرمل حسب الاستخدام')
          : (ar
              ? '${s.sandByUse.first.value.toStringAsFixed(1)} م³ للخرسانة'
              : '${s.sandByUse.first.value.toStringAsFixed(1)} m³ in concrete'),
      parts: vals(s.sandByUse),
    ),
    KpiCard(
      color: t.gravel,
      icon: Icons.scatter_plot,
      label: ar ? 'الزلط / الدولوميت' : 'Gravel / dolomite',
      value: figure(s.gravelM3, 1),
      unit: ar ? 'م³' : 'm³',
      sub: gravelRatio == null
          ? context.tr('the ratio needs the sand split, which the engine does not produce',
              'النسبة محتاجة تقسيم الرمل، والمحرك مابيطلّعهوش')
          : (ar
              ? 'رمل : زلط = 1 : ${gravelRatio.toStringAsFixed(2)}'
              : 'Sand : gravel = 1 : ${gravelRatio.toStringAsFixed(2)}'),
      parts: vals(s.aggregates),
    ),
    KpiCard(
      color: t.bricks,
      icon: Icons.view_module_outlined,
      label: ar ? 'الطوب' : 'Bricks',
      value: figure(s.bricks, 0),
      unit: ar ? 'طوبة' : 'pcs',
      sub: extPct == null || intPct == null
          ? context.tr('the engine does not split the bricks by wall',
              'المحرك مابيقسّمش الطوب حسب الحيطان')
          : (ar ? '$extPct% خارجي · $intPct% قواطيع' : '$extPct% ext. · $intPct% int.'),
      parts: vals(s.bricksSplit),
    ),
  ];
}

// -------------------------------------------------------------- title row

class _TitleRow extends StatelessWidget {
  const _TitleRow({Key? key, required this.narrow, required this.wide}) : super(key: key);

  final bool narrow;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final bool ar = context.isAr;
    final String size = '${ResultsSnapshot.current.planW.toStringAsFixed(0)} × ${ResultsSnapshot.current.planD.toStringAsFixed(0)}';

    final Widget titleBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          context.tr('Dashboard', 'لوحة النتائج'),
          style: ts(context, size: narrow ? 22 : 26, weight: FontWeight.w700, spacing: ar ? 0 : -0.5, height: 1.15),
        ),
        const SizedBox(height: 4),
        Text(
          ar
              ? '${ResultsSnapshot.current.projectAr}${narrow ? '\n' : ' · '}${ResultsSnapshot.current.floors} أدوار · $size م · ${fmtDate(ResultsSnapshot.current.dateValue ?? DateTime(0), isAr: ar)}'
              : '${ResultsSnapshot.current.projectEn}${narrow ? '\n' : ' · '}${ResultsSnapshot.current.floors} floors · $size m · ${fmtDate(ResultsSnapshot.current.dateValue ?? DateTime(0), isAr: ar)}',
          maxLines: narrow ? 2 : 1,
          overflow: TextOverflow.ellipsis,
          style: ts(context, size: 13, color: t.muted, height: 1.3),
        ),
      ],
    );

    final Widget pills = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        _Pill(
          icon: Icons.warning_amber_rounded,
          color: t.warn,
          // The register is the engine's, and the engine does not hand one out:
          // the pill says so rather than printing a count nobody computed.
          text: ResultsSnapshot.current.reviewCount == null
              ? context.tr('Review register not computed', 'سجل المراجعة مش محسوب')
              : context.tr('Review required · ${ResultsSnapshot.current.reviewCount}',
                  'مراجعة مطلوبة · ${ResultsSnapshot.current.reviewCount}'),
        ),
        _Pill(
          icon: Icons.check_circle_outline_rounded,
          color: t.ok,
          text: ResultsSnapshot.current.numericFailures == null
              ? context.tr('Numeric failures not computed', 'الفشل العددي مش محسوب')
              : context.tr('${ResultsSnapshot.current.numericFailures} numeric failures',
                  'لا فشل عددي'),
        ),
        if (wide)
          _Pill(
            icon: Icons.fact_check_outlined,
            color: t.muted,
            neutral: true,
            text: ResultsSnapshot.current.qa == null
                ? context.tr('Live QA not computed', 'الفحص الحي مش محسوب')
                : context.tr('Live QA ${ResultsSnapshot.current.qa}',
                    'فحص حي ${ResultsSnapshot.current.qa}'),
          ),
      ],
    );

    if (narrow) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          titleBlock,
          const SizedBox(height: 12),
          pills,
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Expanded(child: titleBlock),
        const SizedBox(width: 16),
        pills,
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    Key? key,
    required this.icon,
    required this.color,
    required this.text,
    this.neutral = false,
  }) : super(key: key);

  final IconData icon;
  final Color color;
  final String text;
  final bool neutral;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    return Container(
      height: 30,
      padding: const EdgeInsetsDirectional.only(start: 9, end: 12),
      decoration: BoxDecoration(
        color: neutral ? t.surface : color.op(0.10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: neutral ? t.border : color.op(0.30)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 6),
          Text(
            text,
            maxLines: 1,
            style: ts(context, size: 12.5, weight: FontWeight.w600, color: neutral ? t.muted : color),
          ),
        ],
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    return Center(
      child: Text(
        context.tr(
          'Preliminary-design tool. Not an execution approval.  ©  ${ResultsSnapshot.current.designerEn}',
          'أداة تصميم أولي، وليست موافقة تنفيذ.  ©  ${ResultsSnapshot.current.designerAr}',
        ),
        textAlign: TextAlign.center,
        style: ts(context, size: 11.5, color: t.faint, height: 1.5),
      ),
    );
  }
}

class _FamilyTable extends StatelessWidget {
  const _FamilyTable({
    Key? key,
    required this.rows,
    required this.title,
    required this.narrow,
  }) : super(key: key);

  final List<FamilyRow> rows;

  /// The table's own name: the quantities and the checks are two questions, and
  /// a family that did not answer is worded differently in each.
  final String title;
  final bool narrow;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    return Container(
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
            child: Text(
              title,
              style: ts(context, size: 13, weight: FontWeight.w700, color: t.text),
            ),
          ),
          for (int i = 0; i < rows.length; i++) ...<Widget>[
            if (i > 0) Divider(height: 1, color: t.border),
            _FamilyTile(row: rows[i], narrow: narrow),
          ],
          const SizedBox(height: 6),
        ],
      ),
    );
  }
}

class _FamilyTile extends StatelessWidget {
  const _FamilyTile({Key? key, required this.row, required this.narrow})
      : super(key: key);

  final FamilyRow row;
  final bool narrow;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;

    final Widget value = row.computed
        ? Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Text(
                row.valueText,
                style: ts(context, size: 15, weight: FontWeight.w700, color: t.text),
              ),
              if (row.unit.isNotEmpty) ...<Widget>[
                const SizedBox(width: 4),
                Text(row.unit, style: ts(context, size: 11, color: t.muted)),
              ],
            ],
          )
        : Text(
            row.valueText,
            style: ts(context, size: 12.5, weight: FontWeight.w600, color: t.warn),
          );

    final Widget label = Text(
      row.label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: ts(context, size: 12.5, weight: FontWeight.w600, color: t.text),
    );

    final Widget detail = Text(
      row.computed ? (row.note ?? '') : (row.missing ?? ''),
      maxLines: narrow ? 3 : 2,
      overflow: TextOverflow.ellipsis,
      style: ts(context, size: 10.5, color: t.faint, height: 1.35),
    );

    if (narrow) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 9, 16, 9),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(child: label),
                const SizedBox(width: 8),
                value,
              ],
            ),
            const SizedBox(height: 3),
            detail,
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 9, 16, 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(width: 150, child: label),
          const SizedBox(width: 12),
          SizedBox(width: 92, child: value),
          const SizedBox(width: 12),
          Expanded(child: detail),
        ],
      ),
    );
  }
}

/// The structural plan: the model's own grid, panels and columns, drawn by
/// `PlanDrawing`.
///
/// It draws nothing of its own. When the project has no grid there is no plan
/// to draw, and the section says which input it is waiting for instead of an
/// empty frame that reads as a building with no columns.
class _BillSection extends StatelessWidget {
  const _BillSection({
    Key? key,
    required this.board,
    required this.rows,
    required this.reason,
    required this.inner,
  }) : super(key: key);

  final QuantityBoard? board;
  final List<ConcreteRow> rows;
  final String? reason;
  final double inner;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    if (board == null || rows.isEmpty) {
      return Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: t.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              tr('Concrete, member by member'),
              style: ts(context, size: 13, weight: FontWeight.w700, color: t.text),
            ),
            const SizedBox(height: 6),
            Text(
              reason ?? tr('the bill has no member: nothing in the model is designed yet'),
              style: ts(context, size: 11.5, color: t.warn, height: 1.4),
            ),
          ],
        ),
      );
    }

    // A phone gets the same rows in four columns that fit. The sheet is 880
    // wide and belongs on a tablet: on a 390 screen it was cut at the first
    // column, and a table dragged sideways is a table read one column at a time.
    if (inner < 620) {
      return BillLines(board: board!, rows: rows);
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConcreteBillTable(board: board!, rows: rows, width: inner),
      ),
    );
  }
}

/// The ten families, one row each: what it is, its figure, or the input the
/// figure is waiting for.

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

  // The splits the takeoff itself keeps apart. Each slice is a number the
  // engine produced, not a share this screen divided.
  s.cementByUse = takeoff == null
      ? const <Slice>[]
      : <Slice>[
          Slice('In the concrete', 'في الخرسانة', takeoff.cementConcreteT),
          Slice('In the masonry mortar', 'في مونة المباني', takeoff.cementMasonryT),
          Slice('In the plaster', 'في المحارة', takeoff.cementPlasterT),
          Slice('In the floor mortar', 'في مونة الأرضيات', takeoff.cementFloorT),
        ];
  s.sandByUse = takeoff == null
      ? const <Slice>[]
      : <Slice>[
          Slice('In the concrete', 'في الخرسانة', takeoff.sandConcreteM3),
          Slice('In the mortars', 'في المون', takeoff.sandMortarsM3),
          Slice('Fill', 'الردم', takeoff.sandFillM3),
        ];
  s.bricksSplit = takeoff == null
      ? const <Slice>[]
      : <Slice>[
          Slice('External walls', 'الحيطان الخارجية', takeoff.bricksExternal),
          Slice('Partitions', 'القواطيع', takeoff.bricksInternal),
        ];
  s.aggregates = takeoff == null
      ? const <Slice>[]
      : <Slice>[
          Slice('Coarse aggregate', 'الركام الخشن', takeoff.gravelM3),
        ];

  // Steel by diameter is the one split the engine does not keep: the bar
  // schedule prints each row's bars as text (`bottomBars`, `topBars`,
  // `stirrups`) and weighs the row, so there is no diameter to add up. Only a
  // slab panel carries its bars as a diameter, and a split over slabs alone
  // would be a share of the steel presented as the whole of it.
  s.steelByDiameter = const <Slice>[];
  s.checks = const <CheckRow>[];
  s.indicators = const <Indicator>[];
  s.reviewCount = null;
  s.numericFailures = null;
  s.qa = null;
}
