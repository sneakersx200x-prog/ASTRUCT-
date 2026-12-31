// 6-8-2-3-2 on the standalone frame, and the four rows it produces.
//
// The point of these tests is that the check is load-bearing: a frame that
// clears the rows, a frame that fails each row on its own, and the states where
// the clause does not ask or the model cannot answer - because a check that
// cannot fail is worse than no check, and a row that says "not asked" is not a
// tick.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/text/language.dart';

import 'package:astruct/engine/design/frame/frame_joint_checks.dart';
import 'package:astruct/engine/design/frame/portal_frame_engine.dart';
import 'package:astruct/engine/design/seismic/seismic_engine.dart' show DuctilityLevel;

void main() {
  // The rows hold the dictionary's key; the Arabic is what the page reads, so
  // the language is set before any row is asked for its sentence.
  setUp(() => useLanguageForSession('ar'));

  /// One set of numbers a 500 x 500 column with 400 kN of compression gives:
  /// the clause asks for the strong-column sum, and the column carries more
  /// than 1.2 times the beam's.
  List<FrameJointCheck> base({
    double leastMm = 500,
    double largestMm = 500,
    double depthAlongBeamMm = 500,
    double? beamBarMm = 16,
    List<double>? beams = const [180.0],
    double? below = 400,
    double? above = 0,
    double? axial = 400,
    double? area = 250000,
    double? fcu = 30,
    DuctilityLevel? grade = DuctilityLevel.adequate,
  }) => frameJointChecks(
    grade: grade,
    columnLeastMm: leastMm,
    columnLargestMm: largestMm,
    columnDepthAlongBeamMm: depthAlongBeamMm,
    largestBeamBarThroughJointMm: beamBarMm,
    beamCapacitiesKNm: beams,
    columnCapacityBelowKNm: below,
    columnCapacityAboveKNm: above,
    axialKN: axial,
    grossAreaMm2: area,
    fcu: fcu,
  );

  FrameJointCheck byKey(List<FrameJointCheck> checks, String key) =>
      checks.firstWhere((c) => c.key == key);

  group('the four rows of 6-8-2-3-2', () {
    test('a column that clears them all passes each, with two numbers', () {
      final checks = base();
      expect(checks.length, 4);
      for (final c in checks) {
        expect(
          c.state,
          FrameJointCheckState.passed,
          reason: '${c.key} is ${c.state} — ${c.note}',
        );
        expect(c.hasBothNumbers, isTrue, reason: c.key);
        expect(c.valueLine, contains('≥'));
      }
      expect(byKey(checks, 'c').value, 400);
      expect(byKey(checks, 'c').limit, closeTo(216, 1e-9)); // 1.2 x 180
    });

    test('(أ) the smallest side: 250 mm against 300, and the section is the '
        'problem', () {
      final a1 = byKey(base(leastMm: 250, largestMm: 250), 'a1');
      expect(a1.state, FrameJointCheckState.failed);
      expect(a1.value, 250);
      expect(a1.limit, 300);
      // The operator is the clause's own (≥), and the verdict is the state:
      // a row that printed «250 < 300» was showing arithmetic that is false to
      // carry a result the colour already carries.
      expect(a1.valueLine, '250 mm ≥ 300 mm');
      // The ratio row is a separate comparison: a square 250 section passes
      // it while failing the size, so one number cannot stand for the other.
      expect(
        byKey(base(leastMm: 250, largestMm: 250), 'a2').state,
        FrameJointCheckState.passed,
      );
    });

    test('(أ) the ratio: 300 x 900 meets the size and only misses a '
        'recommendation', () {
      final checks = base(leastMm: 300, largestMm: 900);
      expect(byKey(checks, 'a1').state, FrameJointCheckState.passed);
      final a2 = byKey(checks, 'a2');
      // The page says «ويفضل ألا تقل ... عن ٠.٤٠»: a preference, so a section
      // that misses it is reported and not failed. The row still carries both
      // numbers, because a reader has to see what it is being compared with.
      expect(a2.state, FrameJointCheckState.advisory);
      expect(a2.note, contains('يفضل'));
      expect(a2.note, contains('توصية'));
      expect(a2.value, closeTo(300 / 900, 1e-9));
      expect(a2.valueLine, '0.33 ≥ 0.40');
    });

    test('(ب) the depth against 20 bar diameters, both sides of the limit', () {
      // 20 x 25 = 500: exactly on the limit passes.
      final onLimit = byKey(base(beamBarMm: 25), 'b');
      expect(onLimit.limit, 500);
      expect(onLimit.state, FrameJointCheckState.passed);
      // 20 x 30 = 600: the same column is short.
      final short = byKey(base(beamBarMm: 30), 'b');
      expect(short.state, FrameJointCheckState.failed);
      expect(short.valueLine, '500 mm ≥ 600 mm');
      // No bar entered: not computed, never a pass.
      final unknown = byKey(base(beamBarMm: null), 'b');
      expect(unknown.state, FrameJointCheckState.notComputed);
      expect(unknown.hasBothNumbers, isFalse);
      expect(unknown.valueLine, '');
    });

    test('(ج) ΣM_c against 1.2 ΣM_g, with both sums in the note', () {
      final c = byKey(base(), 'c');
      expect(c.state, FrameJointCheckState.passed);
      expect(c.valueLine, '400.0 kN.m ≥ 216.0 kN.m');
      expect(c.note, contains('ΣM_c'));
      // Latin digits now: the sheet doctrine is that a number is Latin in both
      // languages. The note isolates the Latin run, so the isolates come out
      // before the factor is looked for.
      final noteAr = c
          .noteIn(arabic: true)
          .replaceAll('\u2066', '')
          .replaceAll('\u2069', '');
      expect(noteAr, contains('1٫2'));
      // 200 against 1.2 x 180 = 216 is short, and the two numbers are printed.
      final short = byKey(base(below: 200), 'c');
      expect(short.state, FrameJointCheckState.failed);
      expect(short.valueLine, '200.0 kN.m ≥ 216.0 kN.m');
    });

    test(
      '(ج) the column above is part of the sum, and a missing one is not 0',
      () {
        final withAbove = byKey(base(below: 200, above: 200), 'c');
        expect(withAbove.value, 400);
        final missing = byKey(base(above: null), 'c');
        expect(missing.state, FrameJointCheckState.notComputed);
        expect(missing.note, contains('فوق الوصلة'));
        expect(missing.value, isNull);
      },
    );

    test('(ج) below 0.04 A_g f_cu the clause does not ask, and that is not a '
        'pass', () {
      final c = byKey(base(axial: 100), 'c'); // 0.04 x 250000 x 30 = 300 kN
      expect(c.state, FrameJointCheckState.notAsked);
      expect(c.pass, isFalse);
      expect(c.valueLine, '');
      expect(c.note, contains('0.04'));
    });

    test('a frame the clause does not ask is not asked, and says which clause '
        'governs', () {
      for (final grade in [DuctilityLevel.limited, null]) {
        final checks = base(grade: grade);
        expect(checks.length, 4);
        for (final c in checks) {
          expect(c.state, FrameJointCheckState.notAsked);
          expect(c.hasBothNumbers, isFalse);
          expect(c.valueLine, '');
          expect(c.pass, isFalse);
        }
      }
      expect(
        base(grade: DuctilityLevel.limited).first.note,
        contains('6-8-2-2-3'),
      );
    });

    test('no beam capacity: not computed, never a pass', () {
      final c = byKey(base(beams: null), 'c');
      expect(c.state, FrameJointCheckState.notComputed);
      expect(c.hasBothNumbers, isFalse);
    });
  });

  group('the check on the frame path', () {
    test('an adequate frame carries the four rows, and its verdict is not '
        'moved by a row that was not asked', () {
      final d = designPortalFrame(
        const PortalFrameInput(
          fcu: 30,
          fy: 400,
          ductility: DuctilityLevel.adequate,
          columnContinuous: false,
        ),
      );
      // Six, not four: the frame path now carries 6-8-2-1's two geometry
      // conditions (printed p.6-81) in front of the grade's own four. The
      // geometry of this frame passes both, so the verdict is unmoved.
      expect(d.jointChecks.length, 6);
      expect(d.jointChecks.take(2).map((r) => r.clause), ['6-8-2-1', '6-8-2-1']);
      expect(byKey(d.jointChecks, 'a1').state, FrameJointCheckState.passed);
      expect(byKey(d.jointChecks, 'a2').state, FrameJointCheckState.passed);
      expect(byKey(d.jointChecks, 'b').state, FrameJointCheckState.passed);
      // 90 kN of compression against 0.04 x 300 x 500 x 30 = 180 kN: the
      // strong-column condition is not asked of this frame.
      expect(byKey(d.jointChecks, 'c').state, FrameJointCheckState.notAsked);
      // The frame's verdict is FAIL, and it is the column's, not a joint row's:
      // on the design load 1.40 D + 1.60 L the default 300 x 500 section is at
      // 105 per cent of its interaction diagram. This assertion used to read
      // `isNot('FAIL')` while the frame was solved on the service sum (76.6 per
      // cent of the diagram); the load moved, the rows did not. No joint row
      // fails - the one below is the proof of that.
      expect(frameJointFailures(d.jointChecks), isEmpty);
      expect(d.verdict, 'FAIL');
      expect(d.reason, contains('105%'));
    });

  
  test('a roof joint sums the one column it has, and says so', () {
    // A beam-to-column T joint: no column above. ΣM_c is the column below, and
    // the row used to call that "not computed - the clause adds the two", which
    // read as a gap in the model where the model was describing the joint
    // correctly. The axial compression here is over 0.04 A_g f_cu, so the check
    // is asked and answered.
    final rows = frameJointChecks(
      grade: DuctilityLevel.adequate,
      columnLeastMm: 400,
      columnLargestMm: 600,
      columnDepthAlongBeamMm: 600,
      largestBeamBarThroughJointMm: 20,
      beamCapacitiesKNm: const [200.0],
      columnCapacityBelowKNm: 260.0,
      columnCapacityAboveKNm: 0.0,
      axialKN: 1200,
      grossAreaMm2: 400 * 600,
      fcu: 30,
    );
    final c = byKey(rows, 'c');
    expect(c.state, anyOf(FrameJointCheckState.passed, FrameJointCheckState.failed));
    expect(c.value, 260.0);
    expect(c.noteIn(arabic: true), contains('وصلة سطح'));
    expect(c.noteIn(arabic: true), contains('260.0'));
  });


  test('6-8-2-1 (ب) prints the clause\'s ≤, and 250 ≤ 600 is why it passes', () {
    // The clause reads «ألا يزيد عرض الكمرة على الأقل من: عرض العمود + عمق
    // الكمرة، أو ضعف عرض العمود» - a ceiling. The row was built without the
    // flag that says so, so it printed the default floor: "250 ≥ 600" in green,
    // a false sentence next to the word that says it passed. The operator is
    // the clause's, and it is now stated on every row instead of defaulted.
    final rows = frameElementChecks(
      grade: DuctilityLevel.adequate,
      beamWidthMm: 250,
      beamDepthMm: 300,
      columnWidthMm: 300,
      beamAxisOffsetMm: 120,
    );
    final b = rows.firstWhere((r) => r.key == 'g2');
    expect(b.state, FrameJointCheckState.passed);
    expect(b.valueLine, '250 mm ≤ 600 mm');
    final a = rows.firstWhere((r) => r.key == 'g1');
    expect(a.state, FrameJointCheckState.failed);
    expect(a.valueLine, '120 mm ≤ 75 mm');
  });

  test('every row prints a relation that is true of its own numbers', () {
    // The check that would have caught the mirror: whatever the verdict, the
    // printed relation must be arithmetic that works. A row that prints ≥ while
    // the clause says ≤ reads as a false sentence beside a green word, and an
    // engineer who finds one of those stops trusting the rest of the page.
    final sets = <List<FrameJointCheck>>[
      base(),
      base(leastMm: 250),
      base(leastMm: 400, largestMm: 1200),
      base(beamBarMm: 25, depthAlongBeamMm: 400),
      base(below: 100, beams: const [400.0]),
      base(grade: DuctilityLevel.limited),
      base(grade: null),
      frameElementChecks(
        grade: DuctilityLevel.adequate,
        beamWidthMm: 250,
        beamDepthMm: 300,
        columnWidthMm: 300,
        beamAxisOffsetMm: 120,
      ),
      frameElementChecks(
        grade: DuctilityLevel.adequate,
        beamWidthMm: 700,
        beamDepthMm: 300,
        columnWidthMm: 300,
        beamAxisOffsetMm: 10,
      ),
      limitedColumnChecks(
        grade: DuctilityLevel.limited,
        fyColumn: 420,
        smallestColumnBarMm: 16,
        stirrupDiaMm: 10,
        leastSectionMm: 500,
        providedSpacingMm: 100,
        barsPerFace: 3,
      ),
      limitedColumnChecks(
        grade: DuctilityLevel.limited,
        fyColumn: 420,
        smallestColumnBarMm: 16,
        stirrupDiaMm: 10,
        leastSectionMm: 500,
        providedSpacingMm: 180,
        barsPerFace: 2,
      ),
    ];
    var compared = 0;
    for (final rows in sets) {
      for (final r in rows) {
        if (r.valueLine.isEmpty) continue;
        compared++;
        final m = RegExp(
          r'^(-?[\d.]+)(?: \S+)? (≤|≥) (-?[\d.]+)',
        ).firstMatch(r.valueLine);
        expect(m, isNotNull, reason: '${r.key}: ${r.valueLine}');
        final v = double.parse(m!.group(1)!);
        final l = double.parse(m.group(3)!);
        final holds = m.group(2) == '≤' ? v <= l + 1e-9 : v >= l - 1e-9;
        if (r.state == FrameJointCheckState.passed) {
          expect(holds, isTrue, reason: '${r.key} passed but prints ${r.valueLine}');
        }
        if (r.state == FrameJointCheckState.failed) {
          expect(holds, isFalse, reason: '${r.key} failed but prints ${r.valueLine}');
        }
        // The clause's own word carries the direction, and the printed operator
        // has to be the one the sentence used.
        if (r.text.contains('≤')) {
          expect(m.group(2), '≤', reason: '${r.key} says ≤ and prints ${r.valueLine}');
        }
        if (r.text.contains('لا يقل')) {
          expect(m.group(2), '≥', reason: '${r.key} says لا يقل and prints ${r.valueLine}');
        }
      }
    }
    expect(compared, greaterThan(12));
  });

  test('a 250 mm column fails (أ) and the verdict says 6-8-2-3-2', () {
      final d = designPortalFrame(
        const PortalFrameInput(
          fcu: 30,
          fy: 400,
          ductility: DuctilityLevel.adequate,
          columnContinuous: false,
          columnWidthMm: 250,
        ),
      );
      expect(d.verdict, 'FAIL');
      expect(d.reason, contains('6-8-2-3-2'));
      expect(d.reason, contains('250'));
    });

    test(
      'the same frame with no grade declared is not judged on the clause',
      () {
        final d = designPortalFrame(
          const PortalFrameInput(
            fcu: 30,
            fy: 400,
            columnWidthMm: 250,
            columnContinuous: false,
          ),
        );
        for (final c in d.jointChecks) {
          expect(c.state, FrameJointCheckState.notAsked);
        }
        expect(d.reason, isNot(contains('6-8-2-3-2')));
      },
    );
  });

  group('6-8-2-2-3, the limited frame\'s column', () {
    List<FrameJointCheck> limited({
      double fy = 420,
      double bar = 16,
      double stirrup = 8,
      double least = 300,
      int faces = 3,
      double? spacing = 120,
      DuctilityLevel? grade = DuctilityLevel.limited,
    }) => limitedColumnChecks(
      grade: grade,
      fyColumn: fy,
      smallestColumnBarMm: bar,
      stirrupDiaMm: stirrup,
      leastSectionMm: least,
      barsPerFace: faces,
      providedSpacingMm: spacing,
    );

    test('s_o is the smallest of four, and 420 steel takes 8 d_b', () {
      // 8 x 16 = 128, 24 x 8 = 192, 300/2 = 150, 150 -> s_o = 128.
      final so = byKey(limited(), 'so');
      expect(so.clause, '6-8-2-2-3');
      expect(so.page, 'p.6-84');
      expect(so.limit, 128);
      expect(so.state, FrameJointCheckState.passed);
      expect(so.valueLine, '120 mm ≤ 128 mm');
    });

    test('500 steel takes 6 d_b, and the same spacing fails', () {
      // 6 x 16 = 96 -> s_o = 96, and 120 mm is over it.
      final so = byKey(limited(fy: 500), 'so');
      expect(so.limit, 96);
      expect(so.state, FrameJointCheckState.failed);
      expect(so.value, 120);
    });

    test('a 400 steel has no row on the page, so s_o is not computed', () {
      final so = byKey(limited(fy: 400), 'so');
      expect(so.state, FrameJointCheckState.notComputed);
      expect(so.hasBothNumbers, isFalse);
      expect(so.note, contains('400'));
      // And the row over the rest of the height follows it, because its limit
      // is built on the same s_o.
      expect(
        byKey(limited(fy: 400), 'soRest').state,
        FrameJointCheckState.notComputed,
      );
    });

    test('the rest of the height is 2 s_o, capped at 200', () {
      // s_o = 128 -> 2 s_o = 256, so the cap governs: 200.
      final rest = byKey(limited(spacing: 190), 'soRest');
      expect(rest.limit, 200);
      expect(rest.state, FrameJointCheckState.passed);
      // 190 mm passes the rest of the height and fails the critical region.
      expect(
        byKey(limited(spacing: 190), 'so').state,
        FrameJointCheckState.failed,
      );
    });

    test('a spacing nobody entered is not computed, never a pass', () {
      final so = byKey(limited(spacing: null), 'so');
      expect(so.state, FrameJointCheckState.notComputed);
      expect(so.pass, isFalse);
      expect(so.note, contains('ناقصة'));
    });

    test('(ب) three bars a face', () {
      expect(
        byKey(limited(faces: 2), 'faces').state,
        FrameJointCheckState.failed,
      );
      expect(
        byKey(limited(faces: 3), 'faces').state,
        FrameJointCheckState.passed,
      );
    });

    test('an adequate frame is not asked the limited clause', () {
      final rows = limited(grade: DuctilityLevel.adequate);
      for (final r in rows) {
        expect(r.state, FrameJointCheckState.notAsked);
        expect(r.clause, '6-8-2-2-3');
        expect(r.note, contains('6-8-2-3-2'));
      }
    });

    test('on the frame path: a limited frame carries the three rows and a '
        'failing spacing turns the verdict', () {
      // The default cage is two bars a face, and (ب) asks three: the frame
      // fails on the bars before the spacing is even entered.
      final defaultCage = designPortalFrame(
        const PortalFrameInput(
          fcu: 30,
          fy: 400,
          ductility: DuctilityLevel.limited,
          columnContinuous: false,
        ),
      );
      // Five: 6-8-2-1's two geometry conditions, then the limited grade's three.
      expect(defaultCage.jointChecks.length, 5);
      expect(defaultCage.jointChecks.first.clause, '6-8-2-1');
      expect(
        defaultCage.jointChecks[2].clause,
        '6-8-2-2-3',
        reason: 'the grade\'s own rows start after the geometry ones',
      );
      expect(
        byKey(defaultCage.jointChecks, 'faces').state,
        FrameJointCheckState.failed,
      );
      expect(defaultCage.verdict, 'FAIL');
      expect(defaultCage.reason, contains('6-8-2-2-3 (ب)'));

      // Three bars a face, 400 steel: s_o has no row on the page, so the
      // spacing is not computed and does not move the verdict.
      final steel400 = designPortalFrame(
        const PortalFrameInput(
          fcu: 30,
          fy: 400,
          ductility: DuctilityLevel.limited,
          columnFaceBars: 3,
          columnStirrupSpacingMm: 120,
          columnContinuous: false,
        ),
      );
      expect(
        byKey(steel400.jointChecks, 'so').state,
        FrameJointCheckState.notComputed,
      );
      expect(steel400.reason, isNot(contains('(أ)')));

      // With 420 steel the same frame computes, and 200 mm is over s_o = 128.
      final failing = designPortalFrame(
        const PortalFrameInput(
          fcu: 30,
          ductility: DuctilityLevel.limited,
          columnFaceBars: 3,
          fy: 420,
          columnStirrupSpacingMm: 200,
          columnContinuous: false,
        ),
      );
      expect(
        byKey(failing.jointChecks, 'so').state,
        FrameJointCheckState.failed,
      );
      expect(failing.verdict, 'FAIL');
      expect(failing.reason, contains('6-8-2-2-3 (أ)'));
      expect(failing.reason, contains('200'));
    });
  });
}
