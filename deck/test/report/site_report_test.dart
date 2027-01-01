// The site on the report set: the three readings with their pages, the
// coordinate it was read from, and the distance to the printed row.

import 'dart:io';
import 'dart:typed_data';

import 'package:astruct/engine/input/project/climate_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/report/report_set.dart';
import 'package:astruct/report/site_report.dart';
import 'package:flutter_test/flutter_test.dart';
import '../support/out.dart';

Project _project(ClimateInput c) => Project(
  name: 'site report',
  modules: <String, Map<String, dynamic>>{
    kClimateModule: <String, dynamic>{kClimateInputKey: encodeClimateInput(c)},
  },
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('a project with no site record prints no site rows', () {
    expect(
      siteReportRows(Project(name: 'empty', modules: <String, Map<String, dynamic>>{}), 'en'),
      isEmpty,
    );
  });

  test('Cairo prints V, the zone and a_g with the page each was read on', () {
    final List<(String, String)> rows = siteReportRows(
      _project(
        const ClimateInput(
          placeId: 'cairo',
          windSite: 'cairo',
          seismicPlace: 'القاهرة',
          fixLat: 30.01745,
          fixLon: 31.21808,
          fixAccuracyM: 18,
          fixAt: '2026-12-30T10:00:00.000Z',
        ),
      ),
      'en',
    );
    final String text = rows.map(((String, String) r) => '${r.$1}: ${r.$2}').join('\n');
    expect(text, contains('33 m/s'));
    expect(text, contains('table (7-1) p.7-86'));
    expect(text, contains('3 · table (8-2-b) p.119'));
    expect(text, contains('0.15 g · table (8-2-a) p.116'));
    expect(text, contains('30.01745, 31.21808'));
    expect(text, contains('18 m'));
    expect(text, contains('GeoNames, CC BY 4.0'));
    // Cairo's own row of table (7-1) is the row, so no distance is printed.
    expect(text, isNot(contains('nearest printed site')));
  });

  test('a place whose wind row is the nearest printed one prints the distance', () {
    final List<(String, String)> rows = siteReportRows(
      _project(
        const ClimateInput(
          placeId: 'menoufia',
          windSite: 'tanta',
          windNearestKm: 33.4,
          windApproved: true,
        ),
      ),
      'en',
    );
    final String text = rows.map(((String, String) r) => '${r.$1}: ${r.$2}').join('\n');
    expect(text, contains('nearest printed site'));
    expect(text, contains('33 km'));
    expect(text, contains('approved by you'));
  });

  test('a typed speed prints beside the table value', () {
    final List<(String, String)> rows = siteReportRows(
      _project(const ClimateInput(placeId: 'cairo', windSite: 'cairo', vManual: 38)),
      'en',
    );
    final String text = rows.map(((String, String) r) => '${r.$1}: ${r.$2}').join('\n');
    expect(text, contains('38 m/s · typed by you'));
    expect(text, contains('prints 33 m/s'));
  });

  test('the Arabic report prints Arabic rows', () {
    final List<(String, String)> rows = siteReportRows(
      _project(const ClimateInput(placeId: 'giza', windSite: 'cairo')),
      'ar',
    );
    expect(rows.first.$1, isNot('The place'));
    expect(rows.map(((String, String) r) => r.$1).join(' '), contains('المنطقة'));
  });
  test('the English report prints the English names, not the Arabic ones', () {
    final List<(String, String)> rows = siteReportRows(
      _project(const ClimateInput(placeId: 'cairo', windSite: 'cairo')),
      'en',
    );
    final String text = rows.map(((String, String) r) => '${r.$1}: ${r.$2}').join('\n');
    expect(text, contains('Cairo'));
    expect(text, isNot(contains('القاهرة')));
  });

  test('the Arabic report prints the Arabic names', () {
    final List<(String, String)> rows = siteReportRows(
      _project(const ClimateInput(placeId: 'cairo', windSite: 'cairo')),
      'ar',
    );
    final String text = rows.map(((String, String) r) => '${r.$1}: ${r.$2}').join('\n');
    expect(text, contains('القاهرة'));
  });

  test('the set carries the project sheet, which holds the site', () async {
    final Uint8List withSite = await ReportSet.build(
      project: _project(const ClimateInput(placeId: 'cairo', windSite: 'cairo')),
      lang: 'en',
      date: DateTime.utc(2026, 12, 30),
    );
    // A set with the project sheet is a real document; the empty-project case is
    // the rows function's own test above - this set refuses to build at all
    // over a project with nothing computed, which is not a site question.
    expect(withSite.length, greaterThan(1000));
    // The Arabic sheet, written out so its shaping can be looked at rather
    // than assumed: a PDF text widget sets the logical order, and an unshaped
    // Arabic row prints reversed.
    final Uint8List ar = await ReportSet.build(
      project: _project(
        const ClimateInput(
          placeId: 'cairo',
          windSite: 'cairo',
          fixLat: 30.01745,
          fixLon: 31.21808,
          fixAccuracyM: 18,
          fixAt: '2026-12-30T10:00:00.000Z',
        ),
      ),
      lang: 'ar',
      date: DateTime.utc(2026, 12, 30),
    );
    outputFile('site-report-ar.pdf').writeAsBytesSync(ar);
  });
}
