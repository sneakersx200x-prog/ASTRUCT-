// The decision half of an export, with the writing taken out.
//
// The button used to do both, so the only way to test what it decided was to let
// it write a file - and a widget test cannot observe that write: the I/O
// completes on the real clock while the widget's await chain is bound to the
// test's own zone. Four attempts failed for that reason. Here the save is a
// function the test supplies, so every state is reachable in one line.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/report/export_controller.dart';
import 'package:astruct/report/report_action.dart';
import 'package:astruct/report/set_report.dart' show SetReportEmpty;

ExportController _controller({
  Future<ReportSaved> Function({
    required String fileName,
    required Future<List<int>> Function() build,
  })? save,
  bool enabled = true,
  Future<List<int>> Function()? build,
}) =>
    ExportController(
      member: 'Slab',
      projectName: 'Nile building',
      enabled: enabled,
      build: build ?? () async => <int>[1, 2, 3],
      save: save,
    );

void main() {
  test('the file is named for the member and the project', () {
    expect(_controller().fileName, 'Slab - Nile building.pdf');
  });

  test('a run goes idle, working, done - and the path is what came back',
      () async {
    final ExportController c = _controller(
      save: ({
        required String fileName,
        required Future<List<int>> Function() build,
      }) async {
        // The builder is the caller's: the controller passes it through.
        await build();
        return ReportSaved('/tmp/reports/$fileName');
      },
    );
    expect(c.state, ExportState.idle);
    final Future<void> running = c.run();
    expect(c.state, ExportState.working);
    await running;
    expect(c.state, ExportState.done);
    expect(c.path, '/tmp/reports/Slab - Nile building.pdf');
    expect(c.message, isNull);
  });

  // The reader gets a sentence he can act on, and the engineering line is
  // logged instead of printed: `ReportFailure.toString` reads "The report
  // stopped at: building the page. Path: ... What the platform said: ..." and
  // it was shown under the button as if it were the answer.
  test('a failure says what to do, and the technical line stays in the log',
      () async {
    final ExportController c = _controller(
      save: ({
        required String fileName,
        required Future<List<int>> Function() build,
      }) async =>
          throw ReportFailure(
              'building the page', fileName, StateError('the engine refused')),
    );
    await c.run();
    expect(c.state, ExportState.failed);
    expect(c.message, isNotNull);
    expect(c.message, isNot(contains('building the page')));
    expect(c.message, isNot(contains('the engine refused')));
    expect(c.path, isNull);
  });

  test('no design yet is said in words a reader can act on', () async {
    final ExportController c = _controller(
      save: ({
        required String fileName,
        required Future<List<int>> Function() build,
      }) async =>
          throw ReportFailure(
            'building the page',
            fileName,
            SetReportEmpty('Nothing is computed for "Nile", so there is no '
                'report to make.'),
          ),
    );
    await c.run();
    expect(c.state, ExportState.failed);
    expect(
      c.message,
      'there is no design yet - design first, then the report',
    );
    expect(c.message, isNot(contains('Nothing is computed')));
  });

  test('a second run clears the first result instead of stacking two', () async {
    var n = 0;
    final ExportController c = _controller(
      save: ({
        required String fileName,
        required Future<List<int>> Function() build,
      }) async =>
          ReportSaved('/tmp/$fileName', shared: n++ == 0),
    );
    await c.run();
    expect(c.path, '/tmp/Slab - Nile building.pdf');
    await c.run();
    expect(c.state, ExportState.done);
    expect(c.path, '/tmp/Slab - Nile building.pdf');
  });

  test('a disabled controller does nothing, and does not call the builder',
      () async {
    var built = 0;
    var saved = 0;
    final ExportController c = _controller(
      enabled: false,
      build: () async {
        built++;
        return <int>[0];
      },
      save: ({
        required String fileName,
        required Future<List<int>> Function() build,
      }) async {
        saved++;
        return ReportSaved('/tmp/x');
      },
    );
    expect(c.canRun, isFalse);
    await c.run();
    expect(built, 0);
    expect(saved, 0);
    expect(c.state, ExportState.idle);
  });
}
