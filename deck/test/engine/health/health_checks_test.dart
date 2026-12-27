// The health dot is only worth having if it can fail. These tests hold four
// things: every check carries a number read from a workbook cell and names the
// cell it came from; the engines land on those numbers; a disagreement turns
// the dot red and prints both numbers; and an engine that returns nothing
// leaves the dot grey instead of green.

import 'package:astruct/splash/health.dart';
import 'package:flutter_test/flutter_test.dart';

HealthCheck _byName(String needle) =>
    kHealthChecks.firstWhere((HealthCheck c) => c.name.contains(needle));

void main() {
  test('every check carries a sheet value and says where it came from', () {
    expect(kHealthChecks, isNotEmpty);
    for (final HealthCheck c in kHealthChecks) {
      expect(c.expected, isNotEmpty, reason: c.name);
      expect(c.source, contains('b499pz'), reason: c.name);
      expect(c.source, contains('!'), reason: '${c.name}: no cell in the source');
    }
  });

  test('the pile cap check names 7-3-3-1 and not 2-2-2-1', () {
    final HealthCheck c = _byName('كاب خوازيق');
    // 7-3-3-1 limits the clear spacing, floor = max(φb, 1.5 × aggregate).
    // 2-2-2-1 limits the aggregate size itself to two thirds of the clear
    // spacing. Different rule, different number: a check that drifted onto the
    // wrong one would pass over a member that fails.
    expect(c.name, contains('7-3-3-1'));
    expect(c.name, isNot(contains('2-2-2-1')));
    expect(c.expected, '30.0');
    expect(c.source, contains('C270'));
  });

  test('the slab checks name Table 6-1 and their own cells', () {
    final List<HealthCheck> slabs = kHealthChecks
        .where((HealthCheck c) => c.name.contains('بلاطة'))
        .toList();
    expect(slabs.length, 4);
    for (final HealthCheck c in slabs) {
      expect(c.name, contains('جدول 6-1'));
      expect(c.source, contains('Slabs!'));
      expect(c.source, contains('25'));
    }
  });

  test('every engine lands on the workbook number', () {
    final HealthReport report = HealthReport.runAll(kHealthChecks);
    final String detail =
        report.results.map((HealthResult r) => '${r.check.name}: ${r.detail}').join(' | ');
    expect(report.status, HealthStatus.pass, reason: detail);
  });

  test('a number that does not match turns the dot red and prints both', () {
    final HealthReport report = HealthReport.runAll(<HealthCheck>[
      HealthCheck(
        name: 'probe',
        expected: '17.1',
        run: _byName('M+ قصير').run,
        source: 'probe',
        tolerance: 0.01,
      ),
    ]);
    expect(report.status, HealthStatus.fail);
    final String detail = report.results.single.detail;
    expect(detail, startsWith('طلع')); // what the engine said
    expect(detail, contains('17.08')); // the engine's number
    expect(detail, contains('المتوقع 17.1')); // the sheet's number, both on screen
  });

  test('an engine that returns nothing leaves the dot grey, never green', () {
    final HealthReport report = HealthReport.runAll(<HealthCheck>[
      HealthCheck(name: 'probe', expected: '30.0', run: () => null),
    ]);
    expect(report.status, HealthStatus.notRun);
  });
}
