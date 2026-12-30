// The six column rows, against the spec and against the engine running.
//
// Two things this holds that a screenshot cannot: that the row's clause is the
// one printed on the page, and that a row which is not computed says so instead
// of printing a number.
//
// The clause is 6-4-7-أ, and this test asserted 7-4-6-أ until 2026-12-28. The
// page (ص.٦-٥٥, PDF ٢٤٦, footer «صفحة رقم ٥٥-٦») prints the section number
// «٧-٤-٦»: the scan reverses the groups, deepest first, chapter last, so the
// printed form un-reverses to 6-4-7. The «أ.» the page sets belongs to the item
// under it, and the code writes address and item as the pair 6-4-7-أ. The old
// assertion kept the printed order as the address, which is the rule backwards;
// a test that asserts an address nobody can read gets "fixed" by reverting the
// code, so the address here is the one the page was read for.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_checks.dart';
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/engine/results/check_text.dart';
import '../fixtures/cover_fixture.dart';

List<Map<String, dynamic>> _spec() =>
    (jsonDecode(File('specs/verification-rows.json').readAsStringSync())
            as List<dynamic>)
        .cast<Map<String, dynamic>>();

void main() {
  tearDown(clearLanguageOverride);

  // A column has no design until its ends are stated: cl 1-5-4-6 gives H0 from
  // table 6-1 or 6-2 by the end case at each end, and the engine refuses a
  // column whose ends nobody named rather than assume a ratio.
  final ColumnsDesign design = workbookReferenceDesign(
    const ColumnsConfig(
    brace: BraceState.unbraced,coverMm: testCoverMm, 
      fcu: 30,
      fy: 420,
      topEndCase: ColumnEndCase.one,
      bottomEndCase: ColumnEndCase.one,
    ),
  );
  // The three the old tab showed: its sheet took the first three active
  // groups, and the spec's eighteen rows are those three.
  final List<ColumnGroupResult> groups = design.groups
      .where((ColumnGroupResult g) => g.active)
      .take(3)
      .toList();

  test('a group carries the six rows the old tab carried, in its order', () {
    expect(groups, isNotEmpty);
    final List<ColumnCheck> rows = columnChecks(
      groups.first,
      lambdaLimit: design.config.lambdaLimit!,
    );
    expect(
      rows.map((ColumnCheck r) => r.id),
      <String>[
        'axial',
        'bending_x',
        'bending_y',
        'steel_min',
        // The clear spacing between the bars: the row the column's own picture
        // draws, between the minimum steel and the ratio. It reached the engine
        // and no spec, so this file and the two beside it reported it missing.
        'bar_spacing',
        'steel_pct',
        'slenderness',
      ],
    );
  });

  test('every row cites the clause and the page the print gives it', () {
    final List<String> bad = <String>[];
    for (final ColumnGroupResult g in groups) {
      for (final ColumnCheck row in columnChecks(
        g,
        lambdaLimit: design.config.lambdaLimit!,
      )) {
        final Map<String, dynamic> spec = _spec().firstWhere(
          (Map<String, dynamic> r) =>
              r['element'] == 'columns' &&
              r['id'] == row.id &&
              r['group'] == g.code,
        );
        final String clause = spec['clause'] as String;
        if (!row.source.reference.contains(clause.split(' on ').first)) {
          bad.add('${g.code}/${row.id}: row says ${row.source.reference}, '
              'the spec says $clause');
        }
        final String page = spec['page'] as String;
        if (page.isNotEmpty && row.source.page != page) {
          bad.add('${g.code}/${row.id}: page ${row.source.page} against $page');
        }
      }
    }
    expect(bad, isEmpty, reason: bad.join('\n'));
  });

  test('the minimum steel is cl 6-4-7-أ on p.6-55, printed «٧-٤-٦»', () {
    final ColumnCheck row = columnChecks(
      groups.first,
      lambdaLimit: design.config.lambdaLimit!,
    ).firstWhere((ColumnCheck r) => r.id == 'steel_min');
    expect(row.source.reference, contains('6-4-7'));
    expect(row.source.reference, contains('أ'));
    expect(row.source.page, '6-55');
    expect(row.source.reference, isNot(contains('7-4-6')));
  });

  test('the row says which of the two limbs governs, and both are on it', () {
    final ColumnGroupResult g = groups.first;
    final ColumnCheck row = columnChecks(
      g,
      lambdaLimit: design.config.lambdaLimit!,
    ).firstWhere((ColumnCheck r) => r.id == 'steel_min');
    expect(row.value, g.asProvidedMm2);
    expect(row.limit, g.asMinMm2);
    expect(g.asMinMm2, greaterThanOrEqualTo(g.asMinFloorMm2 - 1e-9));
    expect(g.asMinMm2, greaterThanOrEqualTo(g.asMinStrengthMm2 - 1e-9));
    final String note = row.note();
    expect(note, contains(g.asMinFloorMm2.toStringAsFixed(0)));
    expect(note, contains(g.asMinStrengthMm2.toStringAsFixed(0)));
    expect(note, anyOf(contains('0.60 % floor'), contains('strength limb')));
    // Each limb is a percentage of a different section, so the row prints each
    // percentage beside the area it is taken on. The pair read the other way -
    // 0.79 % of the section built against a "minimum 0.80 %" of the section the
    // load requires - reads as a violation on a row that passed, and sent a
    // reader looking for a bar that was not missing.
    final double builtMm2 = g.bMm * g.hMm;
    if (builtMm2 > 0) {
      expect(
        note,
        contains((g.asMinFloorMm2 / builtMm2 * 100).toStringAsFixed(2)),
        reason: 'the floor limb prints its percentage of the built section',
      );
      expect(note, contains(builtMm2.toStringAsFixed(0)));
    }
    if (g.requiredAreaMm2 > 0) {
      expect(
        note,
        contains(
          (g.asMinStrengthMm2 / g.requiredAreaMm2 * 100).toStringAsFixed(2),
        ),
        reason: 'the strength limb prints its percentage of the required area',
      );
      expect(note, contains(g.requiredAreaMm2.toStringAsFixed(0)));
    }
  });

  test('the short-column limit is Table 6-7 on p.6-43, not a bare number', () {
    // The two limits that decide every column's slenderness are constants, and
    // a constant with no page is a number nobody can check. Table 6-7 on
    // printed p.6-43 gives 15 braced and 10 unbraced on lambda_t, and the row
    // that applies them cites the same table and page.
    expect(design.config.lambdaBraced, 15);
    expect(design.config.lambdaUnbraced, 10);
    expect(design.config.lambdaLimit, 10);
    final ColumnCheck row = columnChecks(
      groups.first,
      lambdaLimit: design.config.lambdaLimit!,
    ).firstWhere((ColumnCheck r) => r.id == 'slenderness');
    expect(row.source.reference, contains('Table 6-7'));
    expect(row.source.reference, contains('6-43'));
  });

  test('the rows print as Checks with their Arabic names and their state', () {
    final ColumnGroupResult g = groups.first;
    for (final ColumnCheck row in columnChecks(
      g,
      lambdaLimit: design.config.lambdaLimit!,
    )) {
      final Map<String, dynamic> spec = _spec().firstWhere(
        (Map<String, dynamic> r) =>
            r['element'] == 'columns' &&
            r['id'] == row.id &&
            r['group'] == g.code,
      );
      final Check check = checkOfColumnRow(row, elementId: 'columns');
      expect(check.name(), spec['nameEn'], reason: row.id);
      expect(check.id, row.id);
      final CheckText printed = CheckText.of(check);
      expect(printed.value, isNotEmpty, reason: row.id);
      expect(printed.limit, isNotEmpty, reason: row.id);
      // The book and its edition, with the edition isolated as one run so an
      // Arabic row cannot turn `203-2025` around. The marks are not content:
      // the source is compared without them, and the isolation is asserted on
      // its own below.
      expect(_bare(printed.source), contains('ECP 203-2025'), reason: row.id);
      // The edition is isolated where it is PRINTED, not in the citation.
      // `SourceRef.label` is data - a register lookup or an export compares it
      // and must not have to know about invisible marks - and the marks are
      // added by the render. So the assertion is on the rendered line, in
      // Arabic, which is the page where the turning can happen.
      expect(printed.source, isNot(contains('\u2066')),
          reason: '${row.id}: the citation itself carries no invisible marks');
      useLanguageForSession('ar');
      // One isolate round the whole reference, not one per token: the edition
      // and the clause are one run, and a page that isolated each number
      // separately broke the citation into pieces the paragraph could still
      // reorder between.
      // A citation that carries a lettered clause (`6-4-7-أ`) is split at the
      // letter - the Arabic letter is read as Arabic, and the Latin runs either
      // side of it are isolated on their own - so the assertion is that the
      // render isolates the Latin it prints, not that it is one single run.
      final String rendered = ltrRefs(printed.source);
      expect(rendered, contains('\u2066'),
          reason: '${row.id}: the page opens an isolate on the citation');
      expect(rendered, contains('\u2069'),
          reason: '${row.id}: and closes it');
      clearLanguageOverride();
      useLanguageForSession('ar');
      expect(check.name(), spec['nameAr'], reason: '${row.id} in Arabic');
      clearLanguageOverride();
    }
  });

  test('a row that cannot judge says so, and a slender column is a review', () {
    final ColumnGroupResult g = groups.first;
    // A slenderness limit of zero is the engine not having said which bracing
    // state the building is in, and then the row cannot judge it.
    final ColumnCheck unknown = columnChecks(g, lambdaLimit: 0)
        .firstWhere((ColumnCheck r) => r.id == 'slenderness');
    expect(unknown.verdict, CheckVerdict.notComputed);

    // Past the table the state is a review, never a pass: the clause then
    // raises the minimum steel and adds a moment the row cannot see.
    final ColumnCheck slender =
        columnChecks(g, lambdaLimit: 1).firstWhere(
      (ColumnCheck r) => r.id == 'slenderness',
    );
    expect(slender.verdict, CheckVerdict.review);
    expect(slender.atMost, isTrue, reason: 'a limit is a ceiling here');
  });
}

/// The text without the bidi isolation marks, for comparisons about content.
String _bare(String s) => s.replaceAll('\u2066', '').replaceAll('\u2069', '');
