// A footing given a number that is not a number is refused, not sized on it.
//
// `config.qAllow == null` is false for a NaN and for an Infinity: `double
// .tryParse` answers both as numbers. The pad went on to round one into its
// band spacing and threw `Unsupported operation: Infinity or NaN toInt` inside
// the design, where nothing names the field. The refusal names it, the way an
// empty field already does, and the screen prints that line.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/foundation/footing_engine.dart';

const FootingsConfig _good = FootingsConfig(
  qAllow: 250,
  foundingDepth: 1.5,
  fcu: 30,
  fy: 400,
  serviceRatio: 1.4,
  soilDensity: 18,
  concreteDensity: 25,
);

void main() {
  test('a config with every number in it refuses nothing', () {
    expect(FootingsDesign.refusalOf(_good, null), isNull);
  });

  test('a NaN bearing pressure is a refusal that names it', () {
    const FootingsConfig bad = FootingsConfig(
      qAllow: double.nan,
      foundingDepth: 1.5,
      fcu: 30,
      fy: 400,
      serviceRatio: 1.4,
      soilDensity: 18,
      concreteDensity: 25,
    );
    final String? why = FootingsDesign.refusalOf(bad, null);
    expect(why, isNotNull);
    expect(why, contains('the allowable bearing pressure is not a number'),
        reason: why);
  });

  test('an Infinity grade is a refusal that names the grade', () {
    const FootingsConfig bad = FootingsConfig(
      qAllow: 250,
      foundingDepth: 1.5,
      fcu: double.infinity,
      fy: 400,
      serviceRatio: 1.4,
      soilDensity: 18,
      concreteDensity: 25,
    );
    final String? why = FootingsDesign.refusalOf(bad, null);
    expect(why, contains('the concrete grade f_cu is not a number'), reason: why);
  });
}
