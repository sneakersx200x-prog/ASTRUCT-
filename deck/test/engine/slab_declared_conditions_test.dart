// The sheet says who decided, not who the app assumed.
//
// Two of the five conditions of the deflection table are statements about the
// building - "ordinary use" and "the finishes tolerate the deflection". The app
// defaults both to true and no screen asks for either, and the sheet printed
// "declared by the engineer" anyway: a declaration nobody made, read as a fact.
// These tests hold the two states apart, so the sentence on the paper changes
// with the truth and not with the default.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_thickness_path.dart';

SlabThickness _thickness({
  bool ordinaryUse = true,
  bool finishes = true,
  bool ordinaryDeclared = false,
  bool finishesDeclared = false,
}) =>
    slabThickness(
      shortMm: 4000,
      longMm: 5000,
      liveKnm2: 2.0,
      fy: 400,
      betaP: 1.0,
      shortContinuity: 2,
      ordinaryUse: ordinaryUse,
      finishesTolerate: finishes,
      ordinaryUseDeclared: ordinaryDeclared,
      finishesDeclared: finishesDeclared,
    );

String _against(SlabThickness t, String conditionStart) => t.conditionsMet
    .firstWhere((SlabCondition c) => c.name.startsWith(conditionStart))
    .against;

void main() {
  test('an assumed value is named as the app\'s, not the engineer\'s', () {
    final SlabThickness t = _thickness();
    final String use = _against(t, 'loads uniformly distributed');
    final String finishes = _against(t, 'non-structural elements');
    // ignore: avoid_print
    print('assumed: "$use" / "$finishes"');
    expect(use.contains('no one was asked'), isTrue,
        reason: 'the sheet claims a declaration for a value nobody entered: '
            '"$use"');
    expect(finishes.contains('no one was asked'), isTrue, reason: finishes);
    expect(use.contains('declared by the engineer'), isFalse);
    expect(finishes.contains('declared by the engineer'), isFalse);
  });

  test('a value the engineer stated says so', () {
    final SlabThickness t = _thickness(
      ordinaryDeclared: true,
      finishesDeclared: true,
    );
    expect(_against(t, 'loads uniformly distributed'),
        contains('chosen by the engineer'));
    expect(_against(t, 'non-structural elements'),
        contains('chosen by the engineer'));
  });

}
