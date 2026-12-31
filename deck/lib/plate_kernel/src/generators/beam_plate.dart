/// A beam plate: the beam in elevation with its stirrups, and the two sections
/// that give the bender the top and bottom steel at the support and at
/// mid-span.
///
/// Nothing here decides a bar: the width, the depth, the cover, the span, the
/// bars and the stirrup come from the beam's own schedule row. The plate places
/// them, and it says on the paper when a number it would need is not in the
/// model.
library;

import 'dart:math' as math;

import '../entity.dart';
import '../geom.dart';
import '../layer.dart';
import '../plate_view.dart';

/// One group of bars: a count of one diameter, drawn as circles in a section
/// and as a line in elevation.
class BeamBarSet {
  const BeamBarSet({
    required this.mark,
    required this.diameterMm,
    required this.count,
    required this.role,
    this.lengthMm = 0,
    this.minimum = false,
  });

  final String mark;
  final double diameterMm;
  final int count;

  /// `top`, `bottom` or `side`.
  final String role;

  /// How far this set runs from the support face. Zero means the model does
  /// not hold the curtailment, and then the plate draws it over the span and
  /// says so.
  final double lengthMm;

  /// The steel is the code minimum, not the moment's requirement. A count on a
  /// drawing that does not say which it is reads as a design number, and a
  /// reader who assumes that on a 5 m span reads a number that is not there.
  final bool minimum;

  String get call =>
      '$count\u00D8${diameterMm.toStringAsFixed(0)}${minimum ? '*' : ''}';
}

/// What the beam plate needs, taken from the beam's schedule row.
class BeamPlateInput {
  const BeamPlateInput({
    required this.mark,
    required this.spanMm,
    required this.widthMm,
    required this.depthMm,
    required this.coverMm,
    required this.stirrupDiameterMm,
    required this.stirrupSpacingMm,
    required this.stirrupLegs,
    required this.bottomBars,
    this.topBarsSupport = const <BeamBarSet>[],
    this.topBarsMidspan = const <BeamBarSet>[],
    this.supportWidthMm = 0,
    this.fcu,
    this.fy,
  });

  final String mark;
  final double spanMm, widthMm, depthMm, coverMm;

  final double stirrupDiameterMm, stirrupSpacingMm;
  final int stirrupLegs;

  /// The bottom steel, the same along the beam and the same in both sections.
  final List<BeamBarSet> bottomBars;

  /// The top steel over the support, and the top steel at mid-span. They are
  /// separate because a beam's top steel is not one line: the support carries
  /// the hogging moment and mid-span may carry none.
  final List<BeamBarSet> topBarsSupport;
  final List<BeamBarSet> topBarsMidspan;

  /// The support the beam bears on. Zero means the model does not hold it, and
  /// then the elevation says so instead of drawing a bearing that is not there.
  final double supportWidthMm;

  final double? fcu, fy;

  bool get supportKnown => supportWidthMm > 0;

  /// The top bars the elevation draws across the mid-span cut.
  ///
  /// The support steel runs the length the schedule gives it and stops. A bar
  /// with no length is a bar the model does not curtail, and the elevation
  /// draws it over the full span - so it passes through the mid-span cut, and
  /// the section that cuts there has to show it. Read from the same field the
  /// elevation reads: the section and the drawing of the same beam disagreed,
  /// the drawing showing two bars through the cut and the section saying
  /// "none".
  /// The top steel a mid-span section draws: the mid-span bars, and nothing
  /// else. A support set the model does not curtail used to be drawn through
  /// and added here, which put three bars in section B-B that the schedule did
  /// not name at mid-span.
  List<BeamBarSet> get topBarsAtMidspan => topBarsMidspan;

  /// The width a section draws: the clear width between the stirrups.
  double get innerWidthMm => widthMm - 2 * coverMm - 2 * stirrupDiameterMm;

  /// The depth a section draws: the clear depth between the stirrups.
  double get innerDepthMm => depthMm - 2 * coverMm - 2 * stirrupDiameterMm;
}

/// Builds the views of one beam.
class BeamPlate {
  const BeamPlate({
    required this.input,
    this.scaleDenominator = 20,
    this.sectionScale = 5,
    this.printedTextMm = 2.5,
  });

  final BeamPlateInput input;
  final double scaleDenominator;

  /// The scale the sections are drawn at, their own and not the elevation's.
  ///
  /// A 250 x 600 section at the elevation's 1:10 is 25 mm of paper: a detail
  /// nobody can measure off, which is what a section is for. The sections are
  /// details and print at their own scale, written under each one.
  final double sectionScale;
  final double printedTextMm;

