// The beam page colours every row and, until now, said nothing about the
// member: a beam with one red row read like a beam with none. The count on the
// page is taken from the same rows the verification tab lists, so the two
// cannot disagree.
import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/design/beam/beam_checks.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/checks_for_model.dart';
import 'package:astruct/screens/beams/beams_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the page and the tab count the same rows for a beam', () {
    final app = AppState();
    app.openProject(referenceProject());
    final reading = app.reading()!;
    final beam = reading.beams.first;
    final String name = beam.line.lineName ?? beam.line.name;

    final int onThePage = beamRowsNotPassing(beamRowsFor(beam.design, name));
    final List<ElementCheck> inTheTab = checksForModel(reading)
        .where((ElementCheck r) =>
            r.elementKey == 'Beam {0}' && r.elementCode == name)
        .toList();

    expect(inTheTab, isNotEmpty,
        reason: 'the tab lists no row for $name, so this test compares nothing');
    // The tab counts a row against the member by the same predicate the page's
    // card counts it by. The tab used to count every verdict that was not a
    // pass, so a NOT APPLICABLE row - a check whose condition is not present,
    // not a failure - was counted as one that did not pass, and the page said
    // «4 من 13 صف مش عدّيين» over a member with two such rows. The two sides now
    // read one rule; this test still compares them, and it compares them on the
    // rows that carry a judgement.
    final int inTheTabNotPassing = inTheTab
        .where((ElementCheck r) => beamRowCounts(r.check.verdict))
        .length;
    final int inTheTabCount = inTheTabNotPassing;
    expect(onThePage, inTheTabCount,
        reason: 'the page counts $onThePage and the tab $inTheTabCount for '
            '$name');
  });
}
