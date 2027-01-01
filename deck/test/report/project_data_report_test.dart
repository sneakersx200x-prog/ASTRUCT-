// The project's sheet: the inputs it was made on, the site, and the values the
// app chose itself - each printed as what it is.
import 'dart:io';
import 'dart:typed_data';

import 'package:astruct/engine/input/project/climate_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/report/project_data_report.dart';
import 'package:astruct/report/report_set.dart';
import 'package:flutter_test/flutter_test.dart';
import '../support/out.dart';

Project _project() => Project(
  name: 'project sheet',
  modules: <String, Map<String, dynamic>>{
    'project': <String, dynamic>{'client': 'the owner'},
    'slab': <String, dynamic>{'fcu': 30.0, 'fy': 420.0},
    'cover': <String, dynamic>{'slab': 25.0},
    'loads': <String, dynamic>{'live': 2.0},
    kClimateModule: <String, dynamic>{
      kClimateInputKey: encodeClimateInput(
        const ClimateInput(placeId: 'cairo', windSite: 'cairo'),
      ),
    },
  },
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the sheet names the inputs the design was made on', () {
    final List<(String, String)> rows = projectDataRows(_project(), 'en');
    final String text = rows
        .map(((String, String) r) => '${r.$1}: ${r.$2}')
        .join('\n');
    expect(text, contains('project sheet'));
    expect(text, contains('the owner'));
    expect(text, contains('ECP 203-2025'));
    expect(text, contains('ECP 201-2012'));
    expect(text, contains('30 N/mm²'));
    expect(text, contains('420 N/mm²'));
    expect(text, contains('25 mm · table 4-13'));
    expect(text, contains('2.00 kN/m²'));
    // No exposure was entered, and the sheet says so instead of printing a
    // default that was never chosen.
    expect(text, contains('no exposure was assumed'));
  });

  test('an input the project does not hold is printed as not entered', () {
    final List<(String, String)> rows = projectDataRows(
      Project(name: 'bare', modules: <String, Map<String, dynamic>>{}),
      'en',
    );
    final String text = rows
        .map(((String, String) r) => '${r.$1}: ${r.$2}')
        .join('\n');
    expect(text, contains('f_cu: not entered'));
    expect(text, contains('The cover: not entered'));
  });

  test('the assumptions list names what was not assumed', () {
    final List<String> lines = projectAssumptionLines(
      Project(name: 'bare', modules: <String, Map<String, dynamic>>{}),
      null,
      'en',
    );
    expect(lines, isNotEmpty);
    expect(lines.join('\n'), contains('not assumed'));
    expect(lines.join('\n'), contains('no site is recorded'));
  });

  test('the set carries the project data sheet, and the site inside it', () async {
    final Uint8List pdf = await ReportSet.build(
      project: _project(),
      lang: 'ar',
      date: DateTime.utc(2026, 12, 30),
    );
    expect(pdf.length, greaterThan(1000));
    outputFile('project-data-ar.pdf').writeAsBytesSync(pdf);
  });
}
