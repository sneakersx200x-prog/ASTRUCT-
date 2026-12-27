import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/dxf/sheet_compose.dart';
import 'package:astruct/dxf/sheet_frame.dart';
import 'package:astruct/dxf/wall_dxf.dart';
import 'package:astruct/engine/design/walls/wall_engine.dart';

void main() {
  test('dbg', () {
    final wall = WallDxf(
      wall: designWall(
        const WallInput(id: 'W1', t: 200, length: 5000, height: 3200, qU: 40,
            puKn: 500, k: 1.0, m1Knm: 10, m2Knm: 30, lf: 1.0),
        const WallConfig(fcu: 30, fy: 400, fcd: 20, dc: 16, dcs: 8, ka: 1, cbd: 1, cover: 25),
      ),
      projectName: 'Building A', date: DateTime(2026, 12, 27),
    ).build(sheet: false);
    final e = wall.extent;
    final w = e.maxX - e.minX, h = e.maxY - e.minY;
    // ignore: avoid_print
    print('extent ${w.toStringAsFixed(0)}x${h.toStringAsFixed(0)}');
    const notes = [
      'All dimensions in millimetres unless stated otherwise.',
      'Concrete grade f_cu = 30 N/mm2, steel f_y = 400 N/mm2.',
      'Bar marks refer to the schedule on the right of this sheet.',
    ];
    for (final paper in SheetPaper.values) {
      final f = SheetFrame(paper: paper, title: 'T', number: 'N', scale: 'as noted', notes: notes);
      final c = SheetComposer(frame: f);
      final s = c.scaleFor(wall);
      final a = f.drawingArea;
      final availW = a.right - a.left;
      final availH = a.top - a.bottom - f.u(3.5) - f.u(8);
      // ignore: avoid_print
      print('${paper.name} cell ${availW.toStringAsFixed(0)}x${availH.toStringAsFixed(0)} '
          'scale ${s?.label} placed ${(w / (s?.denominator ?? 1)).toStringAsFixed(0)}x'
          '${(h / (s?.denominator ?? 1)).toStringAsFixed(0)}');
    }
  });
}
