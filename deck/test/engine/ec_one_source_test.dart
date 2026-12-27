// One E_c, one citation.
//
// Two files carried Eq [2-1] with two citation strings, which is how a
// correction lands in one of them and the other keeps printing the old number.
// `ec_modulus.dart` is now a re-export of `concrete_modulus.dart`: the same
// function, the same page, and the Arabic sub-heading the page prints.

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/tools/concrete_modulus.dart';
import 'package:astruct/engine/input/tools/ec_modulus.dart' as shim;

void main() {
  test('both names give the same number', () {
    for (final fcu in [20.0, 25.0, 30.0, 40.0]) {
      expect(shim.ecMpa(fcu), ecMpaFromCode(fcu: fcu));
      // Eq [2-1]: 4400 sqrt(f_cu).
      expect(shim.ecMpa(fcu), closeTo(4400 * (fcu == 25 ? 5.0 : _sqrt(fcu)), 1e-9));
    }
  });

  test('the citation is the one read at 900 dpi, with its page', () {
    expect(kEcBasisEn, contains('2-1'));
    expect(kEcBasisEn, contains('2-23'));
    expect(kEcBasisEn, contains('2-3-3-1'));
    expect(kEcBasisAr, contains('2-23'));
    expect(kEcBasisAr, contains('معايير المرونة'));
    expect(shim.ecSourceLine(overridden: false), kEcBasis);
  });

  test('a measured value is not given the clause as its source', () {
    final measured = ecFor(fcu: 30, measuredMpa: 26000);
    expect(measured.mpa, 26000);
    expect(measured.basis, isNot(kEcBasis));
    expect(ecFor(fcu: 30).mpa, ecMpaFromCode(fcu: 30));
    expect(shim.ecSourceLine(overridden: true), isNot(kEcBasis));
  });
}

double _sqrt(double v) {
  var x = v;
  for (var i = 0; i < 60; i++) {
    x = 0.5 * (x + v / x);
  }
  return x;
}
