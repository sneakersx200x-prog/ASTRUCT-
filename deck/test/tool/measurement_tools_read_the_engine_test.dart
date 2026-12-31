// A measuring tool reads the number the engine printed, and never re-derives it.
//
// The register and the plate tool each carried their own `(area / (pi d^2/4))`
// with `.round()` and a floor of one bar, while the engine's rule is
// `max(2, ceil())`. A requirement of 3.4 bars is 4 on the drawing and was 3 in
// the register, and half a bar is 2 on the drawing and was 1. A register that
// measures less steel than the sheet carries is worse than no register, and the
// defect it produces reads as a change in the design: muLimTop and asMinTop
// moved when the bar rule moved, and the measurement said the design had.
//
// This guard is the part that keeps the next tool honest: a measurement file may
// not carry the area arithmetic and may not round a bar count to nearest.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// A measurement file: everything under tool/, and any test whose name says it
/// measures rather than verifies.
List<File> _measurementFiles() {
  final List<File> out = <File>[];
  for (final String dir in <String>['tool', 'test']) {
    final Directory d = Directory(dir);
    if (!d.existsSync()) continue;
    for (final FileSystemEntity e in d.listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      final String name = e.path.split('/').last;
      final bool measurement = dir == 'tool' ||
          name.contains('probe') ||
          name.contains('measured_register');
      if (measurement) out.add(e);
    }
  }
  return out;
}

void main() {
  test('no measuring tool computes a bar area itself', () {
    final RegExp areaArithmetic =
        RegExp(r'(3\.141592653589793|math\.pi)\s*\*\s*\w+\s*\*\s*\w+\s*/\s*4');
    final List<String> offenders = <String>[];
    for (final File f in _measurementFiles()) {
      for (final String line in f.readAsLinesSync()) {
        final String code = line.trimLeft();
        if (code.startsWith('//')) continue;
        if (areaArithmetic.hasMatch(line)) {
          offenders.add('${f.path}: ${line.trim()}');
        }
      }
    }
    expect(offenders, isEmpty,
        reason: 'a measuring tool carries the bar-area arithmetic:\n'
            '${offenders.join('\n')}\n'
            'read the engine: barCountFor / printedBarAreaMm2 / beamBarLayout');
  });

  test('no measuring tool rounds a bar count to nearest', () {
    // The engine rounds UP and holds a floor of two. `.round()` on an area is
    // the count of a design nobody made.
    final RegExp roundOnArea =
        RegExp(r'(areaMm2|area)\s*/\s*\w+\s*\)\s*\.round\(\)|'
            r'\.round\(\)\s*;?\s*$');
    final List<String> offenders = <String>[];
    for (final File f in _measurementFiles()) {
      final List<String> lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final String code = lines[i].trimLeft();
        if (code.startsWith('//')) continue;
        if (!lines[i].contains('.round()')) continue;
        // A bar count is the only thing this guard is about: the line has to be
        // about a bar, an area or a count, not a paper size or a millimetre.
        final bool aboutBars = RegExp(r'bar|area|count', caseSensitive: false)
            .hasMatch(lines[i]);
        if (aboutBars && roundOnArea.hasMatch(lines[i])) {
          offenders.add('${f.path}:${i + 1}: ${lines[i].trim()}');
        }
      }
    }
    expect(offenders, isEmpty,
        reason: 'a measuring tool rounds a bar count to nearest:\n'
            '${offenders.join('\n')}\n'
            'the engine counts with barCountFor, which rounds up and holds two');
  });
}
