import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/screens/plan_editor_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

String _snapTool() => find
        .byTooltip(tr('Square walls: tap to draw any angle'))
        .evaluate()
        .isNotEmpty
    ? tr('Square walls: tap to draw any angle')
    : tr('Any angle: tap to hold walls square');

/// The bar carries seven controls and a count on a phone 360 px wide, and every
/// tool added to it since has cost it pixels it did not have: the eraser was
/// the seventh and overflowed the row by 20 px. This test is the guard - a
/// tool that does not fit at 360 fails here instead of on his phone.
void main() {
  testWidgets('the plan bar holds every tool at 360 with no overflow', (
    WidgetTester tester,
  ) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);
    useLanguageForSession('en');

    final AppState app = AppState(webFonts: false);
    final Project p = referenceProject();
    app.openProject(p);
    await tester.pumpWidget(AppScope(
      state: app,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
        home: const PlanEditorScreen(),
      ),
    ));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull,
        reason: 'the bar overflowed at 360: a tool does not fit');

    final List<String> tools = <String>[
      tr('Pick the pen up: drag on the sheet to draw a wall'),
      // The hand took the slot the bar's delete button had.
      tr('Hand: tap to move the sheet by dragging'),
      tr('Pick the eraser up: tap a wall or a piece to delete it'),
      // The snap tool names the state it is in, so either name is the tool.
      _snapTool(),
      tr('Add'),
      tr('Readings'),
      tr('Undo'),
      tr('DONE'),
    ];
    for (final String tool in tools) {
      final Finder f = find.byTooltip(tool);
      expect(f, findsOneWidget, reason: 'missing tool: $tool');
      final Rect r = tester.getRect(f);
      expect(r.left, greaterThanOrEqualTo(0.0), reason: '$tool runs off the left');
      expect(r.right, lessThanOrEqualTo(360.0), reason: '$tool runs off the right');
    }
    // ignore: avoid_print
    print('BAR tools=${tools.length} width=360 overflow=none');
    clearLanguageOverride();
  });
}
