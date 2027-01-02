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
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:astruct/data/models.dart' show fmtNum;
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/materials/material_inputs.dart';
import 'package:astruct/engine/input/materials/material_tables.dart';
import 'package:astruct/engine/input/materials/mix_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/soil_inputs.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/input/project/seismic_project.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/quantities/family_quantities.dart';
import 'package:astruct/engine/design/quantities/quantity_board.dart';
import 'package:astruct/engine/design/slab/slab_panels_for_model.dart';
import 'package:astruct/engine/design/stair/stair_detailing.dart';
import 'package:astruct/engine/results/project_reading.dart';
import 'package:astruct/report/doc_l10n.dart';
import 'package:astruct/report/element_summary.dart';
import 'package:astruct/report/report_fonts.dart';
import 'package:astruct/report/set_report.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';

import '../support/out.dart';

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
  // The soil unit weight lives on the soil card now: `footings/soilDensity` is
  // a key nothing writes, and a fixture that writes it keeps a dead key alive
  // and makes the old read path look needed. This is the writer the soil card
  // calls.
  setSoilNumber(p, kSoilUnitWeightKey, 18.0);
  p.setValue('footings', 'concreteDensity', 25.0);
  p.setValue('cover', 'crackSection', 'first');
  p.setValue('cover', 'slab', 20.0);
  // The cover each member's design reads, Table 4-13: the column's and the
  // beam's. The section the crack table takes them from is `crackSection`
  // above - that is the key the readers open (`projectExposureSection`), and
  // a key called `exposure` is read by nothing. Without the column's cover the
  // column design refuses before it produces a group, and every family that
  // stands on a column - the columns, the pads, the ties - leaves the bill. A
  // fixture without it is a building with no columns in it, and a sheet that
  // prints its totals on one is a sheet that proves nothing about the columns.
  p.setValue('cover', 'column', 25.0);
  p.setValue('cover', 'beam', 25.0);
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

