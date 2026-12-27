import 'dart:io';
// The footings are fed by the chain the screen shows, and by no other one.
//
// Two defects this holds shut. The rows were seeded from `LoadChain.build(m)` -
// a chain built from the model alone, with no walls and no beam weight - so a
// footing was sized for 426.77 kN under a column the screen said carries
// 766.71. And they were seeded once, at project creation, before any load was
// entered: twelve rows carrying zero, with a flag that stopped anything from
// filling them. The screen said "12 of 12 designed on less than the chain
// gives" and was right.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/app_state.dart';
import 'package:astruct/footing_engine.dart';
import 'package:astruct/footings_project.dart';
import 'package:astruct/building_chain.dart';
import 'package:astruct/load_chain.dart';

import 'app_frame.dart';

/// The chain's own base load at a column: the floors' share once per floor and
/// the column's own weight once.
double chainBase(LoadChain c, String code) {
  final perFloor = c
      .arrivingAt(code)
      .where((l) => l.from != LoadChain.kSelfWeight)
      .fold(0.0, (a, l) => a + l.loadKN);
  final own = c
      .arrivingAt(code)
      .where((l) => l.from == LoadChain.kSelfWeight)
      .fold(0.0, (a, l) => a + l.loadKN);
  return perFloor * c.floors + own;
}

