// What the solver must refuse, from the reference file's own list.
//
// Three of them were solved silently until now: a truss member with a
// transverse load, a member with I = 0, and a member with A = 0. Each produced
// a number - reactions that added up, a deflection that looked plausible - for
// a structure that cannot exist. A silent wrong answer is the one failure a
// reader cannot see, so each is held here against the reference's reject list.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/analysis/line_solver.dart';

Map<String, dynamic> _reference() =>
    jsonDecode(File('test/reference/structural-cases.json').readAsStringSync())
        as Map<String, dynamic>;

LineModel _twoNodes(LineMember member) => LineModel(
      nodes: const <LineNode>[
        LineNode(x: 0, y: 0, support: SupportKind.fixed),
        LineNode(x: 6, y: 0, support: SupportKind.fixed),
      ],
      members: <LineMember>[member],
    );

const List<MemberLoad> _uniform = <MemberLoad>[
  UniformLoad(member: 0, fromM: 0, toM: 6, kNPerM: 10),
];

void main() {
  test('the reference lists all three, so the contract says what to refuse',
      () {
    final List<dynamic> rejects =
        _reference()['reject_cases'] as List<dynamic>;
    final List<String> inputs = <String>[
      for (final dynamic r in rejects)
        ((r as Map<String, dynamic>)['input'] as String),
    ];
    expect(inputs.any((String s) => s.contains('truss member')), isTrue,
        reason: 'a transverse load on a truss member is not a structure');
    expect(inputs.any((String s) => s.contains('EI = 0')), isTrue,
        reason: 'a member that cannot bend cannot carry a transverse load');
    expect(inputs.any((String s) => s.contains('A = 0')), isTrue);
  });

  test('a transverse load on a truss member is refused', () {
    expect(
      () => solveLineModel(_twoNodes(
        const LineMember(i: 0, j: 1, hingeI: true, hingeJ: true),
      ).withLoads(_uniform)),
      throwsA(isA<UnstableStructure>()),
    );
  });

  test('a member with I = 0 is refused', () {
    expect(
      () => solveLineModel(
        _twoNodes(const LineMember(i: 0, j: 1, inertiaM4: 0)).withLoads(_uniform),
      ),
      throwsA(isA<UnstableStructure>()),
    );
  });

  test('a member with A = 0 is refused', () {
    expect(
      () => solveLineModel(
        _twoNodes(const LineMember(i: 0, j: 1, areaM2: 0)).withLoads(_uniform),
      ),
      throwsA(isA<UnstableStructure>()),
    );
  });

  test('a truss member with no transverse load still solves', () {
    // The refusal is for the load, not for the member: a truss that carries its
    // load at the nodes is the case the solver exists for.
    final LineModel m = LineModel(
      nodes: const <LineNode>[
        LineNode(x: 0, y: 0, support: SupportKind.pin),
        LineNode(x: 6, y: 0, support: SupportKind.roller),
        LineNode(x: 3, y: 2, support: SupportKind.free),
      ],
      members: const <LineMember>[
        LineMember(i: 0, j: 1),
        LineMember(i: 0, j: 2, hingeI: true, hingeJ: true),
        LineMember(i: 1, j: 2, hingeI: true, hingeJ: true),
      ],
    );
    final LineSolution s = solveLineModel(m);
    // One row per node, and the structure solved rather than refused.
    expect(s.reactions.length, m.nodes.length);
  });
}
