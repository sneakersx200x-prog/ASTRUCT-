// The plate, tested where a sheet can go wrong without anyone seeing it.
//
// Three failures this file is built to catch: a title block that prints blank,
// a sheet that is mostly white paper, and a dimension whose line does not
// measure the number printed on it. The last one is the one that gets a
// drawing built wrong: a label is read and believed, and the line under it is
// what a man measures.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/dxf/dxf_document.dart';
import 'package:astruct/report/shop_sheet.dart';

ShopTitleBlock block({String project = 'VIRTUAL PROJECT'}) => ShopTitleBlock(
  project: project,
  client: 'TRAINING SET',
  consultant: 'STRUCTURAL',
  title: 'GENERAL STAIR ARRANGEMENT',
  subtitle: 'PLAN AND SECTIONS',
  scale: '1:25',
  sheetNo: 'S-01',
  revision: '0',
  date: '28-12-2026',
);

void main() {
  group('the title block', () {
    test('refuses to print blank', () {
      expect(
        () => ShopSheet(paper: ShopPaper.a3, block: block(project: '')),
        throwsA(isA<AssertionError>()),
      );
    });

    test('names every field it is missing', () {
      final b = ShopTitleBlock(
        project: '',
        client: '',
        consultant: '',
        title: '',
        subtitle: '',
        scale: '',
        sheetNo: '',
        revision: '',
        date: '',
      );
      // The names are the model's field names, not display words: a sentence
      // in a list of what is missing is a sentence nobody translates.
      expect(b.missing, containsAll(['project', 'title', 'sheetNo']));
    });
  });

  group('the paper', () {
    test('is a property, and A3 is 420 x 297', () {
      expect(ShopPaper.a3.widthMm, 420);
      expect(ShopPaper.a3.heightMm, 297);
      expect(ShopPaper.a1.widthMm, 841);
      final s = ShopSheet(paper: ShopPaper.a3, block: block());
      expect(s.field.width, greaterThan(300));
      expect(s.field.height, greaterThan(200));
    });

    test('the field stops at the notes column', () {
      final withNotes = ShopSheet(
        paper: ShopPaper.a3,
        block: block(),
        notesWidthMm: 65,
      );
      final without = ShopSheet(paper: ShopPaper.a3, block: block());
      expect(withNotes.field.width, lessThan(without.field.width));
      expect(withNotes.field.width + 65, closeTo(without.field.width, 8));
    });
  });

  group('the ink on the sheet', () {
    test('an S-01 at 1:25 covers most of the field, not a corner of it', () {
      final s = ShopSheet(paper: ShopPaper.a3, block: block());
      s.views.addAll([
        const ShopView(
          name: 'plan',
          x: 20,
          y: 170,
          widthMm: 189,
          heightMm: 102,
          scaleDenominator: 25,
        ),
        const ShopView(
          name: 'section AA',
          x: 20,
          y: 30,
          widthMm: 189,
          heightMm: 130,
          scaleDenominator: 25,
        ),
        const ShopView(
          name: 'section BB',
          x: 230,
          y: 30,
          widthMm: 102,
          heightMm: 120,
          scaleDenominator: 25,
        ),
        const ShopView(
          name: 'stair data',
          x: 230,
          y: 200,
          widthMm: 150,
          heightMm: 90,
          scaleDenominator: 1,
        ),
      ]);
      expect(s.inkFraction, greaterThan(0.6),
          reason: 'a sheet at a quarter ink reads as work not done');
      expect(s.inkFraction, lessThanOrEqualTo(1.0));
    });

    test('two views on the same sheet do not overlap', () {
      const a = ShopView(
        name: 'plan',
        x: 20,
        y: 170,
        widthMm: 189,
        heightMm: 102,
        scaleDenominator: 25,
      );
      const b = ShopView(
        name: 'section',
        x: 20,
        y: 30,
        widthMm: 189,
        heightMm: 130,
        scaleDenominator: 25,
      );
      expect(a.overlaps(b), isFalse);
      const c = ShopView(
        name: 'clash',
        x: 100,
        y: 200,
        widthMm: 50,
        heightMm: 50,
        scaleDenominator: 25,
      );
      expect(a.overlaps(c), isTrue);
    });
  });

  group('a dimension is a line that reads its number', () {
    test('a 1:25 dimension of 2320 is drawn at 92.8 and agrees', () {
      final s = ShopSheet(paper: ShopPaper.a3, block: block());
      s.dimH(10, 10 + 2320 / 25, 100, scaleDenominator: 25);
      expect(s.dims, hasLength(1));
      expect(s.dims.single.printedMm, closeTo(2320, 0.5));
      expect(s.dims.single.drawnMm, closeTo(92.8, 0.01));
      expect(s.dims.single.agrees, isTrue);
    });

    test('a label that does not match its line is caught', () {
      final s = ShopSheet(paper: ShopPaper.a3, block: block());
      // The line is 47.6 mm: at 1:25 it measures 1190, and the label says 5930.
      s.dimH(10, 57.6, 100, label: '5930', scaleDenominator: 25);
      expect(s.dims.single.agrees, isFalse,
          reason: 'this is the 5.93 m label over a 1.19 m line');
    });

    test('a vertical dimension is read the same way', () {
      final s = ShopSheet(paper: ShopPaper.a3, block: block());
      s.dimV(10, 10 + 3060 / 25, 200, scaleDenominator: 25);
      expect(s.dims.single.printedMm, closeTo(3060, 0.5));
      expect(s.dims.single.agrees, isTrue);
    });
  });

  group('a sheet can hold two scales', () {
    test('the same 1200 drawn at 1:10 and at 1:5 prints 1200 both times', () {
      final s = ShopSheet(paper: ShopPaper.a3, block: block());
      // 1:10: 120 mm of paper.
      s.beginView(10);
      s.dimH(20, 20 + 1200 / 10, 200);
      // 1:5: 240 mm of paper.
      s.beginView(5);
      s.dimH(20, 20 + 1200 / 5, 100);
      s.endView();
      expect(s.dims, hasLength(2));
      expect(s.dims[0].printedMm, closeTo(1200, 0.5));
      expect(s.dims[1].printedMm, closeTo(1200, 0.5));
      expect(s.dims[0].drawnMm, closeTo(120, 0.01));
      expect(s.dims[1].drawnMm, closeTo(240, 0.01));
      expect(s.dims.every((d) => d.agrees), isTrue);
    });

    test('the file measures 1200 in both views, at their own scales', () {
      final s = ShopSheet(paper: ShopPaper.a3, block: block());
      s.beginView(10);
      s.line(20, 200, 20 + 1200 / 10, 200);
      s.beginView(5);
      s.line(20, 100, 20 + 1200 / 5, 100);
      s.endView();
      final doc = s.toDxf();
      final lines = doc.entities.whereType<DxfLine>().toList();
      expect(lines, hasLength(2));
      for (final l in lines) {
        expect(l.b.x - l.a.x, closeTo(1200, 0.5));
      }
    });

    test('a dimension drawn at the wrong scale stops the file', () {
      final s = ShopSheet(paper: ShopPaper.a3, block: block());
      s.beginView(10);
      // 120 mm of paper inside a 1:10 view is 1200; the label says 2400.
      s.dimH(20, 140, 200, label: '2400');
      s.endView();
      expect(() => s.toDxf(), throwsA(isA<StateError>()));
    });
  });

  group('the file measures the member, not the paper', () {
    test('a line drawn at 92.8 on the paper is 2320 in the file', () {
      final s = ShopSheet(paper: ShopPaper.a3, block: block());
      s.line(10, 10, 10 + 2320 / 25, 10, layer: ShopLayers.concrete);
      final doc = s.toDxf();
      final line = doc.entities.whereType<DxfLine>().single;
      final dx = line.b.x - line.a.x;
      expect(dx, closeTo(2320, 0.5),
          reason: 'a man picks the two ends in AutoCAD and measures 2320');
      expect(doc.plotScale, 25);
    });

    test('a dimension is a real dimension entity that measures 2320', () {
      final s = ShopSheet(paper: ShopPaper.a3, block: block());
      s.dimH(10, 10 + 2320 / 25, 100, scaleDenominator: 25);
      final doc = s.toDxf();
      final dims = doc.entities.whereType<DxfDimension>().toList();
      expect(dims, hasLength(1));
      expect(dims.single.measuredMm, closeTo(2320, 0.5));
      // Its loose lines are not written as well: two sets of dimension lines
      // in one file is a drawing with two dimensions on it.
      expect(
        doc.entities.whereType<DxfLine>().where((l) => l.layer == ShopLayers.dim),
        isEmpty,
      );
    });
  });

  group('the file', () {
    test('the sheet writes a DXF with its frame and its words', () {
      final s = ShopSheet(paper: ShopPaper.a3, block: block());
      s.drawFrame();
      s.drawTitleBlock();
      s.text('S-01', 20, 20);
      final dxf = s.toDxf().toDxf();
      expect(dxf, contains('SECTION'));
      expect(dxf, contains('ENTITIES'));
      expect(dxf, contains('A-SHEET-FRAME'));
      expect(s.words, contains('S-01'));
    });
  });

  // A box typed by hand is a number that has to keep agreeing with a drawing
  // that computes itself, and it does not: the stair data box said 114 mm over
  // a table that drew 125.2. These tests are the guard against the next one.
  group('a declared box and the drawing under it', () {
    test('a table registers the box it drew, at the height it drew', () {
      final s = ShopSheet(paper: ShopPaper.a3, block: block());
      s.drawFrame();
      final f = s.field;
      final bottom = s.table(
        x: f.x + 4,
        yTop: f.y + f.height - 6,
        title: 'TABLE',
        cols: const [('A', 40.0), ('B', 40.0)],
        rows: const [
          ['1', '2'],
          ['3', '4'],
        ],
        rowHeight: 6.0,
        headHeight: 8.0,
      );
      final v = s.views.single;
      expect(v.name, 'table TABLE');
      expect(v.y, closeTo(bottom, 1e-9));
      expect(v.y + v.heightMm, closeTo(f.y + f.height - 6, 1e-9));
      // 3.4 title + 8 head + 2 rows of 6.
      expect(v.heightMm, closeTo(23.4, 1e-9));
    });


    test('a view registers the box it drew, not a number beside it', () {
      final s = ShopSheet(paper: ShopPaper.a3, block: block());
      s.drawFrame();
      s.beginView(25);
      s.line(100, 50, 140, 90);
      final v = s.addView('drawn');
      expect(v, isNotNull);
      expect(v!.x, closeTo(100, 1e-9));
      expect(v.y, closeTo(50, 1e-9));
      expect(v.widthMm, closeTo(40, 1e-9));
      expect(v.heightMm, closeTo(40, 1e-9));
      expect(v.scaleDenominator, 25);
    });

    test('a box with nothing drawn in it is a fault', () {
      final s = ShopSheet(paper: ShopPaper.a3, block: block());
      s.drawFrame();
      final f = s.field;
      s.line(f.x + 10, f.y + 10, f.x + 40, f.y + 10);
      s.views.add(const ShopView(
        name: 'moved',
        x: 200,
        y: 200,
        widthMm: 40,
        heightMm: 20,
        scaleDenominator: 25,
      ));
      expect(
        s.faults,
        contains('moved: the box has nothing drawn in it'),
      );
    });

    test('a box on the title block is a fault', () {
      final s = ShopSheet(paper: ShopPaper.a3, block: block());
      s.drawFrame();
      final t = s.titleRect;
      s.views.add(ShopView(
        name: 'on the block',
        x: t.x + 2,
        y: t.y + 2,
        widthMm: 40,
        heightMm: 20,
        scaleDenominator: 25,
      ));
      expect(
        s.faults,
        contains('on the block: the box sits on the title block'),
      );
    });

    test('two boxes on top of each other are a fault', () {
      final s = ShopSheet(paper: ShopPaper.a3, block: block());
      s.drawFrame();
      final f = s.field;
      for (final name in ['one', 'two']) {
        s.views.add(ShopView(
          name: name,
          x: f.x + 20,
          y: f.y + 20,
          widthMm: 40,
          heightMm: 30,
          scaleDenominator: 25,
        ));
      }
      expect(s.faults, contains('one overlaps two'));
    });

    test('a clean box is not a fault', () {
      final s = ShopSheet(paper: ShopPaper.a3, block: block());
      s.drawFrame();
      final f = s.field;
      s.line(f.x + 20, f.y + 20, f.x + 50, f.y + 40);
      s.views.add(ShopView(
        name: 'clean',
        x: f.x + 15,
        y: f.y + 15,
        widthMm: 60,
        heightMm: 40,
        scaleDenominator: 25,
      ));
      expect(s.faults, isEmpty);
    });
  });
}
