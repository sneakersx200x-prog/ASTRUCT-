import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/text/language.dart';

import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/seismic/seismic_detailing.dart';
import 'package:astruct/screens/seismic/footing_detailing_clause.dart';

// The two densities are stated here because the engine has no default for
// them: a fixture that leaves them out is a design that refuses, and
// `results.single` would throw before any clause was read.
const FootingsConfig _config = FootingsConfig(
  qAllow: 250,
  foundingDepth: 1.5,
  fcu: 30,
  fy: 400,
  serviceRatio: 1.4,
  soilDensity: 18,
  concreteDensity: 25,
);

FootingResult _one({double? seismicAxialKN, String? lateralCase}) =>
    FootingsDesign(_config, <FootingInput>[
      FootingInput(
        code: 'F1',
        type: FootingType.interior,
        puKN: 1500,
        deadKN: 1200,
        columnBMm: 400,
        columnHMm: 400,
        mxKNm: 40,
        myKNm: 30,
        seismicAxialKN: seismicAxialKN,
        horizontalKN: lateralCase == null ? null : 120,
        lateralCaseName: lateralCase,
        overturningMomentKNm: lateralCase == null ? null : 300,
        frictionCoefficient: lateralCase == null ? null : 0.55,
        requiredSlidingFactor: lateralCase == null ? null : 1.5,
        requiredOverturningFactor: lateralCase == null ? null : 1.5,
      ),
    ]).results.single;

void main() {
  // The clause is the dictionary's now: these assertions read the Arabic side.
  setUpAll(() => useLanguageForSession('ar'));
  tearDownAll(clearLanguageOverride);
  test('6-7-5-1: the clause, its page, and what this footing answers', () {
    final DetailingClause c = footingSeismicClause(_one());
    expect(c.clause, '6-7-5-1');
    expect(c.page, 'p.6-77');
    // Item -2 is about pile bars, and a pad has none: it is not a row that
    // reads "applied" over a check nobody made.
    expect(c.items.length, 2);
    expect(c.items.map((DetailingItem i) => i.item), <String>['أ', 'ج']);
  });

  test('no seismic case: the top steel row says it cannot know', () {
    final DetailingClause c = footingSeismicClause(_one());
    final DetailingItem top =
        c.items.firstWhere((DetailingItem i) => i.item == 'ج');
    expect(top.state, DetailingState.missing);
    expect(top.note, contains('مفيش حالة زلزالية'));
    // A missing item means the clause is not met, which is what `met` says.
    expect(c.met, isFalse);
  });

  test('a column in tension from the quake is named, not assumed covered', () {
    final DetailingClause c =
        footingSeismicClause(
            _one(seismicAxialKN: -40, lateralCase: 'seismic y'),
          );
    final DetailingItem top =
        c.items.firstWhere((DetailingItem i) => i.item == 'ج');
    expect(top.state, DetailingState.missing);
    expect(top.note, contains('40.0'));
    expect(top.note, contains('مابيصممهوش'));
  });

  test('a column in compression under the quake asks for no top steel', () {
    final DetailingClause c =
        footingSeismicClause(
            _one(seismicAxialKN: 900, lateralCase: 'seismic y'),
          );
    final DetailingItem top =
        c.items.firstWhere((DetailingItem i) => i.item == 'ج');
    expect(top.state, DetailingState.applied);
    expect(top.note, contains('900.0'));
  });

  test('the dowel row carries its two lengths, and the leg it needs', () {
    final DetailingClause c = footingSeismicClause(_one());
    final DetailingItem dowel =
        c.items.firstWhere((DetailingItem i) => i.item == 'أ');
    expect(dowel.note, contains('مم'));
    // The state is one of the three, and it is decided by the numbers on the
    // row rather than set by hand.
    expect(dowel.state, isNot(DetailingState.partial));
  });
}
