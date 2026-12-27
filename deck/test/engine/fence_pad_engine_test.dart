// A fence post's pad, against hand arithmetic.
//
// The reference tab's example: N 45 kN, M 37 kN.m, post 250 x 250, q_all 150 kPa.
//   on a 0.85 x 0.85 pad: A = 0.7225, N/A = 62.2837 kPa,
//     6M/(B L^2) = 222/0.614125 = 361.4893 kPa,
//     q_max = 423.7730, q_min = -299.2056, e = 0.8222 m against L/6 = 0.1417 m
//   on a 0.60 x 4.60 pad: A = 2.76, N/A = 16.3043, 6M/(B L^2) = 222/12.696 = 17.4858,
//     q_max = 33.7901, q_min = -1.1814, e = 0.8222 against L/6 = 0.7667
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/foundation/fence_pad_engine.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/source_ref.dart';

void main() {
  group('the pressure, q = N/(B L) +/- 6 M/(B L^2)', () {
    test('a small pad is over the allowable and lifts at one edge', () {
      final p = fencePadPressure(
        nwKN: 45,
        mwKNm: 37,
        widthM: 0.85,
        lengthM: 0.85,
      );
      expect(p.qMaxKPa, closeTo(423.7730, 1e-3));
      expect(p.qMinKPa, closeTo(-299.2056, 1e-3));
      expect(p.eccentricityM, closeTo(0.8222, 1e-3));
      expect(p.kernLimitM, closeTo(0.1417, 1e-3));
      expect(p.liftsOff, isTrue);
    });

    test('a long pad brings the pressure down and the kern up', () {
      final p = fencePadPressure(
        nwKN: 45,
        mwKNm: 37,
        widthM: 0.60,
        lengthM: 4.60,
      );
      expect(p.qMaxKPa, closeTo(33.7901, 1e-3));
      expect(p.qMinKPa, closeTo(-1.1814, 1e-3));
      expect(p.kernLimitM, closeTo(0.7667, 1e-3));
      // e is still outside the kern, which is why the tab carries a separate
      // "length with no tension" column
      expect(p.liftsOff, isTrue);
      expect(p.minimumLengthNoTensionM, closeTo(6 * 37 / 45, 1e-9));
    });

    test('the length that bears on its whole area is 6 e', () {
      final p = fencePadPressure(
        nwKN: 45,
        mwKNm: 37,
        widthM: 0.60,
        lengthM: 6 * 37 / 45, // exactly 6 e
      );
      expect(p.eccentricityM, closeTo(p.kernLimitM, 1e-9));
      expect(p.liftsOff, isFalse);
      expect(p.qMinKPa, closeTo(0, 1e-6));
    });

    test('no load is not a number, not a zero', () {
      final p = fencePadPressure(nwKN: 0, mwKNm: 37, widthM: 0.6, lengthM: 4.6);
      expect(p.qMaxKPa.isNaN, isTrue);
    });
  });

  group('the rows', () {
    List<Check> rows({
      double qAll = 150,
      double? ext = 300,
      double? thk = 250,
      double width = 0.60,
      double length = 4.94,
    }) => fencePadChecks(
      nwKN: 45,
      mwKNm: 37,
      widthM: width,
      lengthM: length,
      qAllKPa: qAll,
      pcExtensionMm: ext,
      pcThicknessMm: thk,
    );

    test('three rows: pressure, kern, plain concrete', () {
      final r = rows();
      expect(r.length, 3);
      expect(r[0].verdict, CheckVerdict.pass);
      expect(r[0].source.kind, SourceKind.entered);
      expect(r[1].verdict, CheckVerdict.pass);
      expect(r[2].verdict, CheckVerdict.silent);
    });

    test('a pad over the allowable fails, and a lifting edge is a review', () {
      final r = rows(qAll: 20, length: 4.60);
      expect(r[0].verdict, CheckVerdict.fail);
      expect(r[1].verdict, CheckVerdict.review);
      expect(r[1].noteEn, contains('outside the kern'));
    });

    test('the plain-concrete row says the code is silent, in words', () {
      final r = rows();
      expect(r[2].source.kind, SourceKind.office);
      expect(r[2].source.reference, contains('the code is silent'));
      expect(r[2].source.reference, contains('plain concrete'));
      expect(r[2].source.isPrintedCode, isFalse);
    });

    test('an unsized layer says it was not sized rather than showing a zero', () {
      final r = rows(ext: null, thk: null);
      expect(r[2].verdict, CheckVerdict.silent);
      expect(r[2].noteEn, contains('not sized'));
    });
  });

  group('the plain-concrete layer', () {
    test('grows by the extension on each side, and keeps the thickness', () {
      final l = plainConcreteLayer(
        padWidthM: 0.6,
        padLengthM: 4.6,
        extensionMm: 300,
        thicknessMm: 250,
      );
      expect(l.widthM, closeTo(1.2, 1e-9));
      expect(l.lengthM, closeTo(5.2, 1e-9));
      expect(l.thicknessMm, 250);
    });
  });
}
