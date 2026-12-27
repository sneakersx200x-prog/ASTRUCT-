import 'dart:math' as math;

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../engine/design/slab/slab_engine.dart';
import '../engine/input/project/project.dart';
import 'arabic_shape.dart';
import 'doc_l10n.dart';
import 'drawing_palette.dart';
import 'report_doc.dart';
import 'report_fonts.dart';
import 'report_shell.dart';

/// The slab's page, written from the engine's own result.
///
/// Every number on the sheet is read off [PanelResult] and the [SlabInputs]
/// that produced it; nothing here is a mock value and nothing is read from a
/// workbook. The drawing carries what the panel was designed for - its
/// thickness, its cover, and the bars the steel area works out to at the
/// entered diameter - so a reader can check the page against the section.
class SlabReport {
  SlabReport({
    required this.lang,
    required this.project,
    required this.inputs,
    required this.panel,
    this.member = 'Solid slab panel',
    this.revision = 'A',
    this.isDemo = false,
    this.date,
    this.sheetNumber = 1,
    this.sheetCount = 1,
  });

  final String lang;

  /// The project the sheet reports on. The writer takes the project and not a
  /// name: a screen that hands in a name can hand in the wrong one, and a sheet
  /// that names the wrong building is a sheet that gets filed against it.
  final Project project;

  String get projectName => project.name;
  final SlabInputs inputs;
  final PanelResult panel;
  final String member;
  final String revision;
  final bool isDemo;
  final DateTime? date;
  final int sheetNumber;
  final int sheetCount;

  /// The bar spacing the required steel works out to, at the entered diameter.
  /// A spacing is what a bar schedule and a fixer both need; the engine hands
  /// back an area, and the sheet is where the area becomes something buildable.
  double spacingFor(double asMm2PerM) {
    if (asMm2PerM <= 0) return 0;
    final a = math.pi * inputs.barDiameter * inputs.barDiameter / 4;
    final s = 1000 * a / asMm2PerM;
    return (s / 10).floorToDouble() * 10;
  }

  String get verdictWord {
    if (!panel.applicable) return 'REVIEW';
    if (!panel.thicknessOk) return 'NOT SAFE';
    if (!panel.flexureOk || !panel.shearOk) return 'NOT SAFE';
    return 'SAFE';
  }

  String get verdictNote {
    if (!panel.applicable) {
      return 'This panel is outside the one-way engine: its thickness is checked '
          'and its moments are not designed here.';
    }
    final parts = <String>[
      panel.thicknessOk
          ? 'thickness meets the minimum'
          : 'thickness is under the minimum',
      panel.flexureOk ? 'flexure within the limit' : 'flexure over the limit',
      panel.shearOk ? 'shear within the limit' : 'shear over the limit',
    ];
    return parts.join(', ');
  }

