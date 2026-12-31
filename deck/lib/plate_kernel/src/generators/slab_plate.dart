/// A slab plate: the panel in plan, a section through it, and the corner where
/// the cover and the bar are read.
///
/// Nothing here decides a dimension: the spans, the thickness, the cover and
/// every bar come from the slab engine's own rows. The plate places them.
library;

import 'dart:math' as math;

import '../../../engine/design/slab/slab_schedule.dart';
import '../entity.dart';
import '../geom.dart';
import '../layer.dart';
import '../plate_view.dart';
import 'schedule_table.dart';

/// One bar line as the plate draws it: a mark, a diameter, a spacing and the
/// direction it runs.
class SlabBarLine {
  const SlabBarLine({
    required this.mark,
    required this.diameterMm,
    required this.spacingMm,
    required this.direction,
    required this.role,
    this.isMinimum = false,
    this.providedMm2PerMetre,
    this.requiredMm2PerMetre,
  });

  final String mark;
  final double diameterMm;
  final double spacingMm;

  /// `x` for bars running across the short span, `y` along it.
  final String direction;
  final String role;

  /// True when this line is the code minimum the plate drew because the
  /// schedule had no row for it, not a number from the schedule.
  final bool isMinimum;

  /// The steel this line places over one metre of width, mm2/m, when the
  /// engine computed it. Null for a line whose area is not held: a zero would
  /// read as a field that places nothing.
  final double? providedMm2PerMetre;

  /// What the clause asks for over the same metre, mm2/m. Carried beside the
  /// placed steel so the plate can print the two together: an area printed on
  /// its own says a bar was placed, not that it was enough.
  final double? requiredMm2PerMetre;

  /// The shrinkage and temperature mesh, which is a layer of its own over the
  /// main steel rather than a fourth bar field of it.
  bool get isShrinkage => role.toLowerCase().contains('shrink');
}

/// What the plate needs, taken from the engine.
class SlabPlateInput {
  const SlabPlateInput({
    required this.mark,
    required this.shortSpanMm,
    required this.longSpanMm,
    required this.thicknessMm,
    required this.coverMm,
    required this.bars,
    this.openings = const <SlabOpening>[],
    this.supports = const <SlabSupport>[],
    this.fcu,
    this.fy,
  });

  /// The bars of one panel, from the schedule the engine writes.
  factory SlabPlateInput.fromSchedule({
    required String mark,
    required double shortSpanMm,
    required double longSpanMm,
    required double thicknessMm,
    required double coverMm,
    required List<SlabBarRow> rows,
    List<SlabOpening> openings = const <SlabOpening>[],
    double? fcu,
    double? fy,
  }) {
    final bars = <SlabBarLine>[];
    for (final r in rows) {
      final b = r.bar;
      final role = r.role.toLowerCase();
      bars.add(
        SlabBarLine(
          mark: r.mark,
          diameterMm: b.diameter,
          spacingMm: b.spacingMm,
          direction: role.contains('distrib') || role.contains('secondary')
              ? 'y'
              : 'x',
          role: r.role,
        ),
      );
    }
    return SlabPlateInput(
      mark: mark,
      shortSpanMm: shortSpanMm,
      longSpanMm: longSpanMm,
      thicknessMm: thicknessMm,
      coverMm: coverMm,
      bars: bars,
      openings: openings,
      fcu: fcu,
      fy: fy,
    );
  }

  final String mark;
  final double shortSpanMm, longSpanMm, thicknessMm, coverMm;
  final List<SlabBarLine> bars;
  final List<SlabOpening> openings;

  /// The beams and walls the slab bears on. Empty means the model does not hold
  /// them, and then the plan says so.
  final List<SlabSupport> supports;

  final double? fcu, fy;
}

/// A support the slab bears on: where it sits, how wide it is, and what it is.
class SlabSupport {
  const SlabSupport({
    required this.xMm,
    required this.yMm,
    required this.wMm,
    required this.hMm,
    this.label = '',
  });

