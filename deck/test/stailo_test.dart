// What Stailo must be able to prove: the sheet carries the row's own clause,
// its page, and the number the verdict was computed from - and a missing field
// is named with where it lives, never as "not computed" alone.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/assistant/stailo.dart';
import 'package:astruct/assistant/stailo_router.dart';
import 'package:astruct/assistant/stailo_strings.dart';
import 'package:astruct/engine/design/shrinkage/shrinkage_steel.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/checks_for_model.dart';
import 'package:astruct/engine/results/source_ref.dart';

void main() {
  // A row the engine itself made, not one written here: the shrinkage clause
  // is computed from four numbers and carries its own SourceRef.
  ElementCheck realRow() => ElementCheck(
        elementId: 'S1',
        elementName: 'Slab S1',
        elementKey: 'Slab {0}',
        elementCode: 'S1',
        check: slabShrinkageCheck(
          elementId: 'S1',
          which: SlabShrinkage.suspended,
          fcu: 30,
          fy: 420,
          thicknessMm: 140,
          providedMm2PerMetre: null,
        ),
      );

  test('a real check row: the sheet carries its clause, its page and its number',
      () {
    final ElementCheck row = realRow();
    final WhyNumberSheet sheet = WhyNumberSheet.of(row);
    final String all = sheet.lines
        .map((WhyLine l) => '${l.label}: ${l.value}')
        .join('\n');

    // The clause, as the engine's own SourceRef prints it.
    expect(row.check.source.reference, isNotEmpty);
    expect(all, contains(row.check.source.reference));
    // The page, when the source has one.
    if (row.check.source.page.isNotEmpty) {
      expect(all, contains(row.check.source.page));
    }
    // The number the verdict was computed from, and the ratio it made.
    if (row.check.value != null) {
      expect(sheet.substitution, contains(sheet.valueCell));
      expect(sheet.ratioCell, isNotEmpty);
    }
  });

  // The rule the first CI run broke: a row that computed nothing must never be
  // a dead end. The sheet says what it waits for, from the engine's own words,
  // and the app's own sentence only when the engine named nothing at all.
  test('a row that computed nothing always says what it waits for', () {
    final ElementCheck row = realRow();
    final WhyNumberSheet sheet = WhyNumberSheet.of(row);
    final List<WhyLine> waits =
        sheet.lines.where((WhyLine l) => l.label == sTr('what it waits on')).toList();
    if (row.check.verdict == CheckVerdict.notComputed) {
      expect(waits, hasLength(1));
      expect(waits.first.value, isNotEmpty);
      // The verdict's own word is not an explanation.
      expect(waits.first.value, isNot(row.check.verdict.label()));
      final bool fromEngine = row.check.hasFillIn
          ? waits.first.value == row.check.fillIn()
          : (row.check.note().isNotEmpty
              ? waits.first.value == row.check.note()
              : waits.first.value ==
                  sTr('the engine computed nothing here and named no input'));
      expect(fromEngine, isTrue,
          reason: 'the line has to be the engine\'s own, or the app saying it has none');
    } else {
      expect(waits, isEmpty);
    }
  });

  test('a row the engine named no field for is still listed, and says so', () {
    final ElementCheck unnamed = ElementCheck(
      elementId: 'S1',
      elementName: 'Slab S1',
      check: const Check(
        id: 'shrinkage',
        elementId: 'S1',
        nameKey: 'Shrinkage and temperature steel',
        verdict: CheckVerdict.notComputed,
        source: SourceRef.code('6-2-1-2-6', page: '6-38'),
        noteEn: 'the clause asks for an area and nothing was placed against it',
      ),
    );
    final List<MissingItem> items = missingFrom(
      modelGaps: const <String>[],
      rows: <ElementCheck>[unnamed],
      fieldName: stailoFieldName,
      screenOf: stailoGapScreen,
    );
    // Not dropped: a list that said "nothing is missing" over this row would be
    // the dead end in another shape.
    expect(items, hasLength(1));
    expect(items.first.named, isFalse);
    expect(items.first.opens, 1);
    expect(items.first.name, contains('Shrinkage'));
    expect(items.first.where, 'Slab S1');
  });

  // The router, on the words an engineer writes. No project, no design: this
  // is the table itself, and it is the whole of what routing promises.
  group('routing', () {
    const Map<String, StailoAnswer> cases = <String, StailoAnswer>{
      'ليه الرقم ده؟': StailoAnswer.why,
      'الرقم ده جالي منين': StailoAnswer.why,
      'البند والصفحة ايه': StailoAnswer.why,
      'انت متأكد من الرقم ده؟': StailoAnswer.why,
      'why is this number 0.458': StailoAnswer.why,
      'where did this come from': StailoAnswer.why,
      'إيه الناقص': StailoAnswer.missing,
      'ناقصني إيه': StailoAnswer.missing,
      'مستني إيه عشان يكمل': StailoAnswer.missing,
      'what is missing': StailoAnswer.missing,
      'لو غيرت السمك يعدي؟': StailoAnswer.whatIf,
      'أزود إيه عشان يعدي': StailoAnswer.whatIf,
      'إزاي أخليه يعدي': StailoAnswer.whatIf,
      'what would make it pass': StailoAnswer.whatIf,
      'الكود بيقول إيه في 6-2-1-2-3': StailoAnswer.clarify,
      'تكلفة الحديد كام': StailoAnswer.clarify,
      'صمم لي بلاطة 6x5': StailoAnswer.clarify,
      'عليه حاجة تانية': StailoAnswer.clarify,
    };
    for (final MapEntry<String, StailoAnswer> c in cases.entries) {
      test(c.key, () => expect(stailoRoute(c.key), c.value));
    }
  });

  test('a missing model field is named with its place', () {
    final List<MissingItem> items = missingFrom(
      modelGaps: const <String>['slabThicknessM'],
      rows: const <ElementCheck>[],
      fieldName: stailoFieldName,
      screenOf: stailoGapScreen,
    );
    expect(items, hasLength(1));
    expect(items.first.name, stailoFieldName('slabThicknessM'));
    expect(items.first.where, stailoGapScreen('slabThicknessM'));
    expect(items.first.holdsTheDesign, isTrue);
  });

  test('a missing row input counts the checks it opens', () {
    final ElementCheck waiting = ElementCheck(
      elementId: 'C1',
      elementName: 'Column C1',
      check: Check(
        nameKey: 'slenderness',
        verdict: CheckVerdict.notComputed,
        source: const SourceRef.method('the end condition is not entered'),
        fillInEn: 'the column end condition',
        fillInAr: 'حالة نهاية العمود',
      ),
    );
    final List<MissingItem> items = missingFrom(
      modelGaps: const <String>[],
      rows: <ElementCheck>[waiting, waiting],
      fieldName: stailoFieldName,
      screenOf: stailoGapScreen,
    );
    expect(items, hasLength(1));
    expect(items.first.name, 'the column end condition');
    expect(items.first.where, 'Column C1');
    expect(items.first.opens, 2);
    expect(items.first.holdsTheDesign, isFalse);
  });
}
