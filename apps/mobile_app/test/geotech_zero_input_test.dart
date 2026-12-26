import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/geotech_engine.dart';

/// The geotech screen sends 0 for an emptied cell, and 0 is that screen's
/// "not entered" - not a value.
///
/// The two `double.tryParse(...) ?? 0` calls in the fields are the reason this
/// test exists: a zero that reaches an engine as a number would make a verdict
/// about a foundation nobody described. What is proved here is that the engine
/// refuses on the zero rather than designing on it, which is what makes the
/// screen's convention safe.
void main() {
  Borehole hole({double qAll = 150, double cu = 50}) => Borehole(
    id: 'BH1',
    xM: 0,
    yM: 0,
    gwtDepthM: 3,
    groundLevelM: 0,
    layers: [
      SoilLayer(
        kind: SoilKind.clay,
        sptN: 20,
        cuKpa: cu,
        phiDeg: 30,
        gammaKnm3: 18,
        qAllKpa: qAll,
        fromM: 0,
        toM: 20,
      ),
    ],
  );

  test('no founding level: the recommendation is refused, not made on zero', () {
    final r = recommendFoundation(
      FoundationInputs(
        boreholes: [hole()],
        foundingDepthM: 0,
        allowableBearingKpa: 150,
      ),
    );
    expect(r, isNull);
  });

  test('a founding level with no soil under it is refused too', () {
    final r = recommendFoundation(
      FoundationInputs(
        boreholes: [hole()],
        foundingDepthM: 25, // below the only layer, which stops at 20 m
        allowableBearingKpa: 150,
      ),
    );
    expect(r, isNull);
  });

  test('the sample boreholes are not a recommendation', () {
    final r = recommendFoundation(
      FoundationInputs(
        boreholes: [
          Borehole(
            id: 'sample',
            xM: 0,
            yM: 0,
            gwtDepthM: 3,
            groundLevelM: 0,
            isSample: true,
            layers: [
              SoilLayer(
                kind: SoilKind.clay,
                sptN: 10,
                cuKpa: 0,
                phiDeg: 30,
                gammaKnm3: 18,
                qAllKpa: 0,
                fromM: 0,
                toM: 20,
              ),
            ],
          ),
        ],
        foundingDepthM: 2,
        allowableBearingKpa: 150,
      ),
    );
    expect(r, isNull);
  });

  test('a stated foundation is recommended, so the refusals above are not a wall', () {
    final r = recommendFoundation(
      FoundationInputs(
        boreholes: [hole()],
        foundingDepthM: 2,
        allowableBearingKpa: 150,
      ),
    );
    expect(r, isNotNull);
    expect(r!.reasons, isNotEmpty);
  });
}
