// Every row the site reads carries its name in both languages.
//
// The table is printed in Arabic, so a row built from it carries Arabic by
// default and English only when someone writes it. A row with Arabic alone
// prints «القاهرة» on an English sheet, which is the defect this test exists
// to stop: it is checked row by row, and a new row without its English name
// fails here rather than on a report somebody sent.
import 'package:astruct/engine/input/site/place_table.dart';
import 'package:astruct/engine/input/tools/wind_tables.dart';
import 'package:flutter_test/flutter_test.dart';

bool _arabic(String s) => RegExp(r'[\u0600-\u06FF]').hasMatch(s);
bool _latin(String s) => RegExp(r'[A-Za-z]').hasMatch(s);

void main() {
  test('the seismic rows are the table\'s thirty-eight', () {
    expect(kCodePlaces, hasLength(38));
  });

  test('every row carries an Arabic name and an English one', () {
    for (final CodePlace p in kCodePlaces) {
      expect(p.governorateAr.trim(), isNotEmpty, reason: p.id);
      expect(p.governorateEn.trim(), isNotEmpty, reason: p.id);
      expect(_arabic(p.governorateAr), isTrue, reason: p.id);
      expect(_latin(p.governorateEn), isTrue, reason: '${p.id}: ${p.governorateEn}');
      // A city is named in both languages or in neither: a row that named one
      // in Arabic alone would print an Arabic city on an English sheet.
      expect(
        p.cityAr == null,
        p.cityEn == null,
        reason: '${p.id}: cityAr=${p.cityAr} cityEn=${p.cityEn}',
      );
      if (p.cityAr != null) {
        expect(p.cityAr!.trim(), isNotEmpty, reason: p.id);
        expect(p.cityEn!.trim(), isNotEmpty, reason: p.id);
        expect(_latin(p.cityEn!), isTrue, reason: '${p.id}: ${p.cityEn}');
      }
    }
  });

  test('the English name is a name, not the Arabic one copied over', () {
    for (final CodePlace p in kCodePlaces) {
      expect(_arabic(p.governorateEn), isFalse, reason: '${p.id}: ${p.governorateEn}');
      expect(p.labelIn(true), isNot(p.labelIn(false)), reason: p.id);
    }
  });

  test('every row id is its own', () {
    final Set<String> ids = <String>{};
    for (final CodePlace p in kCodePlaces) {
      expect(ids.add(p.id), isTrue, reason: 'duplicate id ${p.id}');
    }
  });

  test('every printed wind site carries both names too', () {
    expect(WindSite.values, hasLength(22));
    for (final WindSite s in WindSite.values) {
      expect(s.label.trim(), isNotEmpty, reason: s.name);
      expect(s.arabic.trim(), isNotEmpty, reason: s.name);
      expect(_latin(s.label), isTrue, reason: s.name);
      expect(_arabic(s.arabic), isTrue, reason: s.name);
    }
    // Every wind row has a point or says why it has none.
    expect(kWindSitePoints, hasLength(WindSite.values.length));
  });
}
