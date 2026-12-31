import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/tools/crack_width.dart';

import 'package:astruct/dxf/sheet_compose.dart';
import 'package:astruct/dxf/sheet_frame.dart';
import 'package:astruct/dxf/wall_dxf.dart';
import 'package:astruct/engine/design/schedule/bar_schedules.dart';
import 'package:astruct/engine/design/stair/stair_detailing.dart';
import 'package:astruct/engine/design/stair/stair_engine.dart';
import 'package:astruct/engine/design/stair/stair_space.dart';
import 'package:astruct/engine/design/walls/wall_engine.dart';
import 'package:astruct/dxf/stair_dxf.dart';
import 'package:astruct/dxf/combined_footing_dxf.dart';
import 'package:astruct/dxf/pile_cap_dxf.dart';
import 'package:astruct/dxf/slab_dxf.dart';
import 'package:astruct/engine/design/slab/slab_engine.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/design/foundation/pile_cap_engine.dart';
import 'package:astruct/engine/design/foundation/combined_footing_engine.dart';

import '../engine/stair_project_test_support.dart';

import 'dxf_guard.dart';

// The plate a contractor reads is the printed one, and on the Arabic plate Main
// found a block of seven English lines under an Arabic drawing. Nothing caught
// it: every Arabic guard in this tree reads `.dart` source lines, and not one of
// them opens the plate that is printed.
//
// This gate reads the written plate. It walks every TEXT in the Arabic DXF and
// asks, of each one, whether it carries Arabic. A line that carries none is
// English on an Arabic sheet, and the short allowlist below is the whole of what
// may stand: a mark, a sheet number, a name, units, and the English twin of a
// line that is already Arabic on the same plate.
//
// The rest are held in the baseline beside this test - the English that is on
// the plate today. A new one fails the gate, and a baselined one that is gone
// fails it too, so the list can only shrink.
/// The English label debt inherited from the guard this one replaced.
///
/// `test/l10n/sheet_language_guard_test.dart` read the string literals of
/// `lib/dxf` and `lib/report` and counted, file by file, how many of them were
/// English. The owner retired it: a literal that never reaches a page is not a
/// defect, and two guards over one question can disagree with no way to tell
/// which is right. Its ledger is carried here so the inventory is not lost, and
/// each file's count is retired as that file's plate comes under this gate.
///
/// These are source counts, not plate counts: the wall's plate is measured by
/// `plate_arabic_baseline.txt` below, and the rest follow it file by file.
const Map<String, int> kInheritedLabelDebt = <String, int>{
  'lib/dxf/dxf_document.dart': 1,
  'lib/dxf/slab_dxf.dart': 2,
  'lib/report/drawing_palette.dart': 3,
  'lib/report/identity.dart': 2,
  'lib/report/report_build.dart': 1,
  'lib/report/report_shell.dart': 8,
  'lib/report/slab_report.dart': 31,
};

