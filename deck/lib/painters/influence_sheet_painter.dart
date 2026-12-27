/// The influence lines of one beam on one sheet: every line over the same beam,
/// and the values they were drawn from collected in a table underneath.
///
/// A single line answers one question. What a designer does with influence
/// lines is compare them - which reaction peaks where, which section carries
/// the worst moment - so the sheet puts them on one page at one scale, over the
/// same member, with the numbers written out so nothing has to be measured off
/// the picture.
///
/// The values are the engine's. This painter lays them out.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../engine/design/frame/beam_model.dart';
import '../engine/design/frame/influence_line.dart';
import '../report/arabic_shape.dart';
import '../theme/tokens.dart';
import 'influence_line_painter.dart';

class InfluenceSheetPainter extends CustomPainter {
  InfluenceSheetPainter({
    required this.t,
    required this.model,
    required this.set,
    this.title,
    this.tableTitle,
    this.tableHeadings = const [],
    this.labelStyle,
    this.arabicStyle,
    this.ordinateUnit = '',
    this.sectionX,
  });

  final AppTokens t;
  final BeamModel model;
  final InfluenceSet set;

  final String? title;
  final String? tableTitle;

  /// The table's headings, in the sheet's language: section, value, unit.
  final List<String> tableHeadings;
  final TextStyle? labelStyle;
  final TextStyle? arabicStyle;
  final String ordinateUnit;

  /// The section the shear and moment lines belong to, in metres from the left
  /// end, when the set was built for one.
  final double? sectionX;

  /// Every line on the sheet, in drawing order.
  List<InfluenceLine> get lines => [
    ...set.reactions,
    ...set.shears,
    ...set.moments,
  ];

  static String _n(double v) {
    final a = v.abs();
    if (a < 1e-9) return '0';
    if (a >= 100) return v.toStringAsFixed(0);
    if (a >= 1) return v.toStringAsFixed(2);
    return v.toStringAsFixed(3);
  }

  /// The table as it is drawn: what the line is, its extreme value, the unit.
  /// A line that goes below the axis gets a second row, because the trough of a
  /// shear line is a design value and not a detail of the picture.
  List<List<String>> tableRows() {
    final rows = <List<String>>[];
    // The unit belongs to the quantity, not to the sheet: a moment is counted
    // in metres per unit load, a shear and a reaction are a ratio of one load
    // and carry no unit at all.
    String unitOf(InfluenceLine l) =>
        l.label.startsWith('M') ? ordinateUnit : '';
    for (final l in lines) {
      rows.add([l.label, _n(l.maxValue), unitOf(l)]);
      if (l.minValue.abs() > 1e-9 &&
          (l.minValue - l.maxValue).abs() > 1e-9) {
        rows.add([l.label, _n(l.minValue), unitOf(l)]);
      }
    }
    return rows;
  }

  static bool _isArabic(String s) => RegExp(r'[\u0600-\u06FF]').hasMatch(s);

  void _text(
    Canvas canvas,
    String text,
    Offset anchor, {
    TextAlign align = TextAlign.center,
    Color? color,
    double size = 9,
  }) {
    final arabic = _isArabic(text);
    final style = ((arabic ? (arabicStyle ?? labelStyle) : labelStyle) ??
            const TextStyle(fontFamily: 'Inter', fontSize: 9))
        .copyWith(
          color: color ?? t.muted,
          fontSize: math.max(size, kInfluenceMinTextPt),
        );
    final tp = TextPainter(
      text: TextSpan(text: arabic ? shapeArabic(text) : text, style: style),
      textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
    )..layout();
    final dx = arabic || align == TextAlign.right
        ? anchor.dx - tp.width
        : (align == TextAlign.left ? anchor.dx : anchor.dx - tp.width / 2);
    tp.paint(canvas, Offset(dx, anchor.dy - tp.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    const pad = 10.0;
    var top = pad;
    if (title != null) {
      _text(canvas, title!, Offset(size.width - pad, top + 11),
          align: TextAlign.right, color: t.text, size: 11);
      top += 26;
    }

    final ls = lines;
    if (ls.isEmpty) return;

    // The table first: it decides how much of the page the panels get. A table
    // squeezed into what is left of the sheet is a table nobody reads.
    final rows = tableRows();
    const rowH = 11.5;
    final tableH = rowH * (rows.length + 1) + (tableTitle == null ? 0 : 14);
    final tableTop = size.height - pad - 4 - tableH;

    final panelH = math.max(40.0, (tableTop - top - 4) / ls.length);
    for (var i = 0; i < ls.length; i++) {
      canvas.save();
      canvas.translate(0, top + i * panelH);
      InfluenceLinePainter(
        t: t,
        model: model,
        line: ls[i],
        labelStyle: labelStyle,
        arabicStyle: arabicStyle,
        ordinateUnit: ordinateUnit,
        sectionX: sectionX,
      ).paint(canvas, Size(size.width, panelH));
      canvas.restore();
    }

    // The table: ruled, black, the numbers the panels were drawn from.
    final rule = Paint()
      ..color = t.muted
      ..strokeWidth = 0.7;
    var y = tableTop;
    if (tableTitle != null) {
      _text(canvas, tableTitle!, Offset(size.width - pad, y + 6),
          align: TextAlign.right, color: t.text, size: 10);
      y += 14;
    }
    final heads = tableHeadings.length == 3
        ? tableHeadings
        : const ['section', 'value', 'unit'];
    // A table in Arabic runs the other way: the name column at the right and
    // the numbers to its left. Laid out left to right, the Arabic headings sat
    // over the wrong columns.
    final rtl = heads.any(_isArabic);
    final colX = rtl
        ? [size.width - pad, size.width * 0.45, size.width * 0.25]
        : [pad, size.width * 0.55, size.width * 0.75];
    final cellAlign = rtl ? TextAlign.right : TextAlign.left;
    for (var r = 0; r <= rows.length; r++) {
      final ry = y + r * rowH;
      final cells = r == 0 ? heads : rows[r - 1];
      for (var c = 0; c < cells.length && c < colX.length; c++) {
        _text(
          canvas,
          cells[c],
          Offset(colX[c], ry + rowH / 2),
          align: cellAlign,
          color: r == 0 ? t.muted : t.text,
          size: 8.5,
        );
      }
      canvas.drawLine(
        Offset(pad, ry + rowH),
        Offset(size.width - pad, ry + rowH),
        rule,
      );
    }
  }

  @override
  bool shouldRepaint(covariant InfluenceSheetPainter old) =>
      old.set != set || old.model != model || old.t != t;
}
