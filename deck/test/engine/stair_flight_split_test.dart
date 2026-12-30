// A stair between two floors is split into flights, and the split is the
// solver's job, not the engineer's.
//
// The solver laid a 3.20 m storey out as ONE straight flight of nineteen risers
// and then the check failed it: the app built a non-compliant stair and
// complained about it. Above fourteen risers the straight arrangement is not
// offered at all, and the dog-leg carries a landing and is.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/design/stair/stair_space.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/results/checks_for_model.dart';
import 'package:astruct/engine/results/project_reading.dart';
import 'package:astruct/state/app_state.dart';

ProjectReading _read() {
  final Project p = referenceProject();
  final AppState s = AppState(webFonts: false)..openProject(p);
  return ProjectReading.read(project: p, model: s.model!);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a storey over fourteen risers is split, not refused', () {
    final ProjectReading r = _read();
    final StairSpaceResult space = r.stairDetail!.space;
    expect(space.totalRisers, greaterThan(14));
    expect(space.layout, StairLayout.dogLeg,
        reason: 'a straight flight above the limit is a stair the app built '
            'and then failed');
    expect(space.risersPerFlight.length, greaterThan(1));
    // Evenly: no flight differs from another by more than one riser.
    final int longest = space.risersPerFlight.reduce(
      (int a, int b) => a > b ? a : b,
    );
    final int shortest = space.risersPerFlight.reduce(
      (int a, int b) => a < b ? a : b,
    );
    expect(longest - shortest, lessThanOrEqualTo(1));
    expect(longest, lessThanOrEqualTo(StairRules.risersPerFlightMax.value));
  });

  test('the row names the flights, not the total', () {
    final ProjectReading r = _read();
    final ElementCheck row = checksForModel(r).firstWhere(
      (ElementCheck e) =>
          e.elementKey == 'Stair {0}' && e.check.nameKey.contains('Risers'),
    );
    expect(row.check.verdict.name, 'pass');
    expect(row.check.valueText, contains('flights'));
    expect(row.check.valueText, isNot(contains('19')));
  });
}
