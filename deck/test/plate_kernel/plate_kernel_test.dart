// The plate kernel, tested on the drawing that comes out of it.
//
// Every test here builds the ST1 stair plate from the engine's own numbers and
// then measures the result: the geometry the exporters receive, the file the
// DXF writer produced, the PDF's own page. None of them reads the kernel's
// source to decide whether it is right.
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:astruct/engine/design/stair/stair_detailing.dart';
import 'package:astruct/engine/design/stair/stair_engine.dart';
import 'package:astruct/engine/design/stair/stair_space.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/plate_kernel/plate_kernel.dart';
import 'package:flutter_test/flutter_test.dart';

/// The stair the plate is drawn from: 19 risers over two flights, a 1100 mm
/// flight, a 100 mm waist, on a 3.2 m storey.
({StairInput input, StairDetail detail, StairSpaceResult space}) stairFixture() {
  final project = Project(name: 'ST1', modules: {
    'model': {'storeyHeightM': 3.2},
  });
  const spaceInput = StairSpaceInput(
    openingLengthMm: 3900,
    openingWidthMm: 2400,
    unitsPerFloor: 2,
    stairWidthMm: 1100,
    waistMm: 100,
    finishesMm: 30,
    landingThicknessMm: 100,
  );
  final space = StairSpaceSolver.solve(spaceInput, project: project);
  final input = StairInput(
    goingMm: space.treadMm,
    riserMm: space.riserMm,
    goingsPerFlight: space.risersPerFlight.first - 1,
    flightWidthM: space.widthMm / 1000,
    centrelineMm: space.flightRunMm,
    thicknessMm: 100,
    fcu: 30,
    fy: 420,
    coverMm: 25,
    barMm: 12,
    bearingMm: 200,
    // The landing's support: without it the detailer refuses the stair - a
    // stair that stands on nothing is not detailed on a number the app picked -
    // and the plate draws NOT DRAWN instead of a flight. The support is the
    // project's to state, so the fixture states it.
    supportWidthMm: 350,
    landingBeam: true,
    restraint: StairRestraint.simplySupported,
    loading: StairLoading.static,
    finishesKnm2: 1.5,
    liveKnm2: 3.0,
    // The stair is held at the landing, and a stair that does not say how is
    // refused by the engine: without this the fixture is a refused stair and
    // every test below measures an empty plate instead of a drawing.
    landingSupport: LandingSupport.beam,
  );
  final detail =
      StairDetailer.detail(spaceInput: spaceInput, base: input, space: space);
  return (input: input, detail: detail, space: space);
}

const Paper a1 = Paper(size: PaperSize.a1);
const TitleBlock block = TitleBlock(
  project: 'ST1 - RESIDENTIAL BUILDING, CAIRO',
  title: 'STAIR ST1 - SHOP DRAWING',
  sheetNo: 'S-05',
);

