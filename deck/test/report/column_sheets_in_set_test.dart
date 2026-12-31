// The column sheets reach the document, and the set grows by them.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/engine/results/project_reading.dart';
import 'package:astruct/report/report_set.dart';
import 'package:astruct/report/set_report.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the set carries the columns', () async {
    final Directory dir = Directory('/tmp/set-projects')
      ..createSync(recursive: true);
    final AppState state = AppState(
      store: ProjectStore(files: IoProjectFiles(dir)),
    );
    // One project, and it is the state's own: this test used to build a second
    // project by hand and read it with the first one's model, so the columns it
    // was looking for belonged to a building nobody had described.
    //
    // The building: 3 x 2 bays of 5 and 6 m, five storeys of 3.1 m, a 500 mm
    // square column, 12 column positions and 24 groups.
    await state.createProject(
      'column set',
      xSpans: <double>[5, 5, 5],
      ySpans: <double>[6, 6],
      floors: 5,
      storeyHeightM: 3.1,
      columnSideM: 0.5,
      beamWidthM: 0.25,
      slabThicknessM: 0.14,
    );
    final Project project = state.project!;
    project.setValue('model', 'columnEndCase', 2.0);
    // The bracing, per direction, as the columns screen states it. Without it
    // cl 6-4-2's table has no row to read and the engine refuses every column,
    // so the set had no column sheets to carry.
    project.setValue('model', 'columnBraceX', 2);
    project.setValue('model', 'columnBraceY', 2);
    for (final MapEntry<String, double> v in <String, double>{
      'gConc': 25, 'finishes': 1.5, 'plaster': 0.5, 'partitions': 1.0,
      'extra': 0.5, 'roofFinishes': 1.5, 'live': 2.0, 'roofLive': 1.5,
    }.entries) {
      project.setValue('loads', v.key, v.value);
    }
    project.setValue('slab', 'fcu', 30.0);
    project.setValue('slab', 'fy', 420.0);
    final BuildingModel model = state.model!;
    final ProjectReading reading =
        ProjectReading.read(project: project, model: model);
    final int active =
        reading.columns?.groups.where((g) => g.active).length ?? 0;
    print('SET groups=$active');

    // The baseline carries the model, because a set is built from the project
    // and its building: the model this test built is the one the state reads.
    // Without it the set is asked to report on a project nobody designed, and
    // the refusal below is the right answer to that question.
    final List<int> without =
        await ReportSet.build(project: project, lang: 'ar', model: model);
    final List<int> withColumns =
        await ReportSet.build(project: project, lang: 'ar', reading: reading);
    print('SET bytes without=${without.length} with=${withColumns.length}');
    expect(active, greaterThan(0));
    // The bytes are the same either way: handed a model, the set builds the
    // same reading the caller built, so a length comparison here measured
    // "reading vs no reading" and not "columns vs no columns". What the test
    // is about is whether the column sheets are in the document, and that is
    // read off the document itself.
    final File out = File('/tmp/column-set.pdf')
      ..writeAsBytesSync(withColumns);
    final ProcessResult text = Process.runSync(
      'pdftotext',
      <String>[out.path, '-'],
      stdoutEncoding: utf8,
    );
    final String printed = text.stdout as String;
    final List<String> codes = reading.columns!.groups
        .where((g) => g.active)
        .map((g) => g.code)
        .toList();
    expect(codes, isNotEmpty);
    for (final String code in codes) {
      expect(printed.contains(code), isTrue,
          reason: 'the set prints no sheet for column group $code');
    }

    // The other direction, and it is the half that was missing: the same
    // project, the same call, with no model and no reading, holds no design
    // for the set to print. A cover over no sheets is refused by name rather
    // than written as a report of a building nobody designed.
    await expectLater(
      ReportSet.build(project: project, lang: 'ar'),
      throwsA(isA<SetReportEmpty>()),
    );

    File('/tmp/column-set.pdf').writeAsBytesSync(withColumns);
    print('SET wrote /tmp/column-set.pdf');
  });
}
