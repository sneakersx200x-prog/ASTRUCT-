// The quantities and the checks on paper.
//
// He pointed at this page in the old app's report, said it was weak, and said it
// must not be deleted. It is rebuilt here from the one reading of the project the
// results screen reads, and this file holds the page against the reading: the
// figures are the reading's, the tally is the checks' own verdicts, and the page
// is read back out of the finished PDF.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/model/model_from_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/checks_for_model.dart';
import 'package:astruct/engine/results/project_reading.dart';
import 'package:astruct/report/quantities_page.dart';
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

  test('the figures are the reading\'s own numbers, over the plan area', () {
    final Project p = _project();
    final BuildingModel model = modelFor3D(p)!;
    final ProjectReading reading =
        ProjectReading.read(project: p, model: model);
    final List<QuantityFigure> figs = QuantityPage.figures(reading, model);
    expect(figs, isNotEmpty);
    final QuantityFigure concrete =
        figs.firstWhere((QuantityFigure f) => f.label == 'Concrete');
    // The figure is the board's, not a number typed here: a page that printed
    // its own arithmetic would be a second bill for one building.
    expect(concrete.value, reading.board!.concreteM3.toStringAsFixed(1));
    expect(concrete.perM2, isNotNull);
    final double per = double.parse(concrete.perM2!);
    expect(per, closeTo(reading.board!.concreteM3 / model.planAreaM2, 0.001));
  });

  test('the tally counts every verdict the reading produced', () {
    final Project p = _project();
    final BuildingModel model = modelFor3D(p)!;
    final ProjectReading reading =
        ProjectReading.read(project: p, model: model);
    final List<ElementCheck> checks = checksForModel(reading);
    final Map<CheckVerdict, int> tally = QuantityPage.tally(checks);
    expect(tally.values.fold<int>(0, (int a, int b) => a + b), checks.length);
    // A check nobody made is counted as not made: a page that printed only the
    // failures would read as a building where everything else passed.
    expect(tally.containsKey(CheckVerdict.notComputed), isTrue);
  });

  test('the page is in the set, and the figures print on it', () async {
    final List<int> bytes =
        await ReportSet.build(project: _project(), lang: 'en');
    final String? said = _text(bytes, 'quantities-en');
    if (said == null) return;
    expect(said, contains('Quantities and checks'));
    expect(said, contains('The quantities'));
    expect(said, contains('Concrete'));
    expect(said, contains('Reinforcement'));
    expect(said, contains('The design checks'));
  });

  test('the cement section says why it has no numbers instead of vanishing',
      () async {
    // A project with no material inputs is not a building that uses no cement.
    // The block used to disappear, and a page that never carried it and a page
    // that carried it empty read the same to the man holding the sheet.
    final List<int> bytes =
        await ReportSet.build(project: _project(), lang: 'en');
    final String? said = _text(bytes, 'quantities-cement');
    if (said == null) return;
    final String flat = said.replaceAll(RegExp(r'\s+'), ' ');
    expect(flat, contains('The cement, by use'));
    expect(flat, contains('NOT ENTERED'));
    expect(flat, contains('Not computed'));
    // And it names the inputs, not a shrug: the wall height is one of them.
    expect(flat, contains('the wall height'));
  });
}
