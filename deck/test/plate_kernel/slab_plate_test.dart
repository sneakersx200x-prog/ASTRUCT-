// The slab plate, tested on the drawing it produces.
//
// The numbers come from a slab panel handed over as a schedule row set, and
// every assertion measures the drawing: the bars that were drawn, the marks
// that name them, the cover in the section, and the sheet the kernel chose.
import 'package:astruct/plate_kernel/plate_kernel.dart';
import 'package:flutter_test/flutter_test.dart';

const slab = SlabPlateInput(
  mark: 'S1',
  shortSpanMm: 4000,
  longSpanMm: 6000,
  thicknessMm: 160,
  coverMm: 20,
  bars: <SlabBarLine>[
    SlabBarLine(
        mark: '1', diameterMm: 12, spacingMm: 150, direction: 'x', role: 'bottom main'),
    SlabBarLine(
        mark: '2', diameterMm: 12, spacingMm: 200, direction: 'y', role: 'bottom distribution'),
    SlabBarLine(
        mark: '3', diameterMm: 10, spacingMm: 200, direction: 'x', role: 'top over support'),
  ],
  openings: <SlabOpening>[SlabOpening(xMm: 3000, yMm: 4200, wMm: 600, hMm: 600)],
  fcu: 30,
  fy: 420,
);

