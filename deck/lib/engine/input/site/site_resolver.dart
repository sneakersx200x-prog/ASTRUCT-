// One site, read from the code's tables, from a coordinate or from a pick.
//
// The two routes end at the same place: a row of table (8-2-b) p.119 for the
// zone and a_g, and a row of table (7-1) p.7-86 for the basic wind speed V.
// The coordinate route is only a way of naming the row; the numbers are read
// from the same tables either way, so the same site cannot give two answers
// depending on how it was entered. A test holds that.
//
// What the code does not settle, this file refuses rather than fills:
//
// * a fix whose stated accuracy is worse than [kMaxFixAccuracyM] is not a
//   site, and the message carries the accuracy rather than the word failed;
// * a fix that sits farther than [outsideTableCoverageKm] from every row of the table
//   is a site the table does not name, and it is refused;
// * the nearest printed wind site is always computed and always named with
//   its distance. Up to [kWindAutoKm] the design takes it, because clause
//   7-4-2 says a location the table does not list takes the nearest site it
//   does; beyond it the reading is proposed and waits for the engineer's
//   approval, and the approval is what the project records.

import 'dart:math' as math;

// The coordinates in place_table.dart come from GeoNames (CC BY 4.0),
// downloaded 30 December 2026. The tables of ECP 201 print no coordinate.
import '../tools/wind_tables.dart';
import 'place_table.dart';

/// A coordinate as the device reported it, with the accuracy it reported.
class SiteFix {
  const SiteFix({
    required this.lat,
    required this.lon,
    required this.accuracyM,
    required this.at,
  });

  final double lat;
  final double lon;

  /// The radius the device states, in metres. A fix without an accuracy is
  /// not a fix: the caller passes the number the platform gave.
  final double accuracyM;

  final DateTime at;
}

/// Why a coordinate did not become a site.
enum SiteRefusal {
  /// No coordinate at all: the location service is off, the permission was
  /// refused, or no fix arrived.
  noFix,

  /// A fix arrived and its own accuracy is worse than the limit.
  accuracyWorseThanLimit,

  /// The fix is farther than the search radius from every row of the table.
  notInTables,
}

/// The nearest printed wind site, and how far the site is from it.
class NearestWindSite {
  const NearestWindSite(this.site, this.km, this.source);

  final WindSite site;

  /// Great-circle distance from the site to the printed row's point, km.
  final double km;

  /// The point the distance was measured to, as the table file records it.
  final String source;

  /// True when the place is the printed row itself, not a place near it.
  bool get isOwnRow => km <= 0.5;
}

/// What a site gives: the place row, the wind row, and the numbers under them.
class SiteReading {
  const SiteReading({
    required this.place,
    required this.wind,
    required this.accuracyM,
    this.fix,
    this.approved = false,
  });

  final CodePlace place;
  final NearestWindSite wind;

  /// The accuracy the reading came from, or null when the site was picked by
  /// hand rather than read from a fix.
  final double? accuracyM;

  /// The fix the reading came from, kept so the report can print it.
  final SiteFix? fix;

  /// True when the engineer accepted a wind row farther than
  /// [kWindAutoKm] from the site.
  final bool approved;

  /// The basic wind speed in m/s, from the row of table (7-1) the reading
  /// took, and the line that says which row it was.
  double get vMps => wind.site.speedMps;

  String get vSource {
    final s = wind.site;
    return wind.isOwnRow
        ? 'table (7-1) p.7-86, row ${s.label}'
        : 'table (7-1) p.7-86, row ${s.label}, the nearest printed site '
              '(${wind.km.toStringAsFixed(0)} km) per clause 7-4-2';
  }

  /// The zone as table (8-2-b) p.119 prints it.
  String get zone => place.zone;

  String get zoneSource => 'table (8-2-b) p.119, ${place.labelAr}';

  /// The same line with the place named in the reader's language. The table's
  /// own row is Arabic, but a sheet in English that printed «القاهرة» is an
  /// English sheet with Arabic in it.
  String zoneSourceFor(bool arabicUi) =>
      'table (8-2-b) p.119, ${place.labelIn(arabicUi)}';

  /// a_g in g, from table (8-2-a) p.116.
  double? get agG => place.agG;

  String get agSource {
    final a = place.agG;
    if (a == null) return 'table (8-2-a) p.116 prints no value for zone ${place.zone}';
    return 'table (8-2-a) p.116, zone ${place.zone}';
  }

  /// True when the wind row is farther than [kWindAutoKm] and was not
  /// approved: the number is proposed, not the design's.
  bool get windWaitsForApproval => !wind.isOwnRow && wind.km > kWindAutoKm && !approved;
}

/// The result of a coordinate: a reading, or the refusal that stopped it.
class SiteResolution {
  const SiteResolution.reading(SiteReading this.reading)
    : refusal = null,
      refusalDetail = '',
      accuracyM = null;

