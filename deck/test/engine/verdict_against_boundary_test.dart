// `verdictAgainst` and the value that sits exactly on its limit.
//
// The helper called anything at or above 95 % of its limit a REVIEW, and the
// limit itself fell inside that: a design computed exactly on the clause's
// number came out amber. A review is meant to say "this needs an engineer's
// judgement", and a number that meets the clause does not - so amber lit up on
// every compliant design drawn on the limit, which is how a warning colour
// stops meaning anything.
//
// The band is still there and still asks for a look; what changed is that the
// limit is no longer inside it. Both directions are pinned here, and so is the
// tolerance: a value equal on paper arrives as 1.0000000001 of its limit in
// floating point, and the equality has to be read the way the arithmetic reads
// it.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/results/check.dart';

void main() {
  group('a ceiling: the value may not go over', () {
    test('exactly at the limit passes', () {
      expect(verdictAgainst(value: 100, limit: 100), CheckVerdict.pass,
          reason: '«لا يزيد عن 100» includes 100');
    });

    test('a hair over fails, and a hair under is in the review band', () {
      expect(verdictAgainst(value: 100.001, limit: 100), CheckVerdict.fail);
      expect(verdictAgainst(value: 99.9, limit: 100), CheckVerdict.review,
          reason: 'inside the limit but inside the 5 % band: worth a look');
      expect(verdictAgainst(value: 90, limit: 100), CheckVerdict.pass);
    });

    test('the equality is read with the same tolerance as the failure', () {
      // 0.1 + 0.2 is 0.30000000000000004; a value that should be equal must not
      // be called a failure by one bit.
      expect(verdictAgainst(value: 0.1 + 0.2, limit: 0.3), CheckVerdict.pass,
          reason: 'equal on paper, 1.5e-17 over in binary');
    });
  });

  group('a floor: the value may not go under', () {
    test('exactly at the limit passes', () {
      expect(verdictAgainst(value: 100, limit: 100, atMost: false),
          CheckVerdict.pass,
          reason: '«لا يقل عن 100» includes 100');
    });

    test('under it fails, a hair over is in the review band', () {
      expect(verdictAgainst(value: 99, limit: 100, atMost: false),
          CheckVerdict.fail);
      expect(verdictAgainst(value: 100.5, limit: 100, atMost: false),
          CheckVerdict.review);
      expect(verdictAgainst(value: 120, limit: 100, atMost: false),
          CheckVerdict.pass);
    });
  });

  test('a limit that is a question keeps saying so, at the limit too', () {
    // `overIsReview` rows are the ones the clause answers with a question -
    // slenderness raises the minimum steel rather than failing the column. Over
    // the limit they are a review; at the limit they are a pass like any other.
    expect(verdictAgainst(value: 101, limit: 100, overIsReview: true),
        CheckVerdict.review);
    expect(verdictAgainst(value: 100, limit: 100, overIsReview: true),
        CheckVerdict.pass);
  });

  test('a missing number is not computed, at any limit', () {
    expect(verdictAgainst(value: null, limit: 100), CheckVerdict.notComputed);
    expect(verdictAgainst(value: 100, limit: null), CheckVerdict.notComputed);
  });
}
