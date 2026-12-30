// The strut and the two node rows of a pile cap state where their number comes
// from.
//
// They reached the screen with a name and nothing else: a number the engineer
// can read and nobody is answerable for. The clause was in the row's own note -
// "cl 6-11-3-4 on printed p.6-107" - where nothing can read it, and the row had
// no field to carry it in.
//
// These three rows now take `CapCheck.cited`: an id for the checks list, and a
// source that is either a clause with its page or an app decision with its
// reason. This file holds them there.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/foundation/pile_cap_engine.dart';
import 'package:astruct/engine/results/check_source.dart';

PileCapResult _cap() {
  final PileCapResult? cap = designPileCap(
    const PileCapInput(
      exposureWmaxMm: 0.20,
      pileCapacityKn: 1500,
      pileCount: 9,
      fcu: 30,
      fy: 400,
      maxAggregateMm: 20,
    ),
  );
  expect(cap, isNotNull);
  return cap!;
}

void main() {
  test('the strut row carries an id and a clause with its page', () {
    final PileCapResult cap = _cap();
    final List<CapCheck> struts =
        cap.checks.where((CapCheck c) => c.id == 'cap.strut').toList();
    expect(struts, isNotEmpty, reason: 'no row with the strut id');
    for (final CapCheck c in struts) {
      expect(c.source, isNotNull);
      // Either the printed clause, or the app's own reason for there being no
      // strut at all - both are answers, an empty field is not.
      expect(
        c.source is ClauseSource || c.source is AppDecision,
        isTrue,
        reason: 'the strut row cites nothing: ${c.name}',
      );
    }
  });

  test('the two node rows cite 6-11-4-2 on p.6-110', () {
    final PileCapResult cap = _cap();
    for (final String id in <String>['cap.nodeAtColumn', 'cap.nodeAtPile']) {
      final List<CapCheck> rows =
          cap.checks.where((CapCheck c) => c.id == id).toList();
      expect(rows, hasLength(1), reason: 'no row with the id $id');
      final CheckSource? s = rows.first.source;
      expect(s, isA<ClauseSource>());
      final ClauseSource clause = s! as ClauseSource;
      expect(clause.clause, '6-11-4-2');
      expect(clause.page, 'p.6-110');
    }
  });
}
