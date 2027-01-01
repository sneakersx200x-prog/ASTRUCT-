// A page whose rows share a reason prints that reason once.
//
// Twenty-four footing groups printed the same four sentences, so one fact took
// four screens and the page looked like it had far more wrong with it than it
// did. The rows are still all there - the printed row stands for them - and the
// assertion is the same shape as the header's: what is printed must account for
// what it summarises.
import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/results/checks_for_model.dart';
import 'package:astruct/screens/results/verification_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the printed rows are fewer than the rows, and the counts add up', () {
    useLanguageForSession('en');
    final AppState app = AppState(webFonts: false);
    app.openProject(referenceProject());
    addTearDown(app.dispose);
    addTearDown(clearLanguageOverride);

    final List<ElementCheck> rows = checksForModel(app.reading()!);
    final List<dynamic> groups = VerificationList.group(rows);

    // Fewer printed rows than rows: the page collapsed something.
    expect(groups.length, lessThan(rows.length),
        reason: 'nothing was grouped: ${rows.length} rows printed as '
            '${groups.length}');

    // Every row is accounted for, once.
    var accounted = 0;
    for (final dynamic g in groups) {
      accounted += g.count as int;
      expect(g.count as int, greaterThanOrEqualTo(1));
    }
    expect(accounted, rows.length,
        reason: 'the groups do not add up to the rows: $accounted against '
            '${rows.length}');

    // A group that stands for more than one row shares one sentence, and has no
    // number of its own to lose.
    for (final dynamic g in groups) {
      if ((g.count as int) < 2) continue;
      final ElementCheck first = g.first as ElementCheck;
      expect(first.check.value, isNull);
      expect(first.check.limit, isNull);
      expect(first.check.note(), isNotEmpty);
    }
  });
}
