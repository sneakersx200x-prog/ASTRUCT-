// One sheet per element type, and never two.
//
// The report used to carry the slab and the shop drawings and nothing else: the
// beams, the pads, the caps, the stair and the ties were designed by the
// reading and had no member, so the engineer's file was a report of half a
// building. These hold the two things that stop it happening again:
//
//   * every family the reading holds has a member, and that member is one page
//     - so a family added to the enum and given no sheet fails here;
//   * the number on the sheet is the design's number, and changing an input
//     changes it - so a sheet cannot print a design from a project that has
//     moved on.
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/materials/material_inputs.dart';
import 'package:astruct/engine/input/materials/material_tables.dart';
import 'package:astruct/engine/input/materials/mix_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/results/project_reading.dart';
import 'package:astruct/report/element_summary.dart';
import 'package:astruct/report/report_fonts.dart';
import 'package:astruct/report/set_report.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';

class _MemoryFiles implements ProjectFiles {
  final Map<String, String> held = <String, String>{};
  @override
  String get path => '(memory)';
  @override
  Future<void> delete(String name) async => held.remove(name);
  @override
  Future<bool> exists(String name) async => held.containsKey(name);
  @override
  Future<List<String>> names() async => held.keys.toList();
  @override
  Future<String> read(String name) async => held[name]!;
  @override
  Future<void> write(String name, String contents) async =>
      held[name] = contents;
}

const MixInputs _mix = MixInputs(
  fcuMpa: 30,
  slump: SlumpClass.s50to100,
  maxAggregateMm: 20,
  stdDeviationMpa: 5,
  sandPercent: 40,
  minCementKgM3: 300,
  sgCement: 3.15,
  sgSand: 2.65,
  sgGravel: 2.7,
  sandBulkKgM3: 1600,
  gravelBulkKgM3: 1500,
  airPercent: 2,
  k: 1.64,
  maxWaterCement: 0.5,
  admixturePercent: 0,
);

const MaterialInputs _materials = MaterialInputs(
  openingsPercent: 12,
  externalBrick: BrickType.red25x12x6,
  internalBrick: BrickType.red25x12x6,
  brickWastePercent: 5,
  externalThicknessMm: 250,
  internalThicknessMm: 120,
  wallHeightM: 3.0,
  internalWallLengthPerM2: 0.45,
  plasterThicknessMm: 15,
  floorMortarThicknessMm: 50,
  sandFillThicknessMm: 100,
  masonryMortar: MortarMix.oneToFour,
  plasterMortar: MortarMix.oneToThree,
  mix: _mix,
);

/// A building every family is designed on: three bays by two, three storeys,
/// the grades, the loads, the soil and the footings' own inputs.
Project _project() {
  final Project p = Project(name: 'مبنى الفحص');
  p.setValue('model', 'xSpans', <double>[5, 5, 5]);
  p.setValue('model', 'ySpans', <double>[6, 6]);
  p.setValue('model', 'floors', 3);
  p.setValue('model', 'storeyHeights', <double>[3.1, 3.1, 3.1]);
  p.setValue('model', 'columnSideM', 0.5);
  p.setValue('model', 'beamWidthM', 0.25);
  p.setValue('model', 'slabThicknessM', 0.14);
  p.setValue('model', 'columnEndCase', 1);
  p.setValue('model', 'columnBraceX', 1);
  p.setValue('model', 'columnBraceY', 1);
  p.setValue('model', 'braceConditions', true);
  p.setValue('loads', 'gConc', 25.0);
  p.setValue('loads', 'finishes', 1.995);
  p.setValue('loads', 'plaster', 0.4);
  p.setValue('loads', 'partitions', 1.0);
  p.setValue('loads', 'extra', 0.0);
  p.setValue('loads', 'roofFinishes', 2.0);
  p.setValue('loads', 'live', 2.0);
  p.setValue('loads', 'roofLive', 2.0);
  p.setValue('soil', 'bearing', 250.0);
  p.setValue('soil', 'foundingDepth', 1.5);
  p.setValue('footings', 'cover', 50.0);
  p.setValue('footings', 'fcu', 30.0);
  p.setValue('footings', 'fy', 400.0);
  p.setValue('footings', 'serviceRatio', 1.44496908375492);
  p.setValue('footings', 'soilDensity', 18.0);
  p.setValue('footings', 'concreteDensity', 25.0);
  p.setValue('cover', 'slab', 20.0);
  p.setValue('slab', 'fcu', 30.0);
  p.setValue('slab', 'fy', 400.0);
  p.setValue('slab', 'barDia', 12.0);
  p.setValue('slab', 'thickness', 140.0);
  p.setValue('slab', 'spanM', 5.0);
  p.setValue('slab', 'otherSpanM', 6.0);
  p.setValue('slab', 'shortContinuity', 0.0);
  p.setValue('slab', 'longContinuity', 0.0);
  _materials.saveTo(p);
  return p;
}

