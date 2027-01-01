// The measurement runs, and every plate it reports comes out with numbers.
//
// tool/measure_plates.dart did not compile on 76e32e9cb, and the plate numbers
// in the register were believed to have come from it. Compiling is not running:
// the tool reaches dart:ui through the app's imports, so `dart run` on it fails
// and this test is the way it actually runs. The assertion is that the run
// produced numbers for the plates it claims to measure - not that the numbers
// are right, which is the register's job - because a measurement that produces
// nothing must fail here rather than be believed.
import 'dart:async';

import 'package:astruct/plate_kernel/plate_kernel.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../tool/measure_plates.dart' as tool;

void main() {
  test('the plate measurement runs and reports a number for every plate', () {
    final List<String> lines = <String>[];
    runZoned(
      tool.main,
      zoneSpecification: ZoneSpecification(
        print: (Zone self, ZoneDelegate parent, Zone zone, String line) =>
            lines.add(line),
      ),
    );

    expect(lines, isNotEmpty, reason: 'the measurement printed nothing');

    // Every plate the tool claims to measure, by the title it prints.
    for (final String plate in <String>['S-08', 'S-06', 'S-09', 'S-10']) {
      final List<String> forPlate =
          lines.where((String l) => l.startsWith(plate)).toList();
      expect(forPlate, isNotEmpty,
          reason: '$plate produced no line: the run measured nothing for it');
      // A measurement line carries a view count and a number after it.
      expect(
        forPlate.any((String l) => RegExp(r'\d+ views').hasMatch(l)),
        isTrue,
        reason: '$plate printed no view count: ${forPlate.first}',
      );
    }

    // Every plate the run reports gets at least one paper line, and at least
    // one of them composes. A run that printed plate titles and no numbers is
    // the failure this test exists for: compiling is not running.
    var plates = 0, usable = 0;
    for (var i = 0; i < lines.length; i++) {
      if (!RegExp(r'^S-[0-9]').hasMatch(lines[i])) continue;
      if (!lines[i].contains('views')) continue;
      plates++;
      var anyPaper = false;
      for (var j = i + 1; j < lines.length; j++) {
        final String l = lines[j];
        if (RegExp(r'^S-[0-9]').hasMatch(l)) break;
        if (!RegExp(r'^\s+A[0-4]: ').hasMatch(l)) continue;
        anyPaper = true;
        if (!l.contains('refused')) usable++;
      }
      expect(anyPaper, isTrue,
          reason: '${lines[i]} printed no paper line at all');
    }
    expect(plates, greaterThan(0), reason: 'no plate was measured');
    expect(usable, greaterThan(0),
        reason: 'every paper was refused: the run produced no measurement');

    // Every name the register carries is findable by its exact string, and
    // every name the tool asks for is one the register carries. A plate that
    // reads as unmeasured because of a lowercase letter is worse than an
    // unmeasured one - S-03a was refused as "no such plate" for exactly that.
    for (final PlateEntry p in PlateRegister.plates) {
      expect(PlateRegister.byNumber(p.number)?.number, p.number,
          reason: '${p.number} is not findable by its own name');
    }
    for (final String n in tool.kAskedPlates) {
      expect(PlateRegister.byNumber(n), isNotNull,
          reason: 'the tool asks for $n and the register does not carry it');
    }

    // The building's own sheet, from the model rather than a sample.
    expect(lines.any((String l) => l.startsWith('S-08 rows from the model:')),
        isTrue,
        reason: 'the building produced no beam rows');

    // ignore: avoid_print
    for (final String l in lines) {
      print('MEASURED $l');
    }
  });
}
