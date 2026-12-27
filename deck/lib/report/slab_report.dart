import 'dart:math' as math;

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../engine/design/slab/slab_engine.dart';
import '../engine/results/slab_deflection_state.dart';
import '../engine/input/project/project.dart';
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
    // A spacing is an instruction to a steel fixer. Zero is what an
    // infinite area used to turn into; in debug that is a crash, not a
    // number, and in release the guard above this keeps it away.
    assert(asMm2PerM.isFinite, 'spacing from a non-finite area');
    if (asMm2PerM <= 0) return 0;
    final a = math.pi * inputs.barDiameter * inputs.barDiameter / 4;
    final s = 1000 * a / asMm2PerM;
    return (s / 10).floorToDouble() * 10;
  }

  String get verdictWord {
    if (!panel.applicable) return 'REVIEW';
    if (!panel.thicknessOk) return 'NOT SAFE';
    if (!panel.flexureOk || !panel.shearOk) return 'NOT SAFE';
    if (!panel.flexureHogOk || !panel.steelFinite) return 'NOT SAFE';
    // A deflection nobody computed is not a deflection that passed. SAFE used
    // to be printed here for a panel whose deflection had no calculation and no
    // table 4-10 waiver - a certificate for a check that was never made.
    if (panel.deflectionState == SlabDeflectionState.notComputed) {
      return 'REVIEW';
    }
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
      panel.flexureHogOk
          ? 'hogging within the limit'
          : 'hogging over the limit: the support moment exceeds the section',
      panel.steelFinite
          ? 'steel areas finite'
          : 'steel area not computable: the moment is past what the section '
                'carries at all',
      panel.shearOk ? 'shear within the limit' : 'shear over the limit',
      // Why the deflection reads the way it does. "Safe" with no reason lets a
      // reader thin the slab for free: the waiver is the thickness, not luck.
      panel.deflectionLine,
    ];
    return parts.join(', ');
  }

  List<ReportSection> get sections {
    // A sheet is a certificate. If a steel area came out infinite, there is no
    // sheet to print: the numbers below it would be read as instructions.
    if (!panel.steelFinite) {
      return [
        ReportSection('Steel', [
          _row(
            'Steel areas',
            'not computable',
            '',
            'the moment on this panel is past what the section carries at all: '
                'no area, no spacing, and no design sheet until the section is '
                'redesigned',
            'NOT SAFE',
          ),
        ]),
      ];
    }
    return [
    ReportSection('Geometry', [
      _row('Clear span, short direction', _f(panel.spanM * 1000), 'mm',
          'inputs'),
      _row('Panel ratio', _f2(panel.ratio), '', 'long / short'),
      _row('Thickness entered', _f(inputs.thickness), 'mm', 'inputs'),
      _row('Cover', _f(inputs.cover), 'mm', 'inputs'),
      _row('Bar diameter', _f(inputs.barDiameter), 'mm', 'inputs'),
    ]),
    ReportSection('Materials', [
      _row('Concrete fcu', _f(inputs.fcu), 'MPa', 'inputs', 'CODE-VERIFIED'),
      _row('Steel fy', _f(inputs.fy), 'MPa', 'inputs', 'CODE-VERIFIED'),
    ]),
    ReportSection('Minimum thickness', [
      _row('Required', _f(panel.minThickness.requiredMm), 'mm',
          _clause(lang, panel.minThickness.clause, panel.minThickness.page)),
      _row('Table 4-10 waiver at', _f(panel.waiverRequiredMm), 'mm',
          panel.waiverApplies ? 'applies to this panel' : 'not reached'),
      _row('Thickness check', panel.thicknessOk ? 'PASS' : 'FAIL', '',
          _thicknessVerdict(lang, panel.minThickness, inputs.thickness),
          'CODE-VERIFIED'),
    ]),
    ReportSection('Flexure', [
      _row('M+', _f2(panel.mPos), 'kN.m/m', 'span moment'),
      _row('M-', _f2(panel.mNeg), 'kN.m/m', 'support moment'),
      _row('As+ required',
          panel.asPos.isFinite ? _f(panel.asPos) : 'not computable', 'mm2/m',
          panel.asPos.isFinite
              ? 'Ø${_f(inputs.barDiameter)} @ ${_f(spacingFor(panel.asPos))} mm'
              : 'the span moment is past what the section carries'),
      _row('As- required',
          panel.asNeg.isFinite ? _f(panel.asNeg) : 'not computable', 'mm2/m',
          panel.asNeg.isFinite
              ? 'Ø${_f(inputs.barDiameter)} @ ${_f(spacingFor(panel.asNeg))} mm'
              : 'the support moment is past what the section carries'),
      _row('As min', _f(panel.asMinPerMetreMm2), 'mm2/m',
          _clause(lang, '6-2-1-2-3', '')),
      _row('Moment limit', _f2(panel.muLim), 'kN.m/m', _clause(lang, '6-2-1-2', '')),
      _row('Flexure check, span', panel.flexureOk ? 'PASS' : 'FAIL', '', '',
          'ARITHMETIC ONLY'),
      _row('Flexure check, support', panel.flexureHogOk ? 'PASS' : 'FAIL', '', '',
          'ARITHMETIC ONLY'),
    ]),
    ReportSection('Deflection', [
      _row('Deflection', switch (panel.deflectionState) {
        SlabDeflectionState.exempt => 'waived',
        SlabDeflectionState.computed => 'within the limit',
        SlabDeflectionState.notComputed => 'not computed',
      }, '', panel.deflectionLine,
          panel.deflectionState == SlabDeflectionState.notComputed
              ? 'NOT COMPUTED'
              : _clause(lang, '4-10', '')),
    ]),
    ReportSection('Shear', [
      _row('q', _f2(panel.q), 'N/mm2', 'at d from the face'),
      _row('qcu', _f2(panel.qcu), 'N/mm2', _clause(lang, '6-2-1-2-4', '')),
      _row('Shear check', panel.shearOk ? 'PASS' : 'FAIL', '', '',
          'ARITHMETIC ONLY'),
    ]),
    ];
  }

  ReportRow _row(String label, String value, String unit, String source,
          [String tag = '']) =>
      ReportRow(
        label: label,
        value: value,
        unit: unit,
        source: source,
        tag: tag,
      );

  /// A clause and its page in the form the sheet prints: "بند 6-2-1-2-1 · ص.
  /// 6-4". The number stays Latin so it can be read aloud, copied, and found in
  /// the code; the words around it are the sheet's language, and they live in
  /// the dictionary with the rest of the paper's words.
  static String _clause(String lang, String clause, String page) {
    final parts = clause.split(' item ');
    final String sub = parts.length > 1 ? _arabicDigits(parts[1]) : '';
    if (sub.isNotEmpty && page.isNotEmpty) {
      return docTrf(lang, 'cl. {0} · item {1} · p. {2}', [parts.first, sub, page]);
    }
    if (sub.isNotEmpty) {
      return docTrf(lang, 'cl. {0} · item {1}', [parts.first, sub]);
    }
    if (page.isNotEmpty) {
      return docTrf(lang, 'cl. {0} · p. {1}', [parts.first, page]);
    }
    return docTrf(lang, 'cl. {0}', [parts.first]);
  }

  /// The thickness verdict without the word PASS: the row beside it already
  /// says the verdict, and a line that says it twice reads as two checks.
  static String _thicknessVerdict(
    String lang,
    SlabMinThickness min,
    double thicknessMm,
  ) {
    final t = _f(thicknessMm);
    final req = _f(min.requiredMm);
    final head = min.passes(thicknessMm)
        ? docTrf(lang, 't = {0} ≥ {1} mm', [t, req])
        : docTrf(lang, 't = {0} < {1} mm required', [t, req]);
    final bare = _clause(lang, min.clause.split(' item ').first, min.page);
    final basis = min.floorGoverns
        ? docTrf(lang, 'the absolute minimum · {0}', [bare])
        : docTrf(lang, '{0}/{1} · {2}',
            [min.twoWay ? 'a' : 'L', _f(min.divisor), bare]);
    return '$head · $basis';
  }

  /// A small number in the sheet's own digits: an item count is read as a word
  /// beside a clause, not as part of its number.
  static String _arabicDigits(String s) {
    final out = StringBuffer();
    for (final int c in s.runes) {
      out.writeCharCode(c >= 0x30 && c <= 0x39 ? c + 0x0660 - 0x30 : c);
    }
    return out.toString();
  }

  static String _f(double v) => v.toStringAsFixed(0);
  static String _f2(double v) => v.toStringAsFixed(2);

  ReportDoc get doc => ReportDoc(
    projectName: projectName,
    title: 'SLAB DESIGN SHEET',
    subtitle: member,
    meta: [
      ReportRow(label: 'Revision', value: revision),
      ReportRow(label: 'Sheets', value: '$sheetNumber / $sheetCount'),
      ReportRow(
        label: 'Date',
        value: (date ?? DateTime.now()).toIso8601String().substring(0, 10),
      ),
    ],
    sections: sections,
    source: 'engine · slab',
    verdictWord: verdictWord,
    verdictNote: verdictNote,
    drawingNote:
        'Section through the panel, drawn at the scale printed beside it: the '
        'thickness and cover it was designed for, and the bars its steel area '
        'works out to at the entered diameter.',
  );

  pw.Page page(ReportFonts f) {
    final d = doc;
    final flow = <pw.Widget>[
      for (final s in d.sections) ...[
        ReportShell.heading(f, lang, s.heading),
        pw.SizedBox(height: 2),
        for (final r in s.rows)
          ReportShell.row(f, lang, r.label, r.value, r.unit, r.source, r.tag),
        if (s.note.isNotEmpty)
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 2, bottom: 2),
            child: pw.Text(s.note, style: f.t(7, color: ReportShell.muted)),
          ),
        pw.SizedBox(height: 8),
      ],
    ];
    return ReportShell.page(
      f: f,
      lang: lang,
      member: docTrf(lang, member, const []),
      // The basis first, then the two numbers a reader checks the rest
      // against: the sheet says what code it was designed to, and on what.
      subtitle: docTrf(
        lang,
        'ECP 203-2025 · one-way solid slab · one panel · {0} mm, fcu {1}, fy {2}',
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
        inputs: inputs,
        panel: panel,
        spacingPos: spacingFor(panel.asPos),
        spacingNeg: spacingFor(panel.asNeg),
      ).build(height),
      note: d.drawingNote,
      documentTitle: d.title,
      sheetNumber: sheetNumber,
      sheetCount: sheetCount,
      minDrawingHeight: 150,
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
    required this.inputs,
    required this.panel,
    required this.spacingPos,
    required this.spacingNeg,
  });

  final ReportFonts f;
  final SlabInputs inputs;
  final PanelResult panel;
  final double spacingPos;
  final double spacingNeg;

  static const double _width = 519.0;

  /// Room kept at the right for the thickness dimension and its number, and at
  /// the left for the cover's: a label with no room is a number cut in half.
  static const double _rightGutter = 84.0;
  static const double _leftGutter = 62.0;

  /// The scale the section is drawn at, as a drafting scale and not as whatever
  /// filled the space: 1:10 puts a 180 mm slab at 18 mm on the paper, which is
  /// how a section is read on a site. A scale chosen to fill the box changes
  /// with every panel and cannot be measured against with a rule.
  static const double _scaleDenominator = 10;

  /// The longest run of panel the detail shows, in millimetres. A slab has no
  /// length the way a beam has one, so the drawing shows a strip of it; the
  /// caption says how much of the span that strip is, because "1500 mm" beside
  /// a 4000 mm panel reads as a 1500 mm panel.
  static const double _stripMm = 1500;

  /// How much of the panel the detail covers: the strip, unless the panel is
  /// shorter than the strip.
  double get _shownMm {
    final span = panel.spanM * 1000;
    return span > 0 && span < _stripMm ? span : _stripMm;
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
    // Points per millimetre on the paper at the drawing's own scale.
    final ptPerMm = 72 / 25.4 / _scaleDenominator;
    final thicknessMm = inputs.thickness <= 0 ? 1.0 : inputs.thickness;
    final hMm = thicknessMm * ptPerMm;
    final wMm = _stripMm * ptPerMm;
    // The band is anchored to the top of the box and the dimension, the note
    // and the scale follow under it: a drawing anchored to the bottom floats
    // away from the heading it belongs to when the page grows.
    final y0 = height - 26 - hMm;
    return _Geom(
      x0: _leftGutter,
      x1: math.min(_leftGutter + wMm, _width - _rightGutter),
      y0: y0,
      h: hMm,
      ptPerMm: ptPerMm,
      dimY: y0 - 24,
    );
  }

  void _paint(PdfGraphics g, _Geom m) {
    final x0 = m.x0;
    final x1 = m.x1;
    final y0 = m.y0;
    final h = m.h;
    final ink = DrawingPalette.ink;
    final cover = inputs.cover;

    // Concrete outline, open at both ends: a section through a continuous
    // panel is not a closed box. The two breaks say the panel carries on.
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

    // The bars: the bottom layer in the main-steel colour, the top layer over
    // the support, each at its own cover.
    final barR = math.max(1.6, inputs.barDiameter / 2 * m.ptPerMm);
    final yBottom = y0 + cover * m.ptPerMm + barR;
    final yTop = y0 + h - cover * m.ptPerMm - barR;
    final step = math.max(8.0, spacingPos * m.ptPerMm);
    g
      ..setColor(DrawingPalette.mainSteel)
      ..setLineWidth(DrawingPalette.strokeMain);
    for (var x = x0 + step / 2; x < x1; x += step) {
      g
        ..drawEllipse(x, yBottom, barR, barR)
        ..strokePath();
    }
    if (panel.asNeg > 0) {
      final stepTop = math.max(8.0, spacingNeg * m.ptPerMm);
      for (var x = x0 + stepTop / 2; x < x1; x += stepTop) {
        g
          ..drawEllipse(x, yTop, barR, barR)
          ..strokePath();
      }
    }

    // The length of strip the section shows, under the panel.
    g
      ..setColor(ink)
      ..setLineWidth(DrawingPalette.strokeDim)
      ..moveTo(x0, m.dimY)
      ..lineTo(x1, m.dimY)
      ..moveTo(x0, y0 - 5)
      ..lineTo(x0, m.dimY - 4)
      ..moveTo(x1, y0 - 5)
      ..lineTo(x1, m.dimY - 4)
      ..strokePath();

    // The thickness, on the right-hand break: a vertical dimension on the
    // section itself, which is where a reader looks for it.
    final tx = x1 + 16;
    g
      ..moveTo(x1 + 5, y0)
      ..lineTo(tx + 5, y0)
      ..moveTo(x1 + 5, y0 + h)
      ..lineTo(tx + 5, y0 + h)
      ..moveTo(tx, y0)
      ..lineTo(tx, y0 + h)
      ..strokePath();

    // The cover, measured from the soffit to the bottom bar, on the left.
    final cx = x0 - 26;
    g
      ..moveTo(x0 - 5, y0)
      ..lineTo(cx - 5, y0)
      ..moveTo(x0 - 5, yBottom)
      ..lineTo(cx - 5, yBottom)
      ..moveTo(cx, y0)
      ..lineTo(cx, yBottom)
      ..strokePath();
  }

  /// The page's own y axis runs up from the bottom of the sheet; a stacked
  /// label is placed from the top of its box. The two are one conversion, made
  /// here, because a label placed with the drawing's own y printed above the
  /// line it belonged to.
  double _top(double y, double height) => height - y;

  List<pw.Widget> _labels(_Geom m, double height) {
    final style = f.t(7);
    final small = f.t(6, color: ReportShell.muted);
    final cover = inputs.cover;
    final barR = math.max(1.6, inputs.barDiameter / 2 * m.ptPerMm);
    final yBottom = m.y0 + cover * m.ptPerMm + barR;
    final yTop = m.y0 + m.h - cover * m.ptPerMm - barR;
    final markBottom = 'Ø${inputs.barDiameter.toStringAsFixed(0)} @ '
        '${spacingPos.toStringAsFixed(0)} c/c (bottom)';
    final markTop = panel.asNeg > 0
        ? 'Ø${inputs.barDiameter.toStringAsFixed(0)} @ '
            '${spacingNeg.toStringAsFixed(0)} c/c (top)'
        : 'no top steel required';
    return [
      // The strip's length, under its dimension line.
      pw.Positioned(
        left: m.x0 + 2,
        top: _top(m.dimY, height) + 4,
        child: pw.Text(
          'detail · ${_shownMm.toStringAsFixed(0)} mm of '
          '${(panel.spanM * 1000).toStringAsFixed(0)} mm shown',
          style: style,
        ),
      ),
      // The thickness, beside its dimension on the right.
      pw.Positioned(
        left: m.x1 + 24,
        top: _top(m.y0 + m.h / 2, height) - 4,
        child: pw.Text(
          't = ${inputs.thickness.toStringAsFixed(0)}',
          style: style,
        ),
      ),
      // The cover, beside its dimension on the left.
      pw.Positioned(
        left: m.x0 - 58,
        top: _top(m.y0 + cover * m.ptPerMm / 2, height) - 4,
        child: pw.Text('c = ${cover.toStringAsFixed(0)}', style: small),
      ),
      // The bar marks, inside the section, on the side of the bars they name.
      pw.Positioned(
        left: m.x0 + 10,
        top: _top(yBottom, height) - 13,
        child: pw.Text(markBottom, style: style),
      ),
      pw.Positioned(
        left: m.x0 + 10,
        top: _top(yTop, height) + 3,
        child: pw.Text(markTop, style: style),
      ),
      // The scale and the units, at the foot of the drawing.
      pw.Positioned(
        left: m.x0 + 2,
        top: _top(m.dimY, height) + 19,
        child: pw.Text(
          'Scale 1:${_scaleDenominator.toStringAsFixed(0)} on A4 · '
          'dimensions in mm',
          style: small,
        ),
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
