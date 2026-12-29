import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/screens/foundation/footings_screen.dart';

// The two densities: where the number comes from, and what happens when nobody
// stated it.
//
// The engine holds no default for them. A pad weighed on a density the caller
// never entered is a pad for another site, and an engine that quietly filled
// one in is how a design reads as computed while standing on a number nobody
// stated. The number the engineer sees on a fresh project is the screen's, and
// it is marked there as a reference value - declared, not invented.
void main() {
  const FootingInput column = FootingInput(
    code: 'F1',
    type: FootingType.interior,
    puKN: 1500,
    deadKN: null,
    columnBMm: 400,
    columnHMm: 400,
    mxKNm: 40,
    myKNm: 30,
  );

  test('the engine has no default density: an unstated one is refused by name',
      () {
    const FootingsConfig unstated = FootingsConfig(
      qAllow: 200,
      foundingDepth: 1.5,
      fcu: 30,
      fy: 400,
      serviceRatio: 1.45,
    );
    expect(unstated.soilDensity, isNull,
        reason: 'the engine filled in a density nobody stated');
    expect(unstated.concreteDensity, isNull);

    final FootingsDesign design =
        FootingsDesign(unstated, const <FootingInput>[column]);
    expect(design.results, isEmpty,
        reason: 'a config short of the densities designed a pad anyway');
    expect(design.refusal, contains('the soil density'));
    expect(design.refusal, contains('the concrete density'));
  });

  test('the page opens the two densities empty, and says which is missing', () {
    // On this tree the field opens on nothing: the page refuses until the
    // engineer states the density, and names it. The engine has no default
    // either, so there is no number in the design that nobody entered.
    final FootingField soil =
        kFootingFields.firstWhere((FootingField f) => f.key == 'soilDensity');
    final FootingField concrete = kFootingFields
        .firstWhere((FootingField f) => f.key == 'concreteDensity');
    expect(soil.start, isNull, reason: 'the page filled in a soil density');
    expect(concrete.start, isNull);
    expect(soil.hasDefault, isFalse);
    expect(concrete.hasDefault, isFalse);
  });

  test('a design that states the densities designs, and the numbers move', () {
    const FootingsConfig stated = FootingsConfig(
      qAllow: 200,
      foundingDepth: 1.5,
      fcu: 30,
      fy: 400,
      serviceRatio: 1.45,
      soilDensity: 18,
      concreteDensity: 25,
    );
    final FootingsDesign design =
        FootingsDesign(stated, const <FootingInput>[column]);
    expect(design.results, isNotEmpty, reason: design.refusal ?? '');
    // ignore: avoid_print
    print('STATED F1: ${design.results.first.sizeBM} x '
        '${design.results.first.sizeLM} m · net '
        '${design.results.first.netAllowable.toStringAsFixed(2)} kN/m2');

    // A heavier concrete weighs the pad more and moves the net pressure the
    // design is sized on: the density is a number in the arithmetic, not a
    // label beside it.
    const FootingsConfig heavier = FootingsConfig(
      qAllow: 200,
      foundingDepth: 1.5,
      fcu: 30,
      fy: 400,
      serviceRatio: 1.45,
      soilDensity: 18,
      concreteDensity: 30,
    );
    final FootingsDesign other =
        FootingsDesign(heavier, const <FootingInput>[column]);
    expect(other.results.first.netAllowable,
        isNot(design.results.first.netAllowable),
        reason: 'the concrete density does not reach the net pressure');
  });
}