  const SiteResolution.refused(SiteRefusal this.refusal, this.refusalDetail, this.accuracyM)
    : reading = null;

  final SiteReading? reading;
  final SiteRefusal? refusal;

  /// The refusal in the reader's terms, with the number it is about.
  final String refusalDetail;

  final double? accuracyM;

  bool get ok => reading != null;
}

/// A fix whose stated accuracy is worse than this is not a site.
const double kMaxFixAccuracyM = 500;

/// How far a fix may sit from every row of the table and still be a place the
/// code names.
///
/// The table's thirty-eight rows cover Egypt, so 100 km from the nearest one
/// means, in practice, a point outside the country. The number is this app's
/// choice, not a number the code prints.
const double outsideTableCoverageKm = 100;

/// Up to this distance the nearest printed wind site is taken as the design's
/// row by clause 7-4-2. Beyond it the reading is proposed and waits.
const double kWindAutoKm = 50;

/// Great-circle distance, km.
double distanceKm(double lat1, double lon1, double lat2, double lon2) {
  const r = 6371.0088;
  final dLat = (lat2 - lat1) * math.pi / 180;
  final dLon = (lon2 - lon1) * math.pi / 180;
  final a =
      math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(lat1 * math.pi / 180) *
          math.cos(lat2 * math.pi / 180) *
          math.sin(dLon / 2) *
          math.sin(dLon / 2);
  return 2 * r * math.asin(math.min(1, math.sqrt(a)));
}

/// The nearest printed wind site to a point, or null when no printed row
/// carries a point.
NearestWindSite? nearestWindSiteTo(double lat, double lon) {
  NearestWindSite? best;
  for (final p in kWindSitePoints) {
    if (!p.hasPoint) continue;
    final km = distanceKm(lat, lon, p.lat!, p.lon!);
    if (best == null || km < best.km) {
      best = NearestWindSite(p.site, km, p.source);
    }
  }
  return best;
}

/// The row of table (8-2-b) a point sits at, or null when no row is within
/// [outsideTableCoverageKm].
CodePlace? placeNear(double lat, double lon) {
  CodePlace? best;
  var bestKm = double.infinity;
  for (final p in kCodePlaces) {
    final km = distanceKm(lat, lon, p.lat, p.lon);
    if (km < bestKm) {
      bestKm = km;
      best = p;
    }
  }
  return bestKm <= outsideTableCoverageKm ? best : null;
}

/// The nearest row of the table and its distance, for a refusal that has to
/// say how far the site is from anything the code names.
({CodePlace place, double km})? nearestPlaceTo(double lat, double lon) {
  CodePlace? best;
  var bestKm = double.infinity;
  for (final p in kCodePlaces) {
    final km = distanceKm(lat, lon, p.lat, p.lon);
    if (km < bestKm) {
      bestKm = km;
      best = p;
    }
  }
  if (best == null) return null;
  return (place: best, km: bestKm);
}

/// A site read from its own row of the table: the manual route.
SiteReading readingOfPlace(CodePlace place, {bool approved = false}) {
  final wind = nearestWindSiteTo(place.lat, place.lon)!;
  return SiteReading(place: place, wind: wind, accuracyM: null, approved: approved);
}

/// A site read from a coordinate: the device route.
SiteResolution resolveSiteFix(SiteFix? fix) {
  if (fix == null) {
    return const SiteResolution.refused(
      SiteRefusal.noFix,
      'no coordinate was read: the location is off, the permission was refused, '
      'or no fix arrived',
      null,
    );
  }
  if (fix.accuracyM > kMaxFixAccuracyM) {
    return SiteResolution.refused(
      SiteRefusal.accuracyWorseThanLimit,
      'the fix states an accuracy of ${fix.accuracyM.toStringAsFixed(0)} m, and a '
      'site is read at ${kMaxFixAccuracyM.toStringAsFixed(0)} m or better',
      fix.accuracyM,
    );
  }
  final place = placeNear(fix.lat, fix.lon);
  if (place == null) {
    final near = nearestPlaceTo(fix.lat, fix.lon);
    final far = near == null
        ? 'no row of table (8-2-b) p.119 carries a point'
        : 'the nearest row of the table is ${near.place.labelAr}, '
              '${near.km.toStringAsFixed(0)} km away - outside the table\'s '
              'coverage';
    return SiteResolution.refused(
      SiteRefusal.notInTables,
      'the site is not in the tables: $far',
      fix.accuracyM,
    );
  }
  final wind = nearestWindSiteTo(fix.lat, fix.lon)!;
  return SiteResolution.reading(
    SiteReading(place: place, wind: wind, accuracyM: fix.accuracyM, fix: fix),
  );
}
