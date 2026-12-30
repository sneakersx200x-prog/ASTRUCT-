import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/results/bill_blockers.dart';
import 'package:astruct/engine/results/project_reading.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/quantities/quantity_board.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

// The quantities pill prints «أكبر سبب: …» and the cause comes from the
// engine, through reasonClause(), which cuts the sentence at its first colon
// and comma. A clause that is not a dictionary key falls back to English, and
// English inside an Arabic sentence is what the user saw. This walks the
// project from nothing to loaded and holds every clause the board produces to
// the dictionary.
void main() {
  test('every clause the board can produce is a dictionary key', () async {
    final Directory dir = Directory('/tmp/clause-projects4');
    if (dir.existsSync()) dir.deleteSync(recursive: true);
    dir.createSync(recursive: true);
    final AppState state = AppState(webFonts: false, store: ProjectStore(files: IoProjectFiles(dir)));
    final (Project p, _) = await state.createProject('مبنى',
        xSpans: <double>[5, 5], ySpans: <double>[6, 6], floors: 2,
        storeyHeightM: 3.0, columnSideM: 0.5, beamWidthM: 0.25, slabThicknessM: 0.14);
    final Set<String> all = <String>{};
    void collect() {
      final BuildingModel? model = state.model;
      if (model == null) return;
      final QuantityBoard? board = ProjectReading.read(project: p, model: model).board;
      if (board == null) return;
      for (final QuantityLine line in board.notMeasured) {
        final String? r = line.missing;
        if (r == null || r.trim().isEmpty) continue;
        all.add(reasonClause(r));
      }
    }
    collect();
    p.put(StorageKey.modelColumnEndCase, 2);
    collect();
    for (final MapEntry<String, double> v in <String, double>{
      'fcu': 30, 'fy': 420, 'cover': 25, 'barDia': 12, 'thickness': 140,
      'spanM': 5, 'otherSpanM': 6, 'wu': 12.5,
      'shortContinuity': 0, 'longContinuity': 0, 'wDead': 9.0, 'wLive': 2.0,
    }.entries) { p.put(StorageKey.of('slab', v.key)!,  v.value); }
    collect();
    for (final MapEntry<String, double> v in <String, double>{
      'gConc': 25, 'finishes': 1.5, 'plaster': 0.5, 'partitions': 1.0,
      'extra': 0.5, 'roofFinishes': 1.5, 'live': 2.0, 'roofLive': 1.5,
    }.entries) { p.put(StorageKey.of('loads', v.key)!,  v.value); }
    collect();
    final List<String> missing = <String>[
      for (final String c in all) if (!translations.containsKey(c)) c,
    ];
    // ignore: avoid_print
    print('CLAUSES=${all.length} MISSING=${missing.length} ${missing.join(" | ")}');
    expect(missing, isEmpty);
  });
}