void main() {
  setUp(() {
    FootingsProject.resetShared();
    AppState.instance.project = null;
  });
  tearDown(() {
    FootingsProject.resetShared();
    AppState.instance.project = null;
  });

  /// The project the app opens on, with the survey, the cover, the loads and
  /// the two grades entered - everything the chain and the design need.
  void enterEverything() {
    AppState.instance.startProjectIfNone('footings from chain');
    enterSurvey();
    enterCover();
    enterLoads();
    AppState.instance
      ..touch('slab', 'fcu', 30.0)
      ..touch('slab', 'fy', 400.0);
  }

  test('every sync that writes a load into a row asks whether the row is his',
      () {
    // The guard, not the path. There are three sync functions today and a
    // fourth will be written by someone who never read the message that came
    // with this one; the rule they all have to keep is one line long - a
    // function that writes a load into a row must read `loadFromChain` first,
    // because that flag is what says the number is his.
    final source = File('lib/app_state.dart').readAsStringSync();
    // Each function, from its signature to the next one at the same indent.
    final functions = <String, String>{};
    final lines = source.split('\n');
    String? current;
    final body = <String>[];
    for (final line in lines) {
      final m = RegExp(r'^  (?:void|bool|Future<void>|double) (\w+)\(').firstMatch(line);
      if (m != null) {
        if (current != null) functions[current] = body.join('\n');
        current = m.group(1);
        body.clear();
        continue;
      }
      if (current != null) body.add(line);
    }
    if (current != null) functions[current] = body.join('\n');

    final writers = <String>[];
    for (final e in functions.entries) {
      final writesLoad = RegExp(r'\.(puKN|mxKNm|myKNm) = ').hasMatch(e.value);
      if (!writesLoad) continue;
      writers.add(e.key);
      expect(
        e.value.contains('loadFromChain') || e.value.contains('momentsEntered'),
        isTrue,
        reason:
            '${e.key} writes a load or a moment into a row without asking '
            'whether the row is his: the next rebuild of the chain will write '
            'over a number a man typed',
      );
    }
    // The functions this rule is about, so a refactor that renames one of them
    // does not silently empty the check.
    expect(writers, contains('syncFootingsLoads'));
    expect(writers, contains('syncFootingsLoadsFromBuilding'));
  });

  test('a load he typed survives every rebuild of the chain', () {
    // The class this holds: the project writes a computed value into the same
    // field a man types into, so every write path has to know when the number
    // is his. There are two that write a load - the single-storey chain and the
    // building's - and a test per path, because one path remembering the flag
    // and another forgetting it is exactly how 999 became 924.349.
    enterEverything();
    AppState.instance.seedFootingsFromModel();
    final project = FootingsProject.shared;
    final i = project.columns.indexWhere((c) => c.code == 'C1');
    expect(i, greaterThanOrEqualTo(0));
    project.update(i, puKN: 999.0);
    expect(project.columns[i].loadFromChain, isFalse);
    // The building's chain, which is what a screen build reaches.
    final building = AppState.instance.buildingChain;
    expect(building.baseLoadOf('C1'), greaterThan(0));
    expect(project.columns[i].puKN, 999.0, reason: 'the building chain');
    // The single-storey chain the load screen shows.
    AppState.instance.loadChain;
    expect(project.columns[i].puKN, 999.0, reason: 'the storey chain');
    expect(project.columns[i].loadFromChain, isFalse);
  });

  test('a row says its load is not known when the chain did not compute one',
      () {
    enterEverything();
    final m = AppState.instance.model;
    // A chain with the project's loads computes a load for every column.
    final computed = BuildingChain.build(
      m,
      loads: AppState.instance.loads,
      columnLengthsM: {for (final c in m.columns) c.id: 16.729},
    );
    final known = FootingsProject.fromModel(m, computed);
    expect(known.columns.every((c) => c.puKnown), isTrue);
    // A chain built with no design load has computed nothing for anybody, and
    // every row says so.
    final none = BuildingChain.build(m);
    final bare = FootingsProject.fromModel(m, none);
    expect(bare.columns.every((c) => !c.puKnown), isTrue);
    // A column with no length is not this flag: its load is computed, with its
    // own weight missing, and the chain's stage carries that note. The row is
    // not called unknown for it, or every project whose levels are not settled
    // would read "not designed" on all twelve rows.
    final partial = BuildingChain.build(
      m,
      loads: AppState.instance.loads,
      columnLengthsM: {
        for (final c in m.columns)
          if (c.id != 'C1') c.id: 16.729,
      },
    );
    final rows = FootingsProject.fromModel(m, partial);
    expect(rows.columns.firstWhere((c) => c.code == 'C1').puKnown, isTrue);
  });

  test('a footing seeded before the loads carries the chain once they arrive', () {
    AppState.instance.startProjectIfNone('footings from chain');
    // Seeded at creation, with nothing entered: the columns are there, which is
    // what the screen needs, and the rows carry the starter example's own loads.
    // What says the seeding is not done is the flag the chain sets, not the
    // rows: a row with a Pu in it is the example's, not this building's.
    expect(FootingsProject.shared.columns, isNotEmpty);
    expect(FootingsProject.shared.seededFromModel, isFalse);

    enterSurvey();
    enterCover();
    enterLoads();
    AppState.instance
      ..touch('slab', 'fcu', 30.0)
      ..touch('slab', 'fy', 400.0);
    FootingsProject.shared
      ..setAllowableBearing(250)
      ..setFoundingDepth(1.5);
    // The loads are in, so the seeding happens again - the flag is not a lock.
    AppState.instance.seedFootingsFromModel();

    // The building's chain, not one floor multiplied by the count: on a
    // building those are two different numbers (C1 is 766.40 by the old
    // arithmetic and 680.17 by the chain that carries every storey), and the
    // rows are designed on the second.
    final chain = AppState.instance.buildingChain;
    for (final row in FootingsProject.shared.columns) {
      expect(row.puKN, greaterThan(0), reason: row.code);
      expect(
        row.puKN,
        closeTo(chain.baseLoadOf(row.code), 1e-9),
        reason: row.code,
      );
    }
  });

  test('a row follows the chain when the soil is entered, with no button', () {
    enterEverything();
    AppState.instance.seedFootingsFromModel();
    // No soil yet: there is no footing thickness, so no column length, so the
    // chain carries no column self weight.
    final before = AppState.instance.loadChain;
    final rowBefore = FootingsProject.shared.columns.firstWhere(
      (c) => c.code == 'C1',
    );
    expect(rowBefore.loadFromChain, isTrue);
    expect(rowBefore.puKN, closeTo(before.baseLoadOf('C1'), 1e-9));

    // The founding depth is entered. Nothing else happens: no seed, no button.
    FootingsProject.shared
      ..setAllowableBearing(250)
      ..setFoundingDepth(1.5);
    // The load, the thickness, the column's length and its own weight are one
    // circle, and a single write closes it only to within one pass: 766.71 on
    // the pass that writes it, 766.40 on the pass after. So the test settles it
    // - reads the chain until the row and the chain stop moving - and then
    // holds that the last read changed nothing. Pinning one pass's number is
    // pinning where the loop happened to stop.
    FootingColumn rowNow() =>
        FootingsProject.shared.columns.firstWhere((c) => c.code == 'C1');
    double gap() =>
        (rowNow().puKN - AppState.instance.loadChain.baseLoadOf('C1')).abs();
    for (var pass = 0; pass < 5 && gap() > 1.0; pass++) {
      AppState.instance.loadChain;
    }
    expect(gap(), lessThan(1.0));
    final settled = rowNow().puKN;
    // One more read: a settled row does not move again.
    AppState.instance.loadChain;
    expect(rowNow().puKN, settled);
  });

  test('a wider footing does not move the column\'s load', () {
    enterEverything();
    FootingsProject.shared
      ..setAllowableBearing(250)
      ..setFoundingDepth(1.5);
    AppState.instance.seedFootingsFromModel();
    AppState.instance.loadChain;

    FootingResult c1() => FootingsProject.shared.design().results.firstWhere(
      (r) => r.code == 'C1',
    );
    final small = (c1().sizeBM, c1().sizeLM, c1().thicknessMm, c1().puKN);

    // A third of the allowable pressure: the footing has to be much bigger.
    FootingsProject.shared.setAllowableBearing(120);
    AppState.instance.loadChain;
    final wide = (c1().sizeBM, c1().sizeLM, c1().thicknessMm, c1().puKN);

    // The area moves - that is what the allowable pressure buys.
    expect(wide.$1 * wide.$2, greaterThan(small.$1 * small.$2 * 2));
    // The thickness does not: it comes from the punching and shear at the
    // column, which this load does not change, not from the pressure.
    expect(wide.$3, small.$3);
    // And so the column's length does not move, and neither does its weight:
    // the row carries the column's base load, not the footing's area.
    expect(wide.$4, closeTo(small.$4, 1e-9));
  });

  test('a row he typed a load into is not touched', () {
    enterEverything();
    FootingsProject.shared
      ..setAllowableBearing(250)
      ..setFoundingDepth(1.5);
    AppState.instance.seedFootingsFromModel();
    final his = FootingsProject.shared.columns.firstWhere(
      (c) => c.code == 'C1',
    );
    his
      ..puKN = 999.0
      ..loadFromChain = false;
    AppState.instance.loadChain;
    expect(
      FootingsProject.shared.columns.firstWhere((c) => c.code == 'C1').puKN,
      999.0,
    );
  });

  test(
    're-designing twice gives the same footings, and no row goes to zero',
    () {
      enterEverything();
      FootingsProject.shared
        ..setAllowableBearing(250)
        ..setFoundingDepth(1.5);
      AppState.instance.seedFootingsFromModel();

      final first = AppState.instance.reseedFootingsFromChain();
      expect(first, isNotEmpty);
      final afterOne = {
        for (final r in FootingsProject.shared.design().results)
          r.code: (r.sizeBM, r.sizeLM, r.thicknessMm, r.puKN),
      };
      // Every row is designed on the chain's own number, not on a second one.
      final chain = AppState.instance.loadChain;
      for (final e in afterOne.entries) {
        expect(e.value.$4, greaterThan(0), reason: e.key);
        expect(
          e.value.$4,
          closeTo(chainBase(chain, e.key), 1e-9),
          reason: e.key,
        );
      }

      final second = AppState.instance.reseedFootingsFromChain();
      expect(AppState.instance.lastReseedSettled, isTrue);
      final afterTwo = {
        for (final r in FootingsProject.shared.design().results)
          r.code: (r.sizeBM, r.sizeLM, r.thicknessMm, r.puKN),
      };
      expect(afterTwo.length, afterOne.length);
      for (final e in afterOne.entries) {
        final other = afterTwo[e.key];
        expect(other, isNotNull, reason: e.key);
        expect(other!.$1, e.value.$1, reason: e.key);
        expect(other.$2, e.value.$2, reason: e.key);
        expect(other.$3, e.value.$3, reason: e.key);
        expect(other.$4, closeTo(e.value.$4, 1e-9), reason: e.key);
      }
      // And the second press had nothing to change: a fixed point, not a nudge.
      expect(
        second.where(
          (c) => c.newB != c.oldB || c.newL != c.oldL || c.newT != c.oldT,
        ),
        isEmpty,
      );
    },
  );
}
