// The site, as the report set prints it.
//
// The page prints the same three readings the site screen shows, with the same
// source on each line, and the two facts a reader of a report cannot see on a
// screen: the coordinate the site was read from, and how far it is from the
// printed row the wind speed came from. A design whose wind speed is the
// nearest printed site's rather than the site's own is a design a reviewer has
// to be able to judge, and he cannot judge it from a number alone.
//
// The rows are built here, from the project's own record, so the sheet and the
// screen cannot print two different stories about one site. A project with no
// site record prints nothing: an empty site page is a page about nothing.
import 'package:pdf/widgets.dart' as pw;

import '../engine/input/project/climate_project.dart';
import '../engine/input/project/project.dart';
import '../engine/input/site/place_table.dart';
import '../engine/input/site/site_resolver.dart';
import 'doc_l10n.dart';
import 'report_fonts.dart';
import 'report_shell.dart';

/// The site's rows, label and value, in the report's language.
///
/// Each value carries its own source on the same line, because the report is
/// read away from the app: a number with no page beside it is a number the
/// reviewer has to take on trust.
List<(String, String)> siteReportRows(Project project, String lang) {
  final ClimateInput? c = decodeClimateInput(
    project.value<String>(kClimateModule, kClimateInputKey),
  );
  if (c == null) return const <(String, String)>[];
  final CodePlace? place = codePlaceById(c.placeId);
  if (place == null) return const <(String, String)>[];

  final List<(String, String)> rows = <(String, String)>[
    (docTr(lang, 'The place'), place.labelIn(DocLang.isArabic(lang))),
    (
      docTr(lang, 'The governorate'),
      DocLang.isArabic(lang) ? place.governorateAr : place.governorateEn,
    ),
    (
      docTr(lang, 'The seismic zone'),
      '${place.zone} · table (8-2-b) p.119',
    ),
  ];

  final double? ag = c.agManual ?? place.agG;
  if (ag != null) {
    rows.add((
      docTr(lang, 'The design ground acceleration'),
      c.agManual != null
          ? '${c.agManual!.toStringAsFixed(2)} g · ${docTr(lang, 'typed by you')} · '
                '${docTr(lang, 'the table prints')} '
                '${place.agG?.toStringAsFixed(2) ?? '—'} g · table (8-2-a) p.116'
          : '${ag.toStringAsFixed(2)} g · table (8-2-a) p.116, zone ${place.zone}',
    ));
  }

  final String? siteName = c.windSite;
  final double? windKm = c.windNearestKm;
  final double? vTyped = c.vManual;
  if (vTyped != null) {
    rows.add((
      docTr(lang, 'The basic wind speed'),
      '${vTyped.toStringAsFixed(0)} m/s · ${docTr(lang, 'typed by you')} · '
          '${docTr(lang, 'table (7-1) p.7-86 prints')} '
          '${_printedSpeed(siteName)?.toStringAsFixed(0) ?? '—'} m/s',
    ));
  } else if (siteName != null) {
    final double? v = _printedSpeed(siteName);
    if (v != null) {
      rows.add((
        docTr(lang, 'The basic wind speed'),
        windKm == null || windKm <= 0.5
            ? '${v.toStringAsFixed(0)} m/s · table (7-1) p.7-86, '
                  '${_siteLabel(siteName, lang)}'
            : '${v.toStringAsFixed(0)} m/s · table (7-1) p.7-86, '
                  '${_siteLabel(siteName, lang)}, '
                  '${docTr(lang, 'the nearest printed site')} · '
                  '${windKm.toStringAsFixed(0)} km · '
                  '${docTr(lang, 'clause 7-4-2')}'
                  '${c.windApproved == true ? ' · ${docTr(lang, 'approved by you')}' : ''}',
      ));
    }
  }

  if (c.fixLat != null && c.fixLon != null) {
    rows.add((
      docTr(lang, 'The coordinate the site was read from'),
      '${c.fixLat!.toStringAsFixed(5)}, ${c.fixLon!.toStringAsFixed(5)}',
    ));
    // The accuracy and the time are two facts of their own: written on the
    // coordinate's line they ran past the cell and split the timestamp in
    // half, and half a timestamp is not a record of when the fix was taken.
    if (c.fixAccuracyM != null) {
      rows.add((
        docTr(lang, 'The accuracy the device stated'),
        '± ${c.fixAccuracyM!.toStringAsFixed(0)} m',
      ));
    }
    if (c.fixAt != null) {
      rows.add((docTr(lang, 'The fix was taken at'), c.fixAt!));
    }
  }

  if (place.wholeGovernorate) {
    rows.add((
      docTr(lang, 'The zone is the governorate row'),
      docTr(
        lang,
        'its coordinate is the governorate capital, not the project site',
      ),
    ));
  }

  rows.add((
    docTr(lang, 'The coordinates came from'),
    docTr(lang, 'GeoNames, CC BY 4.0, 30 December 2026'),
  ));
  return rows;
}

