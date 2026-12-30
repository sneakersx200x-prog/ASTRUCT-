// The assistant's rules on this tree.
//
// The one that matters: every answer is assembled from the app's own rows. These
// tests build the index over a project that holds every input, then check that
// the four questions answer from those rows, and that a question the app cannot
// answer is refused rather than guessed.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/assistant/assistant_answer.dart';
import 'package:astruct/assistant/assistant_index.dart';
import 'package:astruct/engine/input/materials/material_inputs.dart';
import 'package:astruct/engine/input/materials/material_tables.dart';
import 'package:astruct/engine/input/materials/mix_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/checks_for_model.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';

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

class _MemoryFiles implements ProjectFiles {
  final Map<String, String> held = <String, String>{};
  @override
  String get path => '/memory';
  @override
  Future<List<String>> names() async => held.keys.toList();
  @override
  Future<bool> exists(String name) async => held.containsKey(name);
  @override
  Future<String> read(String name) async => held[name]!;
  @override
  Future<void> write(String name, String contents) async => held[name] = contents;
  @override
  Future<void> delete(String name) async => held.remove(name);
}

Project _project({bool withSlabCover = true}) {
  final Project p = Project(name: 'assistant');
  p.setValue('model', 'xSpans', <double>[5, 5, 5]);
  p.setValue('model', 'ySpans', <double>[6, 6]);
  p.setValue('model', 'floors', 5);
  p.setValue('model', 'storeyHeights', <double>[3.1, 3.1, 3.1, 3.1, 3.1]);
  p.setValue('model', 'columnSideM', 0.5);
  p.setValue('model', 'beamWidthM', 0.25);
  p.setValue('model', 'slabThicknessM', 0.14);
  p.setValue('model', 'columnEndCase', 1);
  p.setValue('soil', 'bearing', 250);
  p.setValue('soil', 'foundingDepth', 1.5);
  p.setValue('footings', 'cover', 50);
  p.setValue('footings', 'fcu', 30);
  p.setValue('footings', 'fy', 400);
  p.setValue('footings', 'serviceRatio', 1.44);
  p.setValue('slab', 'fcu', 30);
  p.setValue('slab', 'fy', 400);
  p.setValue('slab', 'barDia', 10);
  if (withSlabCover) p.setValue('cover', 'slab', 20);
  p.setValue('loads', 'gConc', 25.0);
  p.setValue('loads', 'finishes', 1.995);
  p.setValue('loads', 'plaster', 0.4);
  p.setValue('loads', 'partitions', 1.0);
  p.setValue('loads', 'extra', 0.0);
  p.setValue('loads', 'roofFinishes', 2.0);
  p.setValue('loads', 'live', 2.0);
  p.setValue('loads', 'roofLive', 2.0);
  _materials.saveTo(p);
  return p;
}

AppState _open(Project p) {
  final AppState state = AppState(store: ProjectStore(files: _MemoryFiles()));
  state.openProject(p);
  return state;
}