  final double xMm, yMm, wMm, hMm;
  final String label;
}

/// An opening in the slab: where it starts and how big it is.
class SlabOpening {
  const SlabOpening({
    required this.xMm,
    required this.yMm,
    required this.wMm,
    required this.hMm,
    this.trimBars = const <SlabBarLine>[],
  });

  final double xMm, yMm, wMm, hMm;

  /// The bars the schedule puts round the opening. Empty means the schedule has
  /// none, and the plate says so: an opening drawn without its trim steel reads
  /// as an opening that needs none.
  final List<SlabBarLine> trimBars;

  bool get trimIsCodeMinimum => trimBars.isNotEmpty && trimBars.first.isMinimum;

  bool get hasTrim => trimBars.isNotEmpty;
}

/// Builds the views of one slab.
class SlabPlate {
  const SlabPlate({
    required this.input,
    this.scaleDenominator = 20,
    this.printedTextMm = 2.5,
    this.sectionScaleDenominator = 20,
    this.detailScaleDenominator = 20,
  });

  final SlabPlateInput input;
  final double scaleDenominator;
  final double printedTextMm;

  /// The section and the detail may be drawn at their own scale, but the sheet
  /// packs every view at one scale, so a plate that mixes them needs one sheet
  /// per scale. Until the layout engine places views at different scales, these
  /// stay equal to the plan's.
  final double sectionScaleDenominator;
  final double detailScaleDenominator;

  double get _t => input.thicknessMm;
  double get _s => input.shortSpanMm;
  double get _l => input.longSpanMm;
  double _model(double printedMm) => printedMm * scaleDenominator;

  /// The bar schedule's columns.
  static const List<ScheduleColumn> slabScheduleColumns = <ScheduleColumn>[
    ScheduleColumn('MARK', 16),
    ScheduleColumn('BAR', 18),
    ScheduleColumn('SPACING', 22),
    ScheduleColumn('RUN', 16),
    ScheduleColumn('LENGTH', 22),
    ScheduleColumn('COUNT', 18),
  ];

  List<PlateView> views() => <PlateView>[
    plan(),
    section(),
    detail(),
    schedule(),
  ];

  /// The bars as a table: diameter, spacing, run, length and count.
  ///
  /// A plate that carries only the plan leaves the bender counting bars off a
  /// drawing at 1:20, and it leaves most of the sheet white. The table is the
  /// same numbers the plan's lines are drawn from, read as a list.
  ///
  /// The run is the panel dimension the bar crosses: `x` bars run along the
  /// short span, `y` bars along the long one, which is the convention the plan
  /// draws them on. The count is the spacing across the other direction, plus
  /// the bar at the edge.
  PlateView schedule() {
    final rows = <List<String>>[
      for (final SlabBarLine b in input.bars)
        <String>[
          b.mark,
          '\u00D8${b.diameterMm.toStringAsFixed(0)}',
          '${b.spacingMm.toStringAsFixed(0)}',
          b.direction.toUpperCase(),
          _barRunMm(b).toStringAsFixed(0),
          _barCount(b).toString(),
        ],
    ];
    return ScheduleTable(
      title: 'SLAB BAR SCHEDULE',
      columns: slabScheduleColumns,
      rows: rows,
      scaleDenominator: scaleDenominator,
      note: input.bars.isEmpty
          ? 'No bars in the model: the schedule is empty, not missing.'
          : 'Lengths in millimetres, from the panel the plate draws.',
    ).view();
  }

  double _barRunMm(SlabBarLine b) =>
      b.direction.toLowerCase() == 'x' ? input.shortSpanMm : input.longSpanMm;

  int _barCount(SlabBarLine b) {
    final double across =
        b.direction.toLowerCase() == 'x' ? input.longSpanMm : input.shortSpanMm;
    if (b.spacingMm <= 0) return 0;
    return (across / b.spacingMm).floor() + 1;
  }

