// The combinations of 3-2-1-1, applied to the areal chain.
//
// The equations and their factors are the clause's and live in
// combination_engine.dart; this holds the one producer the loads page has, and
// the three things a reader is told: the value the engine computed, the reason a
// line has none, and which equation governs. The numbers below are worked by
// hand from the factors, so a change in either engine shows up here.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/loads/loads_combinations.dart';
import 'package:astruct/engine/design/loads/loads_engine.dart';
import 'package:astruct/engine/input/project/case_contract.dart';

LoadsResult _chain({required double dead, required double live}) => LoadsResult(
      selfWeight: dead,
      superDead: 0,
      deadFloor: dead,
      deadRoof: dead,
      liveFloor: live,
      liveRoof: live,
      ultimateFloor: 1.4 * dead + 1.6 * live,
      ultimateRoof: 1.4 * dead + 1.6 * live,
      ultimate: 1.4 * dead + 1.6 * live,
      service: dead + live,
    );

LoadsCombinationRow _row(LoadsCombinationReport r, String id) =>
    r.rows.firstWhere((LoadsCombinationRow row) => row.id == id);

void main() {
  test('(3-1) is 1.40 D + 1.60 L on the chain two loads', () {
    final LoadsCombinationReport r =
        loadsCombinationsOf(chain: _chain(dead: 6, live: 3));
    expect(_row(r, '3-1').value, closeTo(1.4 * 6 + 1.6 * 3, 1e-9));
    expect(_row(r, '3-13-a').value, closeTo(9, 1e-9));
  });

  test('(3-2) applies when the live load is at most three quarters of the dead',
      () {
    // L = 3 against D = 6: the condition holds, and 1.50 (D + L) = 13.50 is
    // above (3-1) 13.20, so it governs.
    final LoadsCombinationReport r =
        loadsCombinationsOf(chain: _chain(dead: 6, live: 3));
    expect(_row(r, '3-2').produced, isTrue);
    expect(_row(r, '3-2').value, closeTo(13.5, 1e-9));
    expect(r.governingCombination, '3-2');
    expect(r.governingValue, closeTo(13.5, 1e-9));
  });

  test('(3-2) is named as not produced when its condition fails', () {
    // L = 6 against D = 6: more than three quarters, so the equation may not be
    // applied. It is on the page with the reason, not silently dropped.
    final LoadsCombinationReport r =
        loadsCombinationsOf(chain: _chain(dead: 6, live: 6));
    expect(_row(r, '3-2').produced, isFalse);
    expect(_row(r, '3-2').conditionNotMet, isTrue);
    expect(_row(r, '3-2').missing, isEmpty,
        reason: 'the case is there; the condition is what failed');
    expect(r.governingCombination, '3-1');
    expect(r.governingValue, closeTo(1.4 * 6 + 1.6 * 6, 1e-9));
  });

  test('a combination with no case is named with the type it lacks', () {
    final LoadsCombinationReport r =
        loadsCombinationsOf(chain: _chain(dead: 6, live: 3));
    final LoadsCombinationRow wind = _row(r, '3-4');
    expect(wind.produced, isFalse);
    expect(wind.missing, contains(LoadCaseType.wind));
    expect(wind.missing.map((LoadCaseType t) => t.symbol), contains('W'));
    expect(_row(r, '3-10').missing, contains(LoadCaseType.thermal));
  });

  test('the smallest value is 0.90 D, and the page has it', () {
    final LoadsCombinationReport r =
        loadsCombinationsOf(chain: _chain(dead: 6, live: 3));
    expect(_row(r, '3-6').value, closeTo(5.4, 1e-9));
    expect(r.smallestCombination, '3-6');
    expect(r.smallestValue, closeTo(5.4, 1e-9));
  });

  test('without a building use the seismic equations are not listed', () {
    final LoadsCombinationReport r =
        loadsCombinationsOf(chain: _chain(dead: 6, live: 3));
    expect(r.alpha, isNull);
    expect(r.rows.where((LoadsCombinationRow row) => row.id == '3-5'), isEmpty,
        reason: 'alpha is not known, so the equation that needs it is not '
            'offered with a default');
  });

  test('the equation is written from the engine factors', () {
    final LoadsCombinationReport r =
        loadsCombinationsOf(chain: _chain(dead: 6, live: 3));
    expect(_row(r, '3-1').equation, 'U = 1.40 D + 1.60 L');
    expect(_row(r, '3-13-a').equation, 'W = 1.00 D + 1.00 L');
  });

  test('every row carries the clause and its printed pages', () {
    final LoadsCombinationReport r =
        loadsCombinationsOf(chain: _chain(dead: 6, live: 3));
    expect(r.clause, '3-2-1-1');
    expect(r.page, contains('3-2'));
  });
}
