// One mesh, three readers: the drawing, the bar table and the check row.
//
// The plate drew Ø8@200 both ways while the board printed «الشrinkage…» as
// `not computed` with a dash where the area goes, because the check row passed
// `PlacedSteel.none` by hand and the mesh was worked out somewhere else. Two
// computations of one layer is how a drawing and a verdict disagree without
// either of them being wrong on its own.
//
// What this measures: the row the board prints carries the area the drawing
// places, the clause's requirement is the same number on both, and a slab on
// grade takes 6-7-4-3's five-bar floor rather than the suspended slab's 0.15 %.
import 'package:astruct/data/reference_project.dart' show referenceProject;
import 'package:astruct/engine/design/shrinkage/shrinkage_steel.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/checks_for_model.dart';
import 'package:astruct/engine/results/project_reading.dart';
import 'package:astruct/plate_kernel/plate_kernel.dart' hide referenceProject;
import 'package:astruct/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';

Check _shrinkageRow(Project p, String panelId) {
  final AppState s = AppState(webFonts: false)..openProject(p);
  final ProjectReading r = ProjectReading.read(project: p, model: s.model!);
  return checksForModel(r)
      .where((ElementCheck e) =>
          e.elementKey == 'Slab {0}' &&
          e.elementId == panelId &&
          e.check.id == 'shrinkage')
      .map((ElementCheck e) => e.check)
      .single;
}

List<SlabBarLine> _meshOf(Project p, String panelId, {bool onGround = false}) {
  final AppState s = AppState(webFonts: false)..openProject(p);
  final List<SlabRow> rows = slabRowsFromModel(s.model!, onGround: onGround);
  final SlabRow row = rows.firstWhere((SlabRow r) => r.mark == panelId);
  return row.bars.where((SlabBarLine b) => b.isShrinkage).toList();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the board prints the area the drawing places, not a dash', () {
    final Project p = referenceProject();
    final Check c = _shrinkageRow(p, 'S1');
    expect(
      c.verdict,
      isNot(CheckVerdict.notComputed),
      reason: 'the mesh is placed on the drawing, so the row has an area',
    );
    expect(c.value, isNotNull);
    expect(c.limit, isNotNull);
    expect(c.value! >= c.limit! - 1e-9, isTrue,
        reason: 'placed ${c.value} against the ${c.limit} the clause asks');
    expect(c.verdict, CheckVerdict.pass);
  });

  test('the drawing and the check row are one mesh', () {
    final Project p = referenceProject();
    final List<SlabBarLine> mesh = _meshOf(p, 'S1');
    expect(mesh.length, 2, reason: 'one line each way');
    expect(mesh.map((SlabBarLine b) => b.direction).toSet(), <String>{'x', 'y'});
    final Check c = _shrinkageRow(p, 'S1');
    expect(c.value, closeTo(mesh.first.providedMm2PerMetre!, 1e-9),
        reason: 'the row reads the drawn area, it does not work it out again');
    expect(c.limit, closeTo(mesh.first.requiredMm2PerMetre!, 1e-9),
        reason: 'one requirement for the drawing and the verdict');
  });

  test('a slab on grade takes 6-7-4-3: the five-bar floor governs', () {
    final Project p = referenceProject();
    final List<SlabBarLine> ground = _meshOf(p, 'S1', onGround: true);
    expect(ground.length, 2);
    // 6-7-4-3's floor is five 10 mm bars a metre, 392.7 mm2. Ø8@200 places
    // 251.3, so the bar has to grow: the mesh is the same function's answer on
    // the ground clause, not the suspended one's.
    expect(ground.first.requiredMm2PerMetre,
        closeTo(kFiveBars10PerMetreMm2, 1e-9));
    expect(ground.first.providedMm2PerMetre,
        greaterThanOrEqualTo(kFiveBars10PerMetreMm2 - 1e-9));
    expect(ground.first.diameterMm, greaterThan(8));
    // And the row on the board is that bar's area, not the suspended mesh's.
    final Check c = _shrinkageRow(p, 'S1');
    expect(c.value, isNot(closeTo(ground.first.providedMm2PerMetre!, 1e-6)),
        reason: 'the reference project is a suspended slab');
  });
}