  // ------------------------------------------------------------------- plan

  PlateView plan() {
    final ents = <Ent>[];
    final t = _model(printedTextMm);
    final small = _model(2.0);

    // The panel: one rectangle, its openings, and nothing else is concrete.
    ents.add(Poly(
      id: Ids.next('slab'),
      layer: LayerCatalog.outline,
      points: <Pt>[const Pt(0, 0), Pt(_s, 0), Pt(_s, _l), Pt(0, _l)],
      closed: true,
    ));
    for (final o in input.openings) {
      ents.add(Poly(
        id: Ids.next('slab'),
        layer: LayerCatalog.outline,
        points: <Pt>[
          Pt(o.xMm, o.yMm),
          Pt(o.xMm + o.wMm, o.yMm),
          Pt(o.xMm + o.wMm, o.yMm + o.hMm),
          Pt(o.xMm, o.yMm + o.hMm),
        ],
        closed: true,
      ));
    }

    // The supports, hidden under the slab, drawn so the reader sees what it
    // bears on and where the top steel is for.
    for (final sp in input.supports) {
      ents.add(Poly(
        id: Ids.next('slab'),
        layer: LayerCatalog.hidden,
        points: <Pt>[
          Pt(sp.xMm, sp.yMm),
          Pt(sp.xMm + sp.wMm, sp.yMm),
          Pt(sp.xMm + sp.wMm, sp.yMm + sp.hMm),
          Pt(sp.xMm, sp.yMm + sp.hMm),
        ],
        closed: true,
      ));
    }

    // The bars, at the spacing the schedule gives, clear of the cover.
    final from = input.coverMm;
    for (final b in input.bars) {
      final gap = b.spacingMm;
      if (gap <= 0) continue;
      final layer = _layerFor(b.role);
      final along = b.direction == 'x';
      final far = along ? _s - from : _l - from;
      final across = along ? _l : _s;
      for (var p = from; p <= across - from; p += gap) {
        // A bar stops at an opening: steel does not run through a hole.
        for (final run in _runs(from, far, p, along)) {
          ents.add(Seg(
            id: Ids.next('slab'),
            layer: layer,
            a: along ? Pt(run.$1, p) : Pt(p, run.$1),
            b: along ? Pt(run.$2, p) : Pt(p, run.$2),
          ));
        }
      }
    }

    // The opening trim: the schedule's own bars when it has them, and the code
    // minimum when it has not, drawn the same way and named for what it is.
    final mainBar = input.bars
        .where((b) => !b.role.toLowerCase().contains('top'))
        .fold<SlabBarLine?>(null, (a, b) => a ?? b);
    for (final o in input.openings) {
      final b = o.hasTrim
          ? o.trimBars.first
          : (mainBar == null
              ? null
              : SlabBarLine(
                  mark: 'T',
                  diameterMm: mainBar.diameterMm,
                  spacingMm: mainBar.spacingMm,
                  direction: 'x',
                  role: 'opening trim',
                  isMinimum: true,
                ));
      if (b == null) continue;
      final inset = b.diameterMm;
      // Two bars on every edge, side by side, as the trim needs.
      for (final y in <double>[
        o.yMm - inset,
        o.yMm - inset * 2.6,
        o.yMm + o.hMm + inset,
        o.yMm + o.hMm + inset * 2.6,
      ]) {
        ents.add(Seg(
          id: Ids.next('slab'),
          layer: LayerCatalog.topSteel,
          a: Pt(o.xMm - inset, y),
          b: Pt(o.xMm + o.wMm + inset, y),
        ));
      }
      for (final x in <double>[
        o.xMm - inset,
        o.xMm - inset * 2.6,
        o.xMm + o.wMm + inset,
        o.xMm + o.wMm + inset * 2.6,
      ]) {
        ents.add(Seg(
          id: Ids.next('slab'),
          layer: LayerCatalog.topSteel,
          a: Pt(x, o.yMm - inset),
          b: Pt(x, o.yMm + o.hMm + inset),
        ));
      }
      // The trim's name goes in the margin beside the opening: inside the
      // panel every line is a bar, and a word on a bar is a word nobody reads.
      ents.add(Txt(
        id: Ids.next('slab'),
        layer: LayerCatalog.text,
        text: '2\u00D8${b.diameterMm.toStringAsFixed(0)}/EDGE'
            '${b.isMinimum ? " (CODE MIN)" : ""}',
        at: Pt(o.xMm, -small * 8),
        heightMm: t,
      ));
    }

    // The cut, along the short span, where the section is taken.
    ents.add(SectionCutE(
      id: Ids.next('slab'),
      layer: LayerCatalog.section,
      a: Pt(-small * 2.2, _l / 2),
      b: Pt(_s + small * 2.2, _l / 2),
      letter: 'A',
      lettersBeyondEnds: true,
      arrowMm: _model(6),
      lookRight: false,
    ));

    // The supports stand outside the panel edge, so a mark in the margin has
    // to clear them: the pad is the widest support band plus a text line.
    final supportPad = input.supports.isEmpty
        ? 0.0
        : input.supports
                .expand((s) => <double>[s.wMm, s.hMm])
                .reduce(math.max) /
            2;

    // The marks, in the margin of each bar field and off the bars themselves.
    final xBars = input.bars.where((b) => b.direction == 'x').toList();
    final yBars = input.bars.where((b) => b.direction == 'y').toList();
    // One mark per field, each in the margin its field runs to, spread along
    // that margin so no two marks land on one point. The panel carries four
    // bar fields and the shrinkage mesh adds two more: placed by a role word,
    // the two bottom fields of a direction would print on top of each other
    // and one of them would be a field nobody can see.
    for (var i = 0; i < xBars.length; i++) {
      final b = xBars[i];
      final at = Pt(
        _s * (i + 1) / (xBars.length + 1),
        _l + supportPad + t * 1.2,
      );
      ents.addAll(_mark(b, at, t, markOnly: true));
      ents.add(Txt(
        id: Ids.next('slab'),
        layer: LayerCatalog.text,
        text: _fieldLabel(b),
        at: Pt(at.x, at.y + _markRadius(b, t) + t * 0.8),
        heightMm: t,
        align: HAlign.center,
      ));
    }
    for (var i = 0; i < yBars.length; i++) {
      final b = yBars[i];
      // The marks in the right margin keep clear of the section cut, which is
      // taken across the middle of the long span: a mark set on the cut line
      // is a word on a line, and the sheet check refuses the whole plate for it.
      final double f = yBars.length == 1
          ? 0.62
          : 0.58 + 0.38 * i / (yBars.length - 1);
      final at = Pt(_s + supportPad + t * 1.2, _l * f);
      ents.addAll(_mark(b, at, t, markOnly: true));
      ents.add(Txt(
        id: Ids.next('slab'),
        layer: LayerCatalog.text,
        text: _fieldLabel(b),
        at: Pt(at.x + _markRadius(b, t) + t * 0.6, at.y - t * 0.5),
        heightMm: t,
      ));
    }

    // The dimensions: both spans, outside, their numbers outside those.
    ents.add(DimE(
      id: Ids.next('slab'),
      layer: LayerCatalog.dims,
      dimKind: DimKind.aligned,
      p1: const Pt(0, 0),
      p2: Pt(_s, 0),
      offsetMm: -small * 3,
      decimals: 0,
      arrowMm: _model(2.5),
      labelOutside: true,
    ));
    ents.add(DimE(
      id: Ids.next('slab'),
      layer: LayerCatalog.dims,
      dimKind: DimKind.aligned,
      p1: const Pt(0, 0),
      p2: Pt(0, _l),
      offsetMm: small * 3,
      decimals: 0,
      arrowMm: _model(2.5),
      labelOutside: true,
      labelAtFraction: 0.3,
    ));

    return PlateView(maxScaleDenominator: 100, 
      label: 'SLAB ${input.mark} - PLAN',
      view: View(
        name: 'PLAN',
        title: 'PLAN',
        scaleDenominator: scaleDenominator,
        entities: ents,
      ),
      elementRef: input.mark,
      notes: <String>[
        if (input.supports.isNotEmpty)
          'Supports: ${input.supports.map((s) => s.label).where((l) => l.isNotEmpty).join(", ")}.',
        if (input.supports.isEmpty)
          'Supports are not in the model: the slab is drawn without them.',
        if (input.openings.any((o) => !o.hasTrim))
          'Opening trim is a code minimum, not a row of the slab schedule: '
              'two bars of the main diameter on every edge.',
        if (input.bars.any((b) => b.role.toLowerCase().contains('top')))
          'Top bars are shown over the full span: support positions are not '
              'in the model.',
        if (input.bars.any((b) => b.isShrinkage)) _shrinkageNote(),
      ],
      layerSet: LayerCatalog.standard,
    );
  }

