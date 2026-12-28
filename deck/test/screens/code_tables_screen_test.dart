// The code tables page prints the rows the engines hold, with the page each was
// read on - and prints no row the app does not compute with.
//
// The rows are read from the tables themselves, not retyped here: the page's
// first roof row is whatever LiveLoadTable holds first, and its words are the
// table's own.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/loads/live_load_table.dart';
import 'package:astruct/engine/input/materials/material_tables.dart';
import 'package:astruct/screens/tables/code_tables_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/l10n/l10n.dart';

Widget _host(AppState state) => AppScope(
  state: state,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
    home: const Scaffold(body: CodeTablesScreen()),
  ),
);

void main() {
  testWidgets('the live load table is printed with its own rows and source',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 7000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final AppState state = AppState(webFonts: false);
    addTearDown(state.dispose);
    await tester.pumpWidget(_host(state));
    await tester.pump();

    expect(find.text(pickText(LiveLoadTable.sourceAr, LiveLoadTable.sourceEn)), findsOneWidget,
        reason: 'the table does not name the page it was read from');
    expect(find.text(tr('Roofs')), findsOneWidget);
    expect(find.text(pickText(LiveLoadTable.roofs.first.ar, LiveLoadTable.roofs.first.en)), findsOneWidget,
        reason: 'the first roof row of the table is not on the page');
    // A range stays a range: the page does not collapse it into one number.
    final LiveLoadRow ranged =
        LiveLoadTable.all.firstWhere((LiveLoadRow r) => r.kind == LiveLoadKind.range);
    expect(find.text(pickText(ranged.ar, ranged.en)), findsOneWidget);
    expect(
      find.text('${ranged.min?.toStringAsFixed(2)} - ${ranged.max?.toStringAsFixed(2)}'),
      findsWidgets,
      reason: 'the range row is not printed as the table states it',
    );
  });

  testWidgets('the materials tables are printed too', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 7000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final AppState state = AppState(webFonts: false);
    addTearDown(state.dispose);
    await tester.pumpWidget(_host(state));
    await tester.pump();

    expect(find.text(tr('Brick types')), findsOneWidget);
    expect(find.text(tr(BrickType.red25x12x6.label)), findsOneWidget,
        reason: 'the brick table is not on the page');
    expect(find.text(tr('Mortar mixes')), findsOneWidget);
    expect(find.text(tr(MortarMix.oneToThree.label)), findsWidgets);
  });
}
