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
import '../engine/input/project/climate_project.dart';
import '../engine/input/project/project.dart';
import '../engine/input/site/place_table.dart';
import '../engine/input/site/site_resolver.dart';
import 'doc_l10n.dart';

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
    (docTr(lang, 'The place'), place.labelAr),
    (docTr(lang, 'The governorate'), place.governorateAr),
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
          // sheet: deliberately English
          'table (7-1) p.7-86 prints '
          '${_printedSpeed(siteName)?.toStringAsFixed(0) ?? '—'} m/s',
    ));
  } else if (siteName != null) {
    final double? v = _printedSpeed(siteName);
    if (v != null) {
      rows.add((
        docTr(lang, 'The basic wind speed'),
        windKm == null || windKm <= 0.5
            ? '${v.toStringAsFixed(0)} m/s · table (7-1) p.7-86, row $siteName'
            : '${v.toStringAsFixed(0)} m/s · table (7-1) p.7-86, row $siteName, '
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
      '${c.fixLat!.toStringAsFixed(5)}, ${c.fixLon!.toStringAsFixed(5)}'
          '${c.fixAccuracyM == null ? '' : ' · ± ${c.fixAccuracyM!.toStringAsFixed(0)} m'}'
          '${c.fixAt == null ? '' : ' · ${c.fixAt}'}',
    ));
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
    // sheet: deliberately English
    'GeoNames, CC BY 4.0, 30 December 2026',
  ));
  return rows;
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
  if (wind == null) return place.labelAr;
  return '${place.labelAr} · ${wind.site.label} · '
      '${wind.km.toStringAsFixed(0)} km';
}
