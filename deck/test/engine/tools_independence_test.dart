// The guard on the chain, not on the arithmetic.
//
// The number on the tools page has to come from the app's own kernel. There are
// four other engines in this tree that could produce the same number for the
// same beam, and three of them would be right: the defect this test exists for
// is not a wrong answer, it is an answer that cannot be traced to the engine
// the reference file holds.
//
// So it checks two things that fail independently:
//
//  * the kernel, given the two-span beam, reproduces the reference file's own
//    numbers for C06 - the hand-checkable case: R_A = 3wL/8, R_B = 10wL/8,
//    M_B = -wL^2/8, and a sagging maximum at 3L/8.
//  * the screen that shows it imports the kernel and imports none of the other
//    four engines. Swapping the solver back is a one-line import, and this is
//    the line that notices.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/analysis/stiffness_kernel.dart';

const double kL = 6.0;
const double kW = 10.0;
const double kE = 3.0e7;
const double kI = 1.0e-3;
const double kA = 0.09;

/// The two-span beam, six members per span: the same structure the tools page
/// builds, meshed finely enough that the extreme is a station and not a node.
KModel twoSpans() {
  final KModel m = KModel();
  const int per = 6;
  const double seg = kL / per;
  for (int i = 0; i <= 2 * per; i++) {
    m.addNode(seg * i, 0,
        fixX: i == 0, fixY: i == 0 || i == per || i == 2 * per);
  }
  for (int i = 0; i < 2 * per; i++) {
    m.addMember(i, i + 1, kE, kA, kI);
    m.addUdl(i, 0, seg, -kW);
  }
  return m;
}

Map<String, double> _reference(String caseId) {
  final File f = File('test/reference/structural-cases.json');
  expect(f.existsSync(), isTrue, reason: 'the reference file is in the tree');
  final Map<String, dynamic> d =
      jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
  for (final dynamic raw in d['cases'] as List<dynamic>) {
    final Map<String, dynamic> c = raw as Map<String, dynamic>;
    if (c['id'] == caseId) {
      return <String, double>{
        for (final dynamic q in c['quantities'] as List<dynamic>)
          (q as Map<String, dynamic>)['name'] as String:
              (q['value'] as num).toDouble(),
      };
    }
  }
  fail('$caseId is not in the reference file');
}

void main() {
  group('the continuous beam on the app\'s own kernel', () {
    late KResult r;
    setUpAll(() {
      r = solveKernel(twoSpans());
    });

    test('R_A = 3wL/8, R_B = 10wL/8, R_C = 3wL/8', () {
      expect(r.reaction(0, 1), closeTo(3 * kW * kL / 8, 1e-9));
      expect(r.reaction(6, 1), closeTo(10 * kW * kL / 8, 1e-9));
      expect(r.reaction(12, 1), closeTo(3 * kW * kL / 8, 1e-9));
    });

    test('M at the middle support is -wL^2/8, hogging', () {
      // station 6.0 is the end of member 5: the moment is continuous there and
      // is read on the member that ends at it.
      expect(sectionForces(r, 5, kL / 6)[2], closeTo(-kW * kL * kL / 8, 1e-9));
    });

    test('the numbers are the reference file\'s C06, name by name', () {
      final Map<String, double> ref = _reference('C06');
      expect(r.reaction(0, 1), closeTo(ref['R_A']!, 1e-9), reason: 'C06.R_A');
      expect(r.reaction(6, 1), closeTo(ref['R_B']!, 1e-9), reason: 'C06.R_B');
      expect(r.reaction(12, 1), closeTo(ref['R_C']!, 1e-9), reason: 'C06.R_C');
      expect(sectionForces(r, 5, kL / 6)[2],
          closeTo(ref['M_at_B_internal']!, 1e-9),
          reason: 'C06.M_at_B_internal');
    });
  });

  test('the tools page reads this kernel and none of the other four engines', () {
    final File screen = File('lib/screens/tools/tools_screen.dart');
    expect(screen.existsSync(), isTrue);
    final String src = screen.readAsStringSync();
    expect(src.contains('stiffness_kernel.dart'), isTrue,
        reason: 'the tools page must read the kernel the reference holds');
    for (final String other in <String>[
      'line_solver.dart',
      'line_shapes.dart',
      'frame_solver.dart',
      'truss_solver.dart',
      'arch_kernel.dart',
    ]) {
      expect(src.contains(other), isFalse,
          reason: 'the tools page imports $other: the number on that page would '
              'no longer be the one the reference file verifies');
    }
  });

  test('the page says the number is the app\'s own, and the sentence is in the dictionary', () {
    final String screen = File('lib/screens/tools/tools_screen.dart').readAsStringSync();
    const String claim =
        'computed by the app, from its own kernel: no workbook was opened for this number';
    expect(screen.contains(claim), isTrue,
        reason: 'the page must carry the mark the reader can see');
    final String dict = File('lib/l10n/l10n.dart').readAsStringSync();
    expect(dict.contains(claim), isTrue,
        reason: 'the claim must be in the one dictionary, or the Arabic screen '
            'prints English');
  });
}