  double get _w => input.widthMm;
  double get _d => input.depthMm;
  double get _l => input.spanMm;
  double _model(double printedMm) => printedMm * scaleDenominator;

  List<PlateView> views() => <PlateView>[elevation(), sectionSupport(), sectionMidspan()];

  // -------------------------------------------------------------- elevation

  /// The beam seen from the side: its depth, its stirrups at their spacing, the
  /// top and bottom steel as heavy lines, and the two cut lines the sections
  /// are taken on.
  PlateView elevation() {
    final ents = <Ent>[];
    final t = _model(printedTextMm);
    final small = _model(2.0);
    final cover = input.coverMm;
    final stirrupR = input.stirrupDiameterMm / 2;

    ents.add(Poly(
      id: Ids.next('beam'),
      layer: LayerCatalog.outline,
      points: <Pt>[const Pt(0, 0), Pt(_l, 0), Pt(_l, _d), Pt(0, _d)],
      closed: true,
    ));

    // The stirrup line, one per stirrup at the schedule's spacing, and the
    // first one a cover in from each end.
    final first = cover + stirrupR;
    final last = _l - cover - stirrupR;
    var count = 0;
    // Regular stirrups up to within half a spacing of the far end, then the end
    // stirrup itself: a beam end carries a stirrup, and it does not carry two
    // 60 mm apart.
    var lastDrawn = double.negativeInfinity;
    for (var x = first; x <= last + 0.01; x += input.stirrupSpacingMm) {
      ents.add(Seg(
        id: Ids.next('beam'),
        layer: LayerCatalog.mesh,
        a: Pt(x, cover + stirrupR),
        b: Pt(x, _d - cover - stirrupR),
      ));
      lastDrawn = x;
      count++;
    }
    // The far end always carries one, and never two a few millimetres apart.
    if (last - lastDrawn > 1) {
      ents.add(Seg(
        id: Ids.next('beam'),
        layer: LayerCatalog.mesh,
        a: Pt(last, cover + stirrupR),
        b: Pt(last, _d - cover - stirrupR),
      ));
      count++;
    }

    // The bars along the beam: top dashed, bottom heavy, each at its own depth.
    void barLines(List<BeamBarSet> sets, {required bool top}) {
      var k = 0;
      for (final s in sets) {
        final y = top
            ? _d - cover - stirrupR - s.diameterMm / 2 - k * s.diameterMm * 1.2
            : cover + stirrupR + s.diameterMm / 2 + k * s.diameterMm * 1.2;
        ents.add(Seg(
          id: Ids.next('beam'),
          layer: top ? LayerCatalog.topSteel : LayerCatalog.mainSteel,
          a: Pt(cover, y),
          b: Pt(_l - cover, y),
        ));
        k++;
      }
    }

    barLines(input.bottomBars, top: false);

    // The top steel over each support runs the length the schedule gives it and
    // stops; the rest of the span carries the mid-span steel.
    var topY = _d - cover - stirrupR;
    for (final s in input.topBarsSupport) {
      final y = topY - s.diameterMm / 2;
      topY -= s.diameterMm * 1.2;
      if (s.lengthMm > 0 && s.lengthMm < _l) {
        for (final x0 in <double>[0, _l - s.lengthMm]) {
          ents.add(Seg(
            id: Ids.next('beam'),
            layer: LayerCatalog.topSteel,
            a: Pt(x0 + cover, y),
            b: Pt(x0 + s.lengthMm - cover, y),
          ));
          ents.add(Seg(
            id: Ids.next('beam'),
            layer: LayerCatalog.section,
            a: Pt(x0 + s.lengthMm - cover, y - s.diameterMm),
            b: Pt(x0 + s.lengthMm - cover, y + s.diameterMm),
          ));
        }
      }
      // A support set with no length in the model draws no line across the
      // span. Drawing it through was a guess at a curtailment nobody stated,
      // and a bender reads the line, not the note under it: the drawing showed
      // top steel over the whole span while the schedule said TOP AT SPAN NONE.
    }
    var midY = _d - cover - stirrupR;
    for (final s in input.topBarsMidspan) {
      midY -= s.diameterMm * 1.2;
      final y = midY - s.diameterMm / 2;
      final curtailed = input.topBarsSupport.any((b) => b.lengthMm > 0);
      final from = curtailed ? input.topBarsSupport.first.lengthMm : cover;
      final to = curtailed ? _l - input.topBarsSupport.first.lengthMm : _l - cover;
      if (to - from > 1) {
        ents.add(Seg(
          id: Ids.next('beam'),
          layer: LayerCatalog.topSteel,
          a: Pt(from, y),
          b: Pt(to, y),
        ));
      }
    }

    // The cuts: A-A at the support, B-B at mid-span, each across the depth.
    ents.add(SectionCutE(
      id: Ids.next('beam'),
      layer: LayerCatalog.section,
      a: Pt(input.supportKnown ? input.supportWidthMm / 2 : small * 8, -small * 2.2),
      b: Pt(input.supportKnown ? input.supportWidthMm / 2 : small * 8, _d + small * 2.2),
      letter: 'A',
      arrowMm: _model(6),
      lookRight: true,
      lettersBeyondEnds: true,
    ));
    ents.add(SectionCutE(
      id: Ids.next('beam'),
      layer: LayerCatalog.section,
      a: Pt(_l / 2, -small * 2.2),
      b: Pt(_l / 2, _d + small * 2.2),
      letter: 'B',
      arrowMm: _model(6),
      lookRight: true,
      lettersBeyondEnds: true,
    ));

    // How far the support steel runs, dimensioned where it runs.
    final curtailedTop =
        input.topBarsSupport.where((b) => b.lengthMm > 0).toList();
    if (curtailedTop.isNotEmpty) {
      ents.add(DimE(
        id: Ids.next('beam'),
        layer: LayerCatalog.dims,
        dimKind: DimKind.aligned,
        p1: const Pt(0, 0),
        p2: Pt(curtailedTop.first.lengthMm, 0),
        offsetMm: _d + small * 7,
        decimals: 0,
        arrowMm: _model(2.5),
        labelOutside: true,
        labelAtFraction: 0.5,
      ));
    }

    // The span, under the beam, and the depth beside it.
    ents.add(DimE(
      id: Ids.next('beam'),
      layer: LayerCatalog.dims,
      dimKind: DimKind.aligned,
      p1: const Pt(0, 0),
      p2: Pt(_l, 0),
      offsetMm: -small * 11,
      decimals: 0,
      arrowMm: _model(2.5),
      labelOutside: true,
      labelAtFraction: 0.5,
    ));
    ents.add(DimE(
      id: Ids.next('beam'),
      layer: LayerCatalog.dims,
      dimKind: DimKind.aligned,
      p1: Pt(0, 0),
      p2: Pt(0, _d),
      offsetMm: small * 4,
      decimals: 0,
      arrowMm: _model(2.5),
      labelOutside: true,
      labelAtFraction: 0.5,
    ));

    // The stirrup call, above the beam, with its own mark.
    final stirrup = BeamBarSet(
      mark: 'S',
      diameterMm: input.stirrupDiameterMm,
      count: input.stirrupLegs,
      role: 'stirrup',
    );
    // Below the beam, clear of the span dimension and of the curtailed top
    // bar's dimension above it: the call is a wide word, and above the beam it
    // printed across the dimension line that says how far the top steel runs.
    final stirrupAt = Pt(_l * 0.3, -small * 16);
    ents.addAll(_mark(stirrup, stirrupAt, t, label: _stirrupCall()));
    ents.add(Txt(
      id: Ids.next('beam'),
      layer: LayerCatalog.text,
      text: 'STIRRUP',
      at: Pt(stirrupAt.x, stirrupAt.y - _markRadius(stirrup, t) - t * 0.8),
      heightMm: t,
      align: HAlign.center,
    ));

    // The bars are named on the elevation too: the sections give the counts,
    // the elevation gives which line is which.
    final bottomAt = Pt(_l * 0.72, -small * 9);
    ents.addAll(_mark(
      input.bottomBars.isEmpty
          ? const BeamBarSet(mark: '0', diameterMm: 0, count: 0, role: 'bottom')
          : input.bottomBars.first,
      bottomAt,
      t,
    ));
    ents.add(Txt(
      id: Ids.next('beam'),
      layer: LayerCatalog.text,
      text: 'BOT',
      at: Pt(bottomAt.x, bottomAt.y + _markRadius(input.bottomBars.first, t) + t * 0.8),
      heightMm: t,
      align: HAlign.center,
    ));
    // The mid-span top steel is named where it is drawn, not only in the
    // section: the bender reads the call, not the line.
    if (input.topBarsMidspan.isNotEmpty) {
      final midAt = Pt(_l * 0.5, _d + small * 4);
      ents.addAll(_mark(input.topBarsMidspan.first, midAt, t));
      ents.add(Txt(
        id: Ids.next('beam'),
        layer: LayerCatalog.text,
        text: 'TOP MID',
        at: Pt(
          midAt.x,
          midAt.y + _markRadius(input.topBarsMidspan.first, t) + t * 0.8,
        ),
        heightMm: t,
        align: HAlign.center,
      ));
    }
    if (input.topBarsSupport.isNotEmpty) {
      final topAt = Pt(_l * 0.86, _d + small * 4);
      ents.addAll(_mark(input.topBarsSupport.first, topAt, t));
      ents.add(Txt(
        id: Ids.next('beam'),
        layer: LayerCatalog.text,
        text: 'TOP',
        at: Pt(topAt.x, topAt.y + _markRadius(input.topBarsSupport.first, t) + t * 0.8),
        heightMm: t,
        align: HAlign.center,
      ));
    }

    return PlateView(maxScaleDenominator: 50, 
      label: 'BEAM ${input.mark} - ELEVATION ($count stirrups)',
      view: View(
        name: 'ELEVATION',
        title: 'ELEVATION',
        scaleDenominator: scaleDenominator,
        entities: ents,
      ),
      elementRef: input.mark,
      notes: <String>[
        if (!input.supportKnown)
          'Support width is not in the model: no bearing is drawn.',
        'Stirrups at ${input.stirrupSpacingMm.toStringAsFixed(0)} mm centres, '
            '${input.stirrupLegs} legs.',
        if (input.topBarsSupport.any((b) => b.lengthMm <= 0))
          'Top bar curtailment is not in the model: the support steel is drawn '
              'over the full span.',
      ],
      layerSet: LayerCatalog.standard,
    );
  }

