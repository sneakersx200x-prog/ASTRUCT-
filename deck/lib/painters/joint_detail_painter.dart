/// The beam-column joint as a detail sheet: two views at the scale the space
/// allows, each with its own title, a notes block in the corner, and a bar end
/// that says where the bar stops.
///
/// Carried onto the deck from the old app's influence/joint_detail_painter.dart.
/// The numbers are a JointDesign from engine/design/frame/joint_design.dart;
/// this painter computes none of them.
///
/// The size chooses the scale, not the other way round. A 400 mm column at 1:20
/// is 20 mm on the paper - a thumbnail of a joint, with its bars touching - so
/// each view is drawn at the largest standard scale that fills the room it has,
/// and prints the scale it ended up at. The trade's scales are a set to choose
/// from, not a ceiling on how big a detail may be drawn.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../engine/design/frame/joint_design.dart';
import '../report/arabic_shape.dart';
import '../theme/tokens.dart';

/// The smallest a number is set at, in points. A line that would have to shrink
/// below this is a line that has to wrap instead.
const double kJointMinTextPt = 7;

/// The scales a detail is drawn at, coarsest first. The largest one that fits
/// the room wins, so a view is as big as its space allows and still a scale a
/// reader can measure with a rule.
const List<double> kJointScales = [1, 2, 2.5, 4, 5, 10, 20, 25, 50];

class JointDetailPainter extends CustomPainter {
  JointDetailPainter({
    required this.t,
    required this.design,
    required this.labelStyle,
    this.arabicStyle,
    this.governingText,
    this.notesText,
    this.warningText,
    this.jointTitle,
    this.anchorageTitle,
    this.notesTitle,
  });

  final AppTokens t;
  final JointDesign design;
  final TextStyle labelStyle;

  /// The face Arabic is set in. A canvas carries no theme, and the Latin face
  /// has no Arabic glyph.
  final TextStyle? arabicStyle;

  /// The words, prepared by the caller in the sheet's own language.
  final String? governingText;
  final String? notesText;
  final String? warningText;
  final String? jointTitle;
  final String? anchorageTitle;
  final String? notesTitle;

  Color get ink => t.text;
  Color get dim => t.muted;
  Color get steel => t.blue;
  Color get tie => t.violet;

  static bool _isArabic(String s) => RegExp(r'[\u0600-\u06FF]').hasMatch(s);

  TextStyle _styleFor(String text, Color color, double size) {
    final base = _isArabic(text) ? (arabicStyle ?? labelStyle) : labelStyle;
    return base.copyWith(
      color: color,
      fontSize: math.max(size, kJointMinTextPt),
    );
  }

  TextPainter _lay(String text, TextStyle style, {double? maxWidth}) {
    final arabic = _isArabic(text);
    return TextPainter(
      text: TextSpan(text: arabic ? shapeArabic(text) : text, style: style),
      textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
      textAlign: arabic ? TextAlign.right : TextAlign.left,
    )..layout(maxWidth: maxWidth ?? double.infinity);
  }

  void _text(
    Canvas canvas,
    String text,
    Offset anchor, {
    TextAlign align = TextAlign.center,
    Color? color,
    double? size,
  }) {
    final style = _styleFor(text, color ?? dim, size ?? 9.5);
    final tp = _lay(text, style);
    final dx = _isArabic(text) || align == TextAlign.right
        ? anchor.dx - tp.width
        : (align == TextAlign.left ? anchor.dx : anchor.dx - tp.width / 2);
    tp.paint(canvas, Offset(dx, anchor.dy - tp.height / 2));
  }

  static String _n(double v) {
    final r = v.roundToDouble();
    return (v - r).abs() < 0.05 ? r.toStringAsFixed(0) : v.toStringAsFixed(1);
  }

  /// Points per millimetre at [denominator] on the sheet.
  static double _ptPerMm(double denominator) => 72 / 25.4 / denominator;

