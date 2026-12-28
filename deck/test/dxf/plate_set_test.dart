// The export walks the register, and a plate it cannot draw does not stop the
// ones after it.
//
// The set used to be one plate: the slab, composed on S-09, handed over as the
// whole shop drawing set. The register in `sheet_register.dart` is the list of
// what a set contains - fourteen plates - so the export reads that list. A plate
// with a drawing is written; a plate without one is named with the reason; the
// export carries on to the next.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/dxf_set.dart';
import 'package:astruct/dxf/sheet_register.dart';
import 'package:astruct/engine/input/project/project.dart';

Project _project() {
  final Project p = Project(name: 'Nile building');
  p.setValue('model', 'xSpans', <double>[5, 5, 5]);
  p.setValue('model', 'ySpans', <double>[6, 6]);
  p.setValue('model', 'floors', 3);
  p.setValue('model', 'storeyHeights', <double>[3.1, 3.1, 3.1]);
  p.setValue('model', 'columnSideM', 0.5);
  p.setValue('model', 'beamWidthM', 0.25);
  p.setValue('model', 'slabThicknessM', 0.14);
  p.setValue('model', 'columnEndCase', 1);
  p.setValue('loads', 'gConc', 25.0);
  p.setValue('loads', 'finishes', 1.995);
  p.setValue('loads', 'plaster', 0.4);
  p.setValue('loads', 'partitions', 1.0);
  p.setValue('loads', 'extra', 0.0);
  p.setValue('loads', 'roofFinishes', 2.0);
  p.setValue('loads', 'live', 2.0);
  p.setValue('loads', 'roofLive', 2.0);
  p.setValue('footings', 'qAllow', 250);
  p.setValue('footings', 'foundingDepth', 1.5);
  p.setValue('footings', 'cover', 50);
  p.setValue('footings', 'fcu', 30);
  p.setValue('footings', 'fy', 400);
  p.setValue('footings', 'serviceRatio', 1.44496908375492);
  p.setValue('cover', 'slab', 20);
  p.setValue('slab', 'fcu', 30);
  p.setValue('slab', 'fy', 400);
  p.setValue('slab', 'cover', 20);
  p.setValue('slab', 'barDia', 12);
  p.setValue('slab', 'thickness', 140);
  p.setValue('slab', 'spanM', 5.0);
  p.setValue('slab', 'otherSpanM', 6.0);
  p.setValue('slab', 'wu', 12.0);
  p.setValue('slab', 'continuity', 1);
  return p;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every plate in the register is a file or a named reason', () {
    final PlateSetResult set = DxfSet.plateSet(project: _project(), lang: 'en');
    // The set cannot be quietly short: the register is the count, and each of
    // its plates ends up in one list or the other. The one "Beam details" plate
    // the register holds is replaced by one plate per line, so the count is the
    // register less that plate plus the lines.
    final int beamDetails = set.sheets
        .where((DxfSheet s) => s.title.startsWith('Beam details'))
        .length;
    expect(beamDetails, greaterThan(0));
    expect(set.accounted, SheetRegister.plates.length - 1 + beamDetails);
    expect(set.sheets.length + set.closed.length, set.accounted);
    // And no plate is in both.
    final Set<String> built = <String>{
      for (final DxfSheet s in set.sheets) s.title,
    };
    for (final ClosedPlate c in set.closed) {
      expect(built, isNot(contains(c.title)));
    }
  });

  test('one beam plate per designed line, and each names its line', () {
    final PlateSetResult set = DxfSet.plateSet(project: _project(), lang: 'en');
    final List<DxfSheet> beamSheets = <DxfSheet>[
      for (final DxfSheet s in set.sheets)
        if (s.member == 'beams') s,
    ];
    // The plan (S-07) and one details plate per line: the model's three X
    // lines and four Y lines.
    final List<DxfSheet> details = <DxfSheet>[
      for (final DxfSheet s in beamSheets)
        if (s.title.startsWith('Beam details')) s,
    ];
    expect(beamSheets.length, 8);
    expect(details.length, 7);
    final List<String> names = <String>[
      for (final DxfSheet s in details) s.title.replaceFirst('Beam details — ', ''),
    ];
    expect(names, <String>['X1', 'X2', 'X3', 'Y1', 'Y2', 'Y3', 'Y4']);
    // The line's name is on the sheet itself, not only in the file name.
    for (final DxfSheet s in beamSheets) {
      if (!s.title.startsWith('Beam details')) continue;
      final String line = s.title.replaceFirst('Beam details — ', '');
      expect(s.dxf.contains(line), isTrue, reason: 'no $line on the sheet');
      expect(s.problems, isEmpty, reason: '${s.title}: ${s.problems}');
    }
  });

  test('the beam plan carries every line, at its own designed depth', () {
    final PlateSetResult set = DxfSet.plateSet(project: _project(), lang: 'en');
    final DxfSheet plan =
        set.sheets.firstWhere((DxfSheet s) => s.title == 'Beam plan');
    // One label per line, and the depth on it is the depth that line was
    // designed to: a plan that draws every beam at one section is a plan a
    // fixer pours wrong.
    final List<String> labels = RegExp(r'^(X[0-9]+|Y[0-9]+)  250 x [0-9]+',
            multiLine: true)
        .allMatches(plan.dxf)
        .map((RegExpMatch m) => m.group(0)!)
        .toList();
    expect(labels.length, 7);
    expect(labels.map((String l) => l.split('  ').first).toList(),
        <String>['X1', 'X2', 'X3', 'Y1', 'Y2', 'Y3', 'Y4']);
    // The depths are not one number copied seven times.
    final Set<String> depths =
        labels.map((String l) => l.split(' x ').last).toSet();
    expect(depths.length, greaterThan(1));
    expect(plan.problems, isEmpty);
  });

  test('a closed plate does not stop the plates after it', () {
    final PlateSetResult set = DxfSet.plateSet(project: _project(), lang: 'en');
    // S-01 comes first and has no drawing; S-03a, S-03b, S-04, S-07 and S-08
    // follow before S-09. An export that stopped at the first gap would write
    // nothing at all.
    final List<String> closedNumbers = <String>[
      for (final ClosedPlate c in set.closed) c.number,
    ];
    expect(closedNumbers, contains('S-01'));
    expect(closedNumbers, contains('S-04'));
    expect(closedNumbers, isNot(contains('S-09')));
    expect(
      <String>[for (final DxfSheet s in set.sheets) s.member],
      contains('slab'),
      reason: 'the slab plate is after three closed plates and is still built',
    );
    // A plate that closes says why, and the reason is not a shrug.
    for (final ClosedPlate c in set.closed) {
      expect(c.why.trim(), isNotEmpty, reason: '${c.number} closed with no reason');
    }
  });

  test('the plates that are built today are the six with a design behind them',
      () {
    final PlateSetResult set = DxfSet.plateSet(project: _project(), lang: 'en');
    // Measured, not hoped for: the cover from the register, the foundation plan
    // from the footing design, the column plan and the column details from the
    // column design, the slab plan from the slab panel, the bar schedule from
    // the columns and the footings. A plate that starts being built without
    // this list changing is a plate nobody decided to add.
    expect(
      <String>[for (final DxfSheet s in set.sheets) s.member],
      <String>['cover', 'footings', 'columns', 'columns', 'beams', 'slab',
        'schedule', 'beams', 'beams', 'beams', 'beams', 'beams', 'beams',
        'beams'],
    );
    final List<String> closedNumbers = <String>[
      for (final ClosedPlate c in set.closed) c.number,
    ];
    expect(
      closedNumbers,
      <String>['S-01', 'S-03a', 'S-03b', 'S-04', 'S-10', 'S-11'],
    );
    // The four that close because the project holds no such design say so: a
    // stair, a wall, a combined footing and a pile cap are not "not built yet",
    // they are designs the reading does not carry.
    const List<String> noDesign = <String>['S-03a', 'S-03b', 'S-10', 'S-11'];
    for (final ClosedPlate c in set.closed) {
      if (!noDesign.contains(c.number)) continue;
      expect(c.why, contains('is designed in this set'), reason: c.why);
    }
  });

  test('a built plate is a plate the export writes: nothing on it is refused',
      () {
    final PlateSetResult set = DxfSet.plateSet(project: _project(), lang: 'en');
    for (final DxfSheet s in set.sheets) {
      // The writer refuses a plate whose composer found a problem, so the count
      // of files is the count of plates with an empty list here.
      expect(s.problems, isEmpty, reason: '${s.title}: ${s.problems}');
      expect(s.dxf.codeUnits, isNotEmpty);
    }
  });
}
