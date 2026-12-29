import 'package:engineering_units/engineering_units.dart';
import 'package:test/test.dart';

void main() {
  group('dimensions', () {
    test('force / area is stress', () {
      expect(Dimension.force / Dimension.area, Dimension.stress);
    });
    test('force * length is moment', () {
      expect(Dimension.force * Dimension.length, Dimension.moment);
    });
    test('length / length is dimensionless', () {
      expect(Dimension.length / Dimension.length, Dimension.none);
    });
  });

  group('unit conversion', () {
    test('1 kN = 1000 N', () {
      final q = Units.kilonewton.of(1);
      expect(q.si, closeTo(1000, 1e-9));
      expect(Units.newton.from(q), closeTo(1000, 1e-9));
    });
    test('1 MPa = 1 N/mm2 = 1e6 Pa', () {
      final mpa = Units.megapascal.of(30);
      expect(mpa.si, closeTo(30e6, 1e-3));
      expect(mpa.dimension, Dimension.stress);
      expect(Units.pascal.from(mpa), closeTo(30e6, 1e-3));
    });
    test('mm and m round-trip', () {
      final q = Units.millimetre.of(1500);
      expect(Units.metre.from(q), closeTo(1.5, 1e-12));
      expect(Units.millimetre.from(Units.metre.of(1.5)), closeTo(1500, 1e-9));
    });
    test('bar area 16 mm = 201.06 mm2 in m2', () {
      final a = Units.squareMillimetre.of(201.0619298);
      expect(a.si, closeTo(2.010619298e-4, 1e-15));
    });
    test('unknown symbol is rejected', () {
      expect(() => Units.bySymbol('furlong'), throwsArgumentError);
    });
  });

  group('quantity safety', () {
    test('adding different dimensions throws', () {
      expect(() => Units.newton.of(1) + Units.metre.of(1), throwsArgumentError);
    });
    test('same dimension adds in SI', () {
      final s = Units.kilonewton.of(1) + Units.newton.of(500);
      expect(Units.newton.from(s), closeTo(1500, 1e-9));
    });
    test('multiplying stress by area gives force', () {
      final f = Units.megapascal
          .of(13.4)
          .multiply(Units.squareMillimetre.of(1000));
      expect(f.dimension, Dimension.force);
      expect(Units.kilonewton.from(f), closeTo(13.4, 1e-9));
    });
    test('division by zero is refused', () {
      expect(() => Units.newton.of(1) / 0, throwsArgumentError);
    });
    test('comparing across dimensions throws', () {
      expect(
        () => Units.newton.of(1).equalsWithin(Units.metre.of(1), 0.1),
        throwsArgumentError,
      );
    });
  });

  // The three conversions the workbook makes on every page, each written as the
  // number an engineer knows: a kN·m is a million N·mm, a square metre is a
  // million square millimetres, a fourth power of a metre is 1e12 of a
  // millimetre. They are here because N·mm carried 1.0 once - the same factor
  // as N·m - and nothing in the suite noticed: every test compared a unit with
  // itself.
  group('the conversions the workbook makes', () {
    test('1 kN·m = 1e6 N·mm', () {
      final Quantity q = Units.kilonewtonMetre.of(1);
      expect(Units.newtonMillimetre.from(q), closeTo(1e6, 1e-3));
    });
    test('1 N·mm = 1e-3 N·m', () {
      expect(Units.newtonMillimetre.toSi, closeTo(1e-3, 1e-15));
      final Quantity q = Units.newtonMillimetre.of(1000);
      expect(q.si, closeTo(1.0, 1e-12));
    });
    test('1 m² = 1e6 mm²', () {
      final Quantity q = Units.squareMillimetre.of(1e6);
      expect(q.si, closeTo(1.0, 1e-12));
    });
    test('1 m⁴ = 1e12 mm⁴', () {
      final Quantity q = Units.millimetreFourth.of(1e12);
      expect(q.si, closeTo(1.0, 1e-12));
    });
  });

  // Every pair of units of one dimension, there and back: a factor that is
  // wrong in both directions passes this, so the matrix above pins the numbers
  // and this pins the symmetry.
  group('every pair round-trips', () {
    for (final Unit a in Units.all) {
      for (final Unit b in Units.all) {
        if (a.dimension != b.dimension) continue;
        test('${a.symbol} -> ${b.symbol} -> ${a.symbol}', () {
          final Quantity q = a.of(7.25);
          final Quantity back = b.of(b.from(q));
          expect(back.si, closeTo(q.si, q.si.abs() * 1e-12 + 1e-15));
          expect(back.dimension, q.dimension);
        });
      }
    }
  });

  // From the units patch the plan owner sent: the base and its powers, stated
  // as one idea rather than one unit at a time. Kept beside the conversion
  // matrix above, which is the half their patch does not cover.
  test('the metre is the base, and its powers follow from it', () {
    expect(Units.metre.of(1).si, 1.0);
    expect(Units.millimetre.of(1).si, closeTo(1e-3, 1e-18));
    expect(Units.squareMillimetre.of(1).si, closeTo(1e-6, 1e-21));
    expect(Units.millimetreFourth.of(1).si, closeTo(1e-12, 1e-27));
    expect(Units.newtonMillimetre.of(1).si, closeTo(1e-3, 1e-18));
    expect(Units.kilonewtonMetre.of(1).si, closeTo(1e3, 1e-9));
  });
}
