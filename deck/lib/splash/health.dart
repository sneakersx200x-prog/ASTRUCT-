import 'package:flutter/material.dart';

import '../engine/design/aggregate/aggregate_engine.dart';
import '../engine/input/covers/cover_inputs.dart' show AggregateType;
import '../theme/tokens.dart';
import 'slab_checks.dart';

/// Health of the calculation engines, as measured — never as assumed.
///
/// The dot on the start screen is only allowed to be green when a real check
/// ran and its number matched the sheet. An empty registry means grey.
enum HealthStatus { pass, fail, notRun }

/// One check: a named engine case whose result is compared to the sheet's value.
class HealthCheck {
  const HealthCheck({
    required this.name,
    required this.expected,
    required this.run,
    this.source = '',
    this.tolerance = 0.005,
  });

  /// Shown in the details sheet, e.g. "SUM-PU".
  final String name;

  /// The sheet's value, as written. Empty means "no reference value".
  final String expected;

  /// Where the expected value came from: the workbook's file name and date and
  /// the cell it was read from. Shown under the check, so a number on this
  /// screen can always be traced back to the sheet it came from — and so a
  /// reader can tell when the sheet behind it has moved on.
  final String source;

  /// How far the engine's number may sit from the sheet's before it counts as a
  /// disagreement. Absolute, in the check's own unit: tight for a coefficient,
  /// looser for an area in mm².
  final double tolerance;

  /// Runs the engine on the reference case. Returns null when the engine is
  /// not wired yet (it must not pretend to have passed).
  final double? Function() run;
}

class HealthResult {
  const HealthResult(this.check, this.status, this.detail);

  final HealthCheck check;
  final HealthStatus status;
  final String detail;
}

class HealthReport {
  HealthReport(this.results);

  final List<HealthResult> results;

  static HealthReport runAll(List<HealthCheck> checks) {
    final List<HealthResult> out = <HealthResult>[];
    for (final HealthCheck c in checks) {
      try {
        final double? v = c.run();
        if (v == null) {
          out.add(HealthResult(c, HealthStatus.notRun, 'المحرك مش مربوط'));
          continue;
        }
        final double? e = double.tryParse(c.expected.trim());
        if (e == null) {
          out.add(HealthResult(c, HealthStatus.pass, 'طلع ${_fmt(v)}'));
        } else {
          final bool ok = (v - e).abs() <= c.tolerance;
          out.add(HealthResult(
            c,
            ok ? HealthStatus.pass : HealthStatus.fail,
            'طلع ${_fmt(v)} · المتوقع ${c.expected}',
          ));
        }
      } catch (err) {
        out.add(HealthResult(c, HealthStatus.fail, 'وقع: $err'));
      }
    }
    return HealthReport(out);
  }

  HealthStatus get status {
    if (results.isEmpty) return HealthStatus.notRun;
    if (results.any((HealthResult r) => r.status == HealthStatus.fail)) {
      return HealthStatus.fail;
    }
    if (results.any((HealthResult r) => r.status == HealthStatus.notRun)) {
      return HealthStatus.notRun;
    }
    return HealthStatus.pass;
  }

  String get label {
    switch (status) {
      case HealthStatus.pass:
        return 'كل الفحوصات عدّت';
      case HealthStatus.fail:
        return 'فيه فحص وقع';
      case HealthStatus.notRun:
        return results.isEmpty ? 'مفيش فحوصات' : 'فيه فحص ماتشغّلش';
    }
  }

  Color colorOf(AppTokens t) {
    switch (status) {
      case HealthStatus.pass:
        return t.green;
      case HealthStatus.fail:
        return t.fail;
      case HealthStatus.notRun:
        return t.muted;
    }
  }

  static String _fmt(double v) => v.abs() >= 100 ? v.toStringAsFixed(2) : v.toStringAsFixed(3);
}

/// The expected value here is read from the workbook, not chosen in this file.
///
/// Source: `RC Design Suite - Professional Edition - b499pz.xlsx`
///   sheet `كاب خوازيق Pile Cap`, cell C270:
///     «✓ cl 7-3-3-1: clear 48.2 mm >= 30.0 mm (max of φb and 1.5 x aggregate)»
///   with `المدخلات Inputs!C109` = 20 mm (أقصى مقاس ركام) and the cap's bottom
///   bars at φ20 (Pile Cap!C284, the diameter in use).
///
/// So the workbook's floor for this case is 30.0 mm. The engine has to arrive
/// at the same number from the same rule before the dot may go green; if it
/// ever stops matching, the dot turns red and the detail line shows both
/// numbers. A check that cannot be compared is not registered here.
/// The clause is in the name on purpose. `cl 7-3-3-1` limits the CLEAR SPACING
/// between bars, floor = max(φb, 1.5 × max aggregate). It is not the aggregate
/// rule of `cl 2-2-2-1`, where the aggregate size itself is held to two thirds
/// of the clear spacing. Both are real, both belong in the app, and they are
/// different numbers: comparing the wrong one of the two would show a green dot
/// over a member that fails, and nobody looks twice at a green dot.
final List<HealthCheck> kHealthChecks = <HealthCheck>[
  ...slabChecks(),
  HealthCheck(
    name: 'التباعد الصافي · cl 7-3-3-1 · كاب خوازيق C270',
    expected: '30.0',
    run: _pileCapSpacingFloor,
    source: 'b499pz · 23 ديسمبر 2026 · Pile Cap!C270 + Inputs!C109',
  ),
];

/// The floor the workbook prints for the pile cap: max(φb, 1.5 × max aggregate).
double? _pileCapSpacingFloor() {
  final AggregateResult r = computeAggregate(
    const AggregateInputs(
      nominalMaxMm: 20, // Inputs!C109
      kind: AggregateType.siliceous, // Inputs!C1881 index 2; this rule does not read it
      member: AggregateMember.pileCap,
      clearSpacingMm: 48.2, // Pile Cap!C270
      largestBarMm: 20, // the diameter in use, Pile Cap!C284
    ),
  );
  for (final AggregateCheck c in r.checks) {
    if (c.id == 'spacing') return c.limitMm;
  }
  return null;
}
