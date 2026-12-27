import 'package:flutter_test/flutter_test.dart';

import '../../lib/engine/design/slab/slab_top_mesh.dart';

void main() {
  test('بند ٩ ص.٦-٧: the 160 mm threshold, the 20 % share and the 5 φ8 floor', () {
    // Exactly 160 is not "greater than 160": no mesh is asked for.
    // t = 160, 160 > 160 false -> required 0.
    final at160 = slabTopMeshRequirement(thicknessMm: 160, mainMm2PerM: 2000);
    expect(at160.applies, isFalse);
    expect(at160.requiredMm2PerM, 0);

    // t = 180 > 160, main 400: 0.20 × 400 = 80.0, floor 5 × π × 8²/4 = 251.3,
    // so the floor governs at 251.3 mm²/m.
    final thin = slabTopMeshRequirement(thicknessMm: 180, mainMm2PerM: 400);
    expect(thin.applies, isTrue);
    expect(thin.fractionMm2PerM, closeTo(80.0, 0.01));
    expect(thin.floorMm2PerM, closeTo(251.33, 0.01));
    expect(thin.requiredMm2PerM, closeTo(251.33, 0.01));
    expect(thin.fractionGoverns, isFalse);

    // t = 200, main 2000: 0.20 × 2000 = 400.0 > 251.3, so the share governs.
    final thick = slabTopMeshRequirement(thicknessMm: 200, mainMm2PerM: 2000);
    expect(thick.fractionMm2PerM, closeTo(400.0, 0.01));
    expect(thick.requiredMm2PerM, closeTo(400.0, 0.01));
    expect(thick.fractionGoverns, isTrue);

    // The line carries both legs with their own units, says which one governs,
    // and says the word "قراية" for the meaning of the main steel. Its English
    // twin is one sentence too, so a page set to English never draws the Arabic.
    expect(thin.lineAr, contains('251.3 مم²/م'));
    expect(thin.lineAr, contains('80.0 مم²/م'));
    expect(thin.lineAr, contains('الحاكم الأرضية'));
    expect(thick.lineAr, contains('قراية'));
    expect(thick.lineAr, contains('الحاكم النسبة'));
    expect(thin.lineEn, contains('251.3 mm²/m'));
    expect(thin.lineEn, contains('the floor governs'));
    expect(thick.lineEn, contains('the share governs'));
    expect(thin.lineEn, isNot(contains('قراية')));
  });
}
