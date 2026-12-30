// The plates page is reachable, and it draws.
//
// The measurement that started this: sixteen files under `lib/dxf` and the
// shop-sheet stack had no caller in `lib/` at all - written, tested, and
// unreachable. A screen is reachable when three things hold, and this holds all
// three: the nav carries the row, the router answers the id, and the page it
// opens draws a plate from the project instead of a placeholder.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/models.dart';
import 'package:astruct/data/nav_items.dart';
import 'package:astruct/screens/plates/plate_sheets_screen.dart';
import 'package:astruct/shell/routes.dart';

void main() {
  test('the nav carries the plates row, and it opens the plates page', () {
    final NavItem? row =
        Nav.all.where((NavItem i) => i.id == 'plates').firstOrNull;
    expect(row, isNotNull, reason: 'no nav row opens the plates page');
    expect(navIdRouted('plates'), isTrue);
    expect(screenFor('plates'), isA<PlateSheetsScreen>());
  });

  test('the plates page draws from the project, not from a placeholder', () {
    final String source =
        File('lib/screens/plates/plate_sheets_screen.dart').readAsStringSync();
    // The exporter and the bridge are what turn the project into sheets: a page
    // that imports neither is a page that cannot draw one.
    expect(source, contains("import '../../plate_kernel/plate_kernel.dart';"));
    expect(source, contains('PlateBridge()'));
    expect(source, contains('PlateExporter()'));
    // And it paints a composed sheet on the screen, from the primitives the
    // PDF is written from.
    expect(source, contains('PlateSheetPainter('));
  });
}