  List<ReportSection> get sections => [
    ReportSection(say('Geometry'), [
      _row(say('Clear span, short direction'), _f(panel.spanM * 1000), 'mm',
          say('inputs')),
      _row(say('Panel ratio'), _f2(panel.ratio), '', say('long / short')),
      _row(say('Thickness entered'), _f(inputs.thickness), 'mm', say('inputs')),
      _row(say('Cover'), _f(inputs.cover), 'mm', say('inputs')),
      _row(say('Bar diameter'), _f(inputs.barDiameter), 'mm', say('inputs')),
    ]),
    ReportSection(say('Materials'), [
      _row(say('Concrete fcu'), _f(inputs.fcu), 'MPa', say('inputs'), 'CODE-VERIFIED'),
      _row(say('Steel fy'), _f(inputs.fy), 'MPa', say('inputs'), 'CODE-VERIFIED'),
    ]),
    ReportSection(say('Minimum thickness'), [
      _row(say('Required'), _f(panel.minThickness.requiredMm), 'mm',
          docTr(lang, panel.minThickness.clause)),
      _row(say('Table 4-10 waiver at'), _f(panel.waiverRequiredMm), 'mm',
          panel.waiverApplies ? say('applies to this panel') : say('not reached')),
      _row(say('Thickness check'),
          panel.minThickness.passes(inputs.thickness) ? say('PASS') : say('FAIL'),
          '',
          docTrf(lang, '{0}, p. {1}',
              [docTr(lang, panel.minThickness.clause), panel.minThickness.page]),
          'CODE-VERIFIED'),
    ], note: verdictLine()),
    ReportSection(say('Flexure'), [
      _row(say('M+'), _f2(panel.mPos), 'kN.m/m', say('span moment')),
      _row(say('M-'), _f2(panel.mNeg), 'kN.m/m', say('support moment')),
      _row(say('As+ required'), _f(panel.asPos), 'mm2/m',
          'Ø${_f(inputs.barDiameter)} @ ${_f(spacingFor(panel.asPos))} mm'),
      _row(say('As- required'), _f(panel.asNeg), 'mm2/m',
          'Ø${_f(inputs.barDiameter)} @ ${_f(spacingFor(panel.asNeg))} mm'),
      _row(say('As min'), _f(panel.asMinPerMetreMm2), 'mm2/m', docTrf(lang, 'cl. {0}', ['6-2-1-2-3'])),
      _row(say('Moment limit'), _f2(panel.muLim), 'kN.m/m', docTrf(lang, 'cl. {0}', ['6-2-1-2'])),
      _row(say('Flexure check'), panel.flexureOk ? say('PASS') : say('FAIL'), '', '',
          'ARITHMETIC ONLY'),
    ]),
    ReportSection(say('Shear'), [
      _row(say('q'), _f2(panel.q), 'N/mm2', say('at d from the face')),
      _row(say('qcu'), _f2(panel.qcu), 'N/mm2', docTrf(lang, 'cl. {0}', ['6-2-1-2-4'])),
      _row(say('Shear check'), panel.shearOk ? say('PASS') : say('FAIL'), '', '',
          'ARITHMETIC ONLY'),
    ]),
  ];

  ReportRow _row(String label, String value, String unit, String source,
          [String tag = '']) =>
      ReportRow(
        label: label,
        value: value,
        unit: unit,
        source: source,
        tag: tag,
      );

  /// The verdict line, built here from the engine's own fields.
  ///
  /// The engine hands back a sentence in English, and that sentence is the most
  /// important line on the sheet - the one the engineer looks for. It is not
  /// allowed to be the one line in another language, so the writer builds it
  /// from a key and the engine's numbers: the same numbers, the sheet's words.
  String verdictLine() {
    final mt = panel.minThickness;
    final t = inputs.thickness.toStringAsFixed(0);
    final req = mt.requiredMm.toStringAsFixed(0);
    final basis = mt.floorGoverns
        ? docTrf(lang, 'the absolute minimum of cl. {0}, p. {1}',
            [docTr(lang, mt.clause), mt.page])
        : docTrf(lang, '{0}/{1}, {2}, p. {3}', [
            mt.twoWay ? 'a' : 'L',
            mt.divisor.toStringAsFixed(0),
            docTr(lang, mt.clause),
            mt.page,
          ]);
    return mt.passes(inputs.thickness)
        ? docTrf(lang, 'PASS · t = {0} ≥ {1} mm ({2})', [t, req, basis])
        : docTrf(lang, 'FAIL · t = {0} < {1} mm required ({2})', [t, req, basis]);
  }

  /// The sheet's words, from the dictionary: a page that is Arabic says
  /// 'الانحناء', not 'Flexure', and this writer does not carry its own copy of
  /// the language.
  String say(String key) => docTr(lang, key);

  static String _f(double v) => v.toStringAsFixed(0);
  static String _f2(double v) => v.toStringAsFixed(2);

  ReportDoc get doc => ReportDoc(
    projectName: projectName,
    title: say('SLAB DESIGN SHEET'),
    subtitle: say(member),
    // Revision, date and sheet count are in the title block above this strip.
    // Printed here as well they were two statements of the same fact, and a
    // reader has to decide which one is current.
    meta: [
      ReportRow(label: say('Source'), value: say('engine · slab')),
    ],
    sections: sections,
    source: 'engine · slab',
    verdictWord: verdictWord,
    verdictNote: verdictNote,
    drawingNote: docTr(lang,
        'Section through the panel, drawn at the scale printed beside it: the '
        'thickness and cover it was designed for, and the bars its steel area '
        'works out to at the entered diameter.'),
  );

