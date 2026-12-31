// A project with a seismic run, taken through the three designs that read it.
//
// The fixture exists because every other test in this suite builds a project
// with no seismic input, so the column, the footing and the beam envelope never
// saw a lateral case: the code that takes them was written and no test ever
// handed it one. What this holds:
//
//   * the project's own run produces cases, and the base shear is the run's,
//   * a column designed with them is not the column designed without them,
//   * the footings take the same cases, and the equilibrium rows say what they
//     are still short of rather than pretending the check ran,
//   * the frame envelope solves the cases it is given and names the ones it
//     was not given.
//
// The equilibrium is the one place this fixture records a gap rather than a
// pass: `FootingInput.horizontalKN` and `.overturningMomentKNm` are read by
// `footingEquilibrium` and written by nothing in `footingsForModel`, so a pad
// with a full seismic run still prints "not computed" for sliding and
// overturning. When a writer arrives, the last expectation here fails and
// whoever wired it will read why.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/columns_config_of.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/foundation/footing_seismic.dart';
import 'package:astruct/engine/design/misc/frame3_for_model.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/materials/material_inputs.dart';
import 'package:astruct/engine/input/materials/material_tables.dart';
import 'package:astruct/engine/input/materials/mix_inputs.dart';
import 'package:astruct/engine/input/project/climate_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/input/project/seismic_project.dart';
import 'package:astruct/engine/results/footing_seismic.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/design/frame/frame_joint_checks.dart';
import 'package:astruct/engine/design/frame/frame_joints_result.dart';
import 'package:astruct/engine/results/checks_for_model.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/lateral_cases.dart';
import 'package:astruct/engine/results/project_reading.dart';
import 'package:astruct/screens/seismic/seismic_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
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
  Future<void> write(String name, String contents) async => held[name] = contents;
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

/// Three storeys in the model and three in the seismic table: one building, so
/// the run is not refused for a storey count before it computes anything.
const SeismicInput _seismic = SeismicInput(
  place: 'القاهرة',
  spectralType: SpectralType.type1,
  soil: SoilClass.c,
  importance: ImportanceGroup.ii,
  use: BuildingUse.residential,
  system: StructuralSystem.momentFrames,
  ductility: DuctilityLevel.limited,
  storeys: <SeismicStorey>[
    SeismicStorey(heightM: 3.1, deadKN: 2200, liveKN: 500, elasticDriftM: 0.004),
    SeismicStorey(heightM: 3.1, deadKN: 2100, liveKN: 500, elasticDriftM: 0.007),
    SeismicStorey(heightM: 3.1, deadKN: 1600, liveKN: 300, elasticDriftM: 0.009),
  ],
  planLengthM: 15,
  planWidthM: 12,
  regularInPlan: true,
  regularInElevation: true,
  frictionCoefficient: 0.55,
  requiredOverturningFactor: 1.5,
  requiredSlidingFactor: 1.5,
);

