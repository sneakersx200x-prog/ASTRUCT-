// Zero continuous edges is a number the engineer states, not one the app fills.
//
// The reader turned an absent key into 0, so a continuous panel whose count
// was never entered was designed as simply supported - and a simply supported
// panel carries no hogging steel over its supports at all. The number is still
// 0 when he typed 0; what changed is that "he typed nothing" now says so.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/slab_from_project.dart';

Project _project({double? shortContinuity, double? longContinuity}) => Project(
  name: 'P',
  modules: <String, Map<String, dynamic>>{
    'slab': <String, dynamic>{
      'fcu': 30.0,
      'fy': 400.0,
      'barDia': 12.0,
      'wDead': 6.0,
      'wLive': 3.0,
      if (shortContinuity != null) 'shortContinuity': shortContinuity,
      if (longContinuity != null) 'longContinuity': longContinuity,
    },
    // The project's exposure section, the one the reference project carries
    // (reference_project.dart:138). Without it the cover table cannot be
    // entered and the slab's cover is null, so `missing` reports the cover and
    // this file's tests would be measuring the cover, not the continuity.
    'cover': <String, dynamic>{'slab': 25.0, 'crackSection': 'second'},
  },
);

void main() {
  test('an empty continuity field is missing, not zero', () {
    final SlabFromProject read = slabFromProject(_project());
    expect(read.continuityStated, isFalse);
    expect(read.missing, isNotEmpty,
        reason: 'the design would start on a continuity nobody stated');
  });

  test('a typed zero is a number, and the panel designs', () {
    final SlabFromProject read =
        slabFromProject(_project(shortContinuity: 0, longContinuity: 0));
    expect(read.continuityStated, isTrue);
    expect(read.shortContinuity, 0);
    expect(read.longContinuity, 0);
    expect(read.missing, isEmpty);
  });

  test('a typed one is read as one, not as absent', () {
    final SlabFromProject read =
        slabFromProject(_project(shortContinuity: 1, longContinuity: 2));
    expect(read.continuityStated, isTrue);
    expect(read.shortContinuity, 1);
    expect(read.longContinuity, 2);
    expect(read.missing, isEmpty);
  });
}
