import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/app_state.dart';
import 'package:astruct/building_model.dart';
import 'package:astruct/frame3_for_model.dart';
import 'package:astruct/frame3d.dart';
import 'package:astruct/frame_solver.dart';
import 'package:astruct/project_store.dart';

import 'fixtures/his_project.dart';

// One elimination, many load cases: the equality that makes it allowed.
//
// The space-frame envelope solves the same building eighteen times - gravity,
// then one live pattern per span - and every case shares one stiffness matrix.
// Solving them against one elimination is only legitimate if the answer is the
// answer gaussSolve gives one vector at a time, to the last bit: a column sized
// on a moment that moved in the fifteenth decimal is a column the sheet does not
// have. These tests are that claim, on random systems that force row swaps and
// on his own building.
//
// They are also the guard on the failure this whole exercise started from: if a
// later change makes a case carry something the stiffness depends on, the cases
// stop sharing one and the numbers move. Here they are compared, not assumed.

Frame3Case _caseOf(Frame3 frame) => Frame3Case(
  memberLoads: [
    for (final m in frame.members) (m.wDownKNm, m.wLocalY, m.wLocalZ),
  ],
  loads: frame.loads,
);

double _maxDisplacementGap(Frame3Result a, Frame3Result b) {
  var worst = 0.0;
  for (var i = 0; i < a.displacements.length; i++) {
    for (var d = 0; d < 6; d++) {
      final gap = (a.displacements[i][d] - b.displacements[i][d]).abs();
      if (gap > worst) worst = gap;
    }
  }
  return worst;
}

void main() {
  setUp(() {
    AppState.instance.project = Project(
      name: 'grades',
      modules: <String, Map<String, dynamic>>{
        'slab': <String, dynamic>{'fcu': 30, 'fy': 400},
      },
    );
  });
  tearDown(() => AppState.instance.project = null);

  test('one elimination answers a load vector exactly as gaussSolve does', () {
    final random = math.Random(20261227);
    for (final n in [12, 40, 96]) {
      // A matrix that forces row swaps: the diagonal is made small against the
      // off-diagonal terms, so a solver that skipped the pivot search would
      // divide by almost nothing and still look plausible.
      final a = List.generate(n, (_) => List<double>.filled(n, 0));
      for (var i = 0; i < n; i++) {
        for (var j = 0; j < n; j++) {
          a[i][j] = random.nextDouble() * 2 - 1;
        }
        a[i][i] = random.nextDouble() * 1e-3;
      }
      final b = [for (var i = 0; i < n; i++) random.nextDouble() * 100 - 50];
      final one = gaussSolve(a, b);
      final many = solveFactored(gaussFactor(a), b);
      for (var i = 0; i < n; i++) {
        expect(
          many[i],
          one[i],
          reason:
              'n=$n, degree $i: a vector solved against the elimination must '
              'be the vector gaussSolve returns, not a close one',
        );
      }
    }
  });

  test('a case solved against the shared stiffness is the frame alone', () {
    final model = hisProject().model;
    final frame = frame3ForModel(
      model,
      fcuMpa: 30,
      fcuForBeams: 30,
      fyForBeams: 400,
    );
    final alone = frame.frame.solve();
    final together = frame.frame.solveCases([_caseOf(frame.frame)]).single;
    expect(_maxDisplacementGap(alone, together), 0.0);
    for (var m = 0; m < alone.memberForces.length; m++) {
      expect(
        together.memberForces[m].momentZI,
        alone.memberForces[m].momentZI,
        reason: 'member $m: the end moment must be the same number',
      );
      expect(together.memberForces[m].axialI, alone.memberForces[m].axialI);
    }
  });

  test('a patterned case and the gravity case together are unchanged', () {
    final model = hisProject().model;
    final gravity = frame3ForModel(
      model,
      fcuMpa: 30,
      fcuForBeams: 30,
      fyForBeams: 400,
    );
    final pattern = frame3ForModel(
      model,
      fcuMpa: 30,
      fcuForBeams: 30,
      fyForBeams: 400,
      spanLiveFactor: (line, span) => line == 'X1' && span == 0 ? 1.0 : 0.0,
    );
    final gravityAlone = gravity.frame.solve();
    final patternAlone = pattern.frame.solve();
    final both = gravity.frame.solveCases([
      _caseOf(gravity.frame),
      _caseOf(pattern.frame),
    ]);
    expect(_maxDisplacementGap(gravityAlone, both[0]), 0.0);
    expect(_maxDisplacementGap(patternAlone, both[1]), 0.0);

    // The order of the cases is not a thing the answer may depend on.
    final reversed = gravity.frame.solveCases([
      _caseOf(pattern.frame),
      _caseOf(gravity.frame),
    ]);
    expect(_maxDisplacementGap(patternAlone, reversed[0]), 0.0);
    expect(_maxDisplacementGap(gravityAlone, reversed[1]), 0.0);
  });

  test('the envelope is the same envelope, case by case', () {
    final model = hisProject().model;
    final together = frame3Envelope(
      model,
      fcuMpa: 30,
      fcuForBeams: 30,
      fyForBeams: 400,
    );
    // The same cases, solved one at a time exactly as the envelope used to.
    final spans = <(String, int)>[
      for (final l in model.beamLines)
        for (var s = 0; s < l.beams.length; s++) (l.name, s),
    ];
    final best = <String, ColumnEnvelopeMoment>{};
    final names = <(String, double Function(String, int))>[
      ('gravity, all spans loaded', (_, _) => 1.0),
      for (final (lineName, spanIndex) in spans)
        (
          'live on $lineName span ${spanIndex + 1}',
          (String l, int s) => (l == lineName && s == spanIndex) ? 1.0 : 0.0,
        ),
    ];
    for (final (name, live) in names) {
      final mf = frame3ForModel(
        model,
        fcuMpa: 30,
        spanLiveFactor: live,
        fcuForBeams: 30,
        fyForBeams: 400,
      );
      for (final m in spaceColumnMoments(mf, mf.frame.solve(), model)) {
        final key = '${m.columnId}|${m.storey}';
        final prev = best[key];
        final xWins = prev == null || m.momentXKNm > prev.momentXKNm;
        final yWins = prev == null || m.momentYKNm > prev.momentYKNm;
        best[key] = ColumnEnvelopeMoment(
          columnId: m.columnId,
          storey: m.storey,
          momentXKNm: xWins ? m.momentXKNm : prev.momentXKNm,
          momentYKNm: yWins ? m.momentYKNm : prev.momentYKNm,
          governingCaseX: xWins ? name : prev.governingCaseX,
          governingCaseY: yWins ? name : prev.governingCaseY,
        );
      }
    }
    expect(together.moments.length, best.length);
    for (final m in together.moments) {
      final one = best['${m.columnId}|${m.storey}']!;
      expect(
        m.momentXKNm,
        one.momentXKNm,
        reason: '${m.columnId} storey ${m.storey}: Mx',
      );
      expect(
        m.momentYKNm,
        one.momentYKNm,
        reason: '${m.columnId} storey ${m.storey}: My',
      );
      expect(m.governingCaseX, one.governingCaseX);
      expect(m.governingCaseY, one.governingCaseY);
    }
    expect(together.casesSolved.length, names.length);
  });
}
