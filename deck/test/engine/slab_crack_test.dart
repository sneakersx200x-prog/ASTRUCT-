// The slab's crack width: the check the clause asks of every panel.
//
// cl. 4-3-2 p.4-66 and Eq [4-83] to [4-85] p.4-67 apply to a reinforced element
// with a tension face, and pages 4-66 to 4-70 carry no exemption - not for a
// slab above 160 mm, not for exposure section 3 or 4, not for a live load above
// 5, not for fy above 420. So the app makes the check on every panel.
//
// Two things are held here, and they are the two that catch a defect:
//   * a larger moment gives a WIDER crack. A sign inside Eq 4-84 or 4-85 gives
//     a slab that cracks less the harder it is loaded, and every row still
//     reads as a number.
//   * no exposure section gives NOT COMPUTED with the field named. A default
//     class would pass a slab that is over its limit.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_crack.dart';
import 'package:astruct/engine/design/slab/slab_two_way.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/input/tools/crack_width.dart';
import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/checks_for_model.dart';
import 'package:astruct/engine/results/project_reading.dart';
import 'package:astruct/state/app_state.dart';

TwoWayDesign _panel({required double wu, required double dead, required double live}) =>
    designTwoWaySolid(
      shortSpan: 4,
      longSpan: 5,
      wuKnm2: wu,
      wDeadKnm2: dead,
      wLiveKnm2: live,
      fcu: 30,
      fy: 400,
      coverMm: 20,
      barMm: 12,
      shortContinuity: 0,
      longContinuity: 0,
      thicknessOverrideMm: 140,
    )!;

void main() {
  setUpAll(() => useLanguageForSession('en'));

  test('a heavier panel cracks wider, not narrower', () {
    final TwoWayDesign light = _panel(wu: 12, dead: 9, live: 3);
    final TwoWayDesign heavy = _panel(wu: 18, dead: 13, live: 5);

    final double? lightWk =
        slabCrackResult(light, section: ExposureSection.second)?.width?.wkMm;
    final double? heavyWk =
        slabCrackResult(heavy, section: ExposureSection.second)?.width?.wkMm;

    expect(lightWk, isNotNull, reason: 'the light panel computes a width');
    expect(heavyWk, isNotNull, reason: 'the heavy panel computes a width');
    expect(heavyWk!, greaterThan(lightWk!),
        reason: 'a heavier panel cracks wider: $lightWk then $heavyWk');
  });

  test('no exposure section: not computed, and the row names the field', () {
    final TwoWayDesign d = _panel(wu: 12, dead: 9, live: 3);
    final List<Check> rows = slabCrackChecks(d, section: null, elementId: 'S1');

    expect(rows, hasLength(1));
    final Check row = rows.single;
    expect(row.id, kSlabCrackRowId);
    expect(row.verdict, CheckVerdict.notComputed,
        reason: 'no section, no limit, and the loosest class is not a default');
    expect(row.value, isNull, reason: 'a zero would compare as a number');
    expect(row.note().toLowerCase(), contains('exposure'),
        reason: 'the row names what it waits for: "${row.note()}"');
  });

  test('with a section the row carries the width and the table limit', () {
    final TwoWayDesign d = _panel(wu: 12, dead: 9, live: 3);
    final Check row =
        slabCrackChecks(d, section: ExposureSection.second, elementId: 'S1').single;

    expect(row.value, isNotNull);
    expect(row.limit, 0.20,
        reason: 'Table 4-12, section 2: w_kmax 0.20 mm');
    expect(row.unit, 'mm');
    expect(row.source.reference, '4-3-2');
    expect(row.source.page, '4-67');
  });

  test('every panel reaches the verification tab with its crack row', () {
    final AppState app = AppState(webFonts: false)..openProject(referenceProject());
    addTearDown(app.dispose);
    final ProjectReading r =
        ProjectReading.read(project: app.project!, model: app.model!);
    final int panels = r.slabs?.panels.length ?? 0;
    expect(panels, greaterThan(0), reason: 'the reference building has panels');

    final List<String> ids = checksForModel(r)
        .where((ElementCheck c) => c.check.id == kSlabCrackRowId)
        .map((ElementCheck c) => c.elementId)
        .toList();
    expect(ids, hasLength(panels),
        reason: 'one crack row per panel, in the tab, without a screen wiring '
            'it: $ids');
  });
}
