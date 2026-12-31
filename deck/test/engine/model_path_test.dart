// The builder's refusal, tested as a refusal.
//
// The case that earned this: nodes at 0, 3, 1.5, 6 on a six-metre beam. It
// assembles, it solves, and it returns 78 kN.m against a true 54 - a plausible
// number on a structure that does not exist. A test that only checks the good
// path would pass a builder that sorts the bad one silently, which is the
// behaviour this file exists to forbid.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/analysis/model_path.dart';
import 'package:astruct/engine/design/analysis/stiffness_kernel.dart';

const double kE = 3.0e7;
const double kA = 0.09;
const double kI = 1.0e-3;

/// A model of [xs] in a straight line, one member between consecutive nodes.
KModel line(List<double> xs, {bool vertical = false}) {
  final KModel m = KModel();
  for (final double x in xs) {
    m.addNode(vertical ? 0 : x, vertical ? x : 0);
  }
  for (int i = 0; i + 1 < xs.length; i++) {
    m.addMember(i, i + 1, kE, kA, kI);
  }
  return m;
}

Matcher refusedWith(String code) => throwsA(
    isA<StiffnessReject>().having((StiffnessReject e) => e.code, 'code', code));

void main() {
  test('a path drawn in order is accepted and its stations are returned', () {
    final KModel m = line(<double>[0, 3, 6]);
    final List<double> s = requireModelPath(m, <int>[0, 1]);
    expect(s.length, 3);
    expect(s[0], closeTo(0, 1e-12));
    expect(s[1], closeTo(3, 1e-12));
    expect(s[2], closeTo(6, 1e-12));
  });

  test('nodes at 0, 3, 1.5, 6 are refused, and the node is named', () {
    final KModel m = line(<double>[0, 3, 1.5, 6]);
    expect(
        () => requireModelPath(m, <int>[0, 1, 2]),
        throwsA(isA<StiffnessReject>()
            .having((StiffnessReject e) => e.code, 'code', 'R14')
            .having((StiffnessReject e) => e.detail, 'detail',
                contains('node 2'))));
  });

  test('the same nodes are not silently sorted into a valid path', () {
    final KModel m = line(<double>[0, 3, 1.5, 6]);
    // If a builder sorted the path it would return stations 0, 1.5, 3, 6 and
    // solve. Nothing is returned at all here: the call throws.
    expect(() => requireModelPath(m, <int>[0, 1, 2]), refusedWith('R14'));
  });

  test('a vertical path is monotonic in its own axis, not in x', () {
    final KModel m = line(<double>[0, 3, 6], vertical: true);
    final List<double> s = requireModelPath(m, <int>[0, 1]);
    expect(s[1], closeTo(3, 1e-12));
    expect(s[2], closeTo(6, 1e-12));
  });

  test('a member that does not continue the chain is refused, naming both', () {
    final KModel m = KModel();
    m.addNode(0, 0);
    m.addNode(3, 0);
    m.addNode(3, 4);
    m.addMember(0, 1, kE, kA, kI); // member 0
    m.addMember(1, 2, kE, kA, kI); // member 1
    m.addMember(0, 2, kE, kA, kI); // member 2, a diagonal nobody chained
    expect(
        () => nodePathOf(m, <int>[0, 2]),
        throwsA(isA<StiffnessReject>()
            .having((StiffnessReject e) => e.code, 'code', 'R14')
            .having((StiffnessReject e) => e.detail, 'detail',
                contains('member 2'))));
  });

  test('a path that ends where it starts has no axis and is refused', () {
    final KModel m = KModel();
    m.addNode(0, 0);
    m.addNode(3, 0);
    m.addMember(0, 1, kE, kA, kI);
    expect(() => requireMonotonicPath(m, <int>[0, 1, 0]), refusedWith('R14'));
  });
}