  String _stirrupCall() {
    final d = input.stirrupDiameterMm;
    final dia = d == d.roundToDouble() ? d.toStringAsFixed(0) : d.toStringAsFixed(1);
    return '${input.stirrupLegs}\u00D8$dia @ ${input.stirrupSpacingMm.toStringAsFixed(0)}';
  }

  // ---------------------------------------------------------------- sections

  /// A section across the beam: the stirrup box, the bars as circles, the
  /// cover, and the width and depth it is cut from.
  PlateView sectionSupport() => _section(
        name: 'SECTION A-A',
        top: input.topBarsSupport,
        cut: 'A-A',
        cutAtSupport: true,
      );

  PlateView sectionMidspan() => _section(
        name: 'SECTION B-B',
        top: input.topBarsAtMidspan,
        cut: 'B-B',
        cutAtSupport: false,
      );

  PlateView _section({
    required String name,
    required List<BeamBarSet> top,
    required String cut,
    required bool cutAtSupport,
  }) {
    final ents = <Ent>[];
    // The section's own millimetres: a paper millimetre is [sectionScale]
    // model millimetres here, not the elevation's.
    double model(double printedMm) => printedMm * sectionScale;
    final t = model(printedTextMm);
    final small = model(2.0);
    final cover = input.coverMm;
    final sr = input.stirrupDiameterMm / 2;

    // Concrete.
    ents.add(Poly(
      id: Ids.next('sec'),
      layer: LayerCatalog.outline,
      points: <Pt>[const Pt(0, 0), Pt(_w, 0), Pt(_w, _d), Pt(0, _d)],
      closed: true,
    ));
    // The stirrup, a cover in from every face.
    ents.add(Poly(
      id: Ids.next('sec'),
      layer: LayerCatalog.mainSteel,
      points: <Pt>[
        Pt(cover + sr, cover + sr),
        Pt(_w - cover - sr, cover + sr),
        Pt(_w - cover - sr, _d - cover - sr),
        Pt(cover + sr, _d - cover - sr),
      ],
      closed: true,
    ));

    // The bars: the bottom row across the width, the top row the same way, and
    // each row as many circles as its count.
    // A 16 mm bar is 0.8 mm at 1:20: the section draws it as a dot a reader
    // can see, and the call-out above the section carries the diameter.
    final dot = model(0.75);
    void row(List<BeamBarSet> sets, {required bool isTop}) {
      for (final s in sets) {
        final y = isTop
            ? _d - cover - sr - s.diameterMm / 2
            : cover + sr + s.diameterMm / 2;
        final left = cover + sr + s.diameterMm / 2;
        final right = _w - cover - sr - s.diameterMm / 2;
        final n = s.count <= 1 ? 1 : s.count;
        for (var i = 0; i < n; i++) {
          final x = n == 1 ? _w / 2 : left + (right - left) * i / (n - 1);
          ents.add(CircleE(
            id: Ids.next('sec'),
            layer: isTop ? LayerCatalog.topSteel : LayerCatalog.mainSteel,
            center: Pt(x, y),
            radiusMm: math.max(s.diameterMm / 2, dot),
          ));
        }
      }
    }

    row(input.bottomBars, isTop: false);
    row(top, isTop: true);

    // The calls above the section: the diameter and the count the bender
    // counts, in words, never mixed with a spacing.
    var callAt = _d + small * 2.5;
    for (final entry in <(String, List<BeamBarSet>)>[
      ('TOP', top),
      ('BOT', input.bottomBars),
    ]) {
      final words = entry.$2.isEmpty
          ? '${entry.$1} NONE'
          : '${entry.$1} ${entry.$2.map((b) => b.call).join(' + ')}';
      ents.add(Txt(
        id: Ids.next('sec'),
        layer: LayerCatalog.text,
        text: words,
        at: Pt(0, callAt),
        heightMm: t,
      ));
      callAt += small * 2.6;
    }

    // The two dimensions the section is: its width and its depth, outside.
    ents.add(DimE(
      id: Ids.next('sec'),
      layer: LayerCatalog.dims,
      dimKind: DimKind.aligned,
      p1: const Pt(0, 0),
      p2: Pt(_w, 0),
      // The dimension line stands 8 mm clear of the concrete on paper, the way
      // a working drawing sets it, so the number on it has paper of its own and
      // never lands on a bar. An offset of a few millimetres put the text on the
      // steel and the plate's own check refused the sheet.
      offsetMm: -model(8),
      decimals: 0,
      arrowMm: model(2.5),
      labelOutside: true,
      labelAtFraction: 0.5,
    ));
    ents.add(DimE(
      id: Ids.next('sec'),
      layer: LayerCatalog.dims,
      dimKind: DimKind.aligned,
      p1: const Pt(0, 0),
      p2: Pt(0, _d),
      offsetMm: -model(8),
      decimals: 0,
      arrowMm: model(2.5),
      labelOutside: true,
      labelAtFraction: 0.5,
    ));

    // The bars named beside the section, clear of its own geometry and clear of
    // each other. A fixed step put the second call inside the first: a mark's
    // radius is the width of its own call, and two calls of the same bar are
    // not two marks of the same size - each one advances by the mark before it.
    var x = _w + small * 3;
    for (final s in <BeamBarSet>[...top, ...input.bottomBars]) {
      final r = _markRadius(s, t);
      ents.addAll(_mark(s, Pt(x + r, _d * 0.5), t));
      x += 2 * r + small * 6;
    }

    return PlateView(maxScaleDenominator: 20, 
      label: 'BEAM ${input.mark} - $name',
      view: View(
        name: name,
        title: name,
        scaleDenominator: sectionScale,
        entities: ents,
      ),
      elementRef: input.mark,
      detailOf: cut,
      notes: <String>[
        if (!cutAtSupport && top.isEmpty)
          'No top steel at mid-span in the schedule.',
        // The bars at this cut are the support steel, drawn through because the
        // model does not say where they stop. Said on the section, where a
        // bender reads it, and in the words the elevation already uses.
        if (!cutAtSupport &&
            input.topBarsMidspan.isEmpty &&
            input.topBarsSupport.any((BeamBarSet b) => b.lengthMm <= 0))
          'The top steel at mid-span is the support steel, drawn through: bar '
              'curtailment is not in the model.',
      ],
      layerSet: LayerCatalog.standard,
    );
  }

  // ------------------------------------------------------------------- marks

  double _markRadius(BeamBarSet b, double textMm) {
    final call = b.mark == 'S' ? _stirrupCall() : b.call;
    return math.max(
      textMm * 0.9,
      TextMetrics.widthMm(call, textMm * 0.95) / 2 + textMm * 0.5,
    );
  }

  List<Ent> _mark(BeamBarSet bar, Pt at, double textMm, {String? label}) {
    final call = label ?? bar.call;
    return <Ent>[
      BarMarkE(
        id: Ids.next('mark'),
        layer: LayerCatalog.rebar,
        center: at,
        radiusMm: _markRadius(bar, textMm),
        number: int.tryParse(bar.mark.replaceAll(RegExp(r'[^0-9]'), '')) ?? 1,
        diameterMm: bar.diameterMm,
        barTag: bar.mark,
        callOverride: call,
      ),
    ];
  }
}