AppState _open(Project p) {
  final AppState s = AppState(
    isAr: true,
    themeMode: ThemeMode.light,
    webFonts: false,
    store: ProjectStore(files: _MemoryFiles()),
  );
  s.openProject(p);
  return s;
}

void main() {
  testWidgets('every family the reading holds has one summary member', (
    WidgetTester tester,
  ) async {
    final AppState s = _open(_project());
    addTearDown(s.dispose);
    final ProjectReading r = ProjectReading.read(
      project: s.project!,
      model: s.model!,
    );
    final List<SetMember> members = elementSummaryMembers(
      project: s.project!,
      lang: 'en',
      reading: r,
    );
    final Set<String> titles = <String>{
      for (final SetMember m in members) m.title,
    };

    for (final ElementFamily family in ElementFamily.values) {
      final String title = family.titleIn('en');
      if (family.presentIn(r)) {
        expect(
          titles,
          contains(title),
          reason:
              '${family.name} is designed by the reading and the set has '
              'no member for it: a family in the enum and not on paper is '
              'exactly the defect this test exists for',
        );
      }
    }
    // And the other way: a member the reading has no design for is a page of
    // nothing, and it would be counted as a family the set carries.
    expect(
      members.length,
      titles.length,
      reason: 'two members with one title are two pages of one family',
    );
  });

  testWidgets('a summary member is one page, not a member list', (
    WidgetTester tester,
  ) async {
    final AppState s = _open(_project());
    addTearDown(s.dispose);
    final ProjectReading r = ProjectReading.read(
      project: s.project!,
      model: s.model!,
    );
    final ReportFonts f =
        await tester.runAsync(ReportFonts.load) ??
        (throw StateError('the fonts did not load'));
    for (final ElementFamily family in ElementFamily.values) {
      final SetMember? m = elementSummaryMember(
        family: family,
        project: s.project!,
        lang: 'en',
        reading: r,
      );
      if (m == null) continue;
      final int pages = await _pages(m, f);
      expect(
        pages,
        1,
        reason:
            '${family.name} prints $pages sheets: a summary that flows '
            'to a second page is the member list it exists instead of',
      );
    }
  });

  testWidgets('an input that changes, changes the number on the sheet', (
    WidgetTester tester,
  ) async {
    final AppState s = _open(_project());
    addTearDown(s.dispose);
    final Project p = s.project!;
    final ProjectReading before = ProjectReading.read(
      project: p,
      model: s.model!,
    );
    final FamilySheet columnsBefore = ElementFamily.columns.sheetOf(
      before,
      p,
      'en',
    );

    // One input, the column's own side: the section is sized from it.
    p.setValue('model', 'columnSideM', 0.3);
    s.noteValueWritten();
    final ProjectReading after = ProjectReading.read(
      project: p,
      model: s.model!,
    );
    final FamilySheet columnsAfter = ElementFamily.columns.sheetOf(
      after,
      p,
      'en',
    );

    expect(
      columnsAfter.rows,
      isNot(columnsBefore.rows),
      reason:
          'a stored design printed after its input moved is the stale '
          'number this test exists to catch',
    );
    // And the two runs are two objects: the reading is computed from the
    // project, not carried inside it, so a change of input cannot leave the
    // old design in place for a reader to print.
    expect(identical(after, before), isFalse);
  });
}

/// The pages a member prints, from the saved bytes: the same count the set's
/// own cover uses.
Future<int> _pages(SetMember m, ReportFonts f) async {
  final pw.Document doc = pw.Document();
  for (final pw.Page page in m.pages(f, 1, 1)) {
    doc.addPage(page);
  }
  final List<int> bytes = await doc.save();
  return RegExp(r'/Type\s*/Page[^s]')
      .allMatches(String.fromCharCodes(bytes))
      .length;
}
