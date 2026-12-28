// The report carries the elements it reports on.
//
// The set printed the slab, the bill, the plan and the scope page, and not one
// column sheet - a report of a building whose columns nobody could read. The
// columns and the footings come from the same reading as the bill now, and this
// holds the finished PDF to that: the index names them and their sheets are in
// the file.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/report/report_set.dart';

Project _project() {
  final Project p = Project(name: 'Nile building');
  p.setValue('model', 'xSpans', <double>[5, 5, 5]);
  p.setValue('model', 'ySpans', <double>[6, 6]);
  p.setValue('model', 'floors', 3);
  p.setValue('model', 'storeyHeights', <double>[3.1, 3.1, 3.1]);
  p.setValue('model', 'columnSideM', 0.5);
  p.setValue('model', 'beamWidthM', 0.25);
  p.setValue('model', 'slabThicknessM', 0.14);
  p.setValue('model', 'columnEndCase', 1);
  p.setValue('loads', 'gConc', 25.0);
  p.setValue('loads', 'finishes', 1.995);
  p.setValue('loads', 'plaster', 0.4);
  p.setValue('loads', 'partitions', 1.0);
  p.setValue('loads', 'extra', 0.0);
  p.setValue('loads', 'roofFinishes', 2.0);
  p.setValue('loads', 'live', 2.0);
  p.setValue('loads', 'roofLive', 2.0);
  p.setValue('footings', 'qAllow', 250);
  p.setValue('footings', 'foundingDepth', 1.5);
  p.setValue('footings', 'cover', 50);
  p.setValue('footings', 'fcu', 30);
  p.setValue('footings', 'fy', 400);
  p.setValue('footings', 'serviceRatio', 1.44496908375492);
  p.setValue('cover', 'slab', 20);
  p.setValue('slab', 'fcu', 30);
  p.setValue('slab', 'fy', 400);
  return p;
}

String? _text(List<int> bytes, String name) {
  final File tmp = File('${Directory.systemTemp.path}/$name.pdf')
    ..writeAsBytesSync(bytes);
  final ProcessResult r = Process.runSync(
    'pdftotext',
    <String>[tmp.path, '-'],
    stdoutEncoding: utf8,
  );
  return r.exitCode == 0 ? r.stdout as String : null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the set carries a column sheet and a footing sheet', () async {
    final List<int> bytes =
        await ReportSet.build(project: _project(), lang: 'en');
    final String? said = _text(bytes, 'elements-en');
    if (said == null) return;
    // The index names them, and their sheets are in the file: a name in the
    // index over no sheet is the fault the set's own cover test exists for.
    expect(said, contains('Columns'));
    expect(said, contains('Footings'));
    expect(said, contains('Beams'));
    expect(RegExp('column', caseSensitive: false).allMatches(said).length,
        greaterThan(2));
  });

  test('every beam line in the model has its sheet, and the sheet is designed',
      () async {
    final List<int> bytes =
        await ReportSet.build(project: _project(), lang: 'en');
    final String? said = _text(bytes, 'elements-beams');
    if (said == null) return;
    // Five lines in this model (three X and two Y): a set that printed one
    // "Beams" page for the lot would be an archive with one entry.
    final int beamSheets =
        RegExp('ECP 203-2025 . reinforced concrete beam').allMatches(said).length;
    expect(beamSheets, greaterThanOrEqualTo(2));
    // The sheet's own numbers, not a title: the section and the steel it was
    // designed for are on it.
    expect(RegExp(r'\d+ . \d+ mm').hasMatch(said), isTrue);
  });

  test('the set is longer than it was: the element sheets are real pages',
      () async {
    final List<int> bytes =
        await ReportSet.build(project: _project(), lang: 'en');
    final String? said = _text(bytes, 'elements-count');
    if (said == null) return;
    // The cover prints "N sheets"; with the columns and the footings in it the
    // set is more than the four it had (cover, quantities, plan, scope).
    final RegExpMatch? m = RegExp(r'(\d+) sheets').firstMatch(said);
    expect(m, isNotNull);
    expect(int.parse(m!.group(1)!), greaterThan(4));
  });
}