  pw.Page page(ReportFonts f, {PdfPageFormat? paper}) {
    final d = doc;
    final flow = <pw.Widget>[
      for (final s in d.sections) ...[
        ReportShell.heading(f, lang, s.heading),
        pw.SizedBox(height: 2),
        for (final r in s.rows)
          ReportShell.row(f, lang, r.label, r.value, r.unit, r.source, r.tag),
        if (s.note.isNotEmpty)
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 3, bottom: 3),
            child: ReportShell.run(f, lang, s.note, size: 8.6, bold: true),
          ),
        pw.SizedBox(height: 8),
      ],
    ];
    return ReportShell.page(
      f: f,
      lang: lang,
      member: say(member),
      // The basis first, then the two numbers a reader checks the rest
      // against: the sheet says what code it was designed to, and on what.
      subtitle: docTrf(
        lang,
        'ECP 203-2025 · one-way solid slab · one panel · {0} mm · fcu {1} · '
            'fy {2}',
        [_f(inputs.thickness), _f(inputs.fcu), _f(inputs.fy)],
      ),
      projectName: projectName,
      revision: revision,
      date: date ?? DateTime.now(),
      isDemo: isDemo,
      meta: [for (final m in d.meta) (m.label, m.value)],
      flow: flow,
      drawing: (height) => _SlabSection(
        f: f,
        lang: lang,
        inputs: inputs,
        panel: panel,
        spacingPos: spacingFor(panel.asPos),
        spacingNeg: spacingFor(panel.asNeg),
      ).build(height),
      note: d.drawingNote,
      documentTitle: d.title,
      sheetNumber: sheetNumber,
      sheetCount: sheetCount,
      minDrawingHeight: ReportShell.kMinDrawingHeightPt,
      paper: paper,
    );
  }
}

/// The panel's own section: concrete outline, the two layers of steel, the
/// thickness dimension and the cover dimension, with the bar marks written
/// beside the bars they belong to.
///
/// The lines are drawn on the page's own canvas; the words are widgets, set in
/// the sheet's faces. A label drawn onto the canvas would have to bind a face
/// to the document by hand, and the Arabic on this sheet would lose the shaping
class _SlabSection {
  const _SlabSection({
    required this.f,
    required this.lang,
    required this.inputs,
    required this.panel,
    required this.spacingPos,
    required this.spacingNeg,
  });

  final ReportFonts f;
  final String lang;
  final SlabInputs inputs;
  final PanelResult panel;
  final double spacingPos;
  final double spacingNeg;

  static const double _width = 519.0;

  /// Room kept at the right for the thickness dimension and its number.
  static const double _rightGutter = 84.0;
  static const double _leftGutter = 34.0;

  /// The scale the section is drawn at, as a drafting scale and not as whatever
  /// filled the space: a scale chosen to fill the box changes with every panel
  /// and cannot be measured against with a rule.
  ///
  /// 1:10 was a scale the sheet claimed and could not deliver: 1500 mm of strip
  /// needs 425 points and the box gives 405, so the drawing was clamped and the
  /// bars were spread over what was left. At 1:20 the strip fits and the scale
  /// on the sheet is the scale of the drawing.
  static const double _scaleDenominator = 20;

  /// The run of panel the detail shows, in millimetres. A slab has no length
  /// the way a beam has one, so the drawing shows a strip of it, and the
  /// caption says how much of the span that strip is.
  static const double _stripMm = 1500;

  /// How much of the panel the detail covers: the strip, unless the panel is
  /// shorter than the strip.
  double get _shownMm {
    final span = panel.spanM * 1000;
    return span > 0 && span < _stripMm ? span : _stripMm;
  }

  /// Where the bars sit, from the cover and the spacing - not spread evenly
  /// over the width.
  ///
  /// Spreading them evenly put the first bar 148 mm from the end and five bars
  /// at 325 mm when the sheet said Ø12 @ 280. A drawing whose bars do not sit
  /// where its own spacing says they sit is a drawing that lies about the
  /// steel. The first bar is one cover plus half a diameter from the end, and
  /// every bar after it is one spacing on.
  List<double> barPositionsMm(double spacing) {
    final cover = inputs.cover;
    final barR = inputs.barDiameter / 2;
    final out = <double>[];
    if (spacing <= 0) return out;
    for (var x = cover + barR;
        x <= _shownMm - cover - barR + 1e-9;
        x += spacing) {
      out.add(x);
    }
    return out;
  }

