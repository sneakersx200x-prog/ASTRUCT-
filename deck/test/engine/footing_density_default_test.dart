import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/foundation/footing_from_columns.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';

void main() {
  test('the densities: declared default, and null still refuses by name', () {
    // A project that never opened the two density fields: the design runs on
    // the declared defaults, so it has footings and not an empty list.
    const FootingsConfig unstated = FootingsConfig(
      qAllow: 200,
      foundingDepth: 1.5,
      fcu: 30,
      fy: 400,
      serviceRatio: 1.45,
    );
    expect(unstated.soilDensity, kSoilDensityDefault);
    expect(unstated.concreteDensity, kConcreteDensityDefault);
    final FootingsDesign probe =
        FootingsDesign(unstated, const <FootingInput>[]);
    expect(probe.missing, isEmpty, reason: probe.missing.join(', '));

    final FootingsDesign designed = FootingsDesign(unstated, <FootingInput>[
      const FootingInput(
        code: 'F1',
        type: FootingType.interior,
        puKN: 1500,
        deadKN: null,
        columnBMm: 400,
        columnHMm: 400,
        mxKNm: 40,
        myKNm: 30,
      ),
    ]);
    expect(designed.results, isNotEmpty, reason: 'no pad for an unstated density');
    // ignore: avoid_print
    print('DEFAULTS F1: ${designed.results.first.sizeBM} x '
        '${designed.results.first.sizeLM} m · '
        'net ${designed.results.first.netAllowable.toStringAsFixed(2)} kN/m2');

    // And a caller that says the density is unknown gets a refusal that names
    // it, not a design on a number nobody stated.
    const FootingsConfig unknown = FootingsConfig(
      qAllow: 200,
      foundingDepth: 1.5,
      fcu: 30,
      fy: 400,
      serviceRatio: 1.45,
      soilDensity: null,
    );
    expect(FootingsDesign(unknown, const <FootingInput>[]).missing,
        contains('the soil density'));
    final FootingsDesign none = FootingsDesign(unknown, <FootingInput>[
      const FootingInput(
        code: 'F1',
        type: FootingType.interior,
        puKN: 1500,
        deadKN: null,
        columnBMm: 400,
        columnHMm: 400,
        mxKNm: 40,
        myKNm: 30,
      ),
    ]);
    expect(none.results, isEmpty);
    expect(none.refusal, contains('the soil density'));
  });
}
