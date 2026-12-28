// The cover tables, asked as questions, and the reference they came from.
//
// Two things are held here: the rows in `cover_table_data.dart` are the rows in
// the two TSVs (so a transcription slip is a failing test, not a wrong cover),
// and the answers refuse by name instead of defaulting.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/covers/cover_table_data.dart';
import 'package:astruct/engine/input/covers/cover_tables.dart';

List<List<String>> _tsv(String path) {
  final List<String> lines = File(path)
      .readAsLinesSync()
      .where((String l) => l.trim().isNotEmpty && !l.startsWith('#'))
      .toList();
  return lines.map((String l) => l.split('\t')).toList();

  test('a simply supported 250 beam at four hours is 60 mm, from (2-26)', () {
    final CoverFromTable a =
        beamFireCover(hours: 4, widthMm: 250, continuous: false);
    expect(a.mm, 60);
    expect(a.table, '2-26');
    expect(a.printedPage, '2-39');
  });

  test('a continuous 120 beam at two hours is a refusal, not a number', () {
    final CoverFromTable a =
        beamFireCover(hours: 2, widthMm: 120, continuous: true);
    expect(a.mm, isNull);
    expect(a.refusal, contains('does not reach 2'));
    expect(a.refusal, contains('widened'));
  });

  test('a beam whose end case is not entered is refused by name, not assumed', () {
    final CoverFromTable a =
        beamFireCover(hours: 2, widthMm: 300, continuous: null);
    expect(a.mm, isNull);
    expect(a.refusal, contains('end case is not entered'));
  });

  test('the prestressed rows are kept, named (2-27), and not read as (2-26)', () {
    final List<FireCell> prestressed =
        kFireCells.where((FireCell c) => c.table == '2-27').toList();
    expect(prestressed, isNotEmpty,
        reason: 'the transcription of (2-27) is kept, not deleted');
    expect(prestressed.every((FireCell c) => c.memberCase.isEmpty), isTrue,
        reason: 'they are not beam end-case rows and are not read as such');
    // And no (2-26) row carries the prestressed grid's numbers at four hours.
    final List<double?> four =
        kFireCells.where((FireCell c) => c.table == '2-26' && c.hours == 4).map((FireCell c) => c.mm).toList();
    expect(four, contains(50));
  });
}

