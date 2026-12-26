import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The beam engine's two getters answer `false` when the check was never made.
///
///   bool get lateralOk => lateral?.ok ?? false;
///   bool get bearingOk => bearing?.ok ?? false;
///
/// `false` is the one value a caller must not read as a verdict: a beam whose
/// unbraced length is not held would print FAIL on a check nobody made. The
/// return types stay as they are - a return type is an API - and this guard is
/// what keeps a future screen or report from reading them as a verdict.
///
/// The engine's own lines are exempt, and the design object that carries them
/// (`beam_design.dart`) is exempt because it copies the value rather than
/// deciding on it. Everything else in lib is a reader.
void main() {
  test('no screen or report reads lateralOk / bearingOk as a verdict', () {
    final offenders = <String>[];
    final pattern = RegExp(r'\.(lateralOk|bearingOk)\b');

    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      // The engine that answers, and the object that carries the answer.
      if (f.path.endsWith('beam_engine.dart')) continue;
      if (f.path.endsWith('beam_design.dart')) continue;
      // The pile cap has its own bearingOk, computed from its own ratio, with
      // no "not checked" state behind it.
      if (f.path.endsWith('pile_cap_engine.dart')) continue;
      if (f.path.endsWith('report/pile_cap_pdf.dart')) continue;

      final src = f.readAsStringSync();
      for (final m in pattern.allMatches(src)) {
        final line = src.substring(0, m.start).split('\n').length;
        offenders.add('${f.path}:$line ${m.group(0)}');
      }
    }

    expect(
      offenders,
      isEmpty,
      reason: 'a reader of ${offenders.join(', ')} would print FAIL on a check '
          'that was never made - read the line (lateralLine / bearingLine), '
          'which says "not checked" in words',
    );
  });

  test('the engine still answers false, which is why the guard exists', () {
    // A statement of the hazard, so a reader of this file sees it: the getter
    // does not distinguish "not checked" from "over the limit".
    const source = 'lib/beam_engine.dart';
    final src = File(source).readAsStringSync();
    expect(src, contains('bool get lateralOk => lateral?.ok ?? false;'));
    expect(src, contains('bool get bearingOk => bearing?.ok ?? false;'));
  });
}
