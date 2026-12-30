import 'dart:math' as math;

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/design/quantities/stair_quantities.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

/// The building this file measures: one bay of 4 m by 5 m, five floors, and the
/// stair marked in that bay.
BuildingModel modelWithStair({int floors = 5, double storeyHeightM = 3.1}) =>
    BuildingModel.forTests(
      xSpans: const <double>[4],
      ySpans: const <double>[5],
      floors: floors,
      slabThicknessM: 0.15,
      columnSideM: 0.4,
      beamWidthM: 0.25,
      storeyHeightM: storeyHeightM,
      stairI: 0,
      stairJ: 0,
    );

void main() {
  group('the stair concrete', () {
    test('a plan with no stair bay marked counts no stair, and says so', () {
      final model = BuildingModel.forTests(
        xSpans: const <double>[4],
        ySpans: const <double>[5],
        floors: 5,
        slabThicknessM: 0.15,
        columnSideM: 0.4,
        beamWidthM: 0.25,
      );
      final stair = stairQuantityFor(model);
      expect(stair.volumeM3, isNull);
      expect(stair.missing, isNotNull);
      expect(stair.missing, isNotEmpty);
    });

    test('the marked bay is the opening the stair is laid out in', () {
      final stair = stairQuantityFor(modelWithStair());
      expect(stair.volumeM3, isNotNull);
      // The bay is 4000 by 5000, so the flight runs along the 5000 side.
      expect(stair.flightRunMm, greaterThan(0));
      expect(stair.risersPerFlight, isNotEmpty);
      expect(stair.widthMm, greaterThan(0));
    });

    test('the volume is the waist, the steps and the landing, worked '
        'independently of the cosine', () {
      final model = modelWithStair();
      final stair = stairQuantityFor(model);
      expect(stair.volumeM3, isNotNull);

      final width = stair.widthMm / 1000.0;
      final waist = stair.waistMm / 1000.0;
      final riser = stair.riserMm / 1000.0;
      final tread = stair.treadMm / 1000.0;

      var expected = 0.0;
      for (final risers in stair.risersPerFlight) {
        final goings = risers - 1;
        // Each flight's own run, and the sloping length from the run and the
        // rise themselves, not from the cosine the engine prints.
        final run = goings * tread;
        final rise = goings * riser;
        final slopeLength = math.sqrt(run * run + rise * rise);
        expected += slopeLength * width * waist;
        expected += goings * 0.5 * tread * riser * width;
      }
      // The landing between the flights, at the module's 150 mm.
      expected += (stair.midLandingMm / 1000.0) * width * 0.150;

      expect(stair.perRunM3, closeTo(expected, 1e-9));
      expect(stair.volumeM3, closeTo(expected * stair.runs, 1e-9));
    });

    test('one run per floor, and the total is the runs times one run', () {
      final three = stairQuantityFor(modelWithStair(floors: 3));
      final five = stairQuantityFor(modelWithStair(floors: 5));
      expect(three.runs, 3);
      expect(five.runs, 5);
      expect(three.perRunM3, closeTo(five.perRunM3, 1e-12));
      expect(five.volumeM3!, closeTo(three.volumeM3! * 5 / 3, 1e-9));
    });

    test('the row names the waist as the module input, not a design', () {
      final stair = stairQuantityFor(modelWithStair());
      expect(stair.source, contains('150'));
      expect(stair.source.toLowerCase(), contains('waist'));
    });
  });

  group('the stair steel', () {
    BuildingModel withGrades() {
      // The cover the stair is detailed to. It is read before anything else
      // about a stair, so a fixture that expects a count has to carry one - and
      // it comes in the project the way a saved project carries it, not typed
      // by hand: a test that writes a storage key pins the shape of storage,
      // which is the debt `dead_storage_key_test` holds us to.
      final Project p = Project(
        name: 'grades',
        modules: <String, Map<String, dynamic>>{
          'cover': <String, dynamic>{'slab': 25},
        },
      );
      p.put(StorageKey.slabFcu, 30);
      p.put(StorageKey.slabFy, 400);
      p.put(StorageKey.slabBarDia, 16);
      // The stair's design reads the floor-to-floor from the project, the way
      // the app's own project carries it.
      p.put(StorageKey.modelStoreyHeightM, 3.1);
      // What carries the landing edge. The stair engine refuses a stair whose
      // landing stands on nothing, so a fixture that expects a design states
      // it - the same way the stair page states it.
      p.put(StorageKey.stairLandingSupport, 'beam');
      return BuildingModel.forTests(
        xSpans: const <double>[4],
        ySpans: const <double>[5],
        floors: 5,
        slabThicknessM: 0.15,
        columnSideM: 0.4,
        beamWidthM: 0.25,
        storeyHeightM: 3.1,
        stairI: 0,
        stairJ: 0,
        inputs: ProjectInputs(project: p),
      );
    }

    test('no bay, no steel, and the reason is the bay', () {
      final model = BuildingModel.forTests(
        xSpans: const <double>[4],
        ySpans: const <double>[5],
        floors: 5,
        slabThicknessM: 0.15,
        columnSideM: 0.4,
        beamWidthM: 0.25,
      );
      final steel = stairSteelFor(model, fy: 400);
      expect(steel.kg, isNull);
      expect(steel.missing, isNotNull);
    });

    test('with no support stated the steel is a dash, and the reason names '
        'the input', () {
      // The cover first and the support second: this test is about the
      // support's sentence, so it carries the cover the stair also needs. In
      // the project's own modules, so no test writes a storage key by hand.
      final Project p = Project(
        name: 'no support',
        modules: <String, Map<String, dynamic>>{
          'cover': <String, dynamic>{'slab': 25},
        },
      );
      p.put(StorageKey.slabFcu, 30);
      p.put(StorageKey.slabFy, 400);
      p.put(StorageKey.modelStoreyHeightM, 3.1);
      final BuildingModel model = BuildingModel.forTests(
        xSpans: const <double>[4],
        ySpans: const <double>[5],
        floors: 5,
        slabThicknessM: 0.15,
        columnSideM: 0.4,
        beamWidthM: 0.25,
        storeyHeightM: 3.1,
        stairI: 0,
        stairJ: 0,
        inputs: ProjectInputs(project: p),
      );
      final StairSteel steel = stairSteelFor(model, fy: 400);
      expect(steel.kg, isNull);
      // Not 'the design refused': the engine's own sentence, which names the
      // input a reader can enter.
      expect(
        steel.missing,
        contains(tr('the support at the landing level, a beam or a wall')),
      );
    });

    test('a marked bay with grades weighs the schedule\'s own rows', () {
      final steel = stairSteelFor(withGrades(), fy: 400);
      expect(steel.kg, isNotNull, reason: steel.missing);
      expect(steel.kg!, greaterThan(0));
      // One run per floor, and the total is the runs times one run.
      expect(steel.runs, 5);
      expect(steel.kg!, closeTo(steel.perRunKg * 5, 1e-9));
      // The rows are the schedule's marks, not a single invented number: the
      // main bar, the crank, the top over the support, the distribution, the
      // landing's two ways, the nosing bar.
      expect(steel.rows.length, 7);
      expect(steel.rows.first.mark, 'ST1-S1');
      expect(steel.rows.fold<double>(0, (double a, r) => a + r.kg),
          closeTo(steel.perRunKg, 1e-9));
    });
  });
}
