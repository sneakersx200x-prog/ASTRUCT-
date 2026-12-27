// The guard's one exception, proved in both directions.
//
// A clause item's letter is part of the number it is printed in, and it is
// Arabic: 6-11-3-2-2-هـ is a citation and 6-11-3-2-2 is a shorter one that names
// a different place. A guard that refused the letter would push an engine to
// cite half a clause to stay green, which is the wrong trade.
//
// What must not happen is the exception swallowing a sentence. So these tests
// hold both ends: a citation passes, and one Arabic word beside it fails.
import 'package:flutter_test/flutter_test.dart';

import 'arabic_scan.dart';

void main() {
  group('a clause item letter inside a number passes', () {
    test('the strut angle reference', () {
      expect(
        onlyCitationArabic(
          "source: const SourceRef.code('6-11-3-2-2-هـ', page: '6-108'),",
        ),
        isTrue,
      );
    });

    test('a friction-shear item on an earlier chapter', () {
      expect(onlyCitationArabic("const SourceRef.code('4-2-5-1-ج')"), isTrue);
    });

    test('a two-group reference with an alif', () {
      expect(onlyCitationArabic("'8-2-أ'"), isTrue);
    });

    test('several citations on one line', () {
      expect(
        onlyCitationArabic(
          "'4-2-5-1-ج and 6-11-3-2-2-هـ and 2-1-2-4-د'",
        ),
        isTrue,
      );
    });

    test('a comment is skipped whatever it says', () {
      expect(
        arabicViolations('lib/x.dart', <String>['// مقاومة الضاغط في العقدة']),
        isEmpty,
      );
    });
  });

  group('and a sentence still fails', () {
    test('an Arabic label is not a citation', () {
      expect(onlyCitationArabic("nameAr: 'مقاومة الضاغط',"), isFalse);
    });

    test('a citation with an Arabic word beside it fails', () {
      expect(
        onlyCitationArabic("// مقاومة\nconst c = '6-11-3-2-2-هـ'; مقاومة"),
        isFalse,
      );
      expect(
        onlyCitationArabic("'6-11-3-2-2-هـ مقاومة'"),
        isFalse,
      );
    });

    test('a bare letter with no number in front of it fails', () {
      expect(onlyCitationArabic("'ج'"), isFalse);
      expect(onlyCitationArabic("'البند ج'"), isFalse);
    });

    test('the guard reports the line, and not the citation on the line above', () {
      final violations = arabicViolations('lib/engine/x.dart', <String>[
        "const a = SourceRef.code('6-11-3-2-2-هـ');",
        "const b = 'مقاومة الشداد';",
        '// a comment in Arabic is not a violation',
      ]);
      expect(violations, <String>['lib/engine/x.dart:2']);
    });
  });
}