  /// The largest standard scale at which a [modelW] × [modelH] millimetre view
  /// fits a [boxW] × [boxH] point room.
  static (double denominator, double k) _fitScale(
    double modelW,
    double modelH,
    double boxW,
    double boxH,
  ) {
    for (final d in kJointScales) {
      final k = _ptPerMm(d);
      if (modelW * k <= boxW && modelH * k <= boxH) return (d, k);
    }
    final d = kJointScales.last;
    return (d, _ptPerMm(d));
  }

  @override
  void paint(Canvas canvas, Size size) {
    // The notes block first: it decides how much room the views have. A sheet
    // whose notes are squeezed into what is left is a sheet whose notes are
    // unreadable.
    const pad = 10.0;
    final blockW = math.min(size.width * 0.42, 260.0);
    final blockX = size.width - blockW - pad;

    final lines = <(String, Color)>[
      if (warningText != null) (warningText!, ink),
      (governingText ??
          'governed by: ${design.governs.label} — ${design.governsBecause}',
          ink),
      (notesText ??
          'q_uj ${_n(design.qjuKN)} kN · capacity ${_n(design.capacityKN)} kN · '
              'A_j ${_n(design.ajMm2)} mm² · ties A_st ${_n(design.tieRequiredMm2)} mm²',
          dim),
    ];

    const lineSize = 8.5;
    const blockPad = 6.0;
    var contentH = 0.0;
    final laid = <TextPainter>[];
    for (final (text, color) in lines) {
      final tp = _lay(
        text,
        _styleFor(text, color, lineSize),
        maxWidth: blockW - 2 * blockPad,
      );
      laid.add(tp);
      contentH += tp.height + 3;
    }
    final titleH = notesTitle == null ? 0.0 : 13.0;
    final blockH = contentH + 2 * blockPad + titleH;
    final blockRect = Rect.fromLTWH(
      blockX,
      size.height - blockH - pad,
      blockW,
      blockH,
    );

    // The views take everything above the block.
    final viewsTop = pad + 16;
    final viewsBottom = blockRect.top - 10;
    final viewsH = math.max(60.0, viewsBottom - viewsTop);
    const gutter = 22.0;
    final halfW = (size.width - 2 * pad - gutter) / 2;
    final leftRect = Rect.fromLTWH(pad, viewsTop, halfW, viewsH);
    final rightRect = Rect.fromLTWH(pad + halfW + gutter, viewsTop, halfW, viewsH);

    _drawJoint(canvas, leftRect);
    _drawAnchorage(canvas, rightRect);

    // The notes block: ruled, on the sheet, in black.
    canvas.drawRect(blockRect, Paint()..color = t.surface);
    canvas.drawRect(
      blockRect,
      Paint()
        ..color = ink
        ..strokeWidth = 0.9
        ..style = PaintingStyle.stroke,
    );
    var y = blockRect.top + blockPad;
    if (notesTitle != null) {
      _text(
        canvas,
        notesTitle!,
        Offset(blockRect.right - blockPad, y + 5),
        align: TextAlign.right,
        color: ink,
        size: 9,
      );
      y += titleH;
    }
    for (var i = 0; i < laid.length; i++) {
      final tp = laid[i];
      tp.paint(canvas, Offset(blockRect.right - blockPad - tp.width, y));
      y += tp.height + 3;
    }
  }

  /// The view's own heading: what it is, and the scale it was drawn at under
  /// the name. A bare '1:10' floating in the corner is a number with nothing to
  /// attach it to.
  void _viewTitle(
    Canvas canvas,
    Rect box,
    String title,
    double denominator,
    bool rtl,
  ) {
    final style = _styleFor(title, ink, 10);
    final tp = _lay(title, style);
    final x = rtl ? box.right : box.left;
    final align = rtl ? TextAlign.right : TextAlign.left;
    _text(
      canvas,
      title,
      Offset(x, box.top - 2),
      align: align,
      color: ink,
      size: 10,
    );
    _text(
      canvas,
      '1:${_n(denominator)}',
      Offset(x, box.top + tp.height + 2),
      align: align,
      size: 8.5,
    );
  }

