import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/wall_dxf.dart';
import 'package:astruct/engine/design/walls/wall_engine.dart';

import 'dxf_guard.dart';

// The wall sheet: the elevation and the plan drawn from the design's own
// millimetres, the steel requirement stated as an area and not as a bar call the
// engine never made, and the numbers the screen prints.
void main() {
  // The moments are the wall's own: without them the engine states no required
  // area at all - a stated gap, not a zero - and the sheet has nothing to print
  // for the steel.
  const input = WallInput(
    id: 'W1',
    t: 200,
    length: 4000,
    height: 3000,
    qU: 40,
    puKn: 500,
    k: 1.0,
    m2Knm: 30,
    m1Knm: 10,
    lf: 1.0,
  );
  const config = WallConfig(
    fcu: 30,
    fy: 400,
    fcd: 20,
    dc: 16,
    dcs: 8,
    ka: 1,
    cbd: 1,
    cover: 25,
  );
  final design = designWall(input, config);
  final text = WallDxf(
    wall: design,
    coverMm: config.cover,
    projectName: 'Test project',
    date: DateTime(2026, 12, 27),
  ).build().toDxf();

  test('the sheet draws the wall in the millimetres the design holds', () {
    expect(text, contains('4000'));
    expect(text, contains('3000'));
    expect(text, contains('200'));
    final out = Directory('/tmp/astruct-dxf');
    if (!out.existsSync()) out.createSync(recursive: true);
    File('${out.path}/wall-W1.dxf').writeAsStringSync(text);
  });

  test('the steel is stated as the area the engine gave, not as a bar call', () {
    // The engine states an area per face; a sheet that printed "phi 10 @ 200"
    // would be choosing a bar the design never made.
    expect(text.contains('@'), isFalse,
        reason: 'no bar spacing on a wall the engine never set one for');
    // Each of the three rows prints the design's own number, or the gap in
    // words. What it never does is print a number the design does not hold.
    String row(String label, double? v, String missing) =>
        '$label: ${v == null ? missing : '${v.toStringAsFixed(0)} mm2/m'}';
    expect(text, contains(row('As per face', design.asPerFace, 'not computed')));
    expect(text, contains(row('As provided', design.asProvided, 'none')));
    expect(
      text,
      contains(row('As min', design.asMinTotalMm2, 'not computed')),
    );
    // With no bar chosen the sheet says so in words: an empty frame with no
    // explanation reads as a wall with no steel.
    expect(text, contains('REINFORCEMENT: none selected'));
  });

  test('the wall sheet passes the guard', () {
    final problems = sheetProblems(text, name: 'wall');
    expect(problems, isEmpty, reason: problems.join('\n'));
  });


  test('a wall the project has not described is not drawn at a size the app chose', () {
    // 200 x 4000 x 3000 used to stand in for the wall's own numbers, so a sheet
    // printed a wall nobody entered. Now the sheet names what is missing.
    const bare = WallInput(id: 'W2');
    final bareText = WallDxf(
      wall: designWall(bare, config),
      coverMm: config.cover,
      projectName: 'Test project',
      date: DateTime(2026, 12, 27),
    ).build().toDxf();

    final out = Directory('/tmp/astruct-dxf');
    if (!out.existsSync()) out.createSync(recursive: true);
    File('${out.path}/wall-W2-missing.dxf').writeAsStringSync(bareText);

    expect(bareText, contains('NOT DRAWN'));
    expect(bareText, contains('the wall thickness t'));
    expect(bareText, contains('the wall length'));
    expect(bareText, contains('the wall height'));
    // Measured on the labels, not on the file: a DXF carries coordinates as
    // text too, and "4000" appears in them whether or not a wall was drawn.
    final labels = readDxf(bareText).texts.map((t) => t.text).join('\n');
    expect(labels.contains('4000'), isFalse,
        reason: 'no size the app chose reaches the sheet');
    expect(labels.contains('3000'), isFalse);
    expect(labels.contains(' x 200'), isFalse);
  });

  test('every line on the sheet is one language', () {
    // A DXF text entity is one run: Arabic and Latin in it renders in neither,
    // and the shaper that would order it belongs to the plate, not to this
    // file. The engine states its gap as two halves joined by a pipe, and only
    // the Latin half is printed here.
    final arabic = RegExp(r'[\u0600-\u06FF]');
    for (final label in readDxf(text).texts) {
      expect(
        arabic.hasMatch(label.text),
        isFalse,
        reason: 'a line carries Arabic: ${label.text}',
      );
    }
    expect(text.contains('|'), isFalse, reason: 'a pipe joins two languages');
  });

  test('the drawing measures itself with its labels in, not its lines only', () {
    final pairs = dxfPairs(text);
    var l = double.infinity, b = double.infinity;
    var r = -double.infinity, top = -double.infinity;
    void add(double x, double y) {
      if (x < l) l = x;
      if (y < b) b = y;
      if (x > r) r = x;
      if (y > top) top = y;
    }

    var i = 0;
    while (i < pairs.length) {
      if (pairs[i].$1 != 0) {
        i++;
        continue;
      }
      final kind = pairs[i].$2.trim();
      var j = i + 1;
      final codes = <int, List<String>>{};
      while (j < pairs.length && pairs[j].$1 != 0) {
        codes.putIfAbsent(pairs[j].$1, () => []).add(pairs[j].$2.trim());
        j++;
      }
      if (kind == 'LINE') {
        add(double.parse(codes[10]![0]), double.parse(codes[20]![0]));
        add(double.parse(codes[11]![0]), double.parse(codes[21]![0]));
      }
      if (kind == 'LWPOLYLINE') {
        final xs = codes[10] ?? const <String>[];
        final ys = codes[20] ?? const <String>[];
        for (var k = 0; k < xs.length && k < ys.length; k++) {
          add(double.parse(xs[k]), double.parse(ys[k]));
        }
      }
      i = j;
    }

    for (final label in readDxf(text).texts) {
      final box = label.box;
      expect(
        box.l >= l && box.r <= r && box.b >= b && box.t <= top,
        isTrue,
        reason:
            'text "${label.text}" at (${label.x.round()},${label.y.round()}) '
            'measures (${box.l.round()}..${box.r.round()}, '
            '${box.b.round()}..${box.t.round()}) and the drawing measures '
            '(${l.round()}..${r.round()}, ${b.round()}..${top.round()})',
      );
    }
  });
}
