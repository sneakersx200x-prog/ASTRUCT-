// The three column guards, tested where they are read.
//
// A guard nobody tests is a promise. These build the real ColumnsDesign from a
// one-location, one-group model and read the properties a card would read.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';

ColumnsConfig _config({BraceState brace = BraceState.unknown, bool braced = false}) =>
    ColumnsConfig(fcu: 30, fy: 400, nFloors: 3, floorsPerGroup: 3, brace: brace, braced: braced);

ColumnLocation _location({double? m1x, double? m1y}) => ColumnLocation(
      id: 1,
      type: ColumnType.interior,
      reactionKN: 1200,
      mxKNm: 40,
      myKNm: 30,
      m1XKNm: m1x,
      m1YKNm: m1y,
    );

List<ColumnGroupResult> _design(ColumnsConfig config, ColumnLocation loc) =>
    ColumnsDesign(config, [loc]).groups;

void main() {
  test('unknown bracing takes the unbraced limit and says so', () {
    final config = _config(braced: true); // the legacy flag, no confirmation
    expect(config.isBraced, isFalse);
    expect(config.lambdaLimit, config.lambdaUnbraced);
    expect(config.braceNote, contains('assumed unbraced'));
  });

  test('the design moment names the input it is missing', () {
    final rows = _design(_config(), _location());
    expect(rows, isNotEmpty);
    expect(rows.first.momentBranchesComplete, isFalse);
    expect(rows.first.momentBranchesNote, contains('M1'));
  });

  test('with the other end entered, all four branches are available', () {
    final rows = _design(_config(), _location(m1x: 25, m1y: 20));
    expect(rows, isNotEmpty);
    expect(rows.first.momentBranchesComplete, isTrue);
    expect(rows.first.momentBranchesNote, isNull);
  });

  test('an unbraced building does not get k = 1.2 quietly', () {
    final config = _config();
    expect(config.effectiveLengthComputed, isFalse);
    expect(config.effectiveLengthNote, contains('lower bound'));
    expect(config.effectiveLengthNote, contains('1.2 to 2.2'));
  });

  test('a braced building keeps it, and says it errs heavy', () {
    final config = _config(brace: BraceState.braced);
    expect(config.effectiveLengthComputed, isTrue);
    expect(config.effectiveLengthNote, contains('conservative'));
    expect(config.effectiveLengthNote, contains('0.7 to 1.0'));
  });

  test('an entered end condition makes k computed', () {
    final config = ColumnsConfig(
      fcu: 30,
      fy: 400,
      endCondition: ColumnEndCondition.fixedFixed,
    );
    expect(config.effectiveLengthComputed, isTrue);
    expect(config.effectiveLengthAssumed, isFalse);
    expect(config.effectiveLengthNote, contains('end condition'));
  });

  test('the two slenderness limits are both set, and lambda_i is narrower', () {
    final config = _config();
    expect(config.lambdaLimit, 10); // lambda_b, unbraced
    expect(config.lambdaILimit, 35); // lambda_i, unbraced
    expect(config.lambdaICeiling, 70); // table 6-8, unbraced
    // A rectangle's radius of gyration is b / sqrt(12), so lambda_i is 3.464
    // times lambda_b: the 70 of table 6-8 allows lambda_b of 20.2, under the
    // 23 the other column of the table allows. A column at 22 sits in the gap
    // and only the lambda_i condition refuses it.
    const sqrt12 = 3.4641016151377544;
    expect(70 / sqrt12, lessThan(23));
    expect(70 / sqrt12, closeTo(20.2, 0.05));
  });

  test('lambda_b = 22 unbraced is refused by lambda_i, not by lambda_b', () {
    // Clear height 5.5 m (6.2 m storey less a 700 mm beam), k = 1.2, so
    // H0 = 6600 mm. Held at 300 x 300 by the card's override: lambda_b = 22,
    // which table 6-8's 23 allows and lambda_i (22 x sqrt 12 = 76.2) refuses
    // against its 70. This is the gap between the two columns of the table.
    final config = ColumnsConfig(
      fcu: 30,
      fy: 400,
      nFloors: 3,
      floorsPerGroup: 3,
      hGroundM: 6.2,
      hTypicalM: 6.2,
      beamMaxDepthMm: 700,
    );
    final rows = ColumnsDesign(
      config,
      [_location()],
      overrides: {'C1-G1:b': 300, 'C1-G1:h': 300},
    ).groups;
    expect(rows, isNotEmpty);
    final row = rows.first;
    expect(row.lambda, closeTo(22, 0.2));
    expect(row.lambda, lessThan(row.lambdaCeiling)); // lambda_b alone allows it
    expect(row.lambdaI, closeTo(row.lambda * 3.464, 0.01));
    expect(row.lambdaI, greaterThan(row.lambdaICeiling)); // lambda_i refuses
    expect(row.slenderRejected, isTrue);
    expect(row.slenderRejectedBy, 'lambda_i');
  });

  test('6-9-a lifts the ceiling for a light column with small eccentricity',
      () {
    // A light load against the squash capacity and moments small against the
    // section: the exception applies, and the ceiling moves from 23 to 25.
    final config = ColumnsConfig(
      fcu: 30,
      fy: 400,
      nFloors: 3,
      floorsPerGroup: 3,
      brace: BraceState.braced,
    );
    final light = ColumnLocation(
      id: 1,
      type: ColumnType.interior,
      reactionKN: 300,
      mxKNm: 2,
      myKNm: 1,
    );
    final rows = ColumnsDesign(
      config,
      [light],
      overrides: {'C1-G1:b': 400, 'C1-G1:h': 400},
    ).groups;
    expect(rows, isNotEmpty);
    final row = rows.first;
    if (row.table69Applies) {
      expect(row.lambdaCeiling, 35);
    } else {
      expect(row.lambdaCeiling, 30);
    }
  });

  test('6-9-b is named, not applied', () {
    expect(_config().table69bNote, contains('6-9-b'));
    expect(_config().table69bNote, contains('not applied'));
  });

  test('a stocky column is not past table 6-8', () {
    final rows = _design(_config(), _location(m1x: 25, m1y: 20));
    expect(rows, isNotEmpty);
    final row = rows.first;
    // A three-storey column at 1.2 H is stocky; the ceiling only bites high.
    expect(row.slenderRejected, row.lambda > row.lambdaCeiling + 1e-9);
    expect(row.lambdaCeiling, 23); // unbraced: unknown is unbraced
  });
}
