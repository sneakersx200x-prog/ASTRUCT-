// One exposure axis for the chapter-4 rules, and the cover read off جدول (٤-١٣).
//
// The app carried three four-valued exposure axes: the chapter-4 section
// (`ExposureSection`, جدول ٤-١١), the chapter-2 class (`ExposureClass`,
// carbonation / chlorides / sea water / sulphates, tables ٢-٢١ to ٢-٢٤), and a
// bare `int 1..4` on the footings and the walls. All three were four wide, so a
// wrong one of the three passed for the right one - and the cover and the crack
// width are load-bearing numbers.
//
// This file holds the line: the chapter-4 rules read the section and nothing
// else, and the cover is the greater of what the engineer typed and the table's
// cell for the project's section.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/columns_config_of.dart';
import 'package:astruct/engine/design/loads/beam_loads.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/covers/cover_table.dart';
import 'package:astruct/engine/input/project/crack_section.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/tools/crack_width.dart';

/// His reference building: 5 + 5 + 5 by 6 + 6, three floors, a 250 mm beam and
/// a 140 mm slab, on the sheet's own loads.
BuildingModel _model(Project project) => BuildingModel.forTests(
  xSpans: const <double>[5, 5, 5],
  ySpans: const <double>[6, 6],
  floors: 3,
  inputs: ProjectInputs(
    project: project,
    beamWidthMm: 250,
    columnLeastDimensionMm: 500,
  ),
);

Project _project({ExposureSection? section}) {
  final p = Project(name: 'reference');
  p.setValue('slab', 'fcu', 30);
  p.setValue('slab', 'fy', 400);
  // The column's own cover, the number Table 4-13 raises to for the section.
  // Without it the design refuses with «the concrete cover» and the column
  // cover this test measures reads 0.0 - an empty answer dressed as a number.
  p.setValue('cover', 'column', 25);
  if (section != null) {
    p.setValue('cover', kCrackSectionKey, section.name);
  }
  return p;
}

void main() {
  test('no chapter-4 file reads the chapter-2 exposure class', () {
    // The chapter-2 class sorts a member by what attacks it, and its tables
    // print cover ranges. A chapter-4 rule that reads it is reading the wrong
    // classification, and the four-value counts hide it.
    final offenders = <String>[];
    for (final entity in Directory('lib/engine/design').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final text = entity.readAsStringSync();
      if (text.contains('ExposureClass') || text.contains('ExposureCondition')) {
        offenders.add(entity.path);
      }
    }
    expect(
      offenders,
      isEmpty,
      reason:
          'the chapter-4 rules take ExposureSection; ExposureClass and '
          'ExposureCondition belong to the chapter-2 cover tables (2-21…2-24)',
    );
  });

  test('no cover function takes a bare 1..4 any more', () {
    // The int was the third axis. `generalCodeCover(exposure: 2)` compiled
    // against any of the three and said nothing about which one it meant.
    final table = File('lib/engine/input/covers/cover_table.dart')
        .readAsStringSync();
    expect(table.contains('required int exposure'), isFalse);
    expect(table.contains('generalCodeCover'), isFalse);
    expect(table.contains('wallsCodeCover'), isFalse);
    expect(table.contains('required ExposureSection section'), isTrue);
  });

  test('no section: the typed cover stands alone, and says so', () {
    final c = designCover(
      typedMm: 25,
      section: null,
      column: CoverColumn.general,
      fcu: 30,
      largestBarMm: 16,
    );
    expect(c.mm, 25);
    expect(c.sectionMissing, isTrue);
    expect(c.table, isNull);
    expect(c.fromTable, isFalse);
  });

  test('a section raises the typed cover to the table, and the bar on top', () {
    // Section 3 at f_cu 30: the general column prints 30, the walls column 25.
    final general = designCover(
      typedMm: 25,
      section: ExposureSection.third,
      column: CoverColumn.general,
      fcu: 30,
      largestBarMm: 16,
    );
    expect(general.mm, 30);
    expect(general.fromTable, isTrue);
    final walls = designCover(
      typedMm: 25,
      section: ExposureSection.third,
      column: CoverColumn.wallsAndSolidSlabs,
      fcu: 30,
      largestBarMm: 16,
    );
    expect(walls.mm, 25);
    expect(walls.fromTable, isFalse);
    // A bar bigger than the cell governs, which is the table's footnote.
    final bar = designCover(
      typedMm: 25,
      section: ExposureSection.first,
      column: CoverColumn.general,
      fcu: 30,
      largestBarMm: 32,
    );
    expect(bar.mm, 32);
    expect(bar.fromBar, isTrue);
    // A cover typed above the table is not pulled down to it.
    final typed = designCover(
      typedMm: 50,
      section: ExposureSection.fourth,
      column: CoverColumn.general,
      fcu: 30,
      largestBarMm: 16,
    );
    expect(typed.mm, 50);
    expect(typed.fromTable, isFalse);
  });

  test('the reference building: the beam cover follows the section', () {
    double beamCover(ExposureSection? s) {
      final p = _project(section: s);
      final model = _model(p);
      final line = model.beamLines.first;
      final d = designBeamLineWithLoads(model, line, fcu: 30, fy: 400);
      expect(d, isNotNull, reason: 'the line has a design');
      return d!.inputs.coverMm;
    }

    // No section: the cover card's own 25 mm, which is the state the app was
    // in before this change and the number the report calls «before».
    expect(beamCover(null), 25);
    expect(beamCover(ExposureSection.first), 25);
    expect(beamCover(ExposureSection.second), 25);
    // Section 3 at f_cu 30 asks 30 in the general column, section 4 asks 40.
    expect(beamCover(ExposureSection.third), 30);
    expect(beamCover(ExposureSection.fourth), 40);
  });

  test('the reference building: a beam now carries a crack width', () {
    final p = _project(section: ExposureSection.second);
    final model = _model(p);
    final d = designBeamLineWithLoads(model, model.beamLines.first, fcu: 30, fy: 400);
    expect(d, isNotNull);
    final crack = d!.design.crack;
    expect(crack, isNotNull, reason: 'the design carries a crack row');
    expect(
      crack!.computed,
      isTrue,
      reason:
          'the service moment is held: nothing supplied one before, so every '
          'beam refused with «the service moment is not held» and no w_k was '
          'ever printed',
    );
    expect(crack.width!.wkMm, greaterThan(0));
    expect(crack.width!.wMaxMm, 0.20);
  });

  test('the reference building: the column cover follows the section', () {
    double columnCover(ExposureSection? s) {
      final p = _project(section: s);
      final model = _model(p);
      return columnsConfigOf(
        model: model,
        project: p,
        fcu: 30,
        fy: 400,
      ).coverMm;
    }

    // No section is not «25 mm and carry on»: the cover table is read through
    // the section, and with none chosen there is no entry to read. The engine
    // answers 0 and names the missing section (`config.missing` carries it),
    // which is a refusal a page prints - not a cover the app chose for the
    // engineer. This line asserted 25 while the typed cover stood in for the
    // section; the pin follows the rule, not the other way round.
    expect(columnCover(null), 0);
    expect(columnCover(ExposureSection.second), 25);
    expect(columnCover(ExposureSection.third), 30);
    expect(columnCover(ExposureSection.fourth), 40);
  });
}
