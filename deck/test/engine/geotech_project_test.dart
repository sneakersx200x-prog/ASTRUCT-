// The ground block, and the cap that is designed from it.
//
// The project held an allowable bearing pressure in two places and no layers at
// all, so a pile capacity could not be computed and the project page could only
// report the soil as missing. These cases hold the block that replaces it: the
// layers are written once, the bearing pressure is read from them, and a cap is
// designed from the project without a typed capacity anywhere.

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/foundation/pile_cap_from_model.dart';
import 'package:astruct/engine/input/project/crack_section.dart';
import 'package:astruct/engine/input/tools/crack_width.dart';
import 'package:astruct/engine/design/geotech/geotech_engine.dart';
import 'package:astruct/engine/input/project/element_fields.dart';
import 'package:astruct/engine/input/project/geotech_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:flutter_test/flutter_test.dart';
import '../fixtures/cover_fixture.dart';

Project _grounded() {
  final p = Project(name: 'grounded');
  p.setValue(kGeotechModule, 'foundingDepth', 2.0);
  p.setValue(kGeotechModule, 'gwt', 6.0);
  p.setValue(kGeotechModule, 'soilKind', SoilKind.clay.index);
  p.setValue(kGeotechModule, 'layers', <Map<String, dynamic>>[
    geotechLayerRow(
      fromM: 0,
      toM: 2,
      kind: SoilKind.fill,
      sptN: 4,
      gammaKnm3: 17,
      qAllKpa: 60,
    ),
    geotechLayerRow(
      fromM: 2,
      toM: 9,
      kind: SoilKind.clay,
      cuKpa: 60,
      gammaKnm3: 18,
      qAllKpa: 120,
    ),
    geotechLayerRow(
      fromM: 9,
      toM: 20,
      kind: SoilKind.sand,
      sptN: 25,
      phiDeg: 32,
      gammaKnm3: 19,
      qAllKpa: 200,
    ),
  ]);
  p.setValue('slab', 'fcu', 30.0);
  p.setValue('slab', 'fy', 400.0);
  p.setValue('footings', 'serviceRatio', 1.45);
  p.setValue('footings', 'cover', 75.0);
  p.setValue(kPileCapModule, 'aggregate', 20.0);
  // The crack width limit comes from the exposure section on the cover module,
  // not from a cover thickness: absent is absent, and the cap's config names it
  // as missing. A pile cap in the open air is section 2.
  p.setValue('cover', kCrackSectionKey, ExposureSection.second.name);
  return p;
}

void main() {
  test('the layers are written once and read back as the ground', () {
    final g = geotechOf(_grounded());
    expect(g.missing, isEmpty);
    expect(g.layers.length, 3);
    expect(g.boreholes.single.layers.length, 3);
    expect(g.foundingDepthM, 2);
    expect(g.gwtDepthM, 6);
    expect(g.soilKind, SoilKind.clay);
    // The layer at the founding level is the clay, not the fill above it.
    expect(g.boreholes.single.layerAt(2.5)!.kind, SoilKind.clay);
  });

  test('the bearing pressure is derived from the layers, not typed beside '
      'them', () {
    final p = _grounded();
    // A stale number in the old key must not win over the report's own layer.
    p.setValue('soil', 'bearing', 400.0);
    p.setValue('soil', 'bearing', 400.0);
    final b = bearingKpaOf(p);
    expect(b.fromLayers, isTrue);
    expect(b.kpa, 120);
    expect(b.note, contains('founding level'));
  });

  test('a block with layers but no q_all falls back to the typed number and '
      'says so', () {
    final p = Project(name: 'typed');
    p.setValue(kGeotechModule, 'foundingDepth', 2.0);
    p.setValue(kGeotechModule, 'layers', <Map<String, dynamic>>[
      geotechLayerRow(fromM: 0, toM: 10, kind: SoilKind.clay, cuKpa: 50),
    ]);
    p.setValue('soil', 'bearing', 150.0);
    final b = bearingKpaOf(p);
    expect(b.fromLayers, isFalse);
    expect(b.kpa, 150);
    expect(b.note, contains('typed'));
  });

  test('an empty ground names what it is missing', () {
    final g = geotechOf(Project(name: 'empty'));
    expect(g.missing, contains('the founding level'));
    expect(g.missing, contains('the borehole layers'));
    expect(bearingKpaOf(Project(name: 'empty')).kpa, 0);
  });

  test('a cap is designed from the project block, with no typed capacity', () {
    const columns = ColumnsConfig(
    brace: BraceState.unbraced,coverMm: testCoverMm, 
      fcu: 30,
      fy: 400,
      topEndCase: ColumnEndCase.two,
      bottomEndCase: ColumnEndCase.two,
    );
    final design = workbookReferenceDesign(columns);
    final out = pileCapsFromColumns(
      design,
      config: pileDesignConfigOf(_grounded()),
    );
    expect(out.missing, isEmpty);
    expect(out.refused, isEmpty, reason: '${out.refused}');
    expect(out.caps, isNotEmpty);
    // The capacity on every cap is the soil's, computed from the layers: the
    // project holds no pile capacity anywhere, and none was asked for.
    for (final c in out.caps) {
      expect(c.capacityKN, greaterThan(0));
      expect(c.input.pileCapacityKn, c.capacityKN);
      expect(c.count, greaterThanOrEqualTo(1));
    }
  });
}