  // ---------------------------------------------------------------- section

  /// The mesh's own sentence: what it places, what the clause asks for, and the
  /// one thing the drawing does not state.
  ///
  /// The area is the reason this layer exists at all. A plan that draws a mesh
  /// and never says what it places is a plan that cannot be told apart from one
  /// where the mesh fell short, and the clause's number is the only thing that
  /// turns a bar into a verdict.
  String _shrinkageNote() {
    final SlabBarLine mesh =
        input.bars.firstWhere((b) => b.isShrinkage);
    final double? placed = mesh.providedMm2PerMetre;
    final double? required = mesh.requiredMm2PerMetre;
    final String area = switch ((placed, required)) {
      (null, _) => 'its area is not in the model',
      (final double p, null) =>
        '${p.toStringAsFixed(0)} mm2/m placed, the requirement is not in the '
            'model',
      (final double p, final double r) =>
        '${p.toStringAsFixed(0)} mm2/m against the ${r.toStringAsFixed(0)} '
            'mm2/m the clause asks for',
    };
    return 'Shrinkage and temperature mesh '
        '\u00D8${mesh.diameterMm.toStringAsFixed(0)}'
        '@${mesh.spacingMm.toStringAsFixed(0)} both ways: $area. Its level in '
        'the depth is not in the model, so it is drawn in plan and not in the '
        'section.';
  }

