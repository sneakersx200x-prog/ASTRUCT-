// The optional fields a row can carry, and the proof that each one reaches the
// page rather than only the model.
//
// A field that is stored and never printed is a field nobody can use, so every
// test here reads the printed row, not the field. The two keys are the
// exception and say so: an id on screen would be a slug in the middle of an
// Arabic sentence.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/check_text.dart';
import 'package:astruct/engine/results/site_test.dart';
import 'package:astruct/engine/results/source_ref.dart';

Check _row({
  double? value,
  double? limit,
  String unit = '',
  String valueText = '',
  String limitText = '',
  String id = '',
  String elementId = '',
  String fillInEn = '',
  String fillInAr = '',
  CheckVerdict verdict = CheckVerdict.pass,
}) => Check(
  nameEn: 'Sagging moment capacity at midspan',
  nameAr: 'مقاومة العزم الموجب عند البحر',
  verdict: verdict,
  source: const SourceRef.code('Eq 4-1', page: '4-4'),
  value: value,
  limit: limit,
  unit: unit,
  valueText: valueText,
  limitText: limitText,
  id: id,
  elementId: elementId,
  fillInEn: fillInEn,
  fillInAr: fillInAr,
);

List<Map<String, dynamic>> _spec() =>
    (jsonDecode(File('specs/verification-rows.json').readAsStringSync())
            as List<dynamic>)
        .cast<Map<String, dynamic>>();

