// The stair is an element of the verification tab.
//
// It was designed, detailed and scheduled, and the tab carried 325 rows of
// footing, column, beam and slab and not one of the stair. A building whose
// stair does not fit its opening produced no rows at all, so a tab with no stair
// row read as a building whose stair had passed.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/checks_for_model.dart';
import 'package:astruct/engine/results/project_reading.dart';
import 'package:astruct/state/app_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the stair reaches the tab, with the checks it made', () {
    final Project p = referenceProject();
    final AppState s = AppState(webFonts: false)..openProject(p);
    final ProjectReading r = ProjectReading.read(project: p, model: s.model!);
    final List<ElementCheck> stairRows = checksForModel(r)
        .where((ElementCheck e) => e.elementKey == 'Stair {0}')
        .toList();
    expect(
      stairRows,
      isNotEmpty,
      reason: 'the stair was designed and had no row in the tab',
    );
    // Most rows carry the two numbers they compared. The stair's qualitative
    // rows (a restraint, a support) compare words instead, which is why the
    // engine marks them: a row that prints one number under a rule it does not
    // belong to is worse than one that prints the two things it weighed.
    final int numeric = stairRows
        .where((ElementCheck e) =>
            e.check.valueText.isNotEmpty && e.check.limitText.isNotEmpty)
        .length;
    expect(numeric, greaterThanOrEqualTo(3),
        reason: 'the stair\'s numeric checks lost their numbers on the way in');
    // The building's stair fails one of its own checks - nineteen risers where
    // the flight allows fourteen - and the tab says so instead of staying
    // silent, which is what it did when the stair was not carried at all.
    expect(
      stairRows.any((ElementCheck e) => e.check.verdict == CheckVerdict.fail),
      isTrue,
      reason: 'the stair has a failing check the tab never showed',
    );
  });

  test('the element kinds the tab carries now include the stair', () {
    final Project p = referenceProject();
    final AppState s = AppState(webFonts: false)..openProject(p);
    final ProjectReading r = ProjectReading.read(project: p, model: s.model!);
    final Set<String> kinds = checksForModel(r)
        .map((ElementCheck e) => e.elementKey)
        .toSet();
    expect(kinds, contains('Stair {0}'));
  });
}