  /// The whole joint: the column, the beam into it, the slab line, the beam's
  /// first stirrup and the joint's ties closed inside the column.
  void _drawJoint(Canvas canvas, Rect box) {
    final title = jointTitle ?? 'beam–column joint';
    final rtl = _isArabic(title);
    final room = Rect.fromLTWH(box.left, box.top + 26, box.width, box.height - 26);

    // The model's own extent: the column, plus the beam leaving it.
    final modelW = design.columnWidthMm + design.beamDepthMm * 0.85;
    final modelH = math.max(design.columnDepthMm, design.beamDepthMm);
    // The fit is measured against the room the view actually has: a margin of
    // 24 points on a 276-point column cost the joint a whole scale step.
    final (denom, k) = _fitScale(modelW, modelH, room.width - 8, room.height - 40);
    _viewTitle(canvas, box, title, denom, rtl);

    final colW = design.columnWidthMm * k;
    final colD = design.columnDepthMm * k;
    final beamH = design.beamDepthMm * k;
    final beamL = design.beamDepthMm * 0.85 * k;
    final slabT = math.max(4.0, 160 * k);

    // Centred in the room it was given, slab band included: the view used to
    // start 16 points down and run out of the top of its own box.
    final ox = room.left + math.max(0.0, (room.width - (colW + beamL)) / 2);
    final viewH = math.max(colD, beamH) + slabT;
    final oy = room.top + slabT + math.max(0.0, (room.height - viewH) / 2);

    final beamTop = oy + (colD - beamH) / 2;
    final columnRect = Rect.fromLTWH(ox, oy, colW, colD);
    final beamRect = Rect.fromLTWH(ox + colW, beamTop, beamL, beamH);

    for (final r in [beamRect, columnRect]) {
      canvas.drawRect(r, Paint()..color = ink.op(0.08));
      canvas.drawRect(
        r,
        Paint()
          ..color = ink
          ..strokeWidth = 1.1
          ..style = PaintingStyle.stroke,
      );
    }

    // The slab line over the beam.
    canvas.drawRect(
      Rect.fromLTRB(beamRect.left, beamRect.top - slabT, beamRect.right, beamRect.top),
      Paint()..color = dim.op(0.14),
    );
    canvas.drawLine(
      Offset(beamRect.left, beamRect.top - slabT),
      Offset(beamRect.right, beamRect.top - slabT),
      Paint()
        ..color = ink
        ..strokeWidth = 0.9,
    );

    final cover = 40 * k;
    final barR = math.max(1.4, design.phiBeamMm / 2 * k);
    final barPaint = Paint()
      ..color = steel
      ..strokeWidth = math.max(1.4, design.phiBeamMm * k)
      ..style = PaintingStyle.stroke;

    // The beam's two bars, in their cover, running into the column and ending
    // inside the beam with a cut mark: a bar drawn to the end of its member
    // reads as a bar that carries on into the next one.
    for (final top in [true, false]) {
      final y = top
          ? beamRect.top + cover + barR
          : beamRect.bottom - cover - barR;
      final xStart = beamRect.right - cover - barR;
      canvas.drawLine(Offset(xStart, y), Offset(ox + cover + barR, y), barPaint);
      _cutMark(canvas, Offset(xStart, y), k, top ? 1 : -1);
    }

    // The column's own bars, in their cover: the ties are closed round them.
    final colBarR = math.max(1.4, 16 / 2 * k);
    for (final x in [ox + cover + colBarR, ox + colW - cover - colBarR]) {
      canvas.drawLine(
        Offset(x, oy + cover + colBarR),
        Offset(x, oy + colD - cover - colBarR),
        Paint()
          ..color = steel
          ..strokeWidth = math.max(1.2, 16 * k),
      );
    }

    // The joint's ties: closed rectangles inside the column.
    final tiePaint = Paint()
      ..color = tie
      ..strokeWidth = math.max(1.0, design.phiTieMm * k * 0.9)
      ..style = PaintingStyle.stroke;
    var y = oy + cover;
    var first = true;
    while (y < oy + colD - cover) {
      canvas.drawRect(
        Rect.fromLTRB(ox + cover, y - 2, ox + colW - cover, y + 2),
        tiePaint,
      );
      y += first ? design.tieFirstMm * k : design.tieSpacingMm * k;
      first = false;
    }

    // The beam's first stirrup, at the spacing from the column's face.
    final s1 = ox + colW + design.tieSpacingMm * k;
    if (s1 < beamRect.right - cover) {
      canvas.drawRect(
        Rect.fromLTRB(
          s1 - 1.5,
          beamRect.top + cover,
          s1 + 1.5,
          beamRect.bottom - cover,
        ),
        Paint()
          ..color = tie
          ..strokeWidth = 1.4
          ..style = PaintingStyle.stroke,
      );
      _text(
        canvas,
        'Ø${_n(design.phiTieMm)} @ ${_n(design.tieSpacingMm)}',
        Offset(s1 + 4, beamRect.bottom + 9),
        align: TextAlign.left,
        color: ink,
        size: 8,
      );
    }

    // The dimensions, inside the room the view was given.
    final dimPaint = Paint()
      ..color = dim
      ..strokeWidth = 0.7;
    final dimY = math.min(oy + colD + 14, room.bottom - 4);
    canvas.drawLine(Offset(ox, dimY), Offset(ox + colW, dimY), dimPaint);
    for (final x in [ox, ox + colW]) {
      canvas.drawLine(Offset(x, dimY - 3), Offset(x, dimY + 3), dimPaint);
    }
    _text(canvas, _n(design.columnWidthMm), Offset(ox + colW / 2, dimY + 8), size: 8.5);
    final dimX = math.max(ox - 12, room.left + 8);
    canvas.drawLine(Offset(dimX, oy), Offset(dimX, oy + colD), dimPaint);
    for (final y2 in [oy, oy + colD]) {
      canvas.drawLine(Offset(dimX - 3, y2), Offset(dimX + 3, y2), dimPaint);
    }
    _text(canvas, _n(design.columnDepthMm), Offset(dimX - 4, oy + colD / 2),
        align: TextAlign.right, size: 8.5);
  }