/// The row of table (7-1) as the page prints it: its Arabic spelling on an
/// Arabic sheet, its English one otherwise. The enum's own name is a storage
/// key, not a place, and a report that printed it would be printing the app's
/// internals on the engineer's paper.
String _siteLabel(String? siteName, String lang) {
  if (siteName == null) return '';
  for (final p in kWindSitePoints) {
    if (p.site.name == siteName) return p.site.labelIn(DocLang.isArabic(lang));
  }
  return siteName;
}

/// The speed table (7-1) prints for a row, by the row's own name.
double? _printedSpeed(String? siteName) {
  if (siteName == null) return null;
  for (final p in kWindSitePoints) {
    if (p.site.name == siteName) return p.site.speedMps;
  }
  return null;
}

/// The line the site page prints under the place, for a report that wants one
/// sentence rather than a table.
String? siteReportSentence(Project project, String lang) {
  final ClimateInput? c = decodeClimateInput(
    project.value<String>(kClimateModule, kClimateInputKey),
  );
  final CodePlace? place = codePlaceById(c?.placeId);
  if (place == null) return null;
  final NearestWindSite? wind = nearestWindSiteTo(place.lat, place.lon);
  if (wind == null) return place.labelIn(DocLang.isArabic(lang));
  return '${place.labelIn(DocLang.isArabic(lang))} · ${wind.site.label} · '
      '${wind.km.toStringAsFixed(0)} km';
}

/// The site's page in the report set.
///
/// A sheet with no drawing: the site is a place and three readings, and a
/// drawing of it would be a map this app does not carry. The page prints the
/// same rows the screen shows, from the same record, so the sheet and the
/// phone cannot tell two stories about one site.
class SiteReport {
  const SiteReport._();

  static pw.Page page({
    required Project project,
    required String lang,
    required ReportFonts f,
    DateTime? date,
    int sheetNumber = 1,
    int sheetCount = 1,
  }) {
    final List<(String, String)> rows = siteReportRows(project, lang);
    return ReportShell.page(
      f: f,
      lang: lang,
      member: docTr(lang, 'The site'),
      subtitle: docTr(
        lang,
        'ECP 201-2012 · the site the wind and the seismic chapters read',
      ),
      projectName: project.name,
      revision: 'A',
      date: date ?? DateTime.now(),
      isDemo: false,
      meta: <(String, String)>[for (final r in rows.take(4)) (r.$1, r.$2)],
      flow: <pw.Widget>[
        ReportShell.section(f, lang, docTr(lang, 'The site'), <pw.Widget>[
          for (final r in rows)
            pw.Row(
              children: <pw.Widget>[
                ReportShell.cell(f, lang, r.$1, 74),
                ReportShell.cell(f, lang, r.$2, 120),
              ],
            ),
        ]),
      ],
      drawing: (double h) => pw.SizedBox.shrink(),
      showDrawing: false,
      note: docTr(
        lang,
        'the coordinate is read when the engineer asks for it, and the site '
        'works without it',
      ),
      documentTitle: docTr(lang, 'The site'),
      sheetNumber: sheetNumber,
      sheetCount: sheetCount,
    );
  }
}
