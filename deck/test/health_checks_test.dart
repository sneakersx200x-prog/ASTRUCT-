// The health dot is only worth anything if the number it compares against is
// real. The first registered check takes its expected value from the workbook
// (Pile Cap!C270 = 30.0 mm for a 20 mm aggregate and φ20 bars), so these tests
// hold three things: the value is the workbook's, the engine reaches it, and a
// wrong value actually turns the dot red.

import 'package:astruct/splash/health.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the registered check carries the workbook value', () {
    expect(kHealthChecks, isNotEmpty);
    expect(kHealthChecks.first.expected, '30.0');
  });

  test('the check names its clause and its sheet, so the number is traceable', () {
    final HealthCheck c = kHealthChecks.first;
    // 7-3-3-1 is the clear-spacing rule. 2-2-2-1 is the aggregate-size rule and
    // gives a different number; a check that drifted onto it would still pass
    // silently on the wrong member, so the name has to say which one it is.
    expect(c.name, contains('7-3-3-1'));
    expect(c.name, isNot(contains('2-2-2-1')));
    expect(c.source, contains('b499pz'));
    expect(c.source, contains('C270'));
  });

  test('the engine reaches the workbook floor for the pile cap case', () {
    final HealthReport report = HealthReport.runAll(kHealthChecks);
    final String detail = report.results
        .map((HealthResult r) => '${r.check.name}: ${r.detail}')
        .join(' | ');
    expect(report.status, HealthStatus.pass, reason: detail);
  });

  test('a value that does not match turns the dot red', () {
    final HealthReport report = HealthReport.runAll(<HealthCheck>[
      HealthCheck(name: 'probe', expected: '31.0', run: kHealthChecks.first.run),
    ]);
    expect(report.status, HealthStatus.fail);
  });

  test('a check whose engine returns nothing is not run, never a pass', () {
    final HealthReport report = HealthReport.runAll(<HealthCheck>[
      HealthCheck(name: 'probe', expected: '30.0', run: () => null),
    ]);
    expect(report.status, HealthStatus.notRun);
  });
}
