// A beam's continuity is the line's own fact, not a project setting.
//
// جدول ٢-٢٦ asks a continuous beam to be 180 mm wide and a simply supported one
// 250 mm, at two hours. The app read that row against a constant `true` on the
// cover card, so every line was classified continuous: a 200 mm simply
// supported line needs 250 mm by the table and the app passed it. A fire
// classification that is too generous is worse than a wrong number, because it
// is built on.
//
// The two tests below are the same beam, the same width, the same fire period,
// and the only difference is the number of spans in the line.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/app_state.dart';
import 'package:astruct/beam_loads.dart';
import 'package:astruct/beam_verdict.dart';
import 'package:astruct/building_model.dart';
import 'package:astruct/project_store.dart';

const double _fcu = 30;
const double _fy = 420;

void main() {
  setUp(() {
    AppState.instance.project = Project(
      name: 'continuity',
      modules: <String, Map<String, dynamic>>{
        'slab': <String, dynamic>{'fcu': _fcu, 'fy': _fy},
        // The beam's width, read by the cover card from the model.
        'model': <String, dynamic>{'beamWidthM': 0.2},
      },
    );
  });
  tearDown(() => AppState.instance.project = null);

  BeamLineDesign design(BuildingModel model) => designBeamLineWithLoads(
    model,
    model.beamLines.first,
    columnWidthM: model.columnSideM,
    fcu: _fcu,
    fy: _fy,
    firePeriodHours: 2,
  )!;

  test('a single span is simply supported, and 200 mm fails the 250 it asks', () {
    final model = BuildingModel(
      xSpans: const [6],
      ySpans: const [6],
      floors: 5,
      storeyHeightM: 3.1,
    );
    final line = design(model);

    expect(line.continuous, isFalse);
    expect(model.beamLines.first.beams.length, 1);

    final r = beamVerdictOf(line);
    expect(r.verdict, BeamVerdict.fail);
    expect(r.reason, contains('250'));
    // The reason names where the classification came from, so the assumption is
    // not hidden behind a number.
    expect(line.design.fireLine, contains('from its own spans'));
  });

  test(
    'two spans are one continuous member, and 200 mm passes the 180 it asks',
    () {
      final model = BuildingModel(
        xSpans: const [5, 5],
        ySpans: const [6],
        floors: 5,
        storeyHeightM: 3.1,
      );
      final line = design(model);

      expect(line.continuous, isTrue);
      expect(model.beamLines.first.beams.length, 2);
      expect(beamVerdictOf(line).verdict, BeamVerdict.pass);
    },
  );
}
