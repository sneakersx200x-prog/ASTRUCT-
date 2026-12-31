// The clause's spacing ceiling on the column, on the page's rows.
//
// cl 6-4-7 item ب holds the steel the 250 mm spacing forces to 4 % / 5 % / 6 % /
// 8 % by the column's place in the frame. The engine computed it
// (`steelOverClauseCeiling`) and nothing read it, so a column the clause
// refuses read as a column that passes - the row for the section's own ceiling
// was there, and it is a different ceiling.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/design/column/column_checks.dart';
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/columns_config_of.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/state/app_state.dart';

void main() {
  setUpAll(() => useLanguageForSession('en'));

  test('every column carries the spacing ceiling, with the engine numbers', () {
    final AppState app = AppState(webFonts: false)..openProject(referenceProject());
    addTearDown(app.dispose);
    final ColumnsConfig cfg = columnsConfigOf(
      model: app.model,
      project: app.project!,
      fcu: 30,
      fy: 420,
    );
    final ColumnsDesign design = app.columnsDesignFor(cfg)!;
    expect(design.groups, isNotEmpty, reason: 'the reference building designs');

    var seen = 0;
    for (final ColumnGroupResult g in design.groups) {
      final Iterable<ColumnCheck> rows =
          columnChecks(g, lambdaLimit: cfg.lambdaLimit ?? 0)
              .where((ColumnCheck c) => c.id == 'steel_clause_ceiling');
      expect(rows, hasLength(1),
          reason: 'one row per column for the spacing ceiling: ${g.code}');
      final ColumnCheck row = rows.single;
      expect(row.value, closeTo(g.steelPct, 1e-9),
          reason: 'the row carries the ratio the design computed');
      expect(row.limit, closeTo(g.steelClauseCeilingPct, 1e-9),
          reason: 'and the ceiling the clause prints for this column');
      // The verdict is the engine's own answer, not a second comparison.
      expect(row.verdict,
          g.steelOverClauseCeiling ? CheckVerdict.fail : CheckVerdict.pass,
          reason: 'the row and steelOverClauseCeiling cannot disagree: ${g.code}');
      seen++;
    }
    expect(seen, greaterThan(0), reason: 'no group was examined');
  });
}
