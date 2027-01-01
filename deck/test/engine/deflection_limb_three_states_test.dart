// cl. 4-3-1-2's two limbs, on the reference building's own beam lines.
//
// The clause prints L/480 (Eq 4-78) where the adjoining elements are affected by
// the deflection and L/240 (Eq 4-79) where they are not, p.4-63. Which one
// applies is the engineer's answer, so the row must do three different things:
// hold the part after the finishes to 10.4 mm, hold it to 20.8 mm, or say the
// limit is not chosen - and never pick the stricter limb in silence.
//
// The part itself is 5.1 mm on X1 in all three states: the limb changes the
// limit and never the number.
import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/checks_for_model.dart';
import 'package:astruct/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';

/// The seven beam lines the reference building has: X1..X3 and Y1..Y4.
List<ElementCheck> _beamRows(Object? answer) {
  final AppState app = AppState();
  final Project p = referenceProject();
  p.setValue('slab', 'deflectionAdjoiningAffected', answer);
  app.openProject(p);
  return checksForModel(app.reading()!)
      .where((ElementCheck r) =>
          r.check.id == 'deflection' &&
          (r.elementId.startsWith('X') || r.elementId.startsWith('Y')))
      .toList();
}

void main() {
  test('unanswered: every beam line waits, and the row names the field', () {
    final List<ElementCheck> rows = _beamRows(null);
    expect(rows.length, 7);
    for (final ElementCheck r in rows) {
      expect(r.check.verdict, CheckVerdict.notComputed, reason: r.elementId);
      expect(r.check.fillInEn, contains('adjoining elements'),
          reason: r.elementId);
      expect(r.check.noteEn, contains('its limit is not chosen'),
          reason: r.elementId);
      // Both limbs are printed, so the reader sees what he is choosing between.
      expect(r.check.noteEn, contains('L/480'), reason: r.elementId);
      expect(r.check.noteEn, contains('L/240'), reason: r.elementId);
    }
  });

  test('yes: the part after the finishes is held to L/480, Eq 4-78', () {
    final List<ElementCheck> rows = _beamRows(true);
    expect(rows.length, 7);
    for (final ElementCheck r in rows) {
      expect(r.check.noteEn, contains('(L/480, Eq 4-78)'), reason: r.elementId);
      expect(r.check.fillInEn, isEmpty, reason: r.elementId);
    }
  });

  test('no: the part after the finishes is held to L/240, Eq 4-79', () {
    final List<ElementCheck> rows = _beamRows(false);
    expect(rows.length, 7);
    for (final ElementCheck r in rows) {
      expect(r.check.noteEn, contains('(L/240, Eq 4-79)'), reason: r.elementId);
      expect(r.check.fillInEn, isEmpty, reason: r.elementId);
    }
  });

  test('the limb changes the limit and never the number', () {
    String partOf(Object? answer) {
      final ElementCheck x1 = _beamRows(answer).firstWhere(
          (ElementCheck r) => r.elementId == 'X1');
      final RegExp part = RegExp(r'finishes: ([\d.]+) mm');
      return part.firstMatch(x1.check.noteEn)!.group(1)!;
    }

    // The number itself is the section's business; what this holds is that the
    // three answers leave it alone and move only the limit beside it.
    final String open = partOf(null);
    expect(partOf(true), open);
    expect(partOf(false), open);
  });
}