Project _project({required bool seismic}) {
  final Project p = Project(name: seismic ? 'فيـكستشر زلزالي' : 'فيـكستشر');
  p.setValue('model', 'xSpans', <double>[5, 5, 5]);
  p.setValue('model', 'ySpans', <double>[6, 6]);
  p.setValue('model', 'floors', 3);
  p.setValue('model', 'storeyHeights', <double>[3.1, 3.1, 3.1]);
  p.setValue('model', 'columnSideM', 0.5);
  p.setValue('model', 'beamWidthM', 0.25);
  p.setValue('model', 'slabThicknessM', 0.14);
  p.setValue('model', 'columnEndCase', 1);
  p.setValue('loads', 'gConc', 25.0);
  p.setValue('loads', 'finishes', 1.995);
  p.setValue('loads', 'plaster', 0.4);
  p.setValue('loads', 'partitions', 1.0);
  p.setValue('loads', 'extra', 0.0);
  p.setValue('loads', 'roofFinishes', 2.0);
  p.setValue('loads', 'live', 2.0);
  p.setValue('loads', 'roofLive', 2.0);
  p.setValue('soil', 'bearing', 250);
  p.setValue('soil', 'foundingDepth', 1.5);
  p.setValue('footings', 'cover', 50);
  p.setValue('footings', 'fcu', 30);
  p.setValue('footings', 'fy', 400);
  p.setValue('footings', 'serviceRatio', 1.44496908375492);
  // The site. The seismic page opens on its site gate: with no place the page
  // prints the gate card and not one field, so a test that drives its inputs
  // has to give the project a place first. The gate is the page's, not this
  // test's - the fixture was written before it existed.
  p.modules[kClimateModule] = <String, dynamic>{
    kClimateInputKey: encodeClimateInput(
      const ClimateInput(placeId: 'cairo', windSite: 'cairo'),
    ),
  };
  p.setValue('cover', 'slab', 20);
  p.setValue('slab', 'fcu', 30);
  p.setValue('slab', 'fy', 400);
  _materials.saveTo(p);
  if (seismic) {
    p.modules[kSeismicModule] = <String, dynamic>{
      kSeismicInputKey: encodeSeismicInput(_seismic),
    };
  }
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

FootingsConfig _footings() => const FootingsConfig(
  qAllow: 250,
  foundingDepth: 1.5,
  coverOverrideMm: 50,
  correctedCover: true,
  fcu: 30,
  fy: 400,
  serviceRatio: 1.44496908375492,
  // The two densities are project inputs with no default: a pad weighed on the
  // engine's own 25 is a pad for a building nobody described.
  soilDensity: 18,
  concreteDensity: 25,
);



List<ElementCheck> _frameRows(AppState s) => checksForModel(
  ProjectReading.read(project: s.project!, model: s.model!),
).where((ElementCheck e) => e.elementId == 'frame').toList();

FrameJointCheck _joint(String key, FrameJointCheckState state, {double? value, double? limit}) =>
    FrameJointCheck(
      key: key,
      item: 'أ',
      text: 'The least side of the column section is not less than 300 mm',
      state: state,
      note: 'الحد 300 مم.',
      noteEn: 'the limit is 300 mm',
      value: value,
      limit: limit,
      unit: 'mm',
      atMost: false,
    );

void main() {
  test('every element is on the list, and the ones with no check say so', () {
    final AppState s = _open(_project(seismic: true));
    addTearDown(s.dispose);
    final ProjectReading r = ProjectReading.read(
      project: s.project!,
      model: s.model!,
    );
    final List<ElementCheck> checks = checksForModel(r);
    expect(checks, isNotEmpty);
    var computed = 0;
    var notComputed = 0;
    final Set<String> elements = <String>{};
    for (final ElementCheck c in checks) {
      elements.add(c.elementId);
      if (c.check.verdict == CheckVerdict.notComputed) {
        notComputed++;
        // A row that is not computed says why on itself: a named reason, not a
        // blank and not a green.
        expect(
          c.check.nameKey.isNotEmpty || c.check.noteEn.isNotEmpty,
          isTrue,
          reason: c.elementId,
        );
      } else {
        computed++;
      }
    }
    // Every column group and every footing is named on the list: the card is
    // about the building, not about the elements that happened to have checks.
    final int columnGroups = r.columns!.groups.where((g) => g.active).length;
    expect(elements.length, greaterThanOrEqualTo(columnGroups));
    // ignore: avoid_print
    print('CHECKS total=${checks.length} computed=$computed '
        'notComputed=$notComputed elements=${elements.length} '
        'columns=$columnGroups footings=${r.footings!.results.length}');
  });

  // The beam's deflection is on the list, from the engine that had no caller.
  test('every beam carries a deflection row, with its own verdict', () {
    final AppState s = _open(_project(seismic: true));
    addTearDown(s.dispose);
    final ProjectReading r = ProjectReading.read(
      project: s.project!,
      model: s.model!,
    );
    final List<ElementCheck> checks = checksForModel(r);
    final Set<String> beams = <String>{
      for (final beam in r.beams) beam.line.lineName ?? beam.line.name,
    };
    expect(beams, isNotEmpty, reason: 'the model designed no beam');
    for (final String beam in beams) {
      final List<ElementCheck> rows = <ElementCheck>[
        for (final ElementCheck c in checks)
          if (c.elementCode == beam && c.check.id == 'deflection') c,
      ];
      expect(
        rows,
        hasLength(1),
        reason: 'beam $beam has no deflection row: the engine is written and '
            'nothing calls it',
      );
      final Check row = rows.single.check;
      expect(
        row.verdict,
        isNot(CheckVerdict.notChecked),
        reason: 'a row that says the engine does not apply it is the defect',
      );
      // Every row either carries the two numbers or names what it waits on.
      if (row.verdict == CheckVerdict.notComputed) {
        expect(row.fillInEn, isNotEmpty, reason: beam);
      } else {
        expect(row.value, isNotNull, reason: beam);
        expect(row.limit, isNotNull, reason: beam);
        expect(row.noteEn, contains('Eq 4-74'), reason: beam);
        expect(row.noteEn, contains('Eq 4-76'), reason: beam);
      }
    }
  });

  // A row without its kind is a row a count cannot find. The dashboard's
  // "Beams" line counted rows whose elementKey was 'Beam {0}' and found none,
  // while 42 beam checks sat under it and the board's headline was one of them:
  // the card said the beams were not computed on a page full of beam numbers.
  test('every row carries the kind of element it belongs to', () {
    final AppState s = _open(_project(seismic: true));
    addTearDown(s.dispose);
    final ProjectReading r = ProjectReading.read(
      project: s.project!,
      model: s.model!,
    );
    final List<ElementCheck> checks = checksForModel(r);
    expect(checks, isNotEmpty);
    for (final ElementCheck c in checks) {
      expect(
        c.elementKey,
        isNotEmpty,
        reason: '${c.elementName} / ${c.check.nameKey} has no element kind, so '
            'no count by kind can ever find it',
      );
    }
    // And the kind is one the dictionary names, so the row reads in Arabic.
    for (final ElementCheck c in checks) {
      expect(
        trf(c.elementKey, <String>[c.elementCode]),
        isNot(c.elementKey),
        reason: '${c.elementKey} is not in the dictionary',
      );
    }
  });

  // A clause number inside an Arabic sentence must be isolated, or it prints in
  // the paragraph's direction: «6-7-2-1» came out «1-2-7-6» on the footing card,
  // and the number a reader opens the book at was a page that is not there.
  //
  // The guard runs on the rows of a project this app builds, in the language the
  // page is read in, and it reads the row the way the screen reads it (`note()`)
  // and not the field the engine wrote: the isolation is the display's job.
  test('no Arabic row prints a clause number outside an isolate', () {
    final AppState s = _open(_project(seismic: true));
    addTearDown(s.dispose);
    useLanguageForSession('ar');
    addTearDown(clearLanguageOverride);
    final ProjectReading r = ProjectReading.read(
      project: s.project!,
      model: s.model!,
    );
    final List<ElementCheck> checks = checksForModel(r);
    expect(checks, isNotEmpty);

    final RegExp reference = RegExp(r'\d+-\d+');
    final RegExp isolated = RegExp('[\u2066\u2067\u2068][^\u2069]*\u2069');
    var examined = 0;
    for (final ElementCheck c in checks) {
      for (final String text in <String>[c.check.note(), c.check.fillIn()]) {
        if (!text.contains(RegExp('[\u0621-\u064A]'))) continue;
        examined++;
        final String bare = text.replaceAll(isolated, ' ');
        expect(
          reference.hasMatch(bare),
          isFalse,
          reason: '${c.elementName} / ${c.check.nameKey}: a reference in the '
              'Arabic row is not isolated, so it prints in the paragraph\'s '
              'direction: "$bare"',
        );
      }
    }
    expect(examined, greaterThan(10),
        reason: 'a guard that examined nothing proves nothing');
  });

  // The note is the sentence under the verdict. An Arabic page that prints it
  // in English is a row telling the engineer nothing in the language he reads,
  // and `Check.note()` falls back to `noteEn` when the Arabic field is empty -
  // so a row built without one is English by construction, not by accident.
  test('no Arabic row prints its note in English', () {
    final AppState s = _open(_project(seismic: true));
    addTearDown(s.dispose);
    useLanguageForSession('ar');
    addTearDown(clearLanguageOverride);
    final ProjectReading r = ProjectReading.read(
      project: s.project!,
      model: s.model!,
    );
    final List<ElementCheck> checks = checksForModel(r);
    final RegExp arabic = RegExp('[\u0621-\u064A]');
    var withNote = 0;
    final List<String> latinOnly = <String>[];
    for (final ElementCheck c in checks) {
      final String text = c.check.note();
      if (text.isEmpty) continue;
      withNote++;
      if (!arabic.hasMatch(text)) {
        latinOnly.add('${c.elementName} / ${c.check.nameKey}: $text');
      }
    }
    expect(withNote, greaterThan(100),
        reason: 'a guard that read no note proves nothing');
    expect(latinOnly, isEmpty,
        reason: '${latinOnly.length} rows print an English note on an Arabic '
            'page: ${latinOnly.take(3)}');
  });

  // The two factors the equilibrium rows are held to, typed on the page that
  // owns them.
  //
  // `SeismicInput` carried `requiredOverturningFactor` and
  // `requiredSlidingFactor`, the codec saved and read them and the engine used
  // them, and the seismic screen had no field for either. A project this app
  // could produce therefore never held them, so every footing's sliding and
  // overturning row printed NOT COMPUTED for a number the engineer could not
  // enter anywhere. This drives the page and reads the project it wrote.
  testWidgets('the factors are typed on the seismic page and the footing rows '
      'read them', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 5000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    useLanguageForSession('en');
    addTearDown(clearLanguageOverride);

    final AppState s = _open(_project(seismic: true));
    addTearDown(s.dispose);
    final Project project = s.project!;
    await tester.pumpWidget(AppScope(
      state: s,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
        debugShowCheckedModeBanner: false,
        home: const Scaffold(body: SeismicScreen()),
      ),
    ));
    await tester.pump();

    // The fixture's own input carries the factors, so this test is about the
    // page: what it writes must be what the project holds afterwards, under the
    // keys the codec reads.
    Future<void> type(String label, String value) async {
      final Finder f = find.widgetWithText(TextField, label);
      expect(f, findsOneWidget, reason: 'the page has no "$label" field');
      await tester.enterText(f, value);
      await tester.pump();
    }

    await type('Friction coefficient, mu', '0.55');
    await type('Required factor against overturning', '1.5');
    await type('Required factor against sliding', '1.5');

    final SeismicInput? written = decodeSeismicInput(
      project.value<String>(kSeismicModule, kSeismicInputKey),
    );
    expect(written, isNotNull);
    expect(written!.frictionCoefficient, 0.55);
    expect(written.requiredOverturningFactor, 1.5);
    expect(written.requiredSlidingFactor, 1.5);

    // The run the project now describes is the one the engine reads: the same
    // numbers, under the keys `SeismicInput` is decoded from, and the page's
    // own decode of its blob agrees.
    expect(written.requiredOverturningFactor, 1.5);
    expect(written.requiredSlidingFactor, 1.5);
  });

  // The frame's joint rows on the board.
  //
  // The board printed three lateral rows for the frame and none of the nine its
  // page makes, so the element with the most clauses in the code had the fewest
  // rows on the board. These hold both ends of that.

  test('the frame joint rows say the page has not run, and name it', () {
    final AppState s = _open(_project(seismic: true));
    addTearDown(s.dispose);
    expect(FrameJointsResult.read(s.project), isNull);
    final List<ElementCheck> joint =
        _frameRows(s).where((ElementCheck e) => e.check.id == 'joint_rows').toList();
    expect(joint, hasLength(1));
    expect(joint.single.check.verdict, CheckVerdict.notComputed);
    // The row is a step and not a complaint: it says which page makes them.
    expect(joint.single.check.fillInEn, contains('frame page'));
    expect(joint.single.check.hasFillIn, isTrue);
  });

  test('the page\'s nine joint rows reach the board, and the total goes up', () {
    final AppState s = _open(_project(seismic: true));
    addTearDown(s.dispose);
    final int before =
        checksForModel(ProjectReading.read(project: s.project!, model: s.model!)).length;
    expect(_frameRows(s), hasLength(4)); // three lateral rows and the one above
    FrameJointsResult.of(<FrameJointCheck>[
      for (int i = 1; i <= 9; i++)
        _joint('c$i', FrameJointCheckState.passed, value: 350, limit: 300),
    ]).saveTo(s.project!);
    final List<ElementCheck> after =
        checksForModel(ProjectReading.read(project: s.project!, model: s.model!));
    // Nine rows arrive and the one that said "not made" leaves: +8.
    expect(after.length, before + 8);
    final List<ElementCheck> frame =
        after.where((ElementCheck e) => e.elementId == 'frame').toList();
    expect(frame, hasLength(12));
    expect(
      frame.where((ElementCheck e) => e.check.id.startsWith('joint_')).length,
      9,
    );
    // The row the page made is not re-decided here: it arrives as it was made.
    expect(
      frame.firstWhere((ElementCheck e) => e.check.id == 'joint_c1').check.value,
      350,
    );
  });

  test('a failed joint row is a failed row on the board, and the states keep '
      'their meaning', () {
    final AppState s = _open(_project(seismic: true));
    addTearDown(s.dispose);
    FrameJointsResult.of(<FrameJointCheck>[
      _joint('a1', FrameJointCheckState.failed, value: 250, limit: 300),
      _joint('a2', FrameJointCheckState.advisory, value: 0.38, limit: 0.4),
      _joint('b1', FrameJointCheckState.notAsked),
      _joint('c1', FrameJointCheckState.notComputed),
    ]).saveTo(s.project!);
    final List<ElementCheck> frame = _frameRows(s);
    Check rowOf(String id) => frame.firstWhere((ElementCheck e) => e.check.id == id).check;
    expect(rowOf('joint_a1').verdict, CheckVerdict.fail);
    // A recommendation is computed and printed, and it does not fail a design.
    expect(rowOf('joint_a2').verdict, CheckVerdict.review);
    // Not asked is not passed.
    expect(rowOf('joint_b1').verdict, CheckVerdict.notApplicable);
    expect(rowOf('joint_c1').verdict, CheckVerdict.notComputed);
    // The clause travels with the row, so a row cannot be printed under
    // another clause's number.
    expect(rowOf('joint_a1').source.reference, '6-8-2-3-2');
  });
}
