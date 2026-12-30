// One axis: the exposure section is the project's, and every member's cover is
// computed from it.
//
// The ribbed slab took the typed number alone and the pile cap took a 75 mm
// written in the code, so two members of one building could be detailed with
// the cover of a different environment than the section the project chose.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/foundation/pile_cap_from_model.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/slab/slab_ribbed_for_model.dart';
import 'package:astruct/engine/input/loads/load_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

Project _ribbed({num? cover = 25, num fcu = 25, String? section}) {
  final Project p = Project(name: 'بلاطة مفرغة');
  p.put(StorageKey.slabFcu, fcu);
  p.put(StorageKey.slabFy, 420);
  if (cover != null) p.put(StorageKey.coverSlab, cover);
  p.put(StorageKey.slabBarDia, 12);
  p.put(StorageKey.slabThickness, 300);
  p.put(StorageKey.slabRibSpacingMm, 500);
  p.put(StorageKey.slabRibWidthMm, 120);
  p.put(StorageKey.slabToppingMm, 60);
  p.put(StorageKey.slabRibDepthMm, 300);
  p.put(StorageKey.slabToppingBarMm, 10);
  p.put(StorageKey.slabType, 1);
  if (section != null) p.put(StorageKey.coverCrackSection, section);
  return p;
}

BuildingModel _model(Project p) => BuildingModel.forTests(
      xSpans: const <double>[4],
      ySpans: const <double>[5],
      floors: 1,
      slabThicknessM: 0.30,
      loads: const LoadModel(
        slabThicknessM: 0.30,
        concreteKnm3: 25,
        sdlKnm2: 7.0,
        liveKnm2: 4.0,
        deadFactor: 1.4,
        liveFactor: 1.6,
        wallKnm2: 0,
        wallHeightM: 0,
      ),
      inputs: ProjectInputs(project: p),
    );

void main() {
  test('a ribbed slab takes its cover from the project exposure section',
      () {
    // Typed 25 mm is جدول (٤-١٣) for section 1 only. At f_cu 25 the
    // walls-and-solid-slabs column gives 30 mm for section 3, and the ribbed
    // panel used to be detailed at the typed 25 with no table and no fire.
    final RibbedPanels panels =
        ribbedPanelsForModel(_model(_ribbed(section: 'third')));
    expect(panels.panels, isNotEmpty);
    expect(panels.panels.first.inputs.coverMm, 30);
  });

  test('no exposure section leaves the ribbed cover at the typed number', () {
    final RibbedPanels panels = ribbedPanelsForModel(_model(_ribbed()));
    expect(panels.panels.first.inputs.coverMm, 25);
  });

  test('a ribbed project with no typed cover still refuses', () {
    // The table fills a section in, not a number nobody entered.
    final RibbedPanels panels =
        ribbedPanelsForModel(_model(_ribbed(cover: null, section: 'third')));
    expect(panels.panels, isEmpty);
    expect(panels.missing, isNotEmpty);
  });

  test('a pile cap takes its cover from the project exposure section', () {
    // The cap used to take `footings/cover` or a 75 written in the code, with
    // no table behind it. At f_cu 25 the general column gives 35 mm for
    // section 3, so a 20 mm footing cover designs the cap at 35.
    final Project p = Project(name: 'كابولي');
    p.put(StorageKey.footingsCover, 20);
    p.put(StorageKey.slabFcu, 25);
    p.put(StorageKey.coverCrackSection, 'third');
    expect(pileDesignConfigOf(p).coverMm, 35);
  });

  test('a pile cap with no typed cover keeps the 75 floor', () {
    final Project p = Project(name: 'كابولي');
    p.put(StorageKey.slabFcu, 25);
    expect(pileDesignConfigOf(p).coverMm, 75);
  });

  test('the cover typed on the cap page reaches the cap', () {
    // The card writes `pileCap/cover`; the design read `footings/cover` only,
    // so a number typed on the cap page designed the footing beside it.
    final Project p = Project(name: 'كابولي');
    p.put(StorageKey.pileCapCover, 20);
    p.put(StorageKey.footingsCover, 60);
    p.put(StorageKey.slabFcu, 25);
    p.put(StorageKey.coverCrackSection, 'third');
    expect(pileDesignConfigOf(p).coverMm, 35);
  });
}