void main() {
  final f = stairFixture();
  final plate = StairPlate(
    mark: 'ST1',
    input: f.input,
    detail: f.detail,
    space: f.space,
    projectName: 'ST1',
  );
  final views = plate.views();
  final layout =
      const LayoutEngine().compose(views: views, paper: a1, block: block);
  final sheet = layout.sheets.first;
  final tally = <String, int>{};
  final prims = const Emitter().sheet(sheet, tally: tally);

  group('the numbers come from the model', () {
    test('the flight is the engine\'s flight, not a number in the drawing', () {
      final flight = plate.flights.first;
      expect(flight.goingMm, f.input.goingMm);
      expect(flight.riserMm, f.input.riserMm);
      expect(flight.risers, 10);
      expect(flight.goings, 9);
      expect(flight.runMm, closeTo(2638.42, 0.01));
      expect(flight.riseMm, closeTo(1684.21, 0.01));
      expect(flight.slopeDeg, closeTo(29.88, 0.01));
    });

    test('each section is built from its own flight', () {
      final sections = views.where((v) => v.detailOf != null).toList();
      expect(sections.length, 3, reason: 'A-A, B-B along the flights, C-C across');
      // In words: "10R / 9G" reads as "10R / 90" at 2.5 mm, and a title that
      // prints a number the drawing does not have is worse than a long one.
      expect(sections[0].label, contains('10 RISERS / 9 GOINGS'));
      expect(sections[1].label, contains('9 RISERS / 8 GOINGS'));
      // A cross section cannot show risers, so it carries no flight counts.
      expect(sections[2].label, contains('(CROSS)'));
      expect(sections[2].label, isNot(contains('RISERS')));
      // The two flights are different elements with different counts, and the
      // plate says which is which instead of drawing one and labelling the other.
      expect(plate.flights[0].risers, isNot(plate.flights[1].risers));
    });
  });

  group('the geometry that came out', () {
    test('the waist is the same thickness normal to the slope at both ends '
        'and in the middle', () {
      final flight = plate.flights.first;
      final u = flight.start.unitTo(flight.end);
      final n = u.perpCcw;
      final measured = PerpendicularThickness.at(
        flight.start,
        flight.end,
        flight.start - n * flight.thicknessMm,
        flight.end - n * flight.thicknessMm,
      );
      expect(measured.length, 3);
      for (final m in measured) {
        expect(m, closeTo(flight.thicknessMm, 0.01));
      }
      expect(PerpendicularThickness.spread(measured), lessThan(0.01));
    });

    test('a band drawn corner to corner is caught', () {
      // The rejected plate drew the soffit from one corner of the flight to the
      // other, so the band closed to nothing at the ends. A soffit that runs to
      // the far edge of the landing instead is that same mistake, and the
      // measurement must read it as a varying thickness rather than a waist.
      final flight = plate.flights.first;
      final measured = PerpendicularThickness.at(
        flight.start,
        flight.end,
        flight.start,
        Pt(flight.end.x + 1200, flight.end.y),
      );
      expect(PerpendicularThickness.spread(measured), greaterThan(50));
    });

    test('every printed dimension is the distance it was drawn from', () {
      var checked = 0;
      for (final v in sheet.views) {
        for (final e in v.view.view.entities) {
          if (e is! DimE) continue;
          checked++;
          final printed = double.parse(
            e.label.replaceAll(RegExp(r'[^0-9.]'), ''),
          );
          // A number printed to whole millimetres carries its own rounding.
          final allowed = 0.05 + 0.5 * math.pow(10, -e.decimals);
          expect(printed, closeTo(e.measuredMm, allowed),
              reason: '${e.label} at ${e.p1} to ${e.p2}');
        }
      }
      expect(checked, greaterThan(5));
    });

    test('the plate passes its own self-check', () {
      final findings = const SelfCheck().run(sheet, prims, tally: tally);
      for (final finding in findings) {
        expect(finding.pass, isTrue, reason: finding.toString());
      }
      expect(findings.length, greaterThanOrEqualTo(5));
    });
  });

  group('the paper', () {
    test('no printed word is under two millimetres', () {
      final smallest = sheet.smallestPrintedTextMm;
      expect(smallest, greaterThanOrEqualTo(2.0));
      for (final p in prims.where((p) => p.kind == PrimKind.text)) {
        expect(p.heightMm, greaterThanOrEqualTo(2.0 - 1e-9));
      }
    });

    test('the sheet is drawn at a standard scale', () {
      for (final v in sheet.views) {
        expect(SheetScale.isStandard(v.scaleDenominator), isTrue);
      }
    });

    test('a refused stair prints the reason, and does not throw', () {
      // The engine refuses a stair that does not say how it is held at the
      // landing, and a refused stair has no flights: the generator used to call
      // `flights.first` on an empty list and take the whole plate set down with
      // `Bad state: No element`. A refused member prints a sheet that says why.
      final refusedInput = StairInput(
        goingMm: f.input.goingMm,
        riserMm: f.input.riserMm,
        goingsPerFlight: f.input.goingsPerFlight,
        flightWidthM: f.input.flightWidthM,
        centrelineMm: f.input.centrelineMm,
        thicknessMm: f.input.thicknessMm,
        fcu: 30,
        fy: 420,
        coverMm: 25,
        barMm: 12,
        bearingMm: 200,
        restraint: StairRestraint.simplySupported,
        loading: StairLoading.static,
        finishesKnm2: 1.5,
        liveKnm2: 3.0,
      );
      final refused = StairDetailer.detail(
        spaceInput: const StairSpaceInput(
          openingLengthMm: 3900,
          openingWidthMm: 2400,
          unitsPerFloor: 2,
          stairWidthMm: 1100,
          waistMm: 100,
          finishesMm: 30,
          landingThicknessMm: 100,
        ),
        base: refusedInput,
        space: f.space,
      );
      expect(refused.refused, isTrue);
      final refusedViews = StairPlate(
        mark: 'ST1',
        input: refusedInput,
        detail: refused,
        space: f.space,
        projectName: 'ST1',
      ).views();
      expect(refusedViews.length, 1);
      expect(refusedViews.first.label, contains('NOT DRAWN'));
      final words = refusedViews.first.view.entities
          .whereType<Txt>()
          .map((e) => e.text)
          .join(' ');
      expect(words, isNotEmpty);
      expect(words.toLowerCase(), contains('not detailed'));
    });

    test('a drawing too big for the paper is refused, not shrunk', () {
      final strict = const LayoutEngine(allowSplit: false)
          .compose(views: views, paper: const Paper(size: PaperSize.a4), block: block);
      expect(strict.ok, isFalse);
      expect(strict.refusals.first, contains('does not fit'));
      expect(strict.sheets, isEmpty);
    });

    test('a sheet too small for the plate is refused, not split below the '
        'floor', () {
      // The readability floor is the same for a split sheet as for a whole one.
      // It was not: A3 came back as two sheets whose smallest word printed at
      // 2.0 mm while the composer claimed 2.5, because the split path never
      // read the rule.
      final tooSmall = const LayoutEngine()
          .compose(views: views, paper: const Paper(size: PaperSize.a4), block: block);
      expect(tooSmall.ok, isFalse);
      expect(tooSmall.sheets, isEmpty);
      expect(tooSmall.refusals.first, contains('2.5 mm'),
          reason: 'the refusal names the floor it could not hold');

      // And the plate does fit, whole, on the sheet that holds it at that
      // floor: A2 at 1:20, every word at 2.5 mm, nothing split.
      final fits = const LayoutEngine()
          .compose(views: views, paper: const Paper(size: PaperSize.a2), block: block);
      expect(fits.ok, isTrue);
      expect(fits.sheets.length, 1);
      expect(fits.sheets.first.smallestPrintedTextMm,
          greaterThanOrEqualTo(2.5));
      final placed = <String>[
        for (final s in fits.sheets)
          for (final v in s.views) v.view.name,
      ];
      expect(placed.toSet().length, views.length);
    });
  });

  group('the files', () {
    test('the DXF is R2000, on layers, with the pen weights written', () {
      final dxf = const DxfWriter().write(prims);
      expect(dxf, contains('AC1015'));
      expect(dxf, contains(r'$LWDISPLAY'));
      expect(dxf, contains('370\n35'), reason: '0.35 mm pen on a layer');
      expect(dxf, contains('370\n13'), reason: '0.13 mm pen on a layer');
      expect(dxf, contains('CENTER'));
      expect(dxf, contains('outline'));
      expect(dxf, contains('mainSteel'));
      // Every entity names its layer, and the count is the drawing's own.
      final lines = dxf.split('\n');
      var lineEntities = 0;
      var textEntities = 0;
      for (var i = 0; i < lines.length - 1; i++) {
        if (lines[i].trim() == '0' && lines[i + 1].trim() == 'LINE') {
          lineEntities++;
        }
        if (lines[i].trim() == '0' && lines[i + 1].trim() == 'TEXT') {
          textEntities++;
        }
      }
      // A polyline is one primitive and one LINE per segment in the file.
      final segments = prims
          .where((p) => p.kind == PrimKind.line)
          .fold<int>(0, (a, p) => a + (p.pts.length - 1));
      expect(lineEntities, segments);
      expect(textEntities, prims.where((p) => p.kind == PrimKind.text).length);
    });

    test('the PDF is the paper, with no picture in it and real text', () {
      final bytes = const PdfWriter().write(prims, sheet.paper);
      final text = latin1.decode(bytes);
      final w = (sheet.paper.widthMm * 72 / 25.4).toStringAsFixed(3);
      final h = (sheet.paper.heightMm * 72 / 25.4).toStringAsFixed(3);
      expect(text, contains('/MediaBox [0 0 $w $h]'));
      expect(text, isNot(contains('/Subtype /Image')));
      expect(text, contains('BT'));
      expect(text, contains('/BaseFont /Helvetica'));
      expect(Uint8List.fromList(bytes.sublist(0, 5)).toString(), contains('80'));
    });
  });

  test('the levels on the section are added up from the risers', () {
    // Flight 1 stands on the floor and ends at its own risers; flight 2 starts
    // there. Neither number is typed: both are the flight record's.
    final FlightGeometry f1 = plate.flights.first;
    final FlightGeometry f2 = plate.flights.last;
    expect(f1.baseLevelMm, 0);
    expect(f1.headLevelMm, closeTo(f1.risers * f1.riserMm, 1e-9));
    expect(f2.baseLevelMm, closeTo(f1.headLevelMm, 1e-9),
        reason: 'the second flight starts where the first one ends');
    expect(f2.headLevelMm,
        closeTo(f1.headLevelMm + f2.risers * f2.riserMm, 1e-9));

    // And the numbers are on the paper, in metres to three places.
    List<String> wordsOf(PlateView v) => <String>[
          for (final Ent e in v.view.entities)
            if (e is Txt) e.text,
        ];
    final List<String> sectionA = wordsOf(
      plate.views().firstWhere((v) => v.label.contains('A-A')),
    );
    expect(sectionA, contains('+0.000'),
        reason: 'the foot of the first flight is the floor');
    expect(sectionA, contains('+${(f1.headLevelMm / 1000).toStringAsFixed(3)}'),
        reason: 'the head of the first flight is its own rise');
    // The head of the first flight is the foot of the second: one level, two
    // sections, and they agree because both are added up from the same risers.
    final List<String> sectionB = wordsOf(
      plate.views().firstWhere((v) => v.label.contains('B-B')),
    );
    expect(sectionB,
        contains('+${(f2.baseLevelMm / 1000).toStringAsFixed(3)}'));
  });

  group('the paper', () {
    test('the same content gives the same paper every time', () {
      // A paper that changes between two renders is worse than a wrong one:
      // it makes every comparison between two sheets meaningless.
      const TitleBlock b = TitleBlock(project: 'P', title: 'STAIR', sheetNo: 'S-10');
      final picks = <String>{};
      for (var i = 0; i < 3; i++) {
        final r = const LayoutEngine().compose(
          views: plate.views(),
          paper: const Paper(size: PaperSize.a2),
          block: b,
        );
        picks.add('${r.sheets.first.paper.size.code} ${r.sheets.first.scaleLabel}');
      }
      expect(picks.length, 1, reason: 'the composer changed its mind: $picks');
    });

    test('the title block prints the scale that was drawn, not the one it was '
        'given', () {
      // A block that says 1:500 over a drawing at 1:20 is worse than a block
      // with no scale on it: the reader trusts it and measures off it.
      const TitleBlock wrong = TitleBlock(
        project: 'P',
        title: 'STAIR',
        sheetNo: 'S-10',
      );
      final r = const LayoutEngine().compose(
        views: plate.views(),
        paper: const Paper(size: PaperSize.a2),
        block: wrong,
      );
      final sheet = r.sheets.first;
      expect(sheet.block.fields['SCALE'], sheet.scaleLabel);
      // And there is no way to pass one: TitleBlock has no scale parameter to
      // give it, so the second source is gone rather than corrected.
    });
  });
}