  pw.Widget build(double height) {
    final h = height < 130 ? 130.0 : height;
    final geom = _geometry(h);
    return pw.SizedBox(
      width: _width,
      height: h,
      child: pw.Stack(
        children: [
          pw.Positioned(
            left: 0,
            top: 0,
            child: pw.CustomPaint(
              size: PdfPoint(_width, h),
              painter: (canvas, size) => _paint(canvas, geom),
            ),
          ),
          ..._labels(geom, h),
        ],
      ),
    );
  }

  _Geom _geometry(double height) {
    final ptPerMm = 72 / 25.4 / _scaleDenominator;
    final thicknessMm = inputs.thickness <= 0 ? 1.0 : inputs.thickness;
    final hMm = thicknessMm * ptPerMm;
    final wMm = _shownMm * ptPerMm;
    final y0 = height - 26 - hMm;
    return _Geom(
      x0: _leftGutter,
      x1: math.min(_leftGutter + wMm, _width - _rightGutter),
      y0: y0,
      h: hMm,
      ptPerMm: ptPerMm,
      dimY: y0 - 26,
    );
  }

  void _paint(PdfGraphics g, _Geom m) {
    final x0 = m.x0;
    final x1 = m.x1;
    final y0 = m.y0;
    final h = m.h;
    final ink = DrawingPalette.ink;
    final cover = inputs.cover;
    final k = m.ptPerMm;

    // Concrete, hatched: a section through concrete is hatched, and a blank
    // band reads as a space between two lines rather than as a material.
    g
      ..setColor(ink)
      ..setLineWidth(0.25);
    const hatch = 7.0;
    for (var x = x0 - h; x < x1; x += hatch) {
      final xa = math.max(x0, x);
      final ya = y0 + (xa - x);
      if (ya >= y0 + h) continue;
      final xb = math.min(x1, xa + (y0 + h - ya));
      g
        ..moveTo(xa, ya)
        ..lineTo(xb, ya + (xb - xa))
        ..strokePath();
    }

    // The outline, open at both ends: a section through a continuous panel is
    // not a closed box. The two breaks say the panel carries on.
    g
      ..setColor(ink)
      ..setLineWidth(DrawingPalette.strokeOutline)
      ..moveTo(x0, y0)
      ..lineTo(x1, y0)
      ..moveTo(x0, y0 + h)
      ..lineTo(x1, y0 + h)
      ..strokePath();
    for (final x in [x0, x1]) {
      final dir = x == x0 ? 1.0 : -1.0;
      g
        ..moveTo(x, y0)
        ..lineTo(x + 5 * dir, y0 - 4)
        ..lineTo(x + 5 * dir, y0 + h + 4)
        ..lineTo(x, y0 + h)
        ..strokePath();
    }

    // The bars, where the cover and the spacing put them.
    final barR = math.max(1.6, inputs.barDiameter / 2 * k);
    final yBottom = y0 + cover * k + barR;
    final yTop = y0 + h - cover * k - barR;
    g
      ..setColor(DrawingPalette.mainSteel)
      ..setLineWidth(DrawingPalette.strokeMain);
    for (final xMm in barPositionsMm(spacingPos)) {
      g
        ..drawEllipse(x0 + xMm * k, yBottom, barR, barR)
        ..strokePath();
    }
    if (panel.asNeg > 0) {
      for (final xMm in barPositionsMm(spacingNeg)) {
        g
          ..drawEllipse(x0 + xMm * k, yTop, barR, barR)
          ..strokePath();
      }
    }

    // The cover, dimensioned inside the section from the soffit to the bar: a
    // 'c = 25' in the margin beside a dimension line that is not there is a
    // number with no measurement.
    final cx = x0 + 11;
    g
      ..setColor(ink)
      ..setLineWidth(DrawingPalette.strokeDim)
      ..moveTo(cx, y0)
      ..lineTo(cx, yBottom)
      ..moveTo(cx - 3, y0)
      ..lineTo(cx + 3, y0)
      ..moveTo(cx - 3, yBottom)
      ..lineTo(cx + 3, yBottom)
      ..strokePath();

    // The strip's length, under the section: a dimension line with arrow heads
    // at both ends, its value written on it, and a projection line from each
    // end up to the section so the reader knows what is being measured.
    final dy = m.dimY;
    g
      ..moveTo(x0, dy)
      ..lineTo(x1, dy)
      ..strokePath();
    for (final x in [x0, x1]) {
      final dir = x == x0 ? 1.0 : -1.0;
      g
        ..moveTo(x, dy)
        ..lineTo(x + 6 * dir, dy + 2.5)
        ..moveTo(x, dy)
        ..lineTo(x + 6 * dir, dy - 2.5)
        ..moveTo(x, dy + 6)
        ..lineTo(x, y0 - 6)
        ..strokePath();
    }

    // A leader from each mark down to the first bar of the layer it names: a
    // mark printed over a drawing names nothing until a line ties it to a
    // piece of steel.
    final barsB = barPositionsMm(spacingPos);
    final barsT = barPositionsMm(spacingNeg);
    for (final (list, up) in [(barsB, 14.0), (barsT, 26.0)]) {
      if (list.isEmpty) continue;
      final lx = x0 + list.first * k;
      g
        ..moveTo(lx, y0 + h + 2)
        ..lineTo(lx, y0 + h + up)
        ..strokePath();
    }

    // The thickness, on the right-hand break.
    final tx = x1 + 16;
    g
      ..moveTo(x1 + 5, y0)
      ..lineTo(tx + 5, y0)
      ..moveTo(x1 + 5, y0 + h)
      ..lineTo(tx + 5, y0 + h)
      ..moveTo(tx, y0)
      ..lineTo(tx, y0 + h)
      ..strokePath();
  }

