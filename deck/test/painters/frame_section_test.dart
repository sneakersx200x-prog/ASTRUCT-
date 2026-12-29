import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/frame/frame_envelope.dart';
import 'package:astruct/engine/design/frame/frame_solver.dart';
import 'package:astruct/painters/frame_section_painter.dart';
import 'package:astruct/theme/tokens.dart';

/// The frame's section drawing: built from the solver's own frame, painted, and
/// then read back as pixels - and its envelope read back as numbers.
///
/// The point of the drawing is that it shows the extremes over the cases, not
/// one case: the test solves a portal under two different loads and holds the
/// envelope against the two solutions, so a drawing that quietly shows only the
/// first case fails here.
void main() {
  /// A portal frame: two fixed feet, one beam, three metres high and four
  /// across. The beam carries 20 kN/m in one case; the second case adds a
  /// lateral 30 kN at the top left, which is what a wind case does.
  Frame portal({double lateralKN = 0}) => Frame(
    nodes: [
      FrameNode(x: 0, y: 0, fixX: true, fixY: true, fixR: true),
      FrameNode(x: 0, y: 3),
      FrameNode(x: 4, y: 3),
      FrameNode(x: 4, y: 0, fixX: true, fixY: true, fixR: true),
    ],
    members: [
      FrameMember(i: 0, j: 1, eModulusKNm2: 30e6, areaM2: 0.16, inertiaM4: 2.1e-3),
      FrameMember(
        i: 1,
        j: 2,
        eModulusKNm2: 30e6,
        areaM2: 0.24,
        inertiaM4: 7.2e-3,
        wKNm: 20,
      ),
      FrameMember(i: 2, j: 3, eModulusKNm2: 30e6, areaM2: 0.16, inertiaM4: 2.1e-3),
    ],
    loads: [FrameLoad(1, fx: lateralKN)],
  );

  final gravity = FrameCase('DL+LL', portal().solve());
  final wind = FrameCase('DL+LL+WL', portal(lateralKN: 30).solve());
  final envelope = envelopeOfFrame(portal(), [gravity, wind])!;

  Future<Uint8List> render(FrameSectionPainter p, {int w = 800, int h = 620}) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    p.paint(canvas, Size(w.toDouble(), h.toDouble()));
    final image = await recorder.endRecording().toImage(w, h);
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    return data!.buffer.asUint8List();
  }

  FrameSectionPainter painter({
    FrameEnvelope? env,
    int? selected,
  }) => FrameSectionPainter(
    t: AppTokens.light,
    frame: portal(),
    sections: const [(0.30, 0.30), (0.25, 0.60), (0.30, 0.30)],
    labelStyle: const TextStyle(fontSize: 9.5),
    envelope: env,
    slabThicknessM: 0.16,
    selectedMember: selected,
  );

  test('the envelope keeps both cases and names the one that governs', () {
    expect(envelope.caseCount, 2);
    expect(envelope.cases, ['DL+LL', 'DL+LL+WL']);
    // Every member has an entry, and every entry names a case it came from.
    expect(envelope.members.length, 3);
    for (final m in envelope.members) {
      expect(['DL+LL', 'DL+LL+WL'], contains(m.maxMCase));
      expect(['DL+LL', 'DL+LL+WL'], contains(m.minMCase));
      expect(['DL+LL', 'DL+LL+WL'], contains(m.maxVCase));
    }
    // The lateral case changes the columns: the moment envelope of a column is
    // wider over the two cases than over the gravity case alone, which is the
    // whole reason the drawing reads the envelope.
    final gravityOnly = envelopeOfFrame(portal(), [gravity])!;
    final col = envelope.of(0)!;
    final colGravity = gravityOnly.of(0)!;
    expect(
      (col.maxM - col.minM).abs(),
      greaterThanOrEqualTo((colGravity.maxM - colGravity.minM).abs()),
    );
    expect(envelope.governingCase, isNotEmpty);
  });

  test('the drawing carries the frame, its sections and its envelope', () async {
    final bytes = await render(painter(env: envelope));
    expect(bytes.length, 800 * 620 * 4);

    var inked = 0, accented = 0, minX = 800, maxX = 0, minY = 620, maxY = 0;
    for (var i = 0; i < bytes.length; i += 4) {
      final a = bytes[i + 3];
      if (a == 0) continue;
      final r = bytes[i], b = bytes[i + 2];
      final px = (i ~/ 4) % 800, py = (i ~/ 4) ~/ 800;
      inked++;
      // The envelope's numbers and the governing case are written in the
      // accent colour; the members and joints in the ink.
      if (b > r + 40 && b > 120) accented++;
      if (px < minX) minX = px;
      if (px > maxX) maxX = px;
      if (py < minY) minY = py;
      if (py > maxY) maxY = py;
    }
    expect(inked, greaterThan(4000), reason: 'the frame must be drawn');
    expect(accented, greaterThan(150),
        reason: 'the envelope numbers must be on the drawing: $accented');
    // It fills the frame: a frame drawn in one corner is a thumbnail.
    expect(maxX - minX, greaterThan(500));
    expect(maxY - minY, greaterThan(350));
  });

  test('a drawing without an envelope still draws the frame', () async {
    final bytes = await render(painter());
    expect(bytes.length, 800 * 620 * 4);
    var inked = 0;
    for (var i = 3; i < bytes.length; i += 4) {
      if (bytes[i] != 0) inked++;
    }
    expect(inked, greaterThan(4000));
  });

  test('the same frame paints the same picture twice', () async {
    expect(
      await render(painter(env: envelope)),
      equals(await render(painter(env: envelope))),
    );
  });

  test('selecting a member marks it', () async {
    final plain = await render(painter(env: envelope));
    final selected = await render(painter(env: envelope, selected: 1));
    expect(plain, isNot(equals(selected)));
  });

  // The report that opened this: at the right end of the beam "60.64" and
  // "-60.64" were printed on top of each other, and at the left the number was
  // cut by the edge of the drawing. A label placed by its own formula cannot
  // know what is already on the sheet, so each one landed where its formula
  // said and the two numbers shared a corner.
  test('no label sits on another, on a member, or off the canvas', () async {
    const List<Size> sheets = <Size>[
      Size(330, 300), // the drawing card on a 360-point-wide phone
      Size(380, 300), // and on a 411-point-wide one: 1080x2400 at 2.625
      Size(800, 620), // this test's own canvas
    ];
    for (final Size s in sheets) {
      final FrameSectionPainter p = painter(env: envelope);
      await render(p, w: s.width.toInt(), h: s.height.toInt());
      expect(p.labels.length, greaterThan(6),
          reason: 'the drawing prints its numbers at $s');
      for (final FrameLabelBox l in p.labels) {
        expect(
          l.placed.left >= 0 &&
              l.placed.top >= 0 &&
              l.placed.right <= s.width &&
              l.placed.bottom <= s.height,
          isTrue,
          reason: '"${l.text}" is cut by the edge of $s: ${l.placed}',
        );
        for (final Rect solid in p.solids) {
          expect(
            l.placed.overlaps(solid),
            isFalse,
            reason: '"${l.text}" is printed across the concrete at $s: '
                '${l.placed} over $solid',
          );
        }
      }
      for (int i = 0; i < p.labels.length; i++) {
        for (int j = i + 1; j < p.labels.length; j++) {
          expect(
            p.labels[i].placed.overlaps(p.labels[j].placed),
            isFalse,
            reason: '"${p.labels[i].text}" and "${p.labels[j].text}" '
                'sit on each other at $s: ${p.labels[i].placed} and '
                '${p.labels[j].placed}',
          );
        }
      }
    }
  });
}
