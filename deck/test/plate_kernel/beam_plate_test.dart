// The beam plate, tested on the drawing it produces.
import 'package:astruct/plate_kernel/plate_kernel.dart';
import 'package:flutter_test/flutter_test.dart';

const beam = BeamPlateInput(
  mark: 'B1',
  spanMm: 6000,
  widthMm: 300,
  depthMm: 600,
  coverMm: 40,
  stirrupDiameterMm: 8,
  stirrupSpacingMm: 150,
  stirrupLegs: 2,
  bottomBars: <BeamBarSet>[
    BeamBarSet(mark: '1', diameterMm: 16, count: 4, role: 'bottom'),
  ],
  topBarsSupport: <BeamBarSet>[
    BeamBarSet(mark: '2', diameterMm: 16, count: 3, role: 'top'),
  ],
  topBarsMidspan: <BeamBarSet>[
    BeamBarSet(mark: '3', diameterMm: 12, count: 2, role: 'top'),
  ],
);

void main() {
  const plate = BeamPlate(input: beam, scaleDenominator: 20);
  final views = plate.views();
  final result = const LayoutEngine().compose(
    views: views,
    paper: const Paper(size: PaperSize.a2),
    block: const TitleBlock(
      project: '',
      title: 'BEAM B1 - SHOP DRAWING',
      sheetNo: 'S-03a',
      revision: 'A',
    ),
    notes: const <String>['All dimensions in millimetres.'],
  );
  final sheet = result.sheets.first;
  final tally = <String, int>{};
  final prims = const Emitter().sheet(sheet, tally: tally);

  group('the elevation', () {
    test('one stirrup line per stirrup at the schedule spacing', () {
      final elev = views.firstWhere((v) => v.label.contains('ELEVATION'));
      final segs = elev.view.entities.whereType<Seg>().toList();
      final vertical = segs.where((s) => (s.a.x - s.b.x).abs() < 0.01).toList();
      final expected =
          ((beam.spanMm - 2 * (beam.coverMm + beam.stirrupDiameterMm / 2)) /
                  beam.stirrupSpacingMm)
              .floor() +
          1;
      expect(vertical.length, greaterThanOrEqualTo(expected));
      // No gap is wider than the spacing, and the beam ends carry a stirrup
      // even when the spacing does not divide the span.
      final xs = vertical.map((s) => s.a.x).toList()..sort();
      for (var i = 1; i < xs.length; i++) {
        expect(xs[i] - xs[i - 1],
            lessThanOrEqualTo(beam.stirrupSpacingMm + 0.51));
        expect(xs[i] - xs[i - 1], greaterThan(1));
      }
      expect(xs.last,
          closeTo(beam.spanMm - beam.coverMm - beam.stirrupDiameterMm / 2, 0.51));
    });

    test('the span and the depth are the beam\'s own numbers', () {
      final elev = views.firstWhere((v) => v.label.contains('ELEVATION'));
      final dims = elev.view.entities.whereType<DimE>().toList();
      expect(dims.any((d) => (d.measuredMm - beam.spanMm).abs() < 0.01), isTrue);
      expect(dims.any((d) => (d.measuredMm - beam.depthMm).abs() < 0.01), isTrue);
    });

    test('the elevation says the support is not in the model', () {
      final elev = views.firstWhere((v) => v.label.contains('ELEVATION'));
      expect(elev.notes.any((n) => n.toLowerCase().contains('not in the model')),
          isTrue);
    });
  });

  group('the sections', () {
    test('each section draws one dot per bar of its own field', () {
      for (final entry in <(String, List<BeamBarSet>)>[
        ('SECTION A-A', beam.topBarsSupport),
        ('SECTION B-B', beam.topBarsMidspan),
      ]) {
        final sec = views.firstWhere((v) => v.label.contains(entry.$1));
        final dots = sec.view.entities.whereType<CircleE>().toList();
        final wanted = entry.$2.fold<int>(0, (a, b) => a + b.count) +
            beam.bottomBars.fold<int>(0, (a, b) => a + b.count);
        expect(dots.length, wanted, reason: entry.$1);
      }
    });

    test('a section names its steel in words above it, not in a mixed call',
        () {
      for (final name in <String>['SECTION A-A', 'SECTION B-B']) {
        final sec = views.firstWhere((v) => v.label.contains(name));
        final words = sec.view.entities.whereType<Txt>().map((t) => t.text);
        expect(words.any((w) => w.startsWith('BOT ')), isTrue);
        for (final w in words) {
          final hasCount = RegExp(r'\d+\u00D8').hasMatch(w);
          final hasSpacing = w.contains('@');
          expect(hasCount && hasSpacing, isFalse, reason: w);
        }
      }
    });
  });

  group('the sheet', () {
    test('the plate passes its own self-check', () {
      final findings = const SelfCheck().run(sheet, prims, tally: tally);
      for (final f in findings) {
        expect(f.pass, isTrue, reason: f.toString());
      }
    });

    test('no printed word is under 2.5 mm', () {
      expect(sheet.smallestPrintedTextMm, greaterThanOrEqualTo(2.5 - 1e-9));
    });
  });
}
