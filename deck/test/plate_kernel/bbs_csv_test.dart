import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/plate_kernel/src/bbs/bbs_csv.dart';

// The BBS as CSV: a line per mark, each with its own stock length and its own
// waste, and a total that is the sum of those lines.
void main() {
  test('every mark carries its stock length and its waste', () {
    final csv = bbsCsv(const [
      BbsRow(mark: 'C1-G1-M', diameterMm: 16, shape: 'crank',
          role: 'رئيسي',
          cutMm: 9500, count: 8),
      BbsRow(mark: 'C1-G1-S', diameterMm: 8, shape: 'straight',
          role: 'توزيع',
          cutMm: 1848, count: 64),
    ]);
    final lines = csv.trim().split('\n');
    // ignore: avoid_print
    for (final l in lines) {
      print('CSV $l');
    }
    expect(lines.first.startsWith('MARK,DIAMETER_MM,ROLE,SHAPE,CUT_MM,COUNT,'
        'STOCK_MM,BARS,WASTE_MM,WASTE_PCT'), isTrue);
    expect(lines[1].contains(',رئيسي,crank,'), isTrue,
        reason: 'role and shape are two columns, not one');
    expect(lines[2].contains(',توزيع,straight,'), isTrue);
    expect(lines[1].contains(',12000,'), isTrue,
        reason: '9.50 m comes from 12 m stock');
    expect(lines.last.startsWith('TOTAL'), isTrue);
    // The total is the sum of the marks above it, not a second calculation.
    final markWaste = lines
        .skip(1)
        .take(lines.length - 2)
        .map((l) => double.parse(l.split(',')[8]))
        .fold<double>(0, (a, b) => a + b);
    final total = double.parse(lines.last.split(',')[8]);
    expect(total, closeTo(markWaste, 1e-9));
    // ignore: avoid_print
    print('CSV total waste ${total.toStringAsFixed(0)} mm');
  });

  test('a mark that fits no stock is a line with no stock, not a zero', () {
    final csv = bbsCsv(const [
      BbsRow(mark: 'LONG', diameterMm: 20, shape: 'crank', cutMm: 13000,
          count: 2),
    ]);
    final line = csv.trim().split('\n')[1];
    // ignore: avoid_print
    print('CSV $line');
    expect(line.split(',')[2], 'غير مذكور',
        reason: 'a role nobody said is not an empty cell');
    expect(line.split(',')[6], '', reason: 'no stock length was chosen');
    expect(line.split(',')[7], '');
  });
}
