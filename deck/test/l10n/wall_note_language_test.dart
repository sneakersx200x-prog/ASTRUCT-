import 'package:astruct/engine/design/walls/walls_engine.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:flutter_test/flutter_test.dart';

/// The wall-thickness notes are keys, so the same note reads in either
/// language. The engine used to hold four Arabic sentences, which meant an
/// English deck printed Arabic under an English heading and the key table never
/// saw a word of it.
void main() {
  setUp(clearLanguageOverride);
  tearDown(clearLanguageOverride);

  test('the not-seismic note reads English and Arabic from one key', () {
    useLanguageForSession('en');
    final WallThickness en = wallThickness(
      tMm: 200,
      clearStoreyHeightMm: 2800,
      effectiveHeightMm: 3000,
      lengthMm: 4000,
      seismic: false,
    );
    expect(en.note, contains('cl 6-8-3-2 is not due'));
    // The clause label 6-5-2-1-2-ج keeps its printed letter; the sentence is
    // English and its numbers are Latin.
    expect(en.note, isNot(contains('مش واجب')));
    expect(en.note, contains('120'));

    useLanguageForSession('ar');
    final WallThickness ar = wallThickness(
      tMm: 200,
      clearStoreyHeightMm: 2800,
      effectiveHeightMm: 3000,
      lengthMm: 4000,
      seismic: false,
    );
    expect(ar.note, contains('مش واجب'));
    expect(ar.note, contains('مم'));
  });

  test('the seismic floor note keeps its numbers in both languages', () {
    useLanguageForSession('en');
    final WallThickness en = wallThickness(
      tMm: 200,
      clearStoreyHeightMm: 2800,
      effectiveHeightMm: 3000,
      lengthMm: 4000,
      seismic: true,
    );
    expect(en.note, contains('280'));

    useLanguageForSession('ar');
    final WallThickness ar = wallThickness(
      tMm: 200,
      clearStoreyHeightMm: 2800,
      effectiveHeightMm: 3000,
      lengthMm: 4000,
      seismic: true,
    );
    expect(ar.note, contains('٢٨٠'));
  });
}