void main() {
  // The names the sheets are handed as data: the project's, and the level each
  // plate stands on. They are not English the app wrote, and they are not
  // translated - a project called Building A is called that in both languages.
  // The allowance below is built from these values, so a plate that prints one
  // of them is allowed by the value it was given and not by a pattern somebody
  // typed: a hand-typed `^TYPICAL FLOOR$` would allow any English line that
  // happened to say it.
  const String kProjectName = 'Building A';
  const String kWallLevel = 'TYPICAL FLOOR';
  const String kStairLevel = 'FLOOR +0.000';
  const String kFootingLevel = 'FOUNDATION -1.500';
  const List<String> kHandedIn = <String>[
    kProjectName,
    kWallLevel,
    kStairLevel,
    kFootingLevel,
  ];

  const wallInput = WallInput(
    id: 'W1',
    t: 200,
    length: 5000,
    height: 3200,
    qU: 40,
    rhoPct: 0.5,
    puKn: 500,
    k: 1.0,
    m1Knm: 10,
    m2Knm: 30,
    lf: 1.0,
  );
  const wallConfig = WallConfig(
    fcu: 30,
    fy: 400,
    fcd: 20,
    dc: 16,
    dcs: 8,
    ka: 1,
    cbd: 1,
    cover: 25,
  );
  final wall = designWall(wallInput, wallConfig);

  /// The Arabic plate as it is written, the same way the export writes it.
  List<DxfText> arabicPlate() {
    WallDxf wallIn(SheetLanguage language) => WallDxf(
          wall: wall,
          coverMm: wallConfig.cover,
          fcu: 30,
          fy: 400,
          projectName: kProjectName,
          date: DateTime(2026, 12, 27),
          language: language,
        );
    final view = wallIn(SheetLanguage.arabic).build(
      sheet: false,
      numbers: false,
    );
    final notes = const [
      'All dimensions in millimetres unless stated otherwise.',
      'Concrete grade f_cu = 30 N/mm2, steel f_y = 400 N/mm2.',
      'Bar marks refer to the schedule on the right of this sheet.',
    ];
    final paper = SheetComposer.paperFor(view, notes: notes);
    final probe = SheetComposer(
      frame: SheetFrame(
        paper: paper,
        title: 'WALL DETAILS',
        number: 'S-11',
        scale: 'as noted',
        project: kProjectName,
        date: DateTime(2026, 12, 27),
        level: kWallLevel,
        notes: notes,
      ),
    );
    final scale = probe.scaleFor(view)!;
    final composer = SheetComposer(
      frame: SheetFrame(
        paper: paper,
        title: 'WALL DETAILS',
        number: 'S-11',
        scale: scale.label,
        project: kProjectName,
        date: DateTime(2026, 12, 27),
        level: kWallLevel,
        notes: [for (final n in notes) SheetFrame.arabicOf(n) ?? n],
        unitsPerMm: scale.denominator,
        language: SheetLanguage.arabic,
      ),
    )..place(view, label: 'WALL W1', scale: scale);
    composer.schedule(wallElementSchedule(wall, fcu: 30, fy: 400));
    composer.panel(wallIn(SheetLanguage.arabic).numbersBlock());
    expect(composer.problems, isEmpty,
        reason: 'S-11: ${composer.problems.join('; ')}');
    return readDxf(composer.build().toDxf()).texts;
  }

  final arabicScript = RegExp(r'[\u0600-\u06FF]');
  final latinWord = RegExp(r'[A-Za-z]{2,}');

  /// The Latin a drawing uses as a symbol rather than as a word: a unit, a
  /// grade, a mark's letter. A line made only of these and numbers is not an
  /// English line, and holding it as debt would hide the lines that are.
  const symbols = <String>{
    'mm', 'm', 'cm', 'kN', 'kNm', 'MPa', 'N', 'mm2', 'm2', 'kg', 'deg', 'c',
    'cc', 'Ø', 'fcu', 'fy', 'As', 'Lc', 'L', 'd', 't', 'M', 'wu', 'tmin',
    'req', 'min', 'A', 'B', 'R', 'D', 'T', 'X', 'Y', 'ST', 'No',
  };
  bool onlySymbols(String text) {
    final words = RegExp(r'[A-Za-z]+').allMatches(text).map((m) => m.group(0)!);
    return words.every(symbols.contains);
  }

  /// What may stand in Latin on an Arabic plate, and nothing else: the mark,
  /// the sheet's number, the project's name, the code, a unit, and the English
  /// twin of a line whose Arabic is on the same plate.
  /// The line as a reader sees it, without the direction marks a writer puts
  /// round an English run: LRI/PDI are not English on an Arabic plate, they are
  /// what keeps the run's own order, and a gate that counted them would fail
  /// the fix that stops ':Level' printing.
  String plain(String s) => s.replaceAll(RegExp(r'[\u2066-\u2069]'), '');

  final allowed = <RegExp>[
    RegExp(r'^W1\b'), // the mark and its dimensions
    RegExp(r'^WALL W1$'), // the view's label: the mark a schedule is keyed by
    RegExp(r'^S-11$'),
    RegExp(r'^Sheet S-11$'),
    RegExp('^Project: ${RegExp.escape(kProjectName)}\$'),
    for (final String name in kHandedIn) RegExp('^${RegExp.escape(name)}\$'),
    RegExp(r'^SCALE 1:50$'),
    RegExp(r'^Scale 1:50$'),
    RegExp(r'^Rev A$'),
    RegExp(r'^Date \d{4}-\d{2}-\d{2}$'),
    RegExp(r'^ASTRUCT   ECP 203-2025'), // the code, and the app's name
    RegExp(r'^NOTES$'), // the English twin of ملاحظات
    RegExp(r'^BAR SCHEDULE$'), // the English twin of جدول التسليح
    RegExp(r'^ST1'), // the stair's mark, and the rows keyed by it
    RegExp(r'^S-10$'),
    RegExp(r'^Sheet S-10$'),
    RegExp(r'^SCALE 1:25$'),
    RegExp(r'^Scale 1:25$'),
    RegExp(r'^STAIR DETAILS$'), // the plate's title, handed in as data
    RegExp(r'^WALL DETAILS$'), // the same: the sheet's own name, handed in
    RegExp(r'^STAIR ST1$'), // the view's label: the mark
    for (final String name in kHandedIn)
      RegExp('^Level: ${RegExp.escape(name)}'), // the level's own name, handed in
    RegExp(r'^As = '), // symbols and numbers, no English word
    RegExp(r'^Lc = '),
    RegExp(r'^CF1'), // the footing's marks
    RegExp(r'^PC1'), // the cap's mark and its dimensions
    RegExp(r'^ECP 203-2025 · t = '), // the code and the grades: symbols
    RegExp(r'^Solid slab panel — '), // the member's own name, handed in
    RegExp(r'^PILE CAP DETAILS$'), // the plate's title, handed in
    RegExp(r'^PILE CAP PC1$'), // the view's label: the mark
    RegExp(r'^S-03b$'),
    RegExp(r'^Sheet S-03b$'),
    RegExp(r'^SCALE 1:20$'),
    RegExp(r'^Scale 1:20$'),
    RegExp(r'^ECP 203-2025   ASTRUCT$'), // the code and the app's name
    RegExp(r'^COMBINED FOOTING CF1$'), // the view's label: the mark
    RegExp(r'^COMBINED FOOTING DETAILS$'), // the plate's title, data
    RegExp(r'^S-03a$'),
    RegExp(r'^Sheet S-03a$'),
    RegExp('^Level: ${RegExp.escape(kFootingLevel)}'),
  ];


  /// The Arabic stair plate, composed as the export composes it.
  List<DxfText> arabicStairPlate() {
    const base = StairInput(landingSupport: LandingSupport.beam, fcu: 30, fy: 400, coverMm: 20);
    const space = StairSpaceInput(openingLengthMm: 4000, openingWidthMm: 2800);
    final project = stairProjectAtStoreyHeightMm(3200);
    final solved = StairSpaceSolver.solve(space, project: project);
    final detail = StairDetailer.detail(
      spaceInput: space,
      base: base,
      space: solved,
    );
    final flight = detail.flights.first;
    final view = StairDxf(
      input: base,
      design: flight.design,
      projectName: kProjectName,
      date: DateTime(2026, 12, 27),
      language: SheetLanguage.arabic,
    ).build(sheet: false);
    final notes = const [
      'All dimensions in millimetres unless stated otherwise.',
      'Concrete grade f_cu = 30 N/mm2, steel f_y = 400 N/mm2.',
      'Bar marks refer to the schedule on the right of this sheet.',
    ];
    final paper = SheetComposer.paperFor(view, notes: notes);
    final probe = SheetComposer(
      frame: SheetFrame(
        paper: paper,
        title: 'STAIR DETAILS',
        number: 'S-10',
        scale: 'as noted',
        project: kProjectName,
        date: DateTime(2026, 12, 27),
        level: kStairLevel,
        notes: notes,
      ),
    );
    final scale = probe.scaleFor(view)!;
    final composer = SheetComposer(
      frame: SheetFrame(
        paper: paper,
        title: 'STAIR DETAILS',
        number: 'S-10',
        scale: scale.label,
        project: kProjectName,
        date: DateTime(2026, 12, 27),
        level: kStairLevel,
        notes: [for (final n in notes) SheetFrame.arabicOf(n) ?? n],
        unitsPerMm: scale.denominator,
        language: SheetLanguage.arabic,
      ),
    )..place(view, label: 'STAIR ST1', scale: scale);
    composer.schedule(stairElementSchedule(detail, space: space, base: base));
    expect(composer.problems, isEmpty,
        reason: 'S-10: ${composer.problems.join('; ')}');
    return readDxf(composer.build().toDxf()).texts;
  }


  /// The Arabic combined footing plate.
  List<DxfText> arabicFootingPlate() {
    final cf = CombinedFootingDesign.tryFrom(
      const CombinedFootingInput(eSoilKnm2: 20000, dead1Kn: null, dead2Kn: null, qAllKnm2: 200, fcu: 30, fy: 400),
    )!;
    final view = CombinedFootingDxf(
      design: cf,
      projectName: kProjectName,
      date: DateTime(2026, 12, 27),
      language: SheetLanguage.arabic,
    ).build(sheet: false);
    final notes = const [
      'All dimensions in millimetres unless stated otherwise.',
      'Concrete grade f_cu = 30 N/mm2, steel f_y = 400 N/mm2.',
      'The two columns are set out from the grid on {0}.',
    ];
    final paper = SheetComposer.paperFor(view, notes: notes);
    final probe = SheetComposer(
      frame: SheetFrame(
        paper: paper,
        title: 'COMBINED FOOTING DETAILS',
        number: 'S-03A',
        scale: 'as noted',
        project: kProjectName,
        date: DateTime(2026, 12, 27),
        level: kFootingLevel,
        notes: notes,
      ),
    );
    final scale = probe.scaleFor(view)!;
    final composer = SheetComposer(
      frame: SheetFrame(
        paper: paper,
        title: 'COMBINED FOOTING DETAILS',
        number: 'S-03A',
        scale: scale.label,
        project: kProjectName,
        date: DateTime(2026, 12, 27),
        level: kFootingLevel,
        notes: [for (final n in notes) SheetFrame.arabicOf(n) ?? n],
        unitsPerMm: scale.denominator,
        language: SheetLanguage.arabic,
      ),
    )..place(view, label: 'COMBINED FOOTING CF1', scale: scale);
    composer.schedule(combinedFootingElementSchedule(cf));
    expect(composer.problems, isEmpty,
        reason: 'S-06: ${composer.problems.join('; ')}');
    return readDxf(composer.build().toDxf()).texts;
  }


  /// The pile cap's drawing, which has no plate of the set yet (S-05 is refused
  /// until its top mesh has bars) but is printed on the sheet it is called onto.
  List<DxfText> arabicPileCapDrawing() {
    final design = PileCapDesign.tryFrom(
      const PileCapInput(
        exposureWmaxMm: 0.20, // section 2 of table 4-11
        pileCapacityKn: 1500,
        pileCount: 9,fcu: 30, fy: 400, maxAggregateMm: 20),
    )!;
    return readDxf(
      PileCapDxf(
        design: design,
        name: 'PC1',
        projectName: kProjectName,
        date: DateTime(2026, 12, 27),
        language: SheetLanguage.arabic,
      ).build().toDxf(),
    ).texts;
  }


  /// The slab's drawing, which has no plate of the set yet.
  List<DxfText> arabicSlabDrawing() {
    const inputs = SlabInputs(
      fcu: 30,
      fy: 400,
      cover: 25,
      barDiameter: 12,
      thickness: 180,
    );
    final panel = designOneWayPanel(
      spanM: 4.0,
      otherSpanM: 8.0,
      wu: 12.5,
      fcu: inputs.fcu,
      fy: inputs.fy,
      thickness: inputs.thickness,
      cover: inputs.cover,
      barDiameter: inputs.barDiameter,
      continuity: 1,
    liveKnm2: 2.0,
    waiverRow: DeflectionTableRow.solid,
    teeFactor: 1.0,
    );
    return readDxf(
      SlabDxf.document(
        project: Project(name: kProjectName),
        inputs: inputs,
        panel: panel,
        lang: 'ar',
      ).toDxf(),
    ).texts;
  }


  /// The Arabic pile cap plate, which is published with its gaps stated rather
  /// than withheld.
  List<DxfText> arabicPileCapPlate() {
    const capInput = PileCapInput(
      exposureWmaxMm: 0.20, // section 2 of table 4-11
        pileCapacityKn: 1500,
        pileCount: 9,fcu: 30, fy: 400, maxAggregateMm: 20);
    final cap = PileCapDesign.tryFrom(capInput)!;
    final capResult = designPileCap(capInput)!;
    final view = PileCapDxf(
      design: cap,
      name: 'PC1',
      projectName: kProjectName,
      date: DateTime(2026, 12, 27),
      language: SheetLanguage.arabic,
    ).build(sheet: false);
    final notes = const [
      'All dimensions in millimetres unless stated otherwise.',
      'Concrete grade f_cu = 30 N/mm2, steel f_y = 400 N/mm2.',
      'Piles are not drawn on this sheet: the pile layout is {0}.',
    ];
    final paper = SheetComposer.paperFor(view, notes: notes);
    final probe = SheetComposer(
      frame: SheetFrame(
        paper: paper,
        title: 'PILE CAP DETAILS',
        number: 'S-03B',
        scale: 'as noted',
        project: kProjectName,
        date: DateTime(2026, 12, 27),
        level: kFootingLevel,
        notes: notes,
      ),
    );
    final scale = probe.scaleFor(view)!;
    final composer = SheetComposer(
      frame: SheetFrame(
        paper: paper,
        title: 'PILE CAP DETAILS',
        number: 'S-03B',
        scale: scale.label,
        project: kProjectName,
        date: DateTime(2026, 12, 27),
        level: kFootingLevel,
        notes: [for (final n in notes) SheetFrame.arabicOf(n) ?? n],
        unitsPerMm: scale.denominator,
        language: SheetLanguage.arabic,
      ),
      publishWithGaps: true,
    )..place(view, label: 'PILE CAP PC1', scale: scale);
    composer.schedule(pileCapElementSchedule(capInput, capResult));
    expect(composer.problems, isEmpty,
        reason: 'S-05: ${composer.problems.join('; ')}');
    return readDxf(composer.build().toDxf()).texts;
  }

  /// The English on one Arabic plate against its baseline: a line added fails,
  /// a line that has been translated fails too, so the list can only shrink.
  void holdToBaseline(List<DxfText> texts, String baselinePath) {
    final english = <String>[
      for (final t in texts)
        if (!arabicScript.hasMatch(t.text) &&
            latinWord.hasMatch(t.text) &&
            !onlySymbols(t.text) &&
            !allowed.any((r) => r.hasMatch(plain(t.text).trim())))
          plain(t.text).trim(),
    ]..sort();
    final file = File(baselinePath);
    final baseline = file.existsSync()
        ? (file.readAsLinesSync()
              .map((l) => l.trim())
              .where((l) => l.isNotEmpty && !l.startsWith('#'))
              .toList()
            ..sort())
        : <String>[];
    final added = english.where((e) => !baseline.contains(e)).toList();
    final gone = baseline.where((b) => !english.contains(b)).toList();
    expect(added, isEmpty,
        reason: 'English on the Arabic plate, and not in the baseline:\n'
            '${added.join('\n')}');
    expect(gone, isEmpty,
        reason: 'these lines are no longer English on the plate; take them out '
            'of $baselinePath so the list keeps shrinking:\n${gone.join('\n')}');
  }

  test('the Arabic plate carries no English the allowlist does not name', () {
    final texts = arabicPlate();
    final english = <String>[
      for (final t in texts)
        if (!arabicScript.hasMatch(t.text) &&
            latinWord.hasMatch(t.text) &&
            !onlySymbols(t.text) &&
            !allowed.any((r) => r.hasMatch(plain(t.text).trim())))
          plain(t.text).trim(),
    ]..sort();

    final baselineFile =
        File('test/dxf/plate_arabic_baseline.txt');
    final baseline = baselineFile.existsSync()
        ? (baselineFile.readAsLinesSync()
              .map((l) => l.trim())
              .where((l) => l.isNotEmpty && !l.startsWith('#'))
              .toList()
            ..sort())
        : <String>[];

    final added = english.where((e) => !baseline.contains(e)).toList();
    final gone = baseline.where((b) => !english.contains(b)).toList();
    expect(added, isEmpty,
        reason: 'English on the Arabic plate, and not in the baseline:\n'
            '${added.join('\n')}');
    expect(gone, isEmpty,
        reason: 'these lines are no longer English on the plate; take them out '
            'of plate_arabic_baseline.txt so the list keeps shrinking:\n'
            '${gone.join('\n')}');
  });

  test('the Arabic stair plate carries no English the allowlist does not name',
      () {
    holdToBaseline(arabicStairPlate(), 'test/dxf/plate_arabic_baseline_stair.txt');
  });

  test('the Arabic combined footing plate carries no English the allowlist does not name',
      () {
    holdToBaseline(arabicFootingPlate(),
        'test/dxf/plate_arabic_baseline_footing.txt');
  });

  test('the Arabic pile cap drawing carries no English the allowlist does not name',
      () {
    holdToBaseline(arabicPileCapDrawing(),
        'test/dxf/plate_arabic_baseline_pilecap.txt');
  });

  test('the Arabic slab drawing carries no English the allowlist does not name',
      () {
    holdToBaseline(arabicSlabDrawing(),
        'test/dxf/plate_arabic_baseline_slab.txt');
  });

  test('the Arabic pile cap plate carries no English the allowlist does not name',
      () {
    holdToBaseline(arabicPileCapPlate(),
        'test/dxf/plate_arabic_baseline_pilecap_plate.txt');
  });

  test('an English line nobody handed in fails the gate', () {
    // The allowance is built from the values the sheet is given, so the test
    // that it still bites cannot be the same test that proves it allows them.
    // A sentence that is not one of those values - not the project, not a
    // level, not a symbol, not a title the caller passes - has to come back as
    // English on an Arabic plate.
    final List<DxfText> plate = <DxfText>[
      ...arabicPlate(),
      DxfText('SOMETHING NOBODY HANDED IN', 10, 10, 3, 0, 'TEXT', 0),
    ];
    expect(
      () => holdToBaseline(plate, 'test/dxf/plate_arabic_baseline.txt'),
      throwsA(isA<TestFailure>()),
      reason: 'the gate allowed an English sentence the fixture never handed in',
    );
  });

}