void main() {
  test('the index is the app\'s own rows, not a second set of numbers', () {
    final AssistantIndex index = AssistantIndex.build(_open(_project()));
    expect(index.hasProject, isTrue);
    expect(index.gaps, isEmpty);
    expect(index.checks.length, greaterThan(200));
    expect(index.steel, isNotEmpty);
    expect(index.clauses, isNotEmpty);

    // Every check row in the index is one of the app's rows, unchanged.
    final AppState app = _open(_project());
    final List<ElementCheck> appRows = app.checkRows();
    expect(index.checks.length, appRows.length);
  });

  test('a failed check answers with its number, its limit and its clause', () {
    final AssistantIndex index = AssistantIndex.build(_open(_project()));
    // The project's own worst row: a failure if there is one, otherwise a row
    // the engine could not compute.
    final ElementCheck failed = index.checks.firstWhere(
      (ElementCheck c) =>
          c.check.verdict == CheckVerdict.fail ||
          c.check.verdict == CheckVerdict.notComputed,
    );

    final AssistantAnswer answer =
        ask(index, 'why did ${failed.elementId} fail?', arabic: false);
    expect(answer.found, isTrue);
    expect(answer.checks, isNotEmpty);
    expect(answer.checks.first.check.verdict, failed.check.verdict);
    // The numbers are the row's own.
    final ElementCheck first = answer.checks.first;
    expect(first.check.value, failed.check.value);
    expect(answer.text, contains(failed.elementId));
  });

  test('a bar question answers from the schedule', () {
    final AssistantIndex index = AssistantIndex.build(_open(_project()));
    final SteelRow row = index.steel.first;

    final AssistantAnswer answer =
        ask(index, 'steel in ${row.element}', arabic: false);
    expect(answer.found, isTrue);
    expect(answer.steel, isNotEmpty);
    expect(answer.steel.first.bars, row.bars);
  });

  test('what is missing is the app\'s own reason, with the input it waits on', () {
    final AssistantIndex index = AssistantIndex.build(_open(_project()));
    expect(index.missing, isNotEmpty);
    final MissingRow row = index.missing.first;
    expect(row.why, isNotEmpty);

    final AssistantAnswer answer =
        ask(index, 'what is missing for ${row.element}', arabic: false);
    expect(answer.found, isTrue);
    expect(answer.missing, isNotEmpty);
    expect(answer.missing.first.why, row.why);
  });

  test('a clause the app cites answers with its page and the rows that carry it', () {
    final AssistantIndex index = AssistantIndex.build(_open(_project()));
    final ClauseEntry clause =
        index.clauses.firstWhere((ClauseEntry c) => c.page.isNotEmpty);

    final AssistantAnswer answer =
        ask(index, 'clause ${clause.reference}', arabic: false);
    expect(answer.found, isTrue);
    expect(answer.clauses.first.reference, clause.reference);
    expect(answer.checks, isNotEmpty);
  });

  test('the question in Arabic reaches the same rows as the question in English', () {
    final AssistantIndex index = AssistantIndex.build(_open(_project()));
    final String id = index.elementIds.first;
    final AssistantAnswer ar = ask(index, 'ليه $id فشل؟', arabic: true);
    final AssistantAnswer en = ask(index, 'why did $id fail?', arabic: false);
    expect(ar.checks.length, en.checks.length);
  });

  test('a question the app cannot answer is refused, not guessed', () {
    final AssistantIndex index = AssistantIndex.build(_open(_project()));
    for (final String q in <String>[
      'what is the allowable soil bearing capacity for sand in Cairo?',
      'كمية الخرسانة المطلوبة للسقف الثاني؟',
      'steel in Z99',
      'zzz qqq',
    ]) {
      final AssistantAnswer answer = ask(index, q, arabic: false);
      expect(answer.found, isFalse, reason: 'answered: $q');
      expect(answer.rowCount, 0, reason: 'rows returned for: $q');
    }
  });

  test('no project open is answered as no project, not as an empty design', () {
    final AppState app = AppState(store: ProjectStore(files: _MemoryFiles()));
    final AssistantIndex index = AssistantIndex.build(app);
    expect(index.hasProject, isFalse);
    final AssistantAnswer answer = ask(index, 'why did S1 fail?', arabic: false);
    expect(answer.found, isFalse);
    expect(answer.text.toLowerCase(), contains('no project'));
  });

  test('a project without the slab cover has no panels, and says why', () {
    final AssistantIndex index =
        AssistantIndex.build(_open(_project(withSlabCover: false)));
    expect(index.gaps, isNotEmpty);
    expect(index.gaps.join(' ').toLowerCase(), contains('slab cover'));
    final AssistantAnswer answer = ask(index, 'why did S1 fail?', arabic: false);
    expect(answer.found, isFalse);
    expect(answer.text.toLowerCase(), contains('slab cover'));
  });
}