  /// The page's own y axis runs up from the bottom of the sheet; a stacked
  /// label is placed from the top of its box. The two are one conversion, made
  /// here, because a label placed with the drawing's own y printed above the
  /// line it belonged to.
  double _top(double y, double height) => height - y;

  /// The column the two steel marks hang from, inside the band and clear of
  /// the break and the cover dimension at the left end.
  static const double _leaderX = _leftGutter + 56;

  /// A label on the drawing, set in the face its language needs: the writer
  /// joins no letters, so an Arabic label is shaped here, and nothing else in
  /// this file has to know which way it runs.
  pw.Widget _label(String text, pw.TextStyle style) {
    final arabic = text.runes.any((c) => c >= 0x0600 && c <= 0x06FF);
    return pw.Text(
      arabic ? shapeArabic(text) : text,
      style: arabic
          ? pw.TextStyle(
              font: f.arabic,
              fontFallback: [f.latin],
              fontSize: style.fontSize,
            )
          : style,
    );
  }

  List<pw.Widget> _labels(_Geom m, double height) {
    final style = f.t(7);
    final small = f.t(6, color: ReportShell.muted);
    final cover = inputs.cover;
    final k = m.ptPerMm;
    final barR = math.max(1.6, inputs.barDiameter / 2 * k);
    final yBottom = m.y0 + cover * k + barR;
    final yTop = m.y0 + m.h - cover * k - barR;
    final barsBottom = barPositionsMm(spacingPos);
    final barsTop = barPositionsMm(spacingNeg);
    final markBottom = docTrf(lang, 'Ø{0} @ {1} c/c (bottom)', [
      inputs.barDiameter.toStringAsFixed(0),
      spacingPos.toStringAsFixed(0),
    ]);
    final markTop = panel.asNeg > 0
        ? docTrf(lang, 'Ø{0} @ {1} c/c (top)', [
            inputs.barDiameter.toStringAsFixed(0),
            spacingNeg.toStringAsFixed(0),
          ])
        : docTr(lang, 'no top steel required');

    // Each mark sits over the first bar of the layer it names, so the words and
    // the steel are in the same place on the page.
    final bottomBarX =
        m.x0 + (barsBottom.isEmpty ? 0 : barsBottom.first * k);
    final topBarX = m.x0 + (barsTop.isEmpty ? 0 : barsTop.first * k);
    return [
      pw.Positioned(
        left: (m.x0 + m.x1) / 2 - 16,
        top: _top(m.dimY, height) + 3,
        child: _label(_shownMm.toStringAsFixed(0), style),
      ),
      pw.Positioned(
        left: m.x0 + 2,
        top: _top(m.dimY, height) + 16,
        child: _label(
          docTrf(lang, 'detail · {0} mm of {1} mm shown', [
            _shownMm.toStringAsFixed(0),
            (panel.spanM * 1000).toStringAsFixed(0),
          ]),
          style,
        ),
      ),
      pw.Positioned(
        left: m.x1 + 24,
        top: _top(m.y0 + m.h / 2, height) - 4,
        child: _label('t = ${inputs.thickness.toStringAsFixed(0)}', style),
      ),
      // The cover, under the left break beside its own dimension: inside the
      // band there is no room - 180 mm of slab at 1:20 is five points - and a
      // label printed inside it landed on the bars.
      // The cover, outside the band and joined to the gap it measures: inside
      // the band the words sat on the hatching and over a bar, which read as a
      // cover taken to that bar rather than to the face of the concrete.
      pw.Positioned(
        left: m.x0 + 6,
        top: height - yBottom,
        child: pw.Container(
          width: 0.5,
          height: (yBottom - m.y0) + 18,
          color: DrawingPalette.ink,
        ),
      ),
      pw.Positioned(
        left: m.x0 + 6,
        top: height - yBottom - 0.5,
        child: pw.Container(
          width: 6,
          height: 0.5,
          color: DrawingPalette.ink,
        ),
      ),
      pw.Positioned(
        left: m.x0 + 6,
        top: _top(m.y0, height) - 0.5,
        child: pw.Container(
          width: 9,
          height: 0.5,
          color: DrawingPalette.ink,
        ),
      ),
      pw.Positioned(
        left: m.x0 + 2,
        top: _top(m.y0, height) + 18,
        child: _label(
          '${docTr(lang, 'cover')} ${cover.toStringAsFixed(0)}',
          small,
        ),
      ),
      // Each mark sits on the side of the band its steel is on - bottom steel
      // under the band, top steel over it - and a leader joins the words to the
      // row of bars they name. Both marks used to sit over the band, one above
      // the other, and "bottom" was the upper of the two: a reader could not
      // tell which note belonged to which steel, and on a placing drawing that
      // is the one thing the note is for.
      pw.Positioned(
        left: _leaderX,
        top: height - yBottom,
        child: pw.Container(
          width: 0.5,
          height: (yBottom - m.y0) + 7,
          color: DrawingPalette.ink,
        ),
      ),
      pw.Positioned(
        left: _leaderX + 3,
        top: _top(m.y0, height) + 7,
        child: _label(markBottom, style),
      ),
      if (panel.asNeg > 0)
        pw.Positioned(
          left: _leaderX,
          top: _top(m.y0 + m.h, height) - 11,
          child: pw.Container(
            width: 0.5,
            height: ((m.y0 + m.h) - yTop) + 11,
            color: DrawingPalette.ink,
          ),
        ),
      pw.Positioned(
        left: _leaderX + 3,
        top: _top(m.y0 + m.h, height) - 19,
        child: _label(markTop, panel.asNeg > 0 ? style : small),
      ),
      pw.Positioned(
        left: m.x0 + 2,
        top: _top(m.dimY, height) + 28,
        child: _label(
          docTrf(lang, 'Scale 1:{0} on A4 · dimensions in mm',
              [_scaleDenominator.toStringAsFixed(0)]),
          small,
        ),
      ),
      // On an Arabic sheet the scale itself is a Latin run of its own: inside
      // the Arabic sentence the writer laid 1:20 out as 1:201, so the number and
      // its colon stand a line apart from the words that name them.
      if (DocLang.isArabic(lang))
        pw.Positioned(
          left: m.x0 + 2,
          top: _top(m.dimY, height) + 40,
          child: pw.Text('1:${_scaleDenominator.toStringAsFixed(0)}',
              style: f.t(6, color: ReportShell.muted)),
        ),
    ];
  }
}

class _Geom {
  const _Geom({
    required this.x0,
    required this.x1,
    required this.y0,
    required this.h,
    required this.ptPerMm,
    required this.dimY,
  });
  final double x0;
  final double x1;
  final double y0;
  final double h;
  final double ptPerMm;
  final double dimY;
}
