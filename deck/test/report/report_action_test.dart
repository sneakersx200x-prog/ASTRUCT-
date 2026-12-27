// The report's missing wire: bytes become a file the engineer can find.
//
// The deck had a shell, a dictionary and a slab builder that could make a PDF in
// a test, and nothing in the running app that called it. `ReportAction` is the
// class the old app had and this one did not; these tests hold it to what a
// screen needs: the file is written, its name is one a man can find, and a
// failure says which step failed instead of only that something did.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/report/report_action.dart';

void main() {
  late Directory tmp;

  setUp(() => tmp = Directory.systemTemp.createTempSync('report_action'));
  tearDown(() => tmp.deleteSync(recursive: true));

  test('the bytes become a file in the reports folder, and the path comes back',
      () async {
    final ReportSaved saved = await ReportAction.save(
      fileName: 'Slab - Nile building.pdf',
      directory: tmp,
      // No share sheet in a test: the file is the part that is checked, and the
      // share is the phone's own sheet.
      share: false,
      build: () async => <int>[1, 2, 3, 4],
    );
    final File f = File(saved.path);
    expect(f.existsSync(), isTrue);
    expect(f.readAsBytesSync(), <int>[1, 2, 3, 4]);
    expect(saved.path, contains('/reports/'));
    expect(saved.path, endsWith('Slab - Nile building.pdf'));
    // A save with no share says so rather than claiming a share that did not
    // happen.
    expect(saved.shared, isFalse);
  });

  test('the folder is made when it is not there', () async {
    final Directory deep = Directory('${tmp.path}/a/b');
    final ReportSaved saved = await ReportAction.save(
      fileName: 'x.pdf',
      directory: deep,
      share: false,
      build: () async => <int>[0],
    );
    expect(File(saved.path).existsSync(), isTrue);
  });

  test('a build that throws says which step stopped, and does not write', () async {
    await expectLater(
      ReportAction.save(
        fileName: 'x.pdf',
        directory: tmp,
        share: false,
        build: () async => throw StateError('the engine refused the panel'),
      ),
      throwsA(isA<ReportFailure>()
          .having((ReportFailure f) => f.step, 'step', 'building the page')),
    );
    expect(File('${tmp.path}/reports/x.pdf').existsSync(), isFalse);
  });

  test('a page is not made with no project open', () async {
    await expectLater(
      ReportAction.save(
        fileName: 'x.pdf',
        directory: tmp,
        requireProject: true,
        hasProject: false,
        share: false,
        build: () async => <int>[0],
      ),
      throwsA(isA<ReportFailure>()),
    );
  });

  test('a file name a man can find later', () {
    expect(ReportAction.fileName('Slab', 'Nile building'),
        'Slab - Nile building.pdf');
    // The characters a file system refuses become a dash, and a run of spaces
    // is one space: a name with a slash in it is a name that is not written.
    expect(ReportAction.fileName('Beam/S1', 'A:B*C'),
        'Beam-S1 - A-B-C.pdf');
    expect(ReportAction.fileName('Slab', '  '), 'Slab.pdf');
  });
}
