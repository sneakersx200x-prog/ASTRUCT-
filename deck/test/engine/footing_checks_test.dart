// The footing's verdicts, in the shared shape, on the engine's own sample.
//
// The engine had no test of its own before this file: the sizing iteration, the
// pressure check and the anchorage rows were all unverified, and the sizing
// carried a fifth result shape of its own.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/results/check.dart';

void main() {
  test('every footing reports six checks, each with an id', () {
    final design = sampleFootings();
    expect(design.results, isNotEmpty);
    for (final r in design.results) {
      final checks = r.toChecks();
      expect(checks.length, 6);
      expect(checks.map((c) => c.id).toSet(), {
        'footing.sizing',
        'footing.pressure',
        'footing.contact',
        'footing.anchorage',
        'footing.embedment',
        'footing.tension',
      });
      // A check that says nothing about why is not reviewable.
      for (final c in checks) {
        expect(c.source.reference, isNotEmpty);
        expect(c.nameEn, isNotEmpty);
        expect(c.nameAr, isNotEmpty);
      }
    }
  });

  test('the sample settles, and says how many passes it took', () {
    final design = sampleFootings();
    final r = design.results.first;
    expect(r.sizingConverged, isTrue);
    expect(r.sizingPasses, greaterThanOrEqualTo(1));
    final sizing = r.toChecks().firstWhere((c) => c.id == 'footing.sizing');
    expect(sizing.verdict, CheckVerdict.pass);
    expect(sizing.value, r.sizingPasses.toDouble());
  });

  test('a config that does not iterate reports the sizing as not computed',
      () {
    // The same sample, sized on the assumed thickness and never revisited: the
    // row must not claim a pass it did not make.
    final design = sampleFootings(
      const FootingsConfig(
        qAllow: 250,
        foundingDepth: 1.5,
        fcu: 30,
        fy: 400,
        serviceRatio: 1.44496908375492,
        iterateSizing: false,
      ),
    );
    final r = design.results.first;
    expect(r.sizingIterated, isFalse);
    final sizing = r.toChecks().firstWhere((c) => c.id == 'footing.sizing');
    expect(sizing.verdict, CheckVerdict.notComputed);
    expect(sizing.noteEn, contains('not iterated'));
  });

  test('a sizing that never settles reports REVIEW, not a pass', () {
    // A load far past a soil that can barely carry anything: every pass adopts
    // a thicker footing, the allowable drops with the thickness, and the loop
    // runs out of passes. Without a case like this the convergence flag is a
    // check that cannot fail - the footing's own thicknessOk.
    final design = sampleFootings(
      const FootingsConfig(
        qAllow: 40,
        foundingDepth: 1.5,
        fcu: 30,
        fy: 400,
        serviceRatio: 1.44496908375492,
      ),
    );
    final r = design.results.first;
    expect(r.sizingConverged, isFalse);
    final sizing = r.toChecks().firstWhere((c) => c.id == 'footing.sizing');
    expect(sizing.verdict, CheckVerdict.review);
    expect(sizing.noteEn, contains('did not settle'));
  });

  test('a pressure over the allowable fails, and the row says by how much',
      () {
    // A quarter of the allowable: every footing in the sample is now over it.
    final tight = const FootingsConfig(
      qAllow: 62.5,
      foundingDepth: 1.5,
      fcu: 30,
      fy: 400,
      serviceRatio: 1.44496908375492,
    );
    final design = sampleFootings(tight);
    final r = design.results.first;
    final pressure = r.toChecks().firstWhere((c) => c.id == 'footing.pressure');
    expect(pressure.verdict, CheckVerdict.fail);
    expect(pressure.value, greaterThan(1.0));
    expect(pressure.limit, 1.0);
  });
}