void main() {
  tearDown(clearLanguageOverride);

  test('the row the model took before still builds and still prints', () {
    final Check row = _row(value: 250, limit: 250, unit: 'kN/m²');
    expect(row.ratio, 1.0);
    final CheckText printed = CheckText.of(row);
    expect(printed.value, '250 kN/m²');
    expect(printed.limit, '250 kN/m²');
    expect(printed.verdict, 'PASS');
    expect(printed.source, contains('Eq 4-1'));
    expect(printed.source, contains('4-4'));
    expect(printed.fillIn, '');
  });

  test('a value cell that holds words prints the words, and the number stays '
      'on the model for the arithmetic', () {
    final Check row = _row(
      value: 250,
      limit: 250,
      valueText: 'طريقة: الحساب الإنشائي',
    );
    final CheckText printed = CheckText.of(row);
    expect(printed.value, 'طريقة: الحساب الإنشائي');
    expect(printed.cells()[1], 'طريقة: الحساب الإنشائي');
    expect(printed.cells()[1], isNot('250'));
    expect(row.value, 250, reason: 'the cell prints words; the number is not lost');
    expect(row.ratio, 1.0);
  });

  test('a limit the clause states in words prints the words', () {
    final Check row = _row(value: 550, limitText: 'البند 6-7-1');
    final CheckText printed = CheckText.of(row);
    expect(printed.limit, 'البند 6-7-1');
    expect(printed.value, '550');
  });

  test('a limit the clause does not state reads as a dash, never as a zero', () {
    final CheckText printed = CheckText.of(_row(value: 250));
    expect(printed.limit, kNoCell);
    expect(printed.limit, isNot('0'));
  });

  test('a row that was not computed says so in its value cell', () {
    final CheckText printed = CheckText.of(
      _row(verdict: CheckVerdict.notComputed, limit: 250),
    );
    expect(printed.value, 'NOT COMPUTED');
    expect(printed.value, isNot(kNoCell));
    expect(printed.value, isNot('0'));

    useLanguageForSession('ar');
    expect(CheckText.of(_row(verdict: CheckVerdict.notComputed)).value, 'مش محسوب');
  });

  test('the fill-in line prints on the row, in the page language', () {
    final Check row = _row(
      verdict: CheckVerdict.notComputed,
      fillInEn: 'No field: the beam screen holds no support-width field.',
      fillInAr: 'مفيش خانة: شاشة الكمرة مفيهاش خانة عرض الارتكاز.',
    );
    expect(row.hasFillIn, isTrue);
    expect(CheckText.of(row).fillIn, contains('No field'));
    expect(CheckText.of(row).line(), contains('No field'));

    useLanguageForSession('ar');
    expect(CheckText.of(row).fillIn, contains('مفيش خانة'));
    expect(CheckText.of(row).line(), contains('مفيش خانة'));
  });

  test('a row that carries one language still prints its fill-in', () {
    final Check row = _row(
      verdict: CheckVerdict.notComputed,
      fillInEn: 'No field: the support width.',
    );
    useLanguageForSession('ar');
    expect(CheckText.of(row).fillIn, contains('support width'));
  });

  test('a row that waits on nothing prints no fill-in line', () {
    final Check row = _row(value: 250, limit: 250);
    expect(row.hasFillIn, isFalse);
    expect(CheckText.of(row).fillIn, '');
    expect(CheckText.of(row).line(), isNot(contains('· ·')));
  });

  test('the id and the element are keys and never reach a cell', () {
    final Check row = _row(
      value: 250,
      limit: 250,
      id: 'flexure_sagging',
      elementId: 'beams',
    );
    expect(row.id, 'flexure_sagging');
    expect(row.elementId, 'beams');
    for (final String cell in CheckText.of(row).cells()) {
      expect(cell, isNot(contains('flexure_sagging')));
      expect(cell, isNot(contains('beams')));
    }
    expect(CheckText.of(row).line(), isNot(contains('flexure_sagging')));
  });

  test('a real spec row with a fill-in line prints it, with its clause and page', () {
    final Map<String, dynamic> spec =
        _spec().firstWhere((Map<String, dynamic> r) => r['fillInEn'] != null);
    final Check row = Check(
      id: spec['id'] as String,
      elementId: spec['element'] as String,
      nameEn: spec['nameEn'] as String,
      nameAr: spec['nameAr'] as String,
      verdict: CheckVerdict.values.firstWhere(
        (CheckVerdict v) => v.en == spec['verdict'],
      ),
      source: SourceRef.code(
        spec['clause'] as String,
        page: spec['page'] as String,
      ),
      noteEn: spec['noteEn'] as String? ?? '',
      fillInEn: spec['fillInEn'] as String,
    );
    final CheckText printed = CheckText.of(row);
    expect(printed.fillIn, spec['fillInEn']);
    expect(printed.source, contains(spec['clause'] as String));
    expect(printed.source, contains(spec['page'] as String));
    expect(printed.verdict, spec['verdict']);
    expect(printed.value, isNot(''));
  });

  test('a real spec row that does not apply prints the words, not a blank', () {
    final Map<String, dynamic> spec = _spec().firstWhere(
      (Map<String, dynamic> r) => r['verdict'] == 'NOT APPLICABLE',
    );
    final Check row = Check(
      id: spec['id'] as String,
      elementId: spec['element'] as String,
      nameEn: spec['nameEn'] as String,
      nameAr: spec['nameAr'] as String,
      verdict: CheckVerdict.notApplicable,
      source: SourceRef.code(
        spec['clause'] as String,
        page: spec['page'] as String,
      ),
    );
    final CheckText printed = CheckText.of(row);
    expect(printed.value, 'NOT APPLICABLE');
    expect(printed.value, isNot(kNoCell));
    expect(printed.cells().every((String c) => c.isNotEmpty), isTrue);
  });

  group('a site test', () {
    SiteTest siteTest({
      String conditionEn = '',
      String conditionAr = '',
      String frequencyEn = '',
      String frequencyAr = '',
      CheckVerdict verdict = CheckVerdict.notChecked,
    }) => SiteTest(
      id: 'pour_supervision',
      elementId: 'footings',
      nameEn: 'Supervision of the pour',
      nameAr: 'الإشراف على الصب',
      source: const SourceRef.code('8-3-2', page: '8-31'),
      conditionEn: conditionEn,
      conditionAr: conditionAr,
      frequencyEn: frequencyEn,
      frequencyAr: frequencyAr,
      verdict: verdict,
    );

    test('prints its clause, its page, its condition and its state', () {
      final SiteTestText printed = SiteTestText.of(
        siteTest(
          conditionEn: 'Before the pour, with the reinforcement inspected.',
          conditionAr: 'قبل الصب، بعد معاينة حديد التسليح.',
        ),
      );
      expect(printed.source, contains('8-3-2'));
      expect(printed.source, contains('8-31'));
      expect(printed.condition, contains('reinforcement'));
      expect(printed.verdict, 'NOT CHECKED BY THE ENGINE');
      expect(printed.line(), contains('8-31'));
    });

    test('prints its frequency, and a dash where the clause states none', () {
      expect(
        SiteTestText.of(siteTest(frequencyEn: 'Every storey')).frequency,
        'Every storey',
      );
      expect(SiteTestText.of(siteTest()).frequency, kNoCell);
      expect(SiteTestText.of(siteTest()).condition, kNoCell);
    });

    test('prints its condition in the page language', () {
      final SiteTest test = siteTest(
        conditionEn: 'Before the pour.',
        conditionAr: 'قبل الصب.',
      );
      expect(SiteTestText.of(test).condition, 'Before the pour.');
      useLanguageForSession('ar');
      expect(SiteTestText.of(test).condition, 'قبل الصب.');
      expect(SiteTestText.of(test).verdict, 'المحرك مابيفحصه');
    });
  });
}
