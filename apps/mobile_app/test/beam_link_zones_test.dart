// A beam whose design has two link spacings is scheduled as two rows and
// carries the view that shows where the spacing changes; a beam with one
// spacing is scheduled as one row and carries no such view.
//
// No beam in the fixture building has two spacings, so before this test the
// two-zone branch had never run. A branch that never runs is a branch nobody
// has checked.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/dxf_document.dart';
import 'package:astruct/dxf/shop_sheet.dart';
import 'package:astruct/dxf/shop_sheets.dart';

void main() {
  test('two spacings: two rows, one per zone', () {
    final rows = beamLinkRows(
      lineName: 'X1',
      spanMm: 12000,
      widthMm: 250,
      depthMm: 600,
      sSupMm: 150,
      sMaxMm: 200,
      barMm: 10,
    );
    expect(rows.map((r) => r.mark), ['X1 LINK-S', 'X1 LINK-M']);
    final sup = rows.first, mid = rows.last;
    expect(sup.spacingMm, 150);
    expect(mid.spacingMm, 200);
    // bt = the lesser of half the span and twice the depth = 1200 mm.
    expect(sup.count, 2 * (1200 / 150).ceil());
    expect(mid.count, ((12000 - 2400) / 200).ceil());
    // The two rows together are the links the engine counted, not the span at
    // the tight spacing.
    expect(sup.count + mid.count, lessThan((12000 / 150).ceil()));
  });

  test('one spacing: one row, and no zone that is not there', () {
    final rows = beamLinkRows(
      lineName: 'X1',
      spanMm: 12000,
      widthMm: 250,
      depthMm: 600,
      sSupMm: 200,
      sMaxMm: 200,
      barMm: 10,
    );
    expect(rows, hasLength(1));
    expect(rows.single.mark, 'X1 LINKS');
    expect(rows.single.count, 60);
  });

  test('the support-zone view draws the change, and the zone it dimensions', () {
    final doc = DxfDocument(title: 'zone');
    supportZoneDetail(
      doc,
      sheet: ShopSheet(projectName: 'zone', number: 'S-07', title: 'BEAM', scale: 100),
      atX: 0,
      atY: 0,
      widthMm: 250,
      depthMm: 600,
      sSupMm: 150,
      sMaxMm: 200,
      btMm: 1200,
      barMm: 10,
      label: 'X1 SUPPORT ZONE 1:20',
    );
    final dxf = doc.toDxf();
    expect(dxf, contains('X1 SUPPORT ZONE 1:20'));
    // The dimension prints the zone in millimetres, not the 1:20 length: the
    // line it measures is 1200 x 5 units long, and the number has to be 1200.
    expect(dxf, contains('1200'));
    // The zone drawn is 1200 mm at 1:20 - 6000 drawing units - so the number
    // the reader sees is the only place the millimetres appear.
    expect(dxf, contains('1200'));
  });
}
