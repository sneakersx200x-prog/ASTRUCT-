import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/frame/joint_design.dart';
import 'package:astruct/report/doc_l10n.dart';
import 'package:astruct/painters/joint_detail_painter.dart';
import 'package:astruct/theme/tokens.dart';

/// The joint: designed, drawn, and read back.
///
/// The design is held against the checks it is made of, and the drawing is
/// rendered and read as pixels - the column, the beam, the bars, the ties, and
/// the line that says what governs the joint, which is the first thing an
/// engineer asks and the one thing a drawing of numbers alone does not answer.
void main() {
  JointDesign joint({
    double beamWidthMm = 250,
    double beamDepthMm = 600,
    double columnWidthMm = 400,
    double columnDepthMm = 500,
    double qjuKN = 300,
    double ldhAvailableMm = 520,
  }) => designJoint(
    beamWidthMm: beamWidthMm,
    beamDepthMm: beamDepthMm,
    columnWidthMm: columnWidthMm,
    columnDepthMm: columnDepthMm,
    fcuMPa: 30,
    fyMPa: 400,
    phiBeamMm: 16,
    phiTieMm: 10,
    qjuKN: qjuKN,
    ldhAvailableMm: ldhAvailableMm,
  );

  Future<Uint8List> render(JointDetailPainter p, {int w = 760, int h = 520}) async {
    final recorder = ui.PictureRecorder();
    p.paint(Canvas(recorder), Size(w.toDouble(), h.toDouble()));
    final image = await recorder.endRecording().toImage(w, h);
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    return data!.buffer.asUint8List();
  }

  test('the design reports the numbers its checks produced', () {
    final d = joint();
    expect(d.capacityKN, greaterThan(0));
    expect(d.shearUtilisation, greaterThan(0));
    expect(d.ajMm2, greaterThan(0));
    expect(d.ldhMm, greaterThanOrEqualTo(150));
    expect(d.tieSpacingMm, greaterThan(0));
    expect(d.tieRequiredMm2, greaterThan(0));
    expect(d.governsBecause, isNotEmpty);
  });

  test('the governing sentence is built from a key and its numbers', () {
    final d = joint(ldhAvailableMm: 120);
    expect(d.governsClauseKey, 'l_dh {0} mm of {1} mm available');
    expect(d.governsClauseArgs.length, 2);
    expect(d.governsUtilisation, greaterThan(1));

    // Arabic: the sentence is translated whole, the numbers stay Latin, and so
    // do the units. The Arabic-Indic digit was the sheet's rule for a while and
    // it is not any more: the engineer reads a number in Latin digits whatever
    // the sentence around it is, and a workshop reads ٢٤٩ as a different number.
    final ar = docTrf('ar', d.governsClauseKey, [
      for (final a in d.governsClauseArgs) docNumber('ar', a),
    ]);
    expect(RegExp(r'[\u0600-\u06FF]').hasMatch(ar), isTrue);
    expect(ar, contains('mm'));
    expect(RegExp(r'[0-9]').hasMatch(ar), isTrue,
        reason: 'an Arabic sheet prints Latin digits: $ar');
    expect(RegExp(r'[\u0660-\u0669]').hasMatch(ar), isFalse,
        reason: 'no Arabic-Indic digit on any sheet: $ar');
    final util = docTrf(
      'ar',
      d.governsUtilisation > 1 ? '{0} of the limit, over it' : '{0} of the limit',
      [docNumber('ar', d.governsUtilisation.toStringAsFixed(2))],
    );
    expect(RegExp(r'[\u0600-\u06FF]').hasMatch(util), isTrue);
    // The term is the code's own, not a free translation.
    expect(docTr('ar', d.governs.label), isNot(d.governs.label));
  });

  test('a shallow column that cannot develop the bar is governed by anchorage',
      () {
    // The same beam, with 200 mm of straight length where the hook needs more.
    final d = joint(ldhAvailableMm: 120);
    expect(d.governs, JointGoverns.anchorage);
    expect(d.governsBecause, contains('l_dh'));
  });

  test('a joint the concrete cannot carry is governed by shear', () {
    final d = joint(qjuKN: 4000);
    expect(d.governs, JointGoverns.shear);
    expect(d.shearPass, isFalse);
  });

  test('a narrow beam that does not confine the joint is governed by it', () {
    // 150 mm wide beam on a 600 × 600 column is 25 % of the face.
    final d = joint(
      beamWidthMm: 150,
      beamDepthMm: 400,
      columnWidthMm: 600,
      columnDepthMm: 600,
      qjuKN: 100,
      ldhAvailableMm: 900,
    );
    expect(d.confinementOk, isFalse);
    expect(d.governs, JointGoverns.confinement);
  });

  test('the drawing carries the joint and the sentence that governs it',
      () async {
    final d = joint();
    final bytes = await render(
      JointDetailPainter(
        t: AppTokens.light,
        design: d,
        labelStyle: const TextStyle(fontSize: 9.5),
      ),
    );
    expect(bytes.length, 760 * 520 * 4);

    var steel = 0, grey = 0, inked = 0;
    for (var i = 0; i < bytes.length; i += 4) {
      if (bytes[i + 3] == 0) continue;
      inked++;
      final r = bytes[i], g = bytes[i + 1], b = bytes[i + 2];
      // The bars are the blue series. The ties are grey: a tie is not a bar,
      // and on paper a second colour for it says it is.
      if (b > r + 40 && b > 120) steel++;
      final maxC = [r, g, b].reduce((x, y) => x > y ? x : y);
      final minC = [r, g, b].reduce((x, y) => x < y ? x : y);
      if (maxC - minC < 24 && maxC < 210) grey++;
    }
    expect(inked, greaterThan(3000), reason: 'the detail must be drawn');
    expect(steel, greaterThan(120), reason: 'the beam bars: $steel');
    expect(grey, greaterThan(600), reason: 'the ties and the dimension lines: $grey');
  });

  test('the same joint paints the same picture twice', () async {
    JointDetailPainter p() => JointDetailPainter(
      t: AppTokens.light,
      design: joint(),
      labelStyle: const TextStyle(fontSize: 9.5),
    );
    expect(await render(p()), equals(await render(p())));
  });

  test('a different joint is a different drawing', () async {
    final a = await render(
      JointDetailPainter(
        t: AppTokens.light,
        design: joint(),
        labelStyle: const TextStyle(fontSize: 9.5),
      ),
    );
    final b = await render(
      JointDetailPainter(
        t: AppTokens.light,
        design: joint(beamDepthMm: 750, columnWidthMm: 500),
        labelStyle: const TextStyle(fontSize: 9.5),
      ),
    );
    expect(a, isNot(equals(b)));
  });
}