/// A seismic project, so the tie beam is the member ECP 201 8-8-2-6 gives a
/// force and this build cannot produce it.
const SeismicInput _seismic = SeismicInput(
  place: 'القاهرة',
  spectralType: SpectralType.type1,
  soil: SoilClass.c,
  importance: ImportanceGroup.ii,
  use: BuildingUse.residential,
  system: StructuralSystem.momentFrames,
  ductility: DuctilityLevel.limited,
  storeys: <SeismicStorey>[
    SeismicStorey(heightM: 3.1, deadKN: 3000, liveKN: 900, elasticDriftM: 0.004),
    SeismicStorey(heightM: 3.1, deadKN: 3000, liveKN: 900, elasticDriftM: 0.006),
    SeismicStorey(heightM: 3.1, deadKN: 2800, liveKN: 700, elasticDriftM: 0.008),
  ],
  planLengthM: 15,
  planWidthM: 12,
  regularInPlan: true,
  regularInElevation: true,
  frictionCoefficient: 0.55,
  requiredOverturningFactor: 1.5,
  requiredSlidingFactor: 1.5,
);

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

  testWidgets('a refused tie design is on the sheet with its reason', (
    WidgetTester tester,
  ) async {
    // The paper is what the engineer takes to the site, so the refusal has to
    // be on it. The engine puts the sentence in `refusal`, and the sheet read
    // `refused` and `missing` only: a seismic building's tie page would have
    // printed a heading and a blank table, which reads as a building with no
    // ties in it.
    final Project p = _project();
    p.modules[kSeismicModule] = <String, dynamic>{
      kSeismicInputKey: encodeSeismicInput(_seismic),
    };
    final AppState s = _open(p);
    addTearDown(s.dispose);
    final ProjectReading r = ProjectReading.read(
      project: s.project!,
      model: s.model!,
    );
    expect(r.tieBeams?.refusal, isNotNull,
        reason: 'the reading designed a tie in a seismic building');
    final FamilySheet sheet =
        ElementFamily.tieBeams.sheetOf(r, s.project!, 'en');
    final String said = sheet.reasons.join(' | ');
    expect(said.contains('8-8-2-6'), isTrue,
        reason: 'the sheet does not carry the refusal: $said');
    expect(sheet.note, contains('refused'), reason: sheet.note);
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

  testWidgets('a refused stair is a sheet that says why, not four dashes', (
    WidgetTester tester,
  ) async {
    final AppState s = _open(_project());
    addTearDown(s.dispose);
    final ProjectReading r = ProjectReading.read(
      project: s.project!,
      model: s.model!,
    );
    final StairDetail? d = r.stairDetail;
    // The fixture marks no stair bay, so the space refuses the stair. That is
    // the case this test is about: a refusal, not a design.
    expect(d, isNotNull);
    expect(
      d!.refused,
      isTrue,
      reason:
          'the fixture has to refuse the stair for this test to measure '
          'the refusal it prints',
    );
    final FamilySheet sheet = ElementFamily.stairs.sheetOf(r, s.project!, 'en');
    expect(
      sheet.refusal,
      d.refusal,
      reason:
          'the engine wrote the sentence and named the limit; the sheet '
          'prints it rather than a row of dashes under "Flights"',
    );
    final SetMember? m = elementSummaryMember(
      family: ElementFamily.stairs,
      project: s.project!,
      lang: 'en',
      reading: r,
    );
    expect(
      m,
      isNotNull,
      reason:
          'a refused family that takes no member is a gap on the index, '
          'not a sheet that says what happened',
    );
  });

  testWidgets('a family the project asked for and got no design is named', (
    WidgetTester tester,
  ) async {
    final AppState s = _open(_project());
    addTearDown(s.dispose);
    final Project p = s.project!;
    // The loads are withdrawn, so no beam line carries a design load. The
    // project still holds the building: this is a member the set owes an
    // explanation for, not a module nobody touched.
    for (final String k in <String>[
      'live',
      'roofLive',
      'finishes',
      'plaster',
      'partitions',
      'extra',
      'roofFinishes',
    ]) {
      p.clear('loads', k);
    }
    final ProjectReading r = ProjectReading.read(project: p, model: s.model!);
    final String? why = ElementFamily.beams.absentIn(r, p, 'en');
    expect(
      why,
      isNotNull,
      reason:
          'the project has a building and no load, so the beams are a '
          'member the index has to explain',
    );
    // A family nobody touched is not named: an index of modules the engineer
    // never filled in reads as a set that lost them.
    expect(ElementFamily.pileCaps.absentIn(r, p, 'en'), isNull);
  });

  testWidgets(
    'a lateral refusal reaches the footings sheet, in the engine words',
    (WidgetTester tester) async {
      final AppState s = _open(_project());
      addTearDown(s.dispose);
      final ProjectReading r = ProjectReading.read(
        project: s.project!,
        model: s.model!,
      );
      final FootingsDesign? pads = r.footings;
      expect(pads, isNotNull);
      // The refusal the engine carries when the lateral cases cannot be wired to
      // their columns. The footings screen prints it; the sheet used to print the
      // pads as ordinary rows and say nothing.
      pads!.lateralRefusalKey =
          'the lateral cases are not wired: the column design has {0} '
          'locations and the model has {1} columns, so a footing cannot be '
          'matched to its own column';
      pads.lateralRefusalArgs = <String>['11', '12'];

      final FamilySheet sheet = ElementFamily.footings.sheetOf(
        r,
        s.project!,
        'en',
      );
      expect(sheet.preamble, contains('11'));
      expect(sheet.preamble, contains('12'));
      expect(sheet.preamble, contains('matched to its own column'));
      // The pads are still designed: this is a sentence above the table, not a
      // refusal that empties it.
      expect(sheet.rows, isNotEmpty);
    },
  );

  testWidgets(
    'a refused panel is a row with its reason, and the count agrees',
    (WidgetTester tester) async {
      final AppState s = _open(_project());
      addTearDown(s.dispose);
      final ProjectReading r = ProjectReading.read(
        project: s.project!,
        model: s.model!,
      );
      final FamilySheet before = ElementFamily.slab.sheetOf(
        r,
        s.project!,
        'en',
      );
      final ProjectReading withOneRefused = ProjectReading(
        grades: r.grades,
        columns: r.columns,
        beams: r.beams,
        footings: r.footings,
        schedule: r.schedule,
        board: r.board,
        materials: r.materials,
        rows: r.rows,
        slabPanels: SlabPanels(
          panels: r.slabPanels.panels,
          missing: r.slabPanels.missing,
          refused: const <String>['S7: refused'],
          refusedPanels: const <({String id, String key, List<String> args})>[
            (
              id: 'S7',
              key: 'the panel is not designed: {0} is not entered',
              args: <String>['f_cu'],
            ),
          ],
        ),
        lateralCases: r.lateralCases,
        footingSeismic: r.footingSeismic,
        billEmpty: r.billEmpty,
        slabs: r.slabs,
        stairDetail: r.stairDetail,
        tieBeams: r.tieBeams,
        pileCaps: r.pileCaps,
        assumedFootingInputs: r.assumedFootingInputs,
      );
      final FamilySheet after = ElementFamily.slab.sheetOf(
        withOneRefused,
        s.project!,
        'en',
      );
      expect(
        after.rows.length,
        before.rows.length + 1,
        reason:
            'a refused panel that is not a row is a sheet that looks '
            'complete while the building has one more panel',
      );
      expect(after.rows.last.first, 'S7');
      expect(after.rows.last.last, contains('f_cu'));
    },
  );

  testWidgets('a beam line with no design is named with the engine reason', (
    WidgetTester tester,
  ) async {
    final AppState s = _open(_project());
    addTearDown(s.dispose);
    final Project p = s.project!;
    for (final String k in <String>[
      'live',
      'roofLive',
      'finishes',
      'plaster',
      'partitions',
      'extra',
      'roofFinishes',
    ]) {
      p.clear('loads', k);
    }
    final ProjectReading r = ProjectReading.read(project: p, model: s.model!);
    expect(r.beams, isEmpty);
    expect(
      r.beamRefusals,
      isNotEmpty,
      reason:
          'a line the engine refused has to leave a reason behind, or it '
          'vanishes from the sheet and the sheet looks complete',
    );
    expect(r.beamRefusals.first.key, isNotEmpty);
    // The family is still on the sheet: reasons with no table are a page, an
    // empty table with no words is a lost building.
    expect(ElementFamily.beams.presentIn(r), isTrue);
    final FamilySheet sheet = ElementFamily.beams.sheetOf(r, p, 'en');
    expect(sheet.reasons, isNotEmpty);
    expect(sheet.reasons.first, contains(r.beamRefusals.first.line.name));
  });

  test('the counted noun takes the four Arabic forms, and the English one', () {
    // One, two, three to ten, eleven and up. A rule tested on one number is a
    // rule that is wrong on three, so each case is held.
    expect(docSheets('ar', 1), 'ورقة');
    expect(docSheets('ar', 2), 'ورقتان');
    expect(docSheets('ar', 3), 'ورقات');
    expect(docSheets('ar', 10), 'ورقات');
    expect(docSheets('ar', 11), 'ورقة');
    expect(docSheets('ar', 40), 'ورقة');
    // The cover printed "1 sheets" on a set of one, in English.
    expect(docSheets('en', 1), 'sheet');
    expect(docSheets('en', 2), 'sheets');
  });

  test('a row with a cell missing is refused, and the sheet is named', () {
    // The stair sheet printed a heading row over cells that had no name
    // column: the flight count was read as the stair's name and the weight as
    // a bar count. Nothing threw, and the page looked like a table.
    const FamilySheet wrong = FamilySheet(
      title: 'Stair',
      headers: <String>['Stair', 'Flights', 'Weight, kg'],
      rows: <List<String>>[
        <String>['3', '1200'],
      ],
      note: 'note',
    );
    expect(
      wrong.verifyShape,
      throwsA(
        isA<StateError>().having(
          (StateError e) => e.message,
          'message',
          allOf(contains('Stair'), contains('3 headings'), contains('2 cells')),
        ),
      ),
    );
  });

  test('every family sheet in the fixture has one cell per heading', () {
    // The guard is only worth having if the real sheets pass it: a sheet that
    // fails here would have failed in the app, with a page that read as a
    // table and said the wrong thing.
    final AppState s = _open(_project());
    addTearDown(s.dispose);
    final Project p = s.project!;
    final ProjectReading r = ProjectReading.read(project: p, model: s.model!);
    for (final ElementFamily f in ElementFamily.values) {
      if (!f.presentIn(r)) continue;
      f.sheetOf(r, p, 'en').verifyShape();
    }
  });

  test('a refused family carries its reason on the index', () {
    // The index named a refused member with a page number and nothing else, so
    // the cover promised a table and the page delivered a sentence. The row now
    // says what the page says, in the engine's own words.
    final AppState s = _open(_project());
    addTearDown(s.dispose);
    final Project p = s.project!;
    final ProjectReading r = ProjectReading.read(project: p, model: s.model!);
    for (final ElementFamily f in ElementFamily.values) {
      if (!f.presentIn(r)) continue;
      final FamilySheet sheet = f.sheetOf(r, p, 'en');
      final SetMember? m = elementSummaryMember(
        family: f,
        project: p,
        lang: 'en',
        reading: r,
      );
      if (sheet.refusal == null && sheet.rows.isNotEmpty) continue;
      expect(m, isNotNull);
      expect(
        m!.reason,
        isNotEmpty,
        reason: '${f.name} has no table and the index must say why',
      );
    }
  });

  testWidgets('every family sheet carries the bill\'s two lines and its total', (
    WidgetTester tester,
  ) async {
    // The sheet printed every bar of every member and neither of the two numbers
    // a client prices from. These are the two rules the columns rest on: the
    // total is the bill's own line - not a second measure of the same members -
    // and the members under it add up to it wherever the bill weighs each of
    // them one by one.
    final AppState s = _open(_project());
    addTearDown(s.dispose);
    final Project p = s.project!;
    final ProjectReading r = ProjectReading.read(project: p, model: s.model!);
    final QuantityBoard board = r.board!;

    double? line(String section, String id) {
      final QuantitySection? sec = board.sectionById(section);
      if (sec == null) return null;
      for (final QuantityLine l in sec.parts) {
        if (l.id == id) return l.amount;
      }
      return null;
    }

    // The bill's line each family's total is, by the id the bill gives it: the
    // same ids the bill's own page prints.
    const Map<ElementFamily, String> partOf = <ElementFamily, String>{
      ElementFamily.slab: 'slabs',
      ElementFamily.columns: 'columns',
      ElementFamily.beams: 'beams',
      ElementFamily.footings: 'footings_rc',
      ElementFamily.pileCaps: 'pile_cap',
      ElementFamily.stairs: 'stair',
      ElementFamily.tieBeams: 'tie_beams',
    };
    const Map<ElementFamily, String> steelOf = <ElementFamily, String>{
      ElementFamily.slab: 'Slabs',
      ElementFamily.columns: 'Columns',
      ElementFamily.beams: 'Beams',
      ElementFamily.footings: 'Footings',
      ElementFamily.pileCaps: 'Pile cap',
      ElementFamily.stairs: 'Stair',
      ElementFamily.tieBeams: 'Tie beams',
    };

    final Set<ElementFamily> printedConcrete = <ElementFamily>{};
    for (final ElementFamily family in ElementFamily.values) {
      if (!family.presentIn(r)) continue;
      final FamilySheet sheet = family.sheetOf(r, p, 'en');
      // A refused family's page is the engine's sentence, and it has no table
      // and no quantity columns: there is nothing to add up on it.
      if (sheet.rows.isEmpty) continue;
      final FamilyQuantities? maybeQ = sheet.quantities;
      expect(maybeQ, isNotNull, reason: '${family.name} prints no quantities');
      final FamilyQuantities q = maybeQ!;
      final String steelId =
          'steel_${steelOf[family]!.toLowerCase().replaceAll(' ', '_')}';
      expect(
        q.concreteM3,
        line('concrete', partOf[family]!),
        reason:
            '${family.name}: the sheet\'s concrete total is not the bill\'s '
            'line for ${partOf[family]}',
      );
      expect(
        q.steelKg,
        line('steel', steelId),
        reason:
            '${family.name}: the sheet\'s steel total is not the bill\'s line '
            'for $steelId',
      );
      expect(
        sheet.keys.length,
        sheet.rows.length,
        reason:
            '${family.name}: a row with no member key prints a dash beside a '
            'total that counted it',
      );

      final List<double?> concrete = <double?>[
        for (final String? k in sheet.keys) q.of(k).concreteM3,
      ];
      if (concrete.every((double? v) => v != null)) {
        printedConcrete.add(family);
        expect(
          concrete.fold<double>(0.0, (double a, double? v) => a + v!),
          closeTo(q.concreteM3!, 0.01),
          reason:
              '${family.name}: the members do not add up to the family\'s '
              'concrete',
        );
      }
      final List<double?> steel = <double?>[
        for (final String? k in sheet.keys) q.of(k).steelKg,
      ];
      if (steel.every((double? v) => v != null)) {
        expect(
          steel.fold<double>(0.0, (double a, double? v) => a + v!),
          closeTo(q.steelKg!, 0.01),
          reason:
              '${family.name}: the members do not add up to the family\'s '
              'steel',
        );
      }
    }
    // A loop that skipped every family would pass without measuring anything,
    // which is the failure this whole file is about. And the columns are named
    // rather than counted: the fixture this test used to build declared no
    // exposure class, so the column design refused, the columns family was not
    // on the sheet at all, and a count of three passed on the slabs, the beams
    // and the pads - the three that do not stand on a column.
    expect(
      printedConcrete,
      contains(ElementFamily.columns),
      reason:
          'the columns are not among the families that printed their members\' '
          'concrete: ${printedConcrete.map((ElementFamily f) => f.name).join(', ')}',
    );
    expect(
      printedConcrete,
      containsAll(<ElementFamily>[
        ElementFamily.slab,
        ElementFamily.beams,
        ElementFamily.footings,
      ]),
      reason:
          'a family that is designed and measured is missing from the sheet: '
          '${printedConcrete.map((ElementFamily f) => f.name).join(', ')}',
    );
  });

  testWidgets('the family\'s concrete and steel are on the page, not only in '
      'the sheet object', (WidgetTester tester) async {
    final AppState s = _open(_project());
    addTearDown(s.dispose);
    final Project p = s.project!;
    final ProjectReading r = ProjectReading.read(project: p, model: s.model!);
    final ReportFonts f =
        await tester.runAsync(ReportFonts.load) ??
        (throw StateError('the fonts did not load'));
    final SetMember? m = elementSummaryMember(
      family: ElementFamily.columns,
      project: p,
      lang: 'en',
      reading: r,
    );
    expect(m, isNotNull, reason: 'the columns are designed and have no sheet');
    final Uint8List pdf = await _pdfBytes(m!, f);
    outputFile('element-summary-columns.pdf').writeAsBytesSync(pdf);
    final String? text = _textLayer(pdf);
    if (text == null) {
      markTestSkipped('pdftotext is not installed here');
      return;
    }
    final FamilyQuantities q =
        ElementFamily.columns.sheetOf(r, p, 'en').quantities!;
    expect(text, contains('Total'), reason: 'the sheet has no total row');
    expect(
      text,
      contains(fmtNum(q.concreteM3!, 2)),
      reason: 'the family\'s concrete is not on the page',
    );
    expect(
      text,
      contains(fmtNum(q.steelKg!, 1)),
      reason: 'the family\'s steel is not on the page',
    );
    expect(
      text,
      contains('Concrete'),
      reason: 'the concrete column has no heading',
    );
    expect(text, contains('Steel'), reason: 'the steel column has no heading');
  });

  testWidgets('a figure the bill never measured is a word, and a real zero is '
      'a zero', (WidgetTester tester) async {
    // The rule the columns are built on, on a page: a member the bill weighs
    // prints its number, including a measured zero, and a member it never
    // weighed prints a word. A zero in that cell would read as a member
    // measured and found empty, which is a different fact about a building.
    final ReportFonts f =
        await tester.runAsync(ReportFonts.load) ??
        (throw StateError('the fonts did not load'));
    final FamilyQuantities q = FamilyQuantities(
      byMember: <String, MemberQuantity>{
        'T1': const MemberQuantity(concreteM3: 0, steelKg: 0),
      },
      concreteM3: 12.5,
      steelKg: 320,
    );
    final FamilySheet sheet = FamilySheet(
      title: 'Tie beams',
      headers: <String>['Run', 'Bars'],
      rows: <List<String>>[
        <String>['T1', '4 Ø12'],
        <String>['T2', '4 Ø12'],
      ],
      keys: <String?>['T1', 'T2'],
      note: 'the ties between the pads',
      quantities: q,
    );
    final pw.Document doc = pw.Document();
    doc.addPage(
      summaryPage(
        sheet: sheet,
        project: Project(name: 'Nile building'),
        lang: 'en',
        f: f,
        date: DateTime(2026, 12, 31),
      ),
    );
    final Uint8List pdf = Uint8List.fromList(await doc.save());
    outputFile('element-summary-quantities.pdf').writeAsBytesSync(pdf);
    final String? text = _textLayer(pdf);
    if (text == null) {
      markTestSkipped('pdftotext is not installed here');
      return;
    }
    expect(
      text,
      contains('0.00'),
      reason: 'a measured zero is a number and prints as one',
    );
    expect(
      text,
      contains('not measured'),
      reason: 'a figure that was never measured printed as nothing, or as zero',
    );
    expect(text, contains('Total'), reason: 'the total row is not on the page');
    expect(
      text,
      contains('12.50'),
      reason: 'the family\'s concrete is not in the total row',
    );
    expect(
      text,
      contains('320.0'),
      reason: 'the family\'s steel is not in the total row',
    );
  });
}

/// The bytes a member prints, for a test that has to read the page back.
Future<Uint8List> _pdfBytes(SetMember m, ReportFonts f) async {
  final pw.Document doc = pw.Document();
  for (final pw.Page page in m.pages(f, 1, 1)) {
    doc.addPage(page);
  }
  return Uint8List.fromList(await doc.save());
}

/// The page's own words, read out of the finished file; null when the reader is
/// not installed, which is a missing tool and not a wrong sheet.
String? _textLayer(Uint8List pdf) {
  final File tmp = File('${Directory.systemTemp.path}/element-summary-layer.pdf')
    ..writeAsBytesSync(pdf);
  final ProcessResult r = Process.runSync('pdftotext', <String>[tmp.path, '-']);
  if (r.exitCode != 0) return null;
  return r.stdout as String;
}

/// The pages a member prints, from the saved bytes: the same count the set's
/// own cover uses.
///
/// It sits after `main` and not inside it: this function was once opened where
/// `main` closed, and the nine tests written under it - five of them older than
/// this patch - became statements after its `return`, so they never registered
/// and never ran. `--plain-name` could not find them by name, which is how the
/// file was caught: a test that does not exist cannot be filtered for.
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
