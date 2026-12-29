// The whole path on a real device: the button, the sheet, the file on disk.
//
// The unit tests can prove the builder produces bytes and the controller reports
// what came of it, but the button's own success path crosses a real clock and
// the platform's own folders, which a widget test's zone cannot do honestly. This
// test runs the app's widget on the device, taps it, and then looks for the file
// in the folder it says it wrote to.
//
//   flutter test integration_test/export_path_test.dart -d <device>
//
// It is not part of `flutter test`: a device is needed, and a run here has none.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:astruct/engine/design/beam/beam_design.dart';
import 'package:astruct/engine/design/beam/continuous_beam.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/report/beam_report.dart';
import 'package:astruct/report/report_action.dart';
import 'package:astruct/report/slab_export_button.dart';
import '../test/fixtures/cover_fixture.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the button makes the sheet and writes it to the disk',
      (WidgetTester tester) async {
    final Directory dir =
        Directory.systemTemp.createTempSync('astruct-export-test');
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });

    final BeamDesignInputs inputs = BeamDesignInputs(coverMm: testCoverMm, fcu: 30, fy: 400);
    final ContinuousBeamResult result =
        ContinuousBeam(<BeamSpan>[const BeamSpan(lengthM: 6, wKnm: 25)])
            .solve();
    final BeamDesign design = designBeamLine(result, inputs);

    ReportSaved? saved;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (BuildContext context) => SlabExportButton(
            member: 'Beam',
            projectName: 'Nile building',
            directory: dir,
            share: false,
            onSaved: (ReportSaved s) => saved = s,
            build: () => BeamSheet.pdf(
              lang: 'en',
              project: Project(name: 'Nile building'),
              design: design,
              result: result,
              inputs: inputs,
            ),
          ),
        ),
      ),
    ));

    await tester.tap(find.byType(SlabExportButton));
    await tester.pump();

    // The write is real: wait for the file the button says it wrote, not for a
    // fixed number of pumps.
    final File expected = File('${dir.path}/reports/'
        '${ReportAction.fileName('Beam', 'Nile building')}');
    for (var i = 0; i < 100 && !expected.existsSync(); i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(expected.existsSync(), isTrue,
        reason: 'the button finished but no file is at ${expected.path}');
    expect(expected.lengthSync(), greaterThan(1000));
    expect(String.fromCharCodes(expected.readAsBytesSync().take(5)), '%PDF-');
    expect(saved, isNotNull);
    expect(saved!.path, expected.path);
  });
}
