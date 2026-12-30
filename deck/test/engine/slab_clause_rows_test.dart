// Item أ of 6-2-1-3-4 on the verification tab: the spacing, the share between
// the directions, and the count. The page card carried all three and the tab
// carried none of them, so a panel whose bars were drawn at 250 mm read green
// in the one place a reader looks for a verdict.
//
// The numbers are read off the design of the reference building's own panel S1,
// through the app's own project path - not a model built by hand.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/checks_for_model.dart';
import 'package:astruct/engine/results/project_reading.dart';
import 'package:astruct/state/app_state.dart';

List<Check> _slabRows(Project p, String panelId) {
  final AppState s = AppState(webFonts: false)..openProject(p);
  final ProjectReading r = ProjectReading.read(project: p, model: s.model!);
  return checksForModel(r)
      .where(
        (ElementCheck e) => e.elementKey == 'Slab {0}' && e.elementId == panelId,
      )
      .map((ElementCheck e) => e.check)
      .toList();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the tab carries the spacing, the share and the count of item أ of '
      '6-2-1-3-4', () {
    final List<Check> rows = _slabRows(referenceProject(), 'S1');
    final Map<String, Check> byId = <String, Check>{
      for (final Check c in rows) c.id: c,
    };
    expect(
      byId.keys,
      containsAll(<String>[
        'two_way_max_spacing',
        'secondary_share',
        'main_bar_count',
      ]),
      reason: 'the three rows of item أ were on the page card only',
    );
    // The design's own bars, not a number written here: 175 mm in the short
    // direction against the 200 the clause allows.
    final Check spacing = byId['two_way_max_spacing']!;
    expect(spacing.verdict, CheckVerdict.pass);
    expect(spacing.limit, 200);
    expect(spacing.value, greaterThan(0));
    // The weaker direction against the stronger one.
    final Check share = byId['secondary_share']!;
    expect(share.verdict, CheckVerdict.pass);
    expect(share.limit, 0.25);
    expect(share.value, greaterThanOrEqualTo(0.25));
    // The bar the app chose for each area, with what it provides: an area with
    // no bar on it is steel that is not on the drawing, and a refusal prints
    // its shortfall rather than an empty list.
    final Check bar = byId['bar_choice']!;
    expect(bar.verdict, CheckVerdict.pass);
    expect(bar.noteEn, contains('chosen'));
    expect(bar.noteEn, contains('@'));
    expect(bar.noteEn, contains('provided'));
    // The same 200 mm counted: 1000 / 200 is five.
    final Check count = byId['main_bar_count']!;
    expect(count.verdict, CheckVerdict.pass);
    expect(count.limit, 5);
    expect(count.value, greaterThanOrEqualTo(5));
  });

  test('a 180 mm panel reaches item 9, and the row names the mesh it wants', () {
    // The reference building's panels are 140 mm, under the clause's 160, so
    // item 9 is NOT APPLICABLE on it and never executes. A row that never
    // executes is a row that is not there: this project is the same building
    // with its slab at 180 mm, which is the thickness the clause was written
    // for.
    final Project p = referenceProject();
    p.setValue('slab', 'thickness', 180);
    p.setValue('model', 'slabThicknessM', 0.18);
    final List<Check> rows = _slabRows(p, 'S1');
    final List<Check> mesh = rows
        .where((Check c) => c.id.startsWith('top_mesh'))
        .toList();
    expect(mesh.length, 2, reason: 'one row a direction');
    for (final Check c in mesh) {
      expect(
        c.verdict,
        isNot(CheckVerdict.notApplicable),
        reason: '180 mm is above the 160 mm the clause starts at',
      );
      expect(c.limit, greaterThan(0));
      // 20 per cent of the main steel in that direction, which is the greater
      // of the two floors the clause holds.
      expect(c.value, isNotNull);
    }
  });
}
