// The crossed beams on the report set: the module the screen designs now has a
// sheet, and the sheet prints the same numbers the screen does.

import 'dart:io';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/report/panelled_report.dart';
import 'package:flutter_test/flutter_test.dart';
import '../support/out.dart';

Project _project() => Project(
  name: 'panelled report',
  modules: <String, Map<String, dynamic>>{
    kPanelledModule: <String, dynamic>{
      'longSpan': 6.0,
      'shortSpan': 5.0,
      'thickness': 140.0,
      'width': 250.0,
      'depth': 600.0,
      'cover': 25.0,
      'bar': 16.0,
      'stirrup': 8.0,
      'fcu': 30.0,
      'fy': 420.0,
      'covering': 1.5,
      'live': 2.0,
      'beamLength': 45.0,
    },
  },
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the sheet is a PDF, and it is written out for the eye', () async {
    final List<int> bytes = await PanelledReport.pdf(
      project: _project(),
      lang: 'en',
    );
    expect(bytes.length, greaterThan(1000));
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    outputFile('panelled-sheet-en.pdf').writeAsBytesSync(bytes);
    final List<int> ar = await PanelledReport.pdf(project: _project(), lang: 'ar');
    outputFile('panelled-sheet-ar.pdf').writeAsBytesSync(ar);
    expect(ar.length, greaterThan(1000));
  });

  test('a project with no panel prints no rows', () {
    expect(
      panelledReportRows(
        Project(name: 'empty', modules: <String, Map<String, dynamic>>{}),
        'en',
      ),
      isEmpty,
    );
  });

  test('the sheet carries the slab, the beam and the clause of each line', () {
    final List<(String, String)> rows = panelledReportRows(_project(), 'en');
    expect(rows, isNotEmpty);
    final String all = rows.map((r) => '${r.$1}: ${r.$2}').join('\n');
    // The slab the page now computes: its range, its floor, its steel.
    expect(all, contains('4-3-1-3-2 p.4-66'));
    expect(all, contains('393 mm2/m'));
    // The beam: the steel, the depth and the shear, with their clauses.
    expect(all, contains('4-2-1-2-4 p.4-10'));
    expect(all, contains('4-2-2-1-6 p.4-21'));
    expect(all, contains('mm'));
    // Every line has a clause or a named source on it: a number with no page
    // beside it is a number the reviewer has to take on trust.
    for (final (String, String) row in rows) {
      final bool sourced =
          RegExp(r'\d+-\d+').hasMatch(row.$2) ||
          row.$2.contains('p.') ||
          row.$2.contains('Eq (') ||
          row.$2.contains('slide');
      expect(sourced, isTrue, reason: 'no source on: ${row.$1}');
    }
  });

  test('the design the sheet prints is the engine design', () {
    final record = panelledRecordOf(_project());
    expect(record, isNotNull);
    expect(record!.beam.bars, isNotEmpty);
    expect(record.beam.layers, greaterThanOrEqualTo(1));
    expect(record.slab.tsLowMm, closeTo(5000 / 45, 0.5));
    expect(record.slab.tsHighMm, closeTo(5000 / 35, 0.5));
  });
}
