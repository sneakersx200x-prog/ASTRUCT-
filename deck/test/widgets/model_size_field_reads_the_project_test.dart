// The field the pages use for a model size, and the number it shows.
//
// `ModelSizeField` reads the project once, in `initState`. A page that draws
// its fields before the project is open builds them against null, and they keep
// the empty text they were born with - so the key is in the project and the
// page prints «not defined» over it. The beam width was the smallest case:
// `model/beamWidthM` written by this same field and read back by this same
// field, with the value in the file.
//
// The check is the text in the field, not the widget tree: 0.377 m is 377 mm,
// and 377 is what the engineer reads.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/widgets/model_size_field.dart';

Widget _host(AppState state, Widget child) => AppScope(
  state: state,
  child: MaterialApp(
    theme: AppTheme.build(Brightness.light, isAr: false, webFonts: false),
    home: Scaffold(body: child),
  ),
);

String _text(WidgetTester tester) =>
    tester.widget<TextField>(find.byType(TextField)).controller!.text;

void main() {
  testWidgets('a field built before the project opens shows the stored number',
      (WidgetTester tester) async {
    final AppState state = AppState(webFonts: false);
    addTearDown(state.dispose);
    final Project project = Project(name: 'P', modules: <String, Map<String, dynamic>>{});
    project.setValue('model', 'beamWidthM', 0.377);

    // The page's first frame: no project open yet.
    await tester.pumpWidget(_host(
      state,
      const ModelSizeField(
        label: 'Beam width',
        module: 'model',
        keyName: 'beamWidthM',
        project: null,
      ),
    ));
    await tester.pump();
    expect(_text(tester), isEmpty,
        reason: 'with no project the field holds nothing');

    // The project arrives and the page rebuilds: the same field, a new project.
    await tester.pumpWidget(_host(
      state,
      ModelSizeField(
        label: 'Beam width',
        module: 'model',
        keyName: 'beamWidthM',
        project: project,
      ),
    ));
    await tester.pump();

    expect(_text(tester), '377',
        reason: '0.377 m is 377 mm, and the field has to show the number the '
            'project holds');
  });
}