  /// A bar's end: the cut, and the mark beside it. A line that runs to the
  /// edge of its member with nothing at the end is a line a reader takes for a
  /// bar that carries on.
  void _cutMark(Canvas canvas, Offset at, double k, double dirY) {
    final p = Paint()
      ..color = ink
      ..strokeWidth = 0.9;
    final len = math.max(4.0, 90 * k);
    canvas.drawLine(
      Offset(at.dx - 1.5, at.dy - len / 2),
      Offset(at.dx + 1.5, at.dy + len / 2),
      p,
    );
    _text(
      canvas,
      'Ø${_n(design.phiBeamMm)}',
      Offset(at.dx - 4, at.dy - dirY * (len / 2 + 6)),
      align: TextAlign.right,
      color: ink,
      size: 8,
    );
  }

  /// The anchorage: the column's face, the beam's bars in their cover, the bend
  /// and the leg at l_dh, dimensioned.
  void _drawAnchorage(Canvas canvas, Rect box) {
    final title = anchorageTitle ?? 'anchorage at the joint';
    final rtl = _isArabic(title);
    final room = Rect.fromLTWH(box.left, box.top + 26, box.width, box.height - 26);

    final modelW = design.columnWidthMm;
    final modelH = math.max(design.ldhMm, design.beamDepthMm * 0.8);
    final (denom, k) = _fitScale(modelW, modelH, room.width - 40, room.height - 40);
    _viewTitle(canvas, box, title, denom, rtl);

    final faceW = design.columnWidthMm * k;
    final ox = room.left + (room.width - faceW) / 2;
    final oy = room.top + 14;
    final colD = math.min(
      math.max(design.ldhMm, design.columnDepthMm) * k,
      room.bottom - oy - 10,
    );

    final colRect = Rect.fromLTWH(ox, oy, faceW, colD);
    canvas.drawRect(colRect, Paint()..color = ink.op(0.08));
    canvas.drawRect(
      colRect,
      Paint()
        ..color = ink
        ..strokeWidth = 1.0
        ..style = PaintingStyle.stroke,
    );

    final cover = 40 * k;
    final barR = math.max(1.6, design.phiBeamMm / 2 * k);
    final bend = math.max(4 * barR, 5.0);
    final bar = Paint()
      ..color = steel
      ..strokeWidth = math.max(1.6, design.phiBeamMm * k)
      ..style = PaintingStyle.stroke;

    // The top bar: in from the beam, across the column, bending down; one path,
    // so it prints as a bar and not as a bar with a block beside it.
    final yTop = oy + cover + barR;
    final xEntry = colRect.right + 10;
    final xBend = ox + cover + barR + bend;
    final legBottom = math.min(yTop + design.ldhMm * k, colRect.bottom - 4);
    canvas.drawPath(
      Path()
        ..moveTo(xEntry, yTop)
        ..lineTo(xBend, yTop)
        ..arcToPoint(
          Offset(xBend - bend, yTop + bend),
          radius: Radius.circular(bend),
          clockwise: true,
        )
        ..lineTo(xBend - bend, legBottom),
      bar,
    );
    // The bar's end, cut, at the beam's side of the view.
    _cutMark(canvas, Offset(xEntry, yTop), k, 1);

    // The bottom bar, hooked up: the same detail, mirrored.
    final yBot = math.min(
      yTop + design.beamDepthMm * k - 2 * cover - 2 * barR,
      colRect.bottom - 16,
    );
    canvas.drawPath(
      Path()
        ..moveTo(xEntry, yBot)
        ..lineTo(xBend, yBot)
        ..arcToPoint(
          Offset(xBend - bend, yBot - bend),
          radius: Radius.circular(bend),
          clockwise: false,
        )
        ..lineTo(
          xBend - bend,
          math.max(yBot - design.ldhMm * k, colRect.top + 4),
        ),
      bar,
    );
    _cutMark(canvas, Offset(xEntry, yBot), k, -1);

    // The dimensions: the cover to the bar's surface, and the leg.
    final dimPaint = Paint()
      ..color = dim
      ..strokeWidth = 0.7;
    final cx = math.min(colRect.right + 16, box.right - 24);
    canvas.drawLine(Offset(cx, oy), Offset(cx, yTop), dimPaint);
    for (final y2 in [oy, yTop]) {
      canvas.drawLine(Offset(cx - 3, y2), Offset(cx + 3, y2), dimPaint);
    }
    _text(canvas, 'c ${_n(40)}', Offset(cx + 6, (oy + yTop) / 2),
        align: TextAlign.left, size: 8);

    final legX = math.max(xBend - bend - 8, box.left + 12);
    canvas.drawLine(
      Offset(legX, yTop + bend),
      Offset(legX, legBottom),
      dimPaint,
    );
    _text(
      canvas,
      'l_dh ${_n(design.ldhMm)}',
      Offset(legX - 4, (yTop + bend + legBottom) / 2),
      align: TextAlign.right,
      color: ink,
      size: 8.5,
    );
  }

  @override
  bool shouldRepaint(covariant JointDetailPainter old) =>
      old.design != design ||
      old.t != t ||
      old.governingText != governingText ||
      old.notesText != notesText ||
      old.warningText != warningText;
}
