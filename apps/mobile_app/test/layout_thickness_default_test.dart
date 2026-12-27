// A default the engine uses must be visible on the screen that owns it.
//
// `slabThicknessMm` falls back to 0.14 when the project holds no thickness, and
// `loadsInputs.tSlab` uses the same 140 mm. So the field can read empty while
// every engine computes on 140 - and 140 against 175 is 5.09 m against 6.00 m
// of span. A number that moves the design is not allowed to be invisible, so
// the line under the field says it is being used.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:astruct/design/sheet_scaffold.dart';
import 'package:astruct/app_state.dart';
import 'package:astruct/building_model.dart';
import 'package:astruct/project_store.dart';
import 'package:astruct/l10n.dart';
import 'package:astruct/layout_screen.dart';

import 'app_frame.dart';

const String _note =
    'no thickness entered - the engine computes on the default {0} mm';

/// The line as the screen prints it: the default the engine actually uses, read
/// from the app rather than written here, so a changed default changes both.
String note() => trf(_note, [AppState.instance.slabThicknessMm.toStringAsFixed(0)]);

void main() {
  setUp(() {
    AppState.instance.setLanguage('en');
  });

  testWidgets('no thickness stored: the field is empty and the 140 is said', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 3400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    AppState.instance.project = Project(
      name: 'Site',
      modules: {
        'layout': {'floors': 5, 'fy': 400.0},
        'loads': {'live': 2.0},
      },
    );
    expect(
      AppState.instance.slabThicknessTextMm,
      isNull,
      reason: 'the project holds no thickness, so the field has nothing to show',
    );

    await tester.pumpWidget(appFrame(const LayoutScreen()));
    await tester.pump();

    expect(
      find.text(note()),
      findsOneWidget,
      reason: 'the engine is computing on 140; the screen has to say so',
    );

    // And the number the engine uses is that default, not something stored.
    expect(AppState.instance.project!.modules['model']?['slabThicknessM'], isNull);
  });

  testWidgets('a thickness he types replaces the note with the field\'s own line', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 3400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    AppState.instance.project = Project(
      name: 'Site',
      modules: {
        'layout': {'floors': 5, 'fy': 400.0},
        'loads': {'live': 2.0},
      },
    );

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

    expect(
      AppState.instance.project!.number('model', 'slabThicknessM', 0),
      closeTo(0.175, 1e-9),
      reason: 'what he typed is what is stored, in metres',
    );
    expect(
      find.text(note()),
      findsNothing,
      reason: 'the 140 is not being used any more, so the line goes',
    );
  });
}