void main() {
  const plate = SlabPlate(input: slab, scaleDenominator: 20);
  final views = plate.views();
  final result = const LayoutEngine().compose(
    views: views,
    paper: const Paper(size: PaperSize.a2),
    block: const TitleBlock(
      project: '',
      title: 'SLAB S1 - SHOP DRAWING',
      sheetNo: 'S-02',
      revision: 'A',
    ),
    notes: const <String>[
      'All dimensions in millimetres.',
      'Concrete 30 MPa, steel 420 MPa.',
    ],
  );
  final sheet = result.sheets.first;
  final tally = <String, int>{};
  final prims = const Emitter().sheet(sheet, tally: tally);

  group('the bars are the schedule\'s bars', () {
    test('a bar field draws one line per bar at its own spacing', () {
      final plan = views.firstWhere((v) => v.label.contains('PLAN'));
      final segs = plan.view.entities.whereType<Seg>().toList();
      // The x bars run along the long span at y = cover, cover + spacing, ...
      // A bar's spacing runs across its own direction: bars along the short
      // span are spaced over the long one, and the other way round.
      const from = 20.0;
      final longTo = 6000.0 - 20.0;
      final shortTo = 4000.0 - 20.0;
      for (final b in slab.bars) {
        final to = b.direction == 'x' ? longTo : shortTo;
        final count = ((to - from) / b.spacingMm).floor() + 1;
        final drawn = segs.where((s) {
          if (b.direction == 'x') {
            return (s.a.y - s.b.y).abs() < 0.01;
          }
          return (s.a.x - s.b.x).abs() < 0.01;
        }).length;
        expect(drawn, greaterThanOrEqualTo(count),
            reason: 'mark ${b.mark} at ${b.spacingMm} mm');
      }
    });

    test('every bar field carries a mark, and the mark is that bar', () {
      final plan = views.firstWhere((v) => v.label.contains('PLAN'));
      final marks = plan.view.entities.whereType<BarMarkE>().toList();
      for (final b in slab.bars) {
        final hit = marks.where((m) => m.barTag == b.mark);
        expect(hit.length, 1, reason: 'mark ${b.mark} appears ${hit.length} times');
        expect(hit.first.diameterMm, b.diameterMm);
        expect(hit.first.number, int.parse(b.mark));
      }
      // The mark's circle has to hold its own text, or the text leaves it.
      for (final m in marks) {
        final call = '${m.number}Ø${m.diameterMm.toStringAsFixed(0)}';
        expect(m.radiusMm * 2,
            greaterThanOrEqualTo(TextMetrics.widthMm(call, 2.5) - 0.01),
            reason: call);
      }
    });
  });

  group('the openings', () {
    test('no bar is drawn across an opening', () {
      final plan = views.firstWhere((v) => v.label.contains('PLAN'));
      const o = (3000.0, 4200.0, 600.0, 600.0);
      for (final seg in plan.view.entities.whereType<Seg>()) {
        final horizontal = (seg.a.y - seg.b.y).abs() < 0.01;
        if (horizontal) {
          if (seg.a.y <= o.$2 || seg.a.y >= o.$2 + o.$4) continue;
          final lo = seg.a.x < seg.b.x ? seg.a.x : seg.b.x;
          final hi = seg.a.x < seg.b.x ? seg.b.x : seg.a.x;
          expect(hi <= o.$1 + 0.01 || lo >= o.$1 + o.$3 - 0.01, isTrue,
              reason: 'bar at y=${seg.a.y} runs $lo..$hi through the opening');
        } else {
          if (seg.a.x <= o.$1 || seg.a.x >= o.$1 + o.$3) continue;
          final lo = seg.a.y < seg.b.y ? seg.a.y : seg.b.y;
          final hi = seg.a.y < seg.b.y ? seg.b.y : seg.a.y;
          expect(hi <= o.$2 + 0.01 || lo >= o.$2 + o.$4 - 0.01, isTrue,
              reason: 'bar at x=${seg.a.x} runs $lo..$hi through the opening');
        }
      }
    });
  });

  group('the section is the panel it is cut from', () {
    test('the band is the slab thickness, and the bars sit one cover in', () {
      final sec = views.firstWhere((v) => v.label.contains('SECTION'));
      final band = sec.view.entities.whereType<Poly>().first;
      final ys = band.points.map((p) => p.y).toList();
      expect(ys.reduce((a, b) => a > b ? a : b) - ys.reduce((a, b) => a < b ? a : b),
          closeTo(slab.thicknessMm, 0.01));
      final dots = sec.view.entities.whereType<CircleE>().toList();
      expect(dots, isNotEmpty);
      // The dot is a symbol, not the bar to scale: its centre is where the
      // bar is, one cover plus a radius in from the face.
      final bottom = dots.where((c) => c.center.y < slab.thicknessMm / 2);
      for (final d in bottom) {
        expect(d.center.y - slab.bars.first.diameterMm / 2,
            closeTo(slab.coverMm, 0.01));
      }
    });

    test('the section carries the span it was cut across, not the long one', () {
      final sec = views.firstWhere((v) => v.label.contains('SECTION'));
      final dims = sec.view.entities.whereType<DimE>().toList();
      expect(dims, isNotEmpty);
      expect(dims.any((d) => (d.measuredMm - slab.shortSpanMm).abs() < 0.01),
          isTrue);
      expect(dims.any((d) => (d.measuredMm - slab.thicknessMm).abs() < 0.01),
          isTrue);
    });
  });

  group('the sheet it chose', () {
    test('the plate passes its own self-check', () {
      final findings = const SelfCheck().run(sheet, prims, tally: tally);
      for (final f in findings) {
        expect(f.pass, isTrue, reason: f.toString());
      }
      expect(findings.length, greaterThanOrEqualTo(6));
    });

    test('no printed word is under 2.5 mm', () {
      expect(sheet.smallestPrintedTextMm, greaterThanOrEqualTo(2.5 - 1e-9));
    });

    test('the sheet is a standard size at a standard scale', () {
      expect(PaperSize.values, contains(sheet.paper.size));
      expect(SheetScale.isStandard(views.first.view.scaleDenominator), isTrue);
    });

    test('the empty title-block fields are ruled, not named', () {
      final texts = prims
          .where((p) => p.kind == PrimKind.text)
          .map((p) => p.text ?? '');
      expect(texts.any((t) => t.contains('PROJECT')), isTrue);
      expect(texts.any((t) => t.contains('ST1')), isFalse);
    });
  });

  group('the checks catch a bad plate', () {
    test('a word set on a line is reported, so the check is not vacuous', () {
      // The same sheet with one extra word laid across the plan's left edge.
      final bad = <Prim>[
        ...prims,
        Prim.text(
          layer: LayerCatalog.text,
          text: 'XXXX',
          at: const Pt(60, 300),
          heightMm: 2.5,
        ),
        Prim.line(
          layer: LayerCatalog.outline,
          weightMm: 0.35,
          lineType: LineType.continuous,
          pts: const <Pt>[Pt(30, 300), Pt(120, 300)],
        ),
      ];
      final findings = const SelfCheck().run(sheet, bad);
      final onLine = findings.firstWhere((f) => f.check.contains('on a line'));
      expect(onLine.pass, isFalse);
    });
  });
}
