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
import 'drawing_words.dart';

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
    this.rightOfSectionLabel,
    this.leftOfSectionLabel,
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

  /// The two sides of a section, as the table names them. A shear line carries
  /// two values on one section, and a row that says only '0.500 / -0.500'
  /// leaves the reader to guess which side each belongs to - the guess being
  /// the number he would design with. Two rows, two names, no note needed.
  final String? rightOfSectionLabel;
  final String? leftOfSectionLabel;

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

  /// The table as it is drawn: what the line is, its value, its unit.
  ///
  /// A line that jumps at the section is one line with two values, not two
  /// lines: written as two rows it reads as two sections.
  List<List<String>> tableRows() {
    final rows = <List<String>>[];
    for (final l in lines) {
      final unit = l.label.startsWith('M') ? ordinateUnit : '';
      final jumps = l.minValue.abs() > 1e-9 &&
          (l.minValue - l.maxValue).abs() > 1e-9;
      if (jumps) {
        rows.add([
          rightOfSectionLabel ?? '${l.label} (right)',
          _n(l.maxValue),
          unit.isEmpty ? '—' : unit,
        ]);
        rows.add([
          leftOfSectionLabel ?? '${l.label} (left)',
          _n(l.minValue),
          unit.isEmpty ? '—' : unit,
        ]);
      } else {
        rows.add([
          l.label,
          _n(l.maxValue),
          // An empty cell reads as a forgotten one; a dash says there is no
          // unit to write.
          unit.isEmpty ? '—' : unit,
        ]);
      }
    }
    return rows;
  }

  static bool _isArabic(String s) => RegExp(r'[\u0600-\u06FF]').hasMatch(s);

  /// The one shaping path for text on this sheet.
  ///
  /// `shapeArabic` returns the line in visual order, ready for a left-to-right
  /// writer, and it keeps a run of Latin text whole while doing it. The painter
  /// used to shape the line and then hand it to the writer as right-to-left as
  /// well, which reversed it a second time: the headings survived it because a
  /// single word reversed twice still looks like a word, and the sentence under
  /// the table did not.
  static String shapedText(String text) => text;

  void _text(
    Canvas canvas,
    String text,
    Offset anchor, {
    TextAlign align = TextAlign.center,
    Color? color,
    double size = 9,
  }) {
    final arabic = _isArabic(text);
    final style = arabicReady((arabic ? (arabicStyle ?? labelStyle) : labelStyle) ??
            const TextStyle(fontFamily: 'Inter', fontSize: 9))
        .copyWith(
          color: color ?? t.muted,
          fontSize: math.max(size, kInfluenceMinTextPt),
        );
    final tp = TextPainter(
      text: TextSpan(text: shapedText(text), style: style),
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
    // A row is as tall as a line of 8.5 pt text plus air. At 11.5 a label that
    // wrapped - «Q @ 3.00 · right of the section» - printed its second line on
    // top of the row underneath, which reads as a different number's name.
    const rowH = 13.0;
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
    // The table is as wide as the drawings above it and no wider: a table that
    // runs past the drawings reads as a second, unrelated block.
    final x0 = pad + 30, x1 = size.width - pad - 30;
    final w = x1 - x0;
    var y = tableTop;
    if (tableTitle != null) {
      _text(canvas, tableTitle!, Offset(x1, y + 7),
          align: TextAlign.right, color: t.text, size: 9.5);
      y += 16;
    }
    final heads = tableHeadings.length == 3
        ? tableHeadings
        : const ['line', 'value', 'unit'];
    // One direction for the whole table: the headings sit exactly over the
    // columns they name, and in Arabic the name column is the right-hand one.
    final rtl = heads.any(_isArabic);
    final anchors = rtl
        ? [x1, x0 + w * 0.55, x0]
        : [x0, x0 + w * 0.55, x1];
    final aligns = rtl
        ? const [TextAlign.right, TextAlign.right, TextAlign.right]
        : const [TextAlign.left, TextAlign.left, TextAlign.left];
    for (var r = 0; r <= rows.length; r++) {
      final ry = y + r * rowH;
      final cells = r == 0 ? heads : rows[r - 1];
      for (var c = 0; c < cells.length && c < anchors.length; c++) {
        _text(
          canvas,
          cells[c],
          Offset(anchors[c], ry + rowH / 2),
          align: aligns[c],
          color: r == 0 ? t.muted : t.text,
          size: 8.5,
        );
      }
      canvas.drawLine(Offset(x0, ry + rowH), Offset(x1, ry + rowH), rule);
    }
  }

  @override
  bool shouldRepaint(covariant InfluenceSheetPainter old) =>
      old.set != set || old.model != model || old.t != t;
}
