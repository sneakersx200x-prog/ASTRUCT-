// The thickness he types is the project's number, not the screen's.
//
// The layout screen kept its own copy under `layout/thickness`, so a number
// typed there moved the suggestion and nothing else: the engines read
// `model/slabThicknessM`, and leaving the screen brought the old number back.
// He reported exactly that. This types 175, leaves, comes back, and asks both
// the field and the engine.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/app_state.dart';
import 'package:astruct/building_model.dart';
import 'package:astruct/design/sheet_scaffold.dart';
import 'package:astruct/layout_screen.dart';
import 'package:astruct/l10n.dart';
import 'package:astruct/project_store.dart';
import 'package:material_ui/material_ui.dart';

import 'app_frame.dart';

void main() {
  setUp(() {
    AppState.instance.setLanguage('en');
    AppState.instance.project = Project(
      name: 'Site',
      modules: {
        'layout': {'floors': 5, 'fy': 400.0, 'live': 2.0},
        'slab': {'fcu': 30.0},
        'loads': {'live': 2.0},
      },
    );
  });

  testWidgets('175 typed on the layout screen is still there when he comes back', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 3400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(appFrame(const LayoutScreen()));
    await tester.pump();
    await tester.scrollUntilVisible(
      find.text('Slab thickness'),
      300,
      scrollable: find.byType(Scrollable).first,
      maxScrolls: 80,
    );
    await tester.pump();

    final field = find.descendant(
      of: find.ancestor(
        of: find.text('Slab thickness'),
        matching: find.byType(SheetField),
      ),
      matching: find.byType(TextField),
    );
    await tester.enterText(field, '175');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    // Leaving and coming back, the way a thumb does.
    await tester.pumpWidget(appFrame(const SizedBox()));
    await tester.pump();
    await tester.pumpWidget(appFrame(const LayoutScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(
      AppState.instance.project!.number('model', 'slabThicknessM', 0),
      closeTo(0.175, 1e-9),
      reason: 'the number he typed is the one the engines read, in metres',
    );
    expect(
      AppState.instance.slabThicknessTextMm,
      '175',
      reason: 'and the field shows it again when he comes back',
    );
    expect(
      AppState.instance.project!.modules['layout']?['thickness'],
      isNull,
      reason: 'the layout no longer keeps a copy that can disagree',
    );
  });
}
