// The bracing the project never answered, in three states.
//
// `isBraced` used to answer `unknown` with the config's `braced` flag, so a
// building nobody had answered was limited as unbraced and every row read that
// as a fact. It returns null now, the cap returns null with it, and a location
// whose cap cannot be read is not designed: the section, the steel and the
// slenderness all hang off that number.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import '../fixtures/cover_fixture.dart';

ColumnsDesign _design({
  required BraceState brace,
  double? keManual,
  bool allConfirmed = false,
}) =>
    ColumnsDesign(
      ColumnsConfig(
        brace: brace,
        keManual: keManual,
        // A braced building is only braced when the five conditions are
        // confirmed; without them the state is unknown, which is the point of
        // the first test.
        braceWallsConcrete: allConfirmed,
        braceSymmetric: allConfirmed,
        braceNoLargeOpenings: allConfirmed,
        braceNoSuddenStiffness: allConfirmed,
        braceUniformLoads: allConfirmed,
        coverMm: testCoverMm,
        fcu: 30,
        fy: 420,
        nFloors: 5,
        topEndCase: ColumnEndCase.one,
        bottomEndCase: ColumnEndCase.one,
      ),
      <ColumnLocation>[
        ColumnLocation(
          id: 1,
          xIndex: 0,
          yIndex: 0,
          type: ColumnType.interior,
          reactionKN: 2000,
          deadKN: null,
          baseDeadKN: null,
          mxKNm: 300,
          myKNm: 150,
        ),
      ],
    );

void main() {
  test('the three states of the bracing, and the cap that goes with them', () {
    final ColumnsConfig braced =
        _design(brace: BraceState.braced, allConfirmed: true).config;
    // Braced declared, the five conditions not confirmed: still unknown.
    expect(_design(brace: BraceState.braced).config.isBraced, isNull);
    final ColumnsConfig unbraced =
        _design(brace: BraceState.unbraced).config;
    final ColumnsConfig unknown = _design(brace: BraceState.unknown).config;

    expect(braced.isBraced, isTrue);
    expect(unbraced.isBraced, isFalse);
    expect(unknown.isBraced, isNull);

    expect(braced.lambdaLimit, isNotNull);
    expect(unbraced.lambdaLimit, isNotNull);
    // Not 10, not 23, not a number the project never gave.
    expect(unknown.lambdaLimit, isNull);
    expect(braced.lambdaLimit, isNot(unbraced.lambdaLimit));
  });

  test('a hand-stated factor does not answer which table the column is slender '
      'against, so the location gets no design', () {
    final ColumnsDesign design =
        _design(brace: BraceState.unknown, keManual: 1.0);
    expect(design.config.effectiveLength.ok, isTrue,
        reason: 'his factor answers H0/H');
    expect(design.slendernessCapUnstated, isTrue);
    expect(design.groups, isEmpty);
    // The refusal is the key; the unanswered direction is an argument.
    expect(design.slendernessCapRefusal, contains('{0}'));
    expect(design.slendernessCapArgs.join(' '), contains('X'));
  });

  test('an answered bracing designs, so the refusal is the missing answer and '
      'not the design', () {
    final ColumnsDesign design = _design(brace: BraceState.unbraced);
    expect(design.slendernessCapUnstated, isFalse);
    expect(design.groups, isNotEmpty);
    expect(design.groups.first.sizeSettled, isTrue);
  });

  test('the mark refuses to name a table when the bracing is not stated', () {
    // ke 0.5 is below the lowest cell of either table, so the mark fires - and
    // it must not say which table, because the answer is not there.
    final ColumnsDesign design =
        _design(brace: BraceState.unknown, keManual: 0.5);
    expect(design.config.keMarkTemplate, isNotNull);
    expect(design.config.keMarkTemplate, contains('not stated'));
    expect(design.config.keMarkArgs, isNotNull,
        reason: 'the unanswered directions are the key\'s argument');
  });
}
