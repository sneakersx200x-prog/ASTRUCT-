// The site, from a coordinate and from a pick: the same numbers, and a place
// the tables do not name refused rather than snapped to the nearest one.

import 'package:astruct/engine/input/site/place_table.dart';
import 'package:astruct/engine/input/site/site_resolver.dart';
import 'package:flutter_test/flutter_test.dart';

SiteFix fixAt(CodePlace p, {double accuracyM = 20}) => SiteFix(
  lat: p.lat,
  lon: p.lon,
  accuracyM: accuracyM,
  at: DateTime.utc(2026, 12, 30),
);

void main() {
  test('a place the table does not name is refused, not snapped to the nearest', () {
    // A point in the Libyan desert: 400 km from the nearest row of table
    // (8-2-b), so the app has nothing to read a zone from.
    final res = resolveSiteFix(
      SiteFix(lat: 27.0, lon: 24.0, accuracyM: 15, at: DateTime.utc(2026, 12, 30)),
    );
    expect(res.ok, isFalse);
    expect(res.refusal, SiteRefusal.notInTables);
    expect(res.refusalDetail, contains('not in the tables'));
    expect(res.reading, isNull);
  });

  test('a fix worse than 500 m is refused, and says the accuracy', () {
    final res = resolveSiteFix(
      SiteFix(lat: 30.01745, lon: 31.21808, accuracyM: 1200, at: DateTime.utc(2026, 12, 30)),
    );
    expect(res.refusal, SiteRefusal.accuracyWorseThanLimit);
    expect(res.refusalDetail, contains('1200 m'));
  });

  test('no fix at all is refused', () {
    expect(resolveSiteFix(null).refusal, SiteRefusal.noFix);
  });

  test('the same site gives the same numbers from the fix and from the pick', () {
    for (final id in <String>['cairo', 'alexandria', 'aswan_aswan', 'giza', 'south_sinai_taba']) {
      final place = codePlaceById(id)!;
      final manual = readingOfPlace(place);
      final res = resolveSiteFix(fixAt(place));
      expect(res.ok, isTrue, reason: '$id was refused: ${res.refusalDetail}');
      final gps = res.reading!;
      expect(gps.place.id, manual.place.id, reason: id);
      expect(gps.vMps, manual.vMps, reason: id);
      expect(gps.zone, manual.zone, reason: id);
      expect(gps.agG, manual.agG, reason: id);
    }
  });

  test('a governorate row that prints two zones takes the higher, and says so', () {
    final giza = readingOfPlace(codePlaceById('giza')!);
    expect(giza.place.multiZone, isTrue);
    expect(giza.zone, '3,2');
    expect(giza.agG, 0.15);
  });

  test('the nearest printed wind site is named with its distance, and waits past 50 km', () {
    // Menoufia: the table (7-1) names no row for it, so the nearest printed
    // site is taken per 7-4-2 - Tanta - and the reading says so.
    final r = readingOfPlace(codePlaceById('menoufia')!);
    expect(r.wind.site.label, 'Tanta');
    expect(r.wind.isOwnRow, isFalse);
    expect(r.vSource, contains('nearest printed site'));
    expect(r.windWaitsForApproval, isFalse);
  });

  test('a place whose nearest printed site is past 50 km is proposed, not applied', () {
    // The Red Sea row for Quseir is far from every printed wind site.
    final r = readingOfPlace(codePlaceById('red_sea_quseir')!);
    expect(r.wind.km, greaterThan(kWindAutoKm));
    expect(r.windWaitsForApproval, isTrue);
    final approved = readingOfPlace(codePlaceById('red_sea_quseir')!, approved: true);
    expect(approved.windWaitsForApproval, isFalse);
  });
}