  PlateView section() {
    final ents = <Ent>[];
    final small = 2.0 * sectionScaleDenominator;
    final band = <Pt>[const Pt(0, 0), Pt(_s, 0), Pt(_s, _t), Pt(0, _t)];

    ents.add(Poly(
      id: Ids.next('sec'),
      layer: LayerCatalog.outline,
      points: band,
      closed: true,
    ));
    ents.add(HatchE(
      id: Ids.next('sec'),
      layer: LayerCatalog.hatch,
      boundary: band,
      pattern: HatchPattern.concrete45,
      spacingMm: 1.2,
    ));

    // The bars in section: a dot per bar at its own spacing, bottom and top.
    // A 12 mm bar is 0.6 mm on a 1:20 sheet, so the dot is drawn at a size a
    // reader can see and the call-out carries the diameter: a section whose
    // steel cannot be seen is a rectangle, whatever it says underneath.
    final dot = _model(0.75);
    for (final b in input.bars.where(
      (b) => b.direction == 'x' && !b.isShrinkage,
    )) {
      final top = b.role.toLowerCase().contains('top');
      final y = top
          ? _t - input.coverMm - b.diameterMm / 2
          : input.coverMm + b.diameterMm / 2;
      for (var x = input.coverMm + b.diameterMm / 2;
          x <= _s - input.coverMm;
          x += b.spacingMm) {
        ents.add(CircleE(
          id: Ids.next('sec'),
          layer: top ? LayerCatalog.topSteel : LayerCatalog.mainSteel,
          center: Pt(x, y),
          radiusMm: math.max(b.diameterMm / 2, dot),
        ));
      }
    }

    // The section's own numbers: the thickness, the cover, and each field's
    // call, because the section is where the bender reads the count.
    ents.add(DimE(
      id: Ids.next('sec'),
      layer: LayerCatalog.dims,
      dimKind: DimKind.aligned,
      p1: const Pt(0, 0),
      p2: Pt(0, _t),
      offsetMm: -small * 4,
      decimals: 0,
      arrowMm: 1.2 * sectionScaleDenominator,
      labelOutside: true,
      labelAtFraction: 0.5,
    ));
    final coverNote = 'COVER ${input.coverMm.toStringAsFixed(0)}';
    ents.add(Txt(
      id: Ids.next('sec'),
      layer: LayerCatalog.text,
      text: coverNote,
      at: Pt(small * 1.5, -small * 4.2),
      heightMm: printedTextMm * sectionScaleDenominator,
    ));
    var callAt = _t + small * 3.5;
    for (final b in input.bars.where((b) => b.direction == 'x')) {
      final top = b.role.toLowerCase().contains('top');
      ents.add(Txt(
        id: Ids.next('sec'),
        layer: LayerCatalog.text,
        text: '${top ? "TOP" : "BOT"} \u00D8'
            '${b.diameterMm.toStringAsFixed(0)} @ '
            '${b.spacingMm.toStringAsFixed(0)}',
        at: Pt(small * 1.5, callAt),
        heightMm: printedTextMm * sectionScaleDenominator,
      ));
      callAt += small * 3;
    }

    ents.add(DimE(
      id: Ids.next('sec'),
      layer: LayerCatalog.dims,
      dimKind: DimKind.aligned,
      p1: const Pt(0, 0),
      p2: Pt(_s, 0),
      offsetMm: -small * 3,
      decimals: 0,
      arrowMm: 2.5 * sectionScaleDenominator,
      labelOutside: true,
    ));

    return PlateView(maxScaleDenominator: 20, 
      label: 'SLAB ${input.mark} - SECTION A-A',
      view: View(
        name: 'SECTION A-A',
        title: 'SECTION A-A',
        scaleDenominator: sectionScaleDenominator,
        entities: ents,
      ),
      elementRef: input.mark,
      detailOf: 'A-A',
      layerSet: LayerCatalog.standard,
    );
  }

