// A project saved before today's fields existed must open after them, with the
// same numbers. The new fields are optional and the readers have no fallback:
// an old map has no 'liveSustainedShare' key, the stair comes back without it,
// and the design it produces is the design the old map produced.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/stair_detailing.dart';
import 'package:astruct/stair_engine.dart';
import 'package:astruct/stair_space.dart';
import 'package:astruct/stairs_project.dart';

/// A stair as it was written before the sustained share existed.
Map<String, dynamic> _oldBase() => {
  'goingMm': 300.0,
  'riserMm': 175.0,
  'goingsPerFlight': 10,
  'flightWidthM': 1.2,
  'thicknessMm': 150.0,
  'bearingMm': 200.0,
  'centrelineMm': 3500.0,
  'restraint': 'simplySupported',
  'loading': 'static',
  'finishesKnm2': 1.5,
  'liveKnm2': 3.0,
  'fcu': 25.0,
  'fy': 400.0,
  'barMm': 12.0,
  'coverMm': 20.0,
  'landingBeam': false,
  'landingSupport': 'notStated',
  'type': 'waistSlab',
  'thicknessMode': 'manual',
};

void main() {
  test('an old stair map loads, and its design is the same design', () {
    final loaded = StairInput.fromJson(_oldBase());
    expect(loaded.liveSustainedShare, isNull);
    final direct = StairEngine.run(
      StairInput(
        fcu: 25,
        fy: 400,
        coverMm: 20,
        thicknessMm: 150,
        thicknessMode: StairThicknessMode.manual,
      ),
    );
    final fromMap = StairEngine.run(loaded);
    expect(fromMap.asRequired, closeTo(direct.asRequired, 1e-9));
    expect(fromMap.asProvided, closeTo(direct.asProvided, 1e-9));
    expect(fromMap.momentDesignKnmPerM, closeTo(direct.momentDesignKnmPerM, 1e-9));
    expect(fromMap.momentOverLimit, direct.momentOverLimit);
    expect(fromMap.spacingMm, direct.spacingMm);
  });

  test('an old project opens and its sheet reads the same', () {
    final project = StairsProject();
    // A waist the table does not exempt, so the row has to say why it cannot
    // calculate rather than fall back on a share nobody entered.
    final old = _oldBase()..['thicknessMm'] = 90.0;
    project.loadJson({
      'space': const StairSpaceInput().toJson(),
      'base': old,
    });
    expect(project.base.liveSustainedShare, isNull);
    final detail = project.detail;
    expect(detail.refused, isFalse);
    final row = detail.checks.firstWhere((c) => c.name == 'Deflection');
    // No share in the old project: the row refuses by name, and it does not
    // invent one to get a number.
    expect(row.detail, contains('NOT CALCULATED'));
    expect(row.detail, contains('Sustained share of the live load'));
  });

  test('a saved map round-trips through today"s writer without loss', () {
    final base = StairInput.fromJson(_oldBase()).copyWith(liveSustainedShare: 0.3);
    final again = StairInput.fromJson(base.toJson());
    expect(again.liveSustainedShare, 0.3);
    expect(again.fcu, 25);
    expect(again.fy, 400);
  });
}