void main() {
  test('every durability row in the reference is in the table, and no more', () {
    final List<List<String>> rows = _tsv('docs/references/durability-cover.tsv');
    final List<String> header = rows.first;
    int col(String name) => header.indexOf(name);
    final List<List<String>> body = rows.skip(1).toList();
    expect(kDurabilityCells.length, body.length);
    for (final List<String> r in body) {
      final DurabilityCell? cell = kDurabilityCells.cast<DurabilityCell?>().firstWhere(
            (DurabilityCell? c) =>
                c!.exposure == r[col('exposure_class')] &&
                c.conditionId == r[col('condition_id')],
            orElse: () => null,
          );
      expect(cell, isNotNull, reason: 'missing ${r[col('condition_id')]}');
      expect(cell!.reinforcedMm, double.parse(r[col('cover_reinforced_mm')]));
      expect(cell.prestressedMm, double.parse(r[col('cover_prestressed_mm')]));
      expect(cell.table, r[col('table')]);
      expect(cell.printedPage, r[col('printed_page')]);
      // The governing clause and its page, when the reference carries them.
      // Read by column name: the file gained these two after the first
      // transcription, and a positional reader would have shifted every
      // citation beside them.
      if (header.contains('clause_governing')) {
        expect(cell.clauseGoverning, r[col('clause_governing')]);
      }
      if (header.contains('governing_page')) {
        expect(cell.governingPage, r[col('governing_page')]);
      }
      expect(cell.clause, r[col('clause_printed')],
          reason: 'the printed clause stays as printed, ? and all');
    }
  });

  test('the citation uses the governing clause when there is one', () {
    const CoverFromTable withGoverning = CoverFromTable(
      mm: 40,
      table: '2-21',
      clause: '؟',
      printedPage: '2-32',
      clauseGoverning: '2-4-4-3-2-10',
      governingPage: '2-31',
    );
    expect(withGoverning.source, contains('2-4-4-3-2-10'));
    expect(withGoverning.source, contains('2-31'));
    expect(withGoverning.source, isNot(contains('2-32')),
        reason: 'the table page is not the page the requirement is stated on');

    // And the fallback when the reference carries no governing clause yet.
    const CoverFromTable without = CoverFromTable(
      mm: 40,
      table: '2-21',
      clause: '2-4-4-3-2-10',
      printedPage: '2-32',
    );
    expect(without.source, contains('2-4-4-3-2-10'));
    expect(without.source, contains('2-32'));
  });

  test('every fire row in the reference is in the table', () {
    final List<List<String>> rows = _tsv('docs/references/cover-tables.tsv');
    final List<String> header = rows.first;
    int col(String name) => header.indexOf(name);
    final List<List<String>> body = rows
        .skip(1)
        .where((List<String> r) =>
            <String>['slab', 'beam', 'column'].contains(r[col('member')]) &&
            r[col('category')].contains('الغطاء الخرساني'))
        .toList();
    expect(kFireCells.length, body.length);
    for (final List<String> r in body) {
      final String v = r[col('value')].trim();
      final double? mm = <String>['—', '–', '-', ''].contains(v) ? null : double.parse(v);
      final FireCell? cell = kFireCells.cast<FireCell?>().firstWhere(
            (FireCell? c) =>
                c!.member == r[col('member')] &&
                c.condition == r[col('condition')] &&
                (c.hours - double.parse(r[col('fire_hours')])).abs() < 1e-9,
            orElse: () => null,
          );
      expect(cell, isNotNull,
          reason: 'missing ${r[col('member')]} ${r[col('condition')]} @ ${r[col('fire_hours')]}');
      expect(cell!.mm, mm, reason: '${r[col('member')]} at ${r[col('fire_hours')]} h');
      expect(cell.table, r[col('table')]);
    }
  });

  test('a class that is not entered is refused by name, not defaulted', () {
    final CoverFromTable a = durabilityCoverFor(exposure: '', conditionId: 'carbonation_severe_dry');
    expect(a.answered, isFalse);
    expect(a.mm, isNull);
    expect(a.refusal, contains('exposure class is not entered'));
  });

  test('a class that is in the tables answers with the number and its source', () {
    final CoverFromTable a = durabilityCoverFor(
      exposure: 'carbonation',
      conditionId: 'carbonation_wet_dry_cycles',
    );
    expect(a.mm, 40, reason: 'reinforced, wet and dry cycles');
    expect(a.table, '2-21');
    expect(a.printedPage, '2-32');
    expect(a.source, contains('2-21'));
    final CoverFromTable pre = durabilityCoverFor(
      exposure: 'carbonation',
      conditionId: 'carbonation_wet_dry_cycles',
      prestressed: true,
    );
    expect(pre.mm, 50, reason: 'the bracketed value is the prestressed one');
  });

  test('a condition that is not in the class is refused, and the rows are named', () {
    final CoverFromTable a =
        durabilityCoverFor(exposure: 'chlorides', conditionId: 'carbonation_severe_dry');
    expect(a.answered, isFalse);
    expect(a.refusal, contains('not a row of the chlorides table'));
    expect(durabilityConditionsFor('chlorides').length, greaterThan(0));
  });

  test('a fire period that is not entered is refused by name', () {
    final CoverFromTable a = fireCoverFor(member: 'slab', hours: 0);
    expect(a.answered, isFalse);
    expect(a.refusal, contains('fire period is not entered'));
  });

  test('the fire table answers for a slab at two hours', () {
    final CoverFromTable a = fireCoverFor(
      member: 'slab',
      hours: 2,
      condition: 'ركام كربوناتي أو متوسط الوزن - خرسانة مسلحة',
    );
    expect(a.mm, 25);
    expect(a.table, '2-25');
    expect(a.printedPage, '2-39');
  });

  test('a dash is a refusal, not a number and not a missing value', () {
    final CoverFromTable a = fireCoverFor(
      member: 'beam',
      hours: 3,
      condition: 'كمرات بسيطة الارتكاز - كربوناتي أو سيليسي - ٢٠×س≤١,٠',
    );
    expect(a.mm, isNull);
    expect(a.refusal, contains('not permitted at 3'));
  });

  test('a beam row is not chosen for the caller when the table prints several', () {
    final CoverFromTable a = fireCoverFor(member: 'beam', hours: 2);
    expect(a.answered, isFalse);
    expect(a.refusal, contains('the condition is not chosen'));
  });

  test('a simply supported 250 beam at four hours is 60 mm, from (2-26)', () {
    final CoverFromTable a =
        beamFireCover(hours: 4, widthMm: 250, continuous: false);
    expect(a.mm, 60);
    expect(a.table, '2-26');
    expect(a.printedPage, '2-39');
  });

  test('a continuous 120 beam at two hours is a refusal, not a number', () {
    final CoverFromTable a =
        beamFireCover(hours: 2, widthMm: 120, continuous: true);
    expect(a.mm, isNull);
    expect(a.refusal, contains('does not reach 2'));
    expect(a.refusal, contains('widened'));
  });

  test('a beam whose end case is not entered is refused by name, not assumed', () {
    final CoverFromTable a =
        beamFireCover(hours: 2, widthMm: 300, continuous: null);
    expect(a.mm, isNull);
    expect(a.refusal, contains('end case is not entered'));
  });

  test('the prestressed rows are kept, named (2-27), and not read as (2-26)', () {
    final List<FireCell> prestressed =
        kFireCells.where((FireCell c) => c.table == '2-27').toList();
    expect(prestressed, isNotEmpty,
        reason: 'the transcription of (2-27) is kept, not deleted');
    expect(prestressed.every((FireCell c) => c.memberCase.isEmpty), isTrue,
        reason: 'they are not beam end-case rows and are not read as such');
    // And no (2-26) row carries the prestressed grid's numbers at four hours.
    final List<double?> four =
        kFireCells.where((FireCell c) => c.table == '2-26' && c.hours == 4).map((FireCell c) => c.mm).toList();
    expect(four, contains(50));
  });
}