  // ----------------------------------------------------------------- detail

  /// The corner: the cover, the bar it holds, and the thickness they sit in.
  PlateView detail() {
    final ents = <Ent>[];
    final t = printedTextMm * detailScaleDenominator;
    final size = math.max(_t * 2.2, input.coverMm * 6);

    ents.add(Poly(
      id: Ids.next('det'),
      layer: LayerCatalog.outline,
      points: <Pt>[const Pt(0, 0), Pt(size, 0), Pt(size, size), Pt(0, size)],
      closed: true,
    ));
    final bar = input.bars.isEmpty ? null : input.bars.first;
    final d = bar?.diameterMm ?? 12;
    // The bar sits a cover from both faces, and the cover is what the detail is
    // for: it is dimensioned, not described.
    final c = input.coverMm;
    ents.add(CircleE(
      id: Ids.next('det'),
      layer: LayerCatalog.mainSteel,
      center: Pt(c + d / 2, c + d / 2),
      radiusMm: d / 2,
    ));
    ents.add(Txt(
      id: Ids.next('det'),
      layer: LayerCatalog.text,
      text: 'COVER ${c.toStringAsFixed(0)}',
      at: Pt(0, size + t * 1.8),
      heightMm: t,
    ));
    if (bar != null) {
      ents.addAll(_mark(bar, Pt(size * 0.62, size * 0.72), t));
    }

    return PlateView(maxScaleDenominator: 20, 
      label: 'SLAB ${input.mark} - DETAIL',
      view: View(
        name: 'DETAIL',
        title: 'DETAIL',
        scaleDenominator: detailScaleDenominator,
        entities: ents,
      ),
      elementRef: input.mark,
      minScaleDenominator: 20,
      layerSet: LayerCatalog.standard,
    );
  }

