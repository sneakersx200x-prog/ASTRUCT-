// The element-checks row counts what the engine decided, not what it skipped.
//
// The row counted every verdict that was not `notComputed`. On the reference
// project that printed 381 of 412, and 50 of those 381 were rows nobody
// decided: 39 `notApplicable` - the engine saying this check is not this
// element's - and 11 `review`, a question waiting for the engineer. A figure
// that counts a skipped row as a check that passed is the same defect as a zero
// standing for "not measured", one level up: the reader sees a building whose
// checks all ran, and they did not.
//
// And a failure was invisible: the row printed its number and said nothing
// about the check that failed, so a building with one failed check read exactly
// like a building with none.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/data/reference_project.dart' show referenceProject;
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/checks_for_model.dart';
import 'package:astruct/screens/results/results_data.dart';
import 'package:astruct/state/app_state.dart';

Project _project() {
  final Project p = referenceProject();
  p.setValue('cover', 'slab', 25.0);
  return p;
}

void main() {
  test('the figure is the checks the engine decided, and a skip is not one',
      () {
    final Project p = _project();
    final AppState app = AppState(webFonts: false)..openProject(p);
    final List<ElementCheck> checks = checksForModel(app.reading()!);
    final FamilyRow row = ResultsData.read(app)
        .families
        .firstWhere((FamilyRow f) => f.id == 'element_checks');

    final int pass = checks
        .where((ElementCheck c) => c.check.verdict == CheckVerdict.pass)
        .length;
    final int fail = checks
        .where((ElementCheck c) => c.check.verdict == CheckVerdict.fail)
        .length;
    final int notApplicable = checks
        .where((ElementCheck c) => c.check.verdict == CheckVerdict.notApplicable)
        .length;
    final int review = checks
        .where((ElementCheck c) => c.check.verdict == CheckVerdict.review)
        .length;

    expect(row.value, (pass + fail).toDouble(),
        reason: 'the figure is the decided checks: pass plus fail');
    expect(row.note, contains('${checks.length}'),
        reason: 'the note carries the total the figure is out of');

    // The two states that were counted before and are not checks. If this
    // building has none of them the assertion below is vacuous, so it is stated
    // with the count it relies on.
    if (notApplicable > 0) {
      expect(row.value, isNot((checks.length - notApplicable).toDouble()),
          reason: 'a notApplicable row is not a check that ran');
      expect(row.note, contains('not applicable'),
          reason: 'and it is named under the figure instead of counted');
    }
    if (review > 0) {
      expect(row.note, contains('to review'),
          reason: 'a review is a question, and the note says so');
    }
  });

  test('a failed check makes the row say so, in the state and in the note', () {
    final Project p = _project();
    final AppState app = AppState(webFonts: false)..openProject(p);
    final List<ElementCheck> checks = checksForModel(app.reading()!);
    final int fail = checks
        .where((ElementCheck c) => c.check.verdict == CheckVerdict.fail)
        .length;
    final FamilyRow row = ResultsData.read(app)
        .families
        .firstWhere((FamilyRow f) => f.id == 'element_checks');

    if (fail == 0) {
      // Stated, not skipped: the row must not claim a failure it does not have.
      expect(row.state, isNot(FamilyState.fail));
      expect(row.note, isNot(contains('failed')));
      return;
    }
    expect(row.state, FamilyState.fail,
        reason: 'a row that prints a figure and hides its one failure reads '
            'as a pass');
    expect(row.note, contains('$fail failed'));
    expect(row.value, isNotNull);
  });
}
