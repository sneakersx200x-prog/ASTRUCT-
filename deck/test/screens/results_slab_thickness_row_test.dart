// The slab thickness row prints a thickness.
//
// It printed the margin: `thickness - thicknessRequired`, 140 - 125 = 15 mm,
// under a row labelled "Slab thickness" with the unit mm. The note beside it
// printed the entered 140 correctly, and that is how the defect was caught - a
// number under a label that does not describe it reads as the thickness, and an
// engineer who sees 15 mm concludes his slab is wrong when it is the allowance
// that is 15.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/data/reference_project.dart' show referenceProject;
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/screens/results/results_data.dart';
import 'package:astruct/state/app_state.dart';

void main() {
  test('the value under "Slab thickness" is the thickness, not the margin', () {
    final Project p = referenceProject();
    final AppState app = AppState(webFonts: false)..openProject(p);
    final ResultsData data = ResultsData.read(app);
    final FamilyRow row =
        data.families.firstWhere((FamilyRow f) => f.id == 'slab_thickness');
    expect(row.computed, isTrue);
    expect(row.unit, 'mm');

    // The thickness the design settled on, from the panel the row names.
    final double? entered = p.value<num>('slab', 'thickness')?.toDouble();
    expect(row.value, greaterThan(50),
        reason: 'a slab thickness in millimetres is never 15: that is the '
            'margin over the clause, and it was printed under this label');
    if (entered != null && entered > 0) {
      expect(row.value, entered,
          reason: 'the row prints the thickness the project holds');
    }
    // And the note still carries the comparison, so the margin is not lost.
    expect(row.note, contains('the clause asks'));
    expect(row.note, isNot(contains('15.0')));
  });
}
