// The PDF is the preview: every prim the sheet draws leaves ink in the file.
//
// Acceptance test 9 of the user's list - "PDF matches the preview". The
// comparison is on the primitives, not on pictures: a picture differs by one
// pixel and says "different" without saying where, while a prim that wrote
// nothing is named by its place and its kind.
//
// The writer is asked one prim at a time through the same writers `write`
// uses, so a prim the exporter skips - a word with no text, a text with no
// height - is measured on the real writer rather than on a second one written
// for the test.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/plate_kernel/plate_kernel.dart';

void main() {
  const PdfWriter writer = PdfWriter();
  const Paper paper = Paper(size: PaperSize.a3);

  test('a drawing with ink in every prim reports nothing silent', () {
    final List<Prim> prims = <Prim>[
      Prim.line(
        layer: 'concrete',
        weightMm: LineWeight.w035,
        lineType: LineType.continuous,
        pts: const <Pt>[Pt(20, 20), Pt(120, 20)],
      ),
      Prim.text(
        layer: 'text',
        text: 'S-10',
        at: const Pt(20, 30),
        heightMm: 2.5,
      ),
      Prim.circle(
        layer: 'steel',
        weightMm: LineWeight.w025,
        center: const Pt(60, 60),
        radiusMm: 4,
      ),
    ];
    final List<int> silent = writer.silentPrims(prims, paper);
    expect(silent, isEmpty, reason: 'every prim was written');
    final Finding f = const SelfCheck().everyPrimInked(prims, silent);
    expect(f.pass, isTrue, reason: f.detail);
  });

  test('a word with no text is named by its place, not counted as written', () {
    final List<Prim> prims = <Prim>[
      Prim.text(
        layer: 'text',
        text: 'S-10',
        at: const Pt(20, 30),
        heightMm: 2.5,
      ),
      Prim.text(
        layer: 'text',
        text: '',
        at: const Pt(20, 40),
        heightMm: 2.5,
      ),
    ];
    final List<int> silent = writer.silentPrims(prims, paper);
    expect(silent, <int>[1], reason: 'the empty word is the second prim');
    final Finding f = const SelfCheck().everyPrimInked(prims, silent);
    expect(f.pass, isFalse);
    expect(f.detail, contains('#1 text on text'),
        reason: 'the finding names the place and the kind');
  });

  test('a text with no height writes nothing either', () {
    final List<Prim> prims = <Prim>[
      Prim.text(
        layer: 'text',
        text: 'S-10',
        at: const Pt(20, 30),
        heightMm: 0,
      ),
    ];
    final List<int> silent = writer.silentPrims(prims, paper);
    expect(silent, <int>[0]);
  });

  test('the finding passes when the writer reported nothing silent', () {
    final Finding f = const SelfCheck().everyPrimInked(const <Prim>[], const <int>[]);
    expect(f.pass, isTrue, reason: f.detail);
  });
}
