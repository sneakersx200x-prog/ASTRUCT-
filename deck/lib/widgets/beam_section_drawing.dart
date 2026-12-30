// A beam section: concrete outline, stirrup, bars, and the dimensions on the
// drawing itself.
//
// Three things this drawing must not do. It must not print a scale that only
// holds on paper - a screen has no fixed size, so the scale is named as the
// report's, not the screen's. It must not leave the dimensions in a caption
// under the picture, where a reader has to carry them back up. And it must not
// draw the steel as dots: a bar has a diameter and a count, and both are written
// beside it the way a draftsman writes them.

import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../state/app_state.dart';
import '../theme/text.dart';
import '../theme/tokens.dart';
import '../painters/beam_section_painter.dart';

class BeamSectionDrawing extends StatelessWidget {
  const BeamSectionDrawing({
    super.key,
    required this.widthMm,
    required this.depthMm,
    required this.coverMm,
    required this.barDiaMm,
    required this.barCount,
    this.topBarCount = 2,
    this.topBarDiaMm,
    this.stirrupDiaMm = 8,
    this.stirrupLegs = 2,
    this.stirrupSpacingMm,
    this.maxHeightDp = 150,
    this.maxWidthDp = 250,
    this.sourceNote,
  });

  /// Where the numbers on the drawing came from. The card passes the sentence;
  /// a drawing that does not say who chose the section leaves the reader
  /// checking a number nobody chose.
  final String? sourceNote;

  final double widthMm;
  final double depthMm;
  final double coverMm;
  final double barDiaMm;
  final int barCount;
  final int topBarCount;

  /// The top bars' diameter, when it is not the bottom's. A beam is designed
  /// with one diameter a face, and a section that prints the bottom diameter
  /// beside the top count states steel that was never chosen.
  final double? topBarDiaMm;
  final double stirrupDiaMm;
  final int stirrupLegs;
  final double? stirrupSpacingMm;
  final double maxHeightDp;
  final double maxWidthDp;

  /// The scale the drawing is *drawn* at, printed as the report's scale. The
  /// screen scales the whole picture again to fit, so this number is true of the
  /// printed report and is labelled as such.
  int get scaleDenominator {
    for (final int d in <int>[1, 2, 5, 10, 20]) {
      if (depthMm / d <= maxHeightDp && widthMm / d <= maxWidthDp) return d;
    }
    return 20;
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final int d = scaleDenominator;
    // The drawing itself lives in `BeamSectionPainter`, the one the report
    // prints. This widget was a second copy of it - the same outline, the same
    // stirrup, the same bars, written twice - and two drawings of one beam
    // agree until the day one of them is fixed. What is left here is the
    // screen's paper: the labels, the face, and the size.
    return CustomPaint(
      size: Size(widthMm / d + 62, depthMm / d + 62),
      painter: BeamSectionPainter.screen(
        widthMm: widthMm,
        depthMm: depthMm,
        coverMm: coverMm,
        bottomBarMm: barDiaMm,
        bottomBars: barCount,
        topBarMm: topBarDiaMm ?? barDiaMm,
        topBars: topBarCount,
        stirrupDiaMm: stirrupDiaMm,
        stirrupLegs: stirrupLegs,
        scale: d.toDouble(),
        t: t,
        labelStyle: ts(context, size: 9),
        outline: t.muted,
        steel: t.blue,
        inkColor: t.text,
        faint: t.faint,
        bottomLabel: '$barCount Ø${_n(barDiaMm)} ${tr('bottom')}',
        topLabel: '$topBarCount Ø${_n(topBarDiaMm ?? barDiaMm)} ${tr('top')}',
        coverLabel: tr('cover'),
        sourceNote: sourceNote,
        stirrupLabel:
            'Ø${_n(stirrupDiaMm)} @ ${stirrupSpacingMm == null ? '—' : _n(stirrupSpacingMm!)} · $stirrupLegs ${tr('legs')}',
      ),
    );
  }
}

String _n(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v';

/// The line printed under the drawing: what it was drawn from, and the scale the
/// report prints it at.
/// The lines printed under the drawing: one property per line.
///
/// Seven properties on one line cannot be read on a phone, and mixing Arabic
/// words with Latin numbers on one line reorders them however the isolate is
/// placed. One line each solves both, so there is no separator to reorder.
List<String> beamSectionCaptionLines({
  required double widthMm,
  required double depthMm,
  required double coverMm,
  required double barDiaMm,
  required int barCount,
  required int topBarCount,
  required double stirrupDiaMm,
  required int stirrupLegs,
  double? stirrupSpacingMm,
  required int scaleDenominator,
}) {
  String iso(String s) => '\u2066$s\u2069';
  return <String>[
    iso('${_n(widthMm)} × ${_n(depthMm)} mm'),
    '${tr('cover')} ${iso(_n(coverMm))}',
    '${iso('$barCount Ø${_n(barDiaMm)}')} ${tr('bottom')}',
    if (topBarCount > 0) '${iso('$topBarCount Ø${_n(barDiaMm)}')} ${tr('top')}',
    '${iso('Ø${_n(stirrupDiaMm)}')} ${tr('legs')} ${iso('$stirrupLegs')}'
        '${stirrupSpacingMm == null ? '' : ' ${iso('@ ${_n(stirrupSpacingMm)}')}'}',
    '${tr('Scale in the report')} ${iso('1:$scaleDenominator')}',
  ];
}

/// The same lines as one string, for a caller that prints them in one widget.
String beamSectionCaption({
  required double widthMm,
  required double depthMm,
  required double coverMm,
  required double barDiaMm,
  required int barCount,
  required int topBarCount,
  required double stirrupDiaMm,
  required int stirrupLegs,
  double? stirrupSpacingMm,
  required int scaleDenominator,
}) =>
    beamSectionCaptionLines(
      widthMm: widthMm,
      depthMm: depthMm,
      coverMm: coverMm,
      barDiaMm: barDiaMm,
      barCount: barCount,
      topBarCount: topBarCount,
      stirrupDiaMm: stirrupDiaMm,
      stirrupLegs: stirrupLegs,
      stirrupSpacingMm: stirrupSpacingMm,
      scaleDenominator: scaleDenominator,
    ).join('\n');

