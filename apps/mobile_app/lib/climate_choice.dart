// What the Place page chose, as the design pages read it.
//
// The Place screen saves one record: the governorate, the row of table (7-1)
// the wind speed is read from, and the row of table (8-2-b) the zone is read
// from. The wind and seismic pages used to consult it only when they had no
// input of their own, which meant a design that had ever been opened kept the
// site it was first given: he changed the governorate on the Place page and the
// design pages did not follow, so the wind speed and the ground acceleration on
// the sheet belonged to a place he no longer had.
//
// The choice is answered here, once, so both pages ask the same question of the
// same record.
//
// Where a governorate holds several rows the table does not say which one is
// the site - the engineer does, on the Place page. Until he does, the design
// page leaves the site empty and says so; it does not pick the first row, which
// would be a site nobody chose printed as if it were.

import 'climate_project.dart';
import 'climate_tables.dart';
import 'wind_tables.dart' show WindSite;

/// The wind row the design page should open on, and the sentence for the case
/// where the place cannot answer.
///
/// [site] is the Place page's own row when it names one, the governorate's only
/// row when it holds exactly one, and null otherwise.
({WindSite? site, String? note}) windSiteFromPlace(ClimateInput? climate) {
  final g = governorateOf(climate?.governorate);
  if (g == null) {
    return (
      site: null,
      note:
          'the Place page holds no governorate, so the wind speed has no site '
          'to read',
    );
  }
  if (g.windSites.isEmpty) {
    return (
      site: null,
      note:
          'table (7-1) prints no wind site in ${g.arabic}, so no basic wind '
          'speed can be read for it',
    );
  }
  final named = climate?.windSite;
  if (named != null) {
    for (final s in g.windSites) {
      if (s.name == named) return (site: s, note: null);
    }
  }
  final sole = soleWindSite(g);
  if (sole != null) return (site: sole, note: null);
  return (
    site: null,
    note:
        'table (7-1) prints ${g.windSites.length} wind sites in ${g.arabic}: '
        'which one is the site is his to say on the Place page',
  );
}

/// Whether [site] is one of the rows the place's governorate prints.
///
/// A design that stored a site keeps it while this is true: a site inside the
/// same governorate is his choice and the place page does not overrule it. A
/// site from another governorate is a speed for a place he no longer has.
bool siteBelongsToPlace(WindSite site, ClimateInput? climate) {
  final g = governorateOf(climate?.governorate);
  if (g == null) return false;
  return g.windSites.any((s) => s.name == site.name);
}

/// The seismic row the design page should open on, and the sentence for the
/// case where the place cannot answer.
({String? place, String? note}) seismicPlaceFromPlace(ClimateInput? climate) {
  final g = governorateOf(climate?.governorate);
  if (g == null) {
    return (
      place: null,
      note:
          'the Place page holds no governorate, so the design ground '
          'acceleration has no row to read',
    );
  }
  final rows = g.seismicRows;
  if (rows.isEmpty) {
    return (
      place: null,
      note: 'table (8-2-b) prints no row for ${g.arabic}',
    );
  }
  final named = climate?.seismicPlace;
  if (named != null) {
    for (final r in rows) {
      if ((r.city ?? r.governorate) == named) {
        return (place: named, note: null);
      }
    }
  }
  if (rows.length == 1) {
    return (place: rows.first.city ?? rows.first.governorate, note: null);
  }
  return (
    place: null,
    note:
        'table (8-2-b) prints ${rows.length} rows for ${g.arabic}: which one '
        'is the site is his to say on the Place page',
  );
}

/// Whether [place] is one of the rows the place's governorate prints.
bool placeBelongsToPlace(String place, ClimateInput? climate) {
  final g = governorateOf(climate?.governorate);
  if (g == null) return false;
  return g.seismicRows.any((r) => (r.city ?? r.governorate) == place);
}
