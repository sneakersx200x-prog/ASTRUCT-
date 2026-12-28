// Every gate carries the code it refuses under.
//
// The app is built on the Egyptian code and will not always be. A gate that
// does not say which code it belongs to cannot be told apart from another
// code's gate saying something else, and the day a second code arrives every
// gate has to be rewritten instead of given a value.
//
// So each of the three gate types carries a code, and this holds them to it:
// the default, the value on a gate a real run produced, and the fact that the
// wind gate's own name and its standard are two different fields.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/loads/combination_engine.dart';
import 'package:astruct/engine/design/seismic/seismic_engine.dart';
import 'package:astruct/engine/design/wind/wind_gates.dart';

void main() {
  test('a combination gate carries a code, and it is the Egyptian one', () {
    const g = CombinationGate(
      clause: '3-2-1-1',
      page: 'pp.3-2 to 3-4',
      message: 'the dead load is not entered',
    );
    expect(g.code, 'ECP 203');
  });

  test('a seismic gate carries a code', () {
    const g = SeismicGate(
      clause: '8-1-2',
      page: 'p.120',
      printed: 'the zone is not declared',
      message: 'the zone is not entered',
    );
    expect(g.code, 'ECP 203');
    // The source line is built from the clause and the page, and stays as it
    // was: the code is a field beside it, not a prefix that changes the text.
    expect(g.source, contains('ECP 203'));
    expect(g.source, contains('p.120'));
  });

  test('a seismic check carries a code', () {
    const c = SeismicCheck(
      key: 'drift',
      text: 'the drift is not over the limit',
      clause: '8-4-5',
      page: 'p.130',
      value: 0.004,
      limit: 0.005,
    );
    expect(c.code, 'ECP 203');
    expect(c.pass, isTrue);
  });

  test('a wind gate keeps its own name and its standard apart', () {
    final g = canopySlopeGate(35);
    expect(g.code, 'CANOPY_SLOPE_ABOVE_TABLE');
    expect(g.standard, 'ECP 203');
    // They are not the same field and neither is derived from the other.
    expect(g.code, isNot(g.standard));
  });

  test('a code can be set to another standard without touching the gate', () {
    // What the field is for: a second code is a value on the gate.
    const g = CombinationGate(
      clause: 'x',
      page: 'y',
      message: 'z',
      code: 'ECP 201',
    );
    expect(g.code, 'ECP 201');
    const w = SeismicCheck(
      key: 'k',
      text: 't',
      clause: 'c',
      page: 'p',
      value: 1,
      limit: 2,
      code: 'ECP 201',
    );
    expect(w.code, 'ECP 201');
  });
}
