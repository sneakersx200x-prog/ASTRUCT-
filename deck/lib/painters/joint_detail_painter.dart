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
    this.columnFaceLabel,
    this.beamFaceLabel,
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

  /// The two faces the anchorage is measured from, named on the drawing. They
  /// arrive as words like every other label on the sheet: a painter does not
  /// carry a language.
  final String? columnFaceLabel;
  final String? beamFaceLabel;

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

  /// The one shaping path for text on this sheet.
  ///
  /// The line reaches the writer in logical order with a right-to-left
  /// direction, and the writer shapes it: pre-shaping it here and then handing
  /// it over right-to-left reversed it a second time, and a word reversed twice
  /// still looks like a word, which is why the headings survived it and the
  /// sentences did not.
  static String shapedText(String text) => text;

  TextPainter _lay(String text, TextStyle style, {double? maxWidth}) {
    final arabic = _isArabic(text);
    return TextPainter(
      text: TextSpan(text: shapedText(text), style: style),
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

    // The notes are read on paper at the page's own scale: 9.5 pt, not the
    // 8.5 that looked fine on a screen and printed as a smudge.
    const lineSize = 9.5;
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
        size: 10,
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

    // The model's own extent: the column, plus the beam leaving it. A beam
    // deeper than the column hangs below it, and the view has to have the room
    // to draw the overhang it is going to dimension.
    // A stub long enough to show the bars leaving, short enough that reserving
    // the dimension margin does not cost the view a scale step.
    final beamStubMm = design.beamDepthMm * 0.55;
    final modelW = design.columnWidthMm + beamStubMm;
    final modelH = math.max(design.columnDepthMm, design.beamDepthMm);
    // The margin is measured on the widest thing in the view, and the widest
    // thing is not the concrete: it is the dimension that has to sit outside
    // it, with its number readable.
    final (denom, k) = _fitScale(modelW, modelH, room.width - 46, room.height - 44);
    _viewTitle(canvas, box, title, denom, rtl);

    final colW = design.columnWidthMm * k;
    final colD = design.columnDepthMm * k;
    final beamH = design.beamDepthMm * k;
    final beamL = beamStubMm * k;
    final slabT = math.max(4.0, 160 * k);

    final ox = room.left + math.max(0.0, (room.width - (colW + beamL)) / 2);
    final viewH = math.max(colD, beamH) + slabT;
    final oy = room.top + slabT + math.max(0.0, (room.height - viewH) / 2);

    // The tops are flush. Centring the beam on the column instead would have
    // hung it out of both ends and left the drawing unable to say which way the
    // extra depth went.
    final columnRect = Rect.fromLTWH(ox, oy, colW, colD);
    final beamRect = Rect.fromLTWH(ox + colW, oy, beamL, beamH);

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

    // The slab over the beam and on over the column: it is one slab, and a band
    // that stops at the column's face reads as a slab that stops there.
    final slabRect = Rect.fromLTRB(ox, oy - slabT, beamRect.right, oy);
    canvas.drawRect(slabRect, Paint()..color = dim.op(0.14));
    canvas.drawLine(
      Offset(slabRect.left, slabRect.top),
      Offset(slabRect.right, slabRect.top),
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
    // Both bars start at the column's face and end inside the beam. They used
    // to start inside the column, which drew the bottom bar running under it -
    // a bar in the wrong member. What the top bar does once it is inside the
    // column is the anchorage view's business, not this one's.
    for (final top in [true, false]) {
      final y = top
          ? beamRect.top + cover + barR
          : beamRect.bottom - cover - barR;
      final xStart = beamRect.right - cover - barR;
      canvas.drawLine(Offset(ox + colW, y), Offset(xStart, y), barPaint);
      _cutMark(canvas, Offset(xStart, y), k, top ? 1 : -1);
    }

    // The column's own bars: grey and thin, like the ties, because the bar
    // being designed is the only heavy line on the sheet. They run past the
    // member on both sides - a column's steel does not stop at the joint - so
    // they leave the view instead of stopping in mid-air.
    // Three weights, not two: the bar being designed is heavy, the column's own
    // bar is medium, and a tie is thin. On one weight and one grey the column's
    // bar disappeared into the tie leg it sits on.
    final colBarR = math.max(1.4, 16 / 2 * k);
    final colBarPaint = Paint()
      ..color = dim
      ..strokeWidth = math.max(1.4, 16 * k * 0.45);
    for (final x in [ox + cover + colBarR + 2, ox + colW - cover - colBarR - 2]) {
      canvas.drawLine(
        Offset(x, oy - slabT - 8),
        Offset(x, oy + colD + 8),
        colBarPaint,
      );
    }

    // The ties: thin grey, and closed. A tie drawn as a bar with two short
    // stubs at its ends is a ladder; the hoop is a rectangle, so the two legs
    // run the depth of the member and every spacing closes a box.
    final tiePaint = Paint()
      ..color = dim
      ..strokeWidth = 0.8
      ..style = PaintingStyle.stroke;
    final tieL = ox + cover, tieR = ox + colW - cover;
    final tieTop = oy + cover, tieBot = oy + colD - cover;
    // Each tie is a closed rectangle: two legs the depth of the column and two
    // horizontals. Drawn as a horizontal line with the legs left implied, it
    // read as a line between two bars, which is not a hoop.
    var y = tieTop;
    var first = true;
    var prevY = tieTop;
    while (y <= tieBot + 0.1) {
      canvas.drawRect(Rect.fromLTRB(tieL, prevY, tieR, y), tiePaint);
      prevY = y;
      y += first ? design.tieFirstMm * k : design.tieSpacingMm * k;
      first = false;
    }

    // The beam's first stirrup, at the spacing from the column's face: the same
    // grey as the column's ties, because it is a tie and not a bar.
    final s1 = ox + colW + design.tieSpacingMm * k;
    if (s1 < beamRect.right - cover) {
      canvas.drawRect(
        Rect.fromLTRB(
          s1 - 1.5,
          beamRect.top + cover,
          s1 + 1.5,
          beamRect.bottom - cover,
        ),
        tiePaint,
      );
      // Under the top bar, where the beam is empty: below the member it ran
      // into the bottom bar's own mark and the two read as one number.
      _text(
        canvas,
        'Ø${_n(design.phiTieMm)} @ ${_n(design.tieSpacingMm)}',
        Offset(s1 + 5, beamRect.top + cover + 20),
        align: TextAlign.left,
        color: ink,
        size: 8.5,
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

    // The beam's depth, and - when it is the deeper of the two - how far it
    // hangs below the column's face. A sentence saying so is not a drawing
    // saying so: the overhang is on the sheet with its own dimension.
    final rx = math.min(beamRect.right + 9, room.right - 26);
    canvas.drawLine(Offset(rx, beamRect.top), Offset(rx, beamRect.bottom), dimPaint);
    for (final y2 in [beamRect.top, beamRect.bottom]) {
      canvas.drawLine(Offset(rx - 3, y2), Offset(rx + 3, y2), dimPaint);
    }
    _text(canvas, _n(design.beamDepthMm), Offset(rx + 4, (beamRect.top + beamRect.bottom) / 2),
        align: TextAlign.left, size: 8.5);
    if (design.beamDeeperThanColumn) {
      final ex = math.min(rx + 24, room.right - 10);
      canvas.drawLine(Offset(ex, oy + colD), Offset(ex, beamRect.bottom), dimPaint);
      for (final y2 in [oy + colD, beamRect.bottom]) {
        canvas.drawLine(Offset(ex - 3, y2), Offset(ex + 3, y2), dimPaint);
      }
      _text(
        canvas,
        _n(design.beamDepthMm - design.columnDepthMm),
        Offset(ex - 4, (oy + colD + beamRect.bottom) / 2),
        align: TextAlign.right,
        color: ink,
        size: 8.5,
      );
    }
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

  /// The anchorage: the beam's top bar arriving at the column's face, bending
  /// a quarter turn, and running down inside the column for l_dh.
  ///
  /// Read as a picture, this has to say: here is the column's face, here is the
  /// beam's face, the bar comes in horizontally and stops at the face, the bend
  /// is a bend, the leg is inside the column, and this length is the leg's. The
  /// column's own steel is drawn thin because it is there to be seen, not
  /// designed; the bottom bar is not in the detail at all, because a bottom bar
  /// next to the top one reads as the same bar turning back.
  void _drawAnchorage(Canvas canvas, Rect box) {
    final title = anchorageTitle ?? 'anchorage at the joint';
    final rtl = _isArabic(title);
    final room = Rect.fromLTWH(box.left, box.top + 26, box.width, box.height - 26);

    // The view is the column's depth plus a stub of beam, and its height is
    // whichever of the column or the bent leg is longer.
    final stubMm = 300.0;
    final modelW = design.columnWidthMm + stubMm;
    final modelH = math.max(
      design.columnDepthMm,
      40 + design.phiBeamMm + design.ldhMm,
    );
    final (denom, k) = _fitScale(modelW, modelH, room.width - 56, room.height - 44);
    _viewTitle(canvas, box, title, denom, rtl);

    final colW = design.columnWidthMm * k;
    final colD = design.columnDepthMm * k;
    final beamH = design.beamDepthMm * k;
    final stub = stubMm * k;
    final cover = 40 * k;
    final barR = math.max(1.6, design.phiBeamMm / 2 * k);
    final bend = math.max(6.0, 4 * barR);
    final leg = design.ldhMm * k;

    final viewW = stub + colW;
    final viewH = math.max(colD, cover + bend + leg);
    final ox = room.left + math.max(0.0, (room.width - viewW) / 2);
    final oy = room.top + math.max(0.0, (room.height - viewH) / 2);

    // The two faces, named. The beam's end face is drawn just clear of the
    // column's face so the two are separate lines with a name each.
    final cf = ox + stub;
    final bf = cf - math.max(5.0, 6 * k);
    final columnRect = Rect.fromLTWH(cf, oy, colW, colD);
    final beamRect = Rect.fromLTWH(bf - stub, oy, stub, beamH);

    canvas.drawRect(columnRect, Paint()..color = ink.op(0.07));
    canvas.drawRect(
      columnRect,
      Paint()
        ..color = ink
        ..strokeWidth = 1.0
        ..style = PaintingStyle.stroke,
    );
    canvas.drawRect(
      beamRect,
      Paint()
        ..color = ink
        ..strokeWidth = 1.0
        ..style = PaintingStyle.stroke,
    );

    final facePaint = Paint()
      ..color = ink
      ..strokeWidth = 1.2;
    canvas.drawLine(
      Offset(cf, math.min(oy, beamRect.top)),
      Offset(cf, math.max(oy + colD, beamRect.bottom)),
      facePaint,
    );
    canvas.drawLine(
      Offset(bf, beamRect.top),
      Offset(bf, beamRect.bottom),
      facePaint,
    );
    _text(canvas, columnFaceLabel ?? 'column face',
        Offset(cf + colW / 2, oy - 9), color: ink, size: 8.5);
    _text(canvas, beamFaceLabel ?? 'beam face',
        Offset(bf - stub / 2, beamRect.bottom + 10), color: ink, size: 8.5);

    // The column's own steel, thin: one bar and one tie, to show what the leg
    // is anchored past.
    final refPaint = Paint()
      ..color = dim
      ..strokeWidth = 0.8;
    final refX = cf + colW - cover;
    canvas.drawLine(Offset(refX, oy + cover), Offset(refX, oy + colD - cover), refPaint);
    for (var ty = oy + cover; ty < oy + colD - cover; ty += design.tieSpacingMm * k) {
      canvas.drawLine(Offset(cf + cover, ty), Offset(refX, ty), refPaint);
    }

    // The bar: horizontal into the face, a quarter bend, then the leg down.
    final yTop = math.max(beamRect.top, oy) + cover + barR;
    final xStart = beamRect.left + cover + barR;
    final xLeg = cf + bend;
    final yLegEnd = yTop + bend + leg;
    final bar = Paint()
      ..color = steel
      ..strokeWidth = math.max(2.0, design.phiBeamMm * k)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      Path()
        ..moveTo(xStart, yTop)
        ..lineTo(cf, yTop)
        ..quadraticBezierTo(cf, yTop + bend, xLeg, yTop + bend)
        ..lineTo(xLeg, yLegEnd),
      bar,
    );
    _cutMark(canvas, Offset(xStart, yTop), k, -1);

    // The cover: from the beam's face to the bar's surface, on this one bar,
    // between two arrow heads.
    final dimPaint = Paint()
      ..color = dim
      ..strokeWidth = 0.7;
    final cx = beamRect.left + math.min(stub * 0.45, 46);
    final ySurface = yTop - math.max(1.6, design.phiBeamMm * k) / 2;
    canvas.drawLine(Offset(cx, beamRect.top), Offset(cx, ySurface), dimPaint);
    _arrow(canvas, Offset(cx, beamRect.top), -1);
    _arrow(canvas, Offset(cx, ySurface), 1);
    _text(canvas, 'c ${_n(40)}', Offset(cx + 4, (beamRect.top + ySurface) / 2),
        align: TextAlign.left, color: ink, size: 8.5);

    // l_dh, on the leg itself: from the end of the bend to the end of the leg.
    final lx = xLeg + 14;
    canvas.drawLine(Offset(lx, yTop + bend), Offset(lx, yLegEnd), dimPaint);
    for (final y2 in [yTop + bend, yLegEnd]) {
      canvas.drawLine(Offset(lx - 3, y2), Offset(lx + 3, y2), dimPaint);
    }
    _text(canvas, 'l_dh ${_n(design.ldhMm)}', Offset(lx + 4, (yTop + bend + yLegEnd) / 2),
        align: TextAlign.left, color: ink, size: 8.5);
    // The end of the leg, cut: the bar stops here. A vertical bar's cut is a
    // line across it, and its mark sits beside it - the slanted mark that suits
    // a horizontal bar reads as a hook when the bar is standing up.
    _cutMarkV(canvas, Offset(xLeg, yLegEnd), k);
  }

  /// A vertical bar's end: a cut across the bar and the mark beside it.
  void _cutMarkV(Canvas canvas, Offset at, double k) {
    final p = Paint()
      ..color = ink
      ..strokeWidth = 0.9;
    final half = math.max(4.0, 90 * k);
    canvas.drawLine(Offset(at.dx - half, at.dy), Offset(at.dx + half, at.dy), p);
    _text(
      canvas,
      'Ø${_n(design.phiBeamMm)}',
      Offset(at.dx + half + 3, at.dy),
      align: TextAlign.left,
      color: ink,
      size: 8.5,
    );
  }

  /// A dimension's arrow head, pointing the way the line runs.
  void _arrow(Canvas canvas, Offset at, double dir) {
    final p = Paint()
      ..color = dim
      ..strokeWidth = 0.7;
    canvas.drawLine(at, Offset(at.dx - 3, at.dy + dir * 6), p);
    canvas.drawLine(at, Offset(at.dx + 3, at.dy + dir * 6), p);
  }

  @override
  bool shouldRepaint(covariant JointDetailPainter old) =>
      old.design != design ||
      old.t != t ||
      old.governingText != governingText ||
      old.notesText != notesText ||
      old.warningText != warningText;
}
