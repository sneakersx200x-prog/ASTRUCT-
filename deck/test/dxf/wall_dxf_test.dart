import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/wall_dxf.dart';
import 'package:astruct/engine/design/schedule/bar_schedules.dart';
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
    fcu: 30,
    fy: 400,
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
    // The engine's As fields are totals over the wall's length, so the sheet
    // names each row's basis and prints no bare "mm2/m" beside a total. The
    // old form of this test asserted the total was printed as mm2/m, which is
    // the label error Main found on the S-12 plate: 2500 mm2 printed as
    // "mm2/m" beside a drawn Ø10@150 that is 524 mm2/m a face.
    expect(text, contains('As per face: not computed'));
    expect(text, contains('As rho states: none entered'));
    final minRow =
        readDxf(text).texts.map((e) => e.text).firstWhere((t) => t.startsWith('As min:'));
    expect(minRow.contains('0.5 % of A_creq') || minRow.contains('not computed'),
        isTrue,
        reason: 'the As min row names where its number comes from: $minRow');
    for (final t in readDxf(text).texts.map((e) => e.text)) {
      expect(
        t.startsWith('As ') &&
            t.contains('mm2/m') &&
            !t.contains('mm2 total') &&
            !t.contains('mm2 a face'),
        isFalse,
        reason: 'a per-metre area stated with no total beside it, or a total '
            'stated as if it were per metre: $t',
      );
    }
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
      fcu: 30,
      fy: 400,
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
  // Main's question on the wall plate: "As per face: 2500 mm2/m" printed beside
  // a drawn Ø10@150, which is 524 mm2/m a face. The engine's As fields are
  // totals over the wall's length, so a label reading mm2/m on 2500 overstates
  // the steel five times. Every area the sheet prints now names its basis, and
  // the per-metre figure it prints is the one the drawn pitch actually gives.
  test('each printed area carries its basis, and the per-metre figure is the '
      'drawn pitch', () {
    const tall = WallInput(
      id: 'W2',
      t: 200,
      length: 5000,
      height: 3200,
      qU: 40,
      puKn: 500,
      k: 1.0,
      m2Knm: 30,
      m1Knm: 10,
      lf: 1.0,
      rhoPct: 0.5,
    );
    final design2 = designWall(tall, config);
    final dxf2 = WallDxf(
      wall: design2,
      coverMm: config.cover,
      fcu: 30,
      fy: 400,
      projectName: 'Test project',
      date: DateTime(2026, 12, 27),
    ).build().toDxf();
    final doc = readDxf(dxf2);
    final texts = doc.texts.map((t) => t.text).toList();

    // The pitch the drawing actually uses, measured off the DXF.
    final verticals = doc.lines
        .where((l) => l.layer == 'mainSteel' && (l.x1 - l.x2).abs() < 0.01)
        .toList();
    expect(verticals.length, greaterThan(2));
    // The bars are drawn in two staggered sets now - the lower bars run up to
    // the casting joint, the upper ones start a lap below it - so the pitch is
    // measured inside one set: the lines that start at the same level.
    final bottom = verticals.map((l) => l.y1).reduce(math.min);
    final lower = verticals.where((l) => (l.y1 - bottom).abs() < 0.01).toList();
    final xs = lower.map((l) => l.x1).toList()..sort();
    final pitch = (xs.last - xs.first) / (xs.length - 1);
    final dia = design2.barDiaMm!;
    final drawnPerMetre = math.pi / 4 * dia * dia * 1000 / pitch;

    final barsLine = texts.firstWhere((t) => t.startsWith('As the bars give:'));
    final printed = double.parse(
        RegExp(r'= ([\d.]+) mm2/m').firstMatch(barsLine)!.group(1)!);
    expect(
      (printed - drawnPerMetre).abs(),
      lessThan(1.0),
      reason: 'the sheet says $printed mm2/m a face; the drawn bars at '
          '${pitch.round()} mm over ${xs.length} lines are '
          '${drawnPerMetre.toStringAsFixed(1)} mm2/m a face over ${lower.length} '
          'bars at that level',
    );

    final perFace = texts.firstWhere((t) => t.startsWith('As per face:'));
    expect(perFace, contains('mm2 total over 5.00 m'),
        reason: 'a total over the length is named as a total');
    expect(perFace, contains('= 500 mm2/m'));

    final rho = texts.firstWhere((t) => t.startsWith('As rho states:'));
    expect(rho, contains('5000 mm2 total'));
    expect(rho, contains('% of Ac'));

    final minRow = texts.firstWhere((t) => t.startsWith('As min:'));
    expect(minRow, contains('0.5 % of A_creq'));

    // The table states what the sheet states: the bars the drawing holds are
    // the bars the schedule counts, and the cut length is the run less a cover
    // at each end. The S-12 plate drew 33 vertical bars a face and its own
    // schedule said 35, at 3200 mm cut for a 3200 mm wall.
    final schedule = wallElementSchedule(design2, fcu: 30, fy: 400);
    final vRow = schedule.rows.firstWhere((r) => r.mark == 'W2-V');
    final hRow = schedule.rows.firstWhere((r) => r.mark == 'W2-H');
    final horizontals = doc.lines
        .where((l) => l.layer == 'mesh' && (l.y1 - l.y2).abs() < 0.01)
        .toList();
    // One bar is drawn in two segments at the lap, so the count is the bars at
    // one level, not the lines: 33 a face, 66 both faces.
    expect(vRow.count, lower.length * 2,
        reason: 'the table counts ${vRow.count} vertical bars, the drawing '
            'holds ${lower.length} a face');
    expect(hRow.count, horizontals.length * 2,
        reason: 'the table counts ${hRow.count} horizontal bars, the drawing '
            'holds ${horizontals.length} a face');
    // A wall on a typical floor is cast in lifts, so its vertical bar carries a
    // splice at the casting joint: 1.3 L_d, 4-2-5-4-1 item c. The cut is the
    // height less the covers plus the two laps, and the row says so.
    final lap = columnSpliceMm(design2.barDiaMm!, fcu: 30, fy: 400)!;
    expect(vRow.cutMm, 3200 - 2 * config.cover + 2 * lap,
        reason: 'a vertical bar is the height less two covers plus two laps of '
            '${lap.toStringAsFixed(0)} mm at the casting joints');
    expect(vRow.rule, contains('4-2-5-4-1'));
    expect(hRow.cutMm, 5000 - 2 * config.cover,
        reason: 'a horizontal bar is the length less a cover at each end');

    // No line states a total as if it were a per-metre area.
    for (final t in texts) {
      expect(
        t.startsWith('As ') &&
            t.contains('mm2/m') &&
            !t.contains('mm2 total') &&
            !t.contains('mm2 a face'),
        isFalse,
        reason: 'a per-metre area stated with no total beside it, or a total '
            'stated as if it were per metre: $t',
      );
    }
  });

}
