// Selection behaviour on the columns screen. The section drawing and the
// detail card both read the selected row's own result, so a tap has to move
// them together, and the screen opens on the governing column rather than an
// arbitrary one. The list is its own tab; tapping a row opens the detail.

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:astruct/building_model.dart';
import 'package:astruct/column_engine.dart';
import 'package:astruct/column_screen.dart';
import 'package:astruct/design/sheet_scaffold.dart';
import 'package:astruct/design/slab_drawings.dart';
import 'package:astruct/app_state.dart';
import 'package:astruct/project_store.dart';

import 'schedule_materials_fixture.dart';

/// The group the DETAIL tab says it is showing, read from its section label
/// rather than from the list behind it.
///
/// Scrolled to first: the detail tab is a lazy list, so a section label only
/// exists once the list has built that far. The cl 6-4-2 checklist at the top
/// of the tab pushed "THE DETAIL" past the built window, and reading the labels
/// without scrolling made this test depend on how tall the blocks above it are
/// rather than on what the label says.
Future<String> _detailCode(WidgetTester tester) async {
  await tester.scrollUntilVisible(
    find.text('THE DETAIL'),
    300,
    scrollable: find.byType(Scrollable).first,
  );
  final label = tester
      .widgetList<SectionLabel>(find.byType(SectionLabel))
      .firstWhere((l) => l.text == 'THE DETAIL');
  return label.trailing ?? '';
}

/// The bars the section drawing drew, scrolled to first.
///
/// The detail tab is a lazy list, so the drawing is only built once the list has
/// scrolled to it. Reading it without scrolling made this test depend on how tall
/// the blocks above it are, not on what the drawing says: on a head where nothing
/// about the drawing had changed it failed with "Bad state: No element" from the
/// finder, which reads as a blank screen and was not one. Scrolling first makes
/// the assertion about the drawing's own content, and a drawing that is genuinely
/// absent now fails on the scroll rather than on the finder.
Future<int> _drawnBars(WidgetTester tester) async {
  await tester.scrollUntilVisible(
    find.byType(ColumnSectionDrawing),
    300,
    scrollable: find.byType(Scrollable).first,
  );
  return tester
      .widget<ColumnSectionDrawing>(find.byType(ColumnSectionDrawing))
      .bars;
}

/// The bars the GROUPS row itself prints for `code`, read from the row's own
/// line ("450 × 450   ·   8 bars   ·   0.79 %").
///
/// The drawing is checked against this, not against a design recomputed in the
/// test: the screen shows the settled design - re-solved on the sections the
/// first pass chose - while a design rebuilt from the model is one pass
/// earlier, where C2-G2 carries 6 bars against the 4 the screen prints. Two
/// designs, two numbers, and the picture was being held to the one it was
/// never drawn from.
int _rowBars(WidgetTester tester, String code) {
  final row = find
      .ancestor(of: find.text(code), matching: find.byType(Row))
      .first;
  final line = tester
      .widgetList<Text>(find.descendant(of: row, matching: find.byType(Text)))
      .map((t) => t.data ?? '')
      .firstWhere((d) => d.contains(' bars'));
  return int.parse(RegExp(r'(\d+)\s+bars').firstMatch(line)!.group(1)!);
}

Future<void> _loadManrope() async {
  final file = File('assets/fonts/Manrope.ttf');
  if (!file.existsSync()) return;
  final loader = FontLoader('Manrope');
  loader.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
  await loader.load();
}

void main() {
  setUpAll(_loadManrope);

  // The screen reads its grades from the project. A project with none has no
  // column to draw - that is the refusal working - so a test that wants a
  // governing row gives it the two grades and the seven loads.
  setUp(() async {
    final tmp = await Directory.systemTemp.createTemp('column-screen');
    AppState.instance.store.dispose();
    AppState.instance.store = ProjectStore(root: tmp);
    final project = await AppState.instance.store.create('columns');
    project.setValue('slab', 'fcu', 30);
    project.setValue('slab', 'fy', 400);
    putHisLoads(project);
    AppState.instance.project = project;
  });

  testWidgets('opens on the governing column and follows a tap', (
    tester,
  ) async {
    // The design the screen itself runs on: the project's model and the
    // project's config. Built here from an empty BuildingModel and a hand-made
    // ColumnsConfig, this was another building's design - the screen reads the
    // project's storey heights and cover, so its C2-G2 carries 4 bars where
    // the bare model's carries 6 - and the drawing was then compared against a
    // design it had never been given.
    final design = modelColumnDesign(
      AppState.instance.model,
      columnsConfigFromAppState(),
      const {},
      null,
      null,
      const {},
      null,
      AppState.instance.lateralCasesForFrame,
    );
    var worst = design.groups.first;
    var worstU = 0.0;
    for (final g in design.groups) {
      final u = g.axialUtil > g.bendingUtil ? g.axialUtil : g.bendingUtil;
      if (u > worstU) {
        worstU = u;
        worst = g;
      }
    }

    tester.view.physicalSize = const Size(1080, 7200);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: ColumnScreen()));
    await tester.pumpAndSettle();

    // The list is the tab the screen opens on, and the governing row is in it.
    expect(find.text(worst.code), findsOneWidget);
    final worstBars = _rowBars(tester, worst.code);

    await tester.tap(find.text(worst.code));
    await tester.pumpAndSettle();
    expect(await _detailCode(tester), '${worst.code} · group ${worst.group}');
    expect(await _drawnBars(tester), worstBars);

    // The list scrolls itself to the row that was just tapped, so the row
    // that is certain to be built when we come back to it is the one beside
    // that row - not whichever group happens to come first. Asking for the
    // first group by name read as "the row is missing" when it was only
    // scrolled out of the window above the selected row.
    final iWorst = design.groups.indexOf(worst);
    final iOther = iWorst + 1 < design.groups.length ? iWorst + 1 : iWorst - 1;
    final other = design.groups[iOther];

    // The tab bar sits at the top of the page and reading the detail scrolls it
    // out of the viewport, so it is brought back before it is tapped.
    await tester.ensureVisible(find.text('GROUPS'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('GROUPS'));
    await tester.pumpAndSettle();
    if (find.text(other.code).evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        find.text(other.code),
        iOther > iWorst ? 300 : -300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
    }
    final otherBars = _rowBars(tester, other.code);
    await tester.tap(find.text(other.code));
    await tester.pumpAndSettle();

    expect(await _detailCode(tester), '${other.code} · group ${other.group}');
    expect(await _drawnBars(tester), otherBars);
  });

  testWidgets('the detail card names the selected column', (tester) async {
    final design = modelColumnDesign(
      BuildingModel(),
      const ColumnsConfig(fcu: 30, fy: 400),
    );
    final target = design.groups[3];

    tester.view.physicalSize = const Size(1080, 7200);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: ColumnScreen()));
    await tester.pumpAndSettle();

    await tester.tap(find.text(target.code));
    await tester.pumpAndSettle();

    expect(await _detailCode(tester), '${target.code} · group ${target.group}');
    await tester.scrollUntilVisible(
      find.text('THE DETAIL'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('THE DETAIL'), findsOneWidget);
  });
}
