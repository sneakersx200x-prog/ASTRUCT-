import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/dxf/pile_cap_dxf.dart';
import 'package:astruct/engine/design/foundation/pile_cap_engine.dart';

import 'dxf_guard.dart';

// The pile cap DXF against the cap the engine designed: every pile is drawn at
// the position the design holds, and the size and thickness are its own.
void main() {
  test('the pile cap DXF carries the design it was drawn from', () {
    // The grades are the test's own: this tree's engine refuses to design a cap
    // with no f_cu and no f_y, where the old one stood 30/400 in for them.
    final design = PileCapDesign.tryFrom(
      const PileCapInput(fcu: 30, fy: 400, maxAggregateMm: 20),
    )!;
    final doc = PileCapDxf(
      design: design,
      name: 'PC1',
      projectName: 'Test project',
      date: DateTime(2026, 12, 23),
    ).build();
    final text = doc.toDxf();

    final out = Directory('/tmp/astruct-dxf');
    if (!out.existsSync()) out.createSync(recursive: true);
    File('${out.path}/pilecap-PC1.dxf').writeAsStringSync(text);

    expect(text.contains('outline'), isTrue);
    expect(text.contains(r'$INSUNITS'), isTrue);
    expect(text.contains(design.i.lengthMm.toStringAsFixed(0)), isTrue);
    expect(text.contains(design.i.thicknessMm.toStringAsFixed(0)), isTrue);
    expect(text.contains(design.spacingX.toStringAsFixed(0)), isTrue);

    // One circle per pile, plus the piles in the section.
    final circles = text.split('\n').where((l) => l == 'CIRCLE').length;
    expect(circles, greaterThanOrEqualTo(design.i.pileCount));
  });

  test('the drawing measures itself with its labels in, not its lines only', () {
    // The lines are not the drawing: the notes sit under the section and the
    // titles sit beside it, so a reader that measures the geometry alone cuts
    // them off. Every text box has to fall inside what the geometry measures.
    final design = PileCapDesign.tryFrom(
      const PileCapInput(fcu: 30, fy: 400, maxAggregateMm: 20),
    )!;
    final text = PileCapDxf(
      design: design,
      name: 'PC1',
      projectName: 'Test project',
      date: DateTime(2026, 12, 23),
    ).build().toDxf();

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
