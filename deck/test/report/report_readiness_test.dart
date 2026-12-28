// What the reports screen asks, answered in one call.
//
// The screen and the set have to agree on which members are exportable: a
// button that says ready over a member the set drops is a button that lies.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/report/report_inputs.dart';
import 'package:astruct/report/report_set.dart';

void main() {
  test('no project open: every member comes back with a reason', () {
    final List<MemberReadiness> read = ReportSet.readiness(null);
    expect(read.length, ReportSet.memberOrder.length);
    expect(read.every((MemberReadiness m) => !m.ready), isTrue);
    expect(read.every((MemberReadiness m) => m.reason.isNotEmpty), isTrue);
  });

  test('a project that holds nothing: nothing is ready, and each says why', () {
    final List<MemberReadiness> read =
        ReportSet.readiness(Project(name: 'Nile building'));
    expect(read.where((MemberReadiness m) => m.ready), isEmpty);
    for (final MemberReadiness m in read) {
      expect(m.reason, isNotEmpty, reason: m.module);
    }
  });

  test('readiness is the same read the set is built from', () {
    final Project p = Project(name: 'Nile building');
    final ReportInputs inputs = ReportInputs.of(p);
    final List<MemberReadiness> read = ReportSet.readiness(p);
    final MemberReadiness slab =
        read.firstWhere((MemberReadiness m) => m.module == 'slab');
    expect(slab.ready, inputs.slab != null && inputs.panel != null);
    final MemberReadiness seismic =
        read.firstWhere((MemberReadiness m) => m.module == 'seismic');
    expect(seismic.ready, inputs.seismic != null);
  });

  test('every member carries the name the screen puts on the row', () {
    final Project p = Project(name: 'Nile building');
    final List<MemberReadiness> read = ReportSet.readiness(p);
    for (final MemberReadiness m in read) {
      expect(m.title, isNotEmpty, reason: m.module);
    }
    final MemberReadiness ar = ReportSet.readiness(p, lang: 'ar').firstWhere(
        (MemberReadiness m) => m.module == ReportSet.shopDrawingsModule);
    expect(ar.title, isNot('shop drawings'),
        reason: 'a key is not a label: the Arabic sheet prints Arabic');
  });

  test('the plates are ready only when the composer has laid them out', () {
    final Project p = Project(name: 'Nile building');
    final MemberReadiness off = ReportSet
        .readiness(p)
        .firstWhere((MemberReadiness m) => m.module == 'shop drawings');
    final MemberReadiness on = ReportSet
        .readiness(p, plates: true)
        .firstWhere((MemberReadiness m) => m.module == 'shop drawings');
    expect(off.ready, isFalse);
    expect(off.reason, isNotEmpty);
    expect(on.ready, isTrue);
  });
}
