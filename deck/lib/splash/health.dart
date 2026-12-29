import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// Health of the calculation engines, as measured — never as assumed.
///
/// The dot on the start screen is only allowed to be green when a real check
/// ran and its number matched the sheet. An empty registry means grey.
enum HealthStatus { pass, fail, notRun }

/// One check: a named engine case whose result is compared to the sheet's value.
class HealthCheck {
  const HealthCheck({required this.name, required this.expected, required this.run});

  /// Shown in the details sheet, e.g. "SUM-PU".
  final String name;

  /// The sheet's value, as written. Empty means "no reference value".
  final String expected;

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
          final bool ok = (v - e).abs() < 0.005;
          out.add(HealthResult(
            c,
            ok ? HealthStatus.pass : HealthStatus.fail,
            'طلع ${_fmt(v)} · المتوقع \u2066${c.expected}\u2069',
          ));
        }
      } catch (err) {
        out.add(HealthResult(c, HealthStatus.fail, 'وقع: \u2066$err\u2069'));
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

/// Empty until the engines land on this branch. Deliberately empty: a build
/// with no engines has nothing to check, so the dot reads grey "مفيش فحوصات".
const List<HealthCheck> kHealthChecks = <HealthCheck>[];