  /// Top steel is dashed, bottom main steel is the heaviest line on the plan,
  /// the distribution steel is the lightest, and the shrinkage mesh has a layer
  /// of its own so it reads as the second layer of bars it is.
  String _layerFor(String role) {
    final r = role.toLowerCase();
    if (r.contains('shrink')) return LayerCatalog.shrinkage;
    if (r.contains('top')) return LayerCatalog.topSteel;
    if (r.contains('distrib') || r.contains('secondary')) {
      return LayerCatalog.mesh;
    }
    return LayerCatalog.mainSteel;
  }

  /// The lengths of a bar that survive the openings, given the bar's fixed
  /// coordinate across the panel.
  List<(double, double)> _runs(double a0, double a1, double at, bool along) {
    var runs = <(double, double)>[(a0, a1)];
    for (final o in input.openings) {
      final lo = along ? o.yMm : o.xMm;
      final hi = along ? o.yMm + o.hMm : o.xMm + o.wMm;
      if (at <= lo || at >= hi) continue;
      final cutLo = along ? o.xMm : o.yMm;
      final cutHi = along ? o.xMm + o.wMm : o.yMm + o.hMm;
      final next = <(double, double)>[];
      for (final r in runs) {
        if (cutHi <= r.$1 || cutLo >= r.$2) {
          next.add(r);
          continue;
        }
        if (cutLo > r.$1) next.add((r.$1, cutLo));
        if (cutHi < r.$2) next.add((cutHi, r.$2));
      }
      runs = next;
    }
    return runs.where((r) => r.$2 - r.$1 > 1).toList();
  }

  /// The word the bender reads beside a mark.
  String _roleWord(String role) {
    final r = role.toLowerCase();
    if (r.contains('shrink')) return 'MESH';
    if (r.contains('top')) return 'TOP';
    if (r.contains('distrib') || r.contains('secondary')) return 'DIST';
    return 'BOT';
  }

  /// The call beside a field's mark: its word, its bar and its spacing.
  ///
  /// The mesh's call stays this short on purpose: its area against the
  /// clause's is a sentence, not a call, and it is printed with the notes
  /// where a reader can take it in without measuring a margin.
  String _fieldLabel(SlabBarLine b) =>
      '${_roleWord(b.role)} \u00D8${b.diameterMm.toStringAsFixed(0)}'
      '@${b.spacingMm.toStringAsFixed(0)}';

  /// The circle a mark needs to hold its own call, in model mm.
  double _markRadius(SlabBarLine bar, double textMm) {
    final number = int.tryParse(bar.mark.replaceAll(RegExp(r'[^0-9]'), '')) ?? 1;
    final call = '$number\u00D8${bar.diameterMm.toStringAsFixed(0)}';
    return math.max(
      textMm * 0.9,
      TextMetrics.widthMm(call, textMm * 0.95) / 2 + textMm * 0.5,
    );
  }

  List<Ent> _mark(SlabBarLine bar, Pt at, double textMm,
      {bool markOnly = false}) {
    final number = int.tryParse(bar.mark.replaceAll(RegExp(r'[^0-9]'), '')) ?? 1;
    return <Ent>[
      BarMarkE(
        id: Ids.next('mark'),
        layer: LayerCatalog.rebar,
        center: at,
        radiusMm: _markRadius(bar, textMm),
        number: number,
        diameterMm: bar.diameterMm,
        barTag: bar.mark,
        callOverride: markOnly ? '$number' : null,
      ),
    ];
  }
}
