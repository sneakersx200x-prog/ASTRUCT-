// The column side and the beam width are typed where their design is read.
//
// Both are typed in millimetres and stored in the model's own metres, and the
// conversion happens in one widget so the two screens cannot disagree about it.
// A field that is emptied is a value the user withdrew, not a zero.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/widgets/model_size_field.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

Widget _host(Widget child) {
  final AppState s = AppState(webFonts: false)..isAr = true;
  return AppScope(
    state: s,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
      debugShowCheckedModeBanner: false,
      builder: (BuildContext c, Widget? w) =>
          Directionality(textDirection: TextDirection.rtl, child: w!),
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  setUpAll(() => useLanguageForSession('ar'));

  testWidgets('a typed side is stored in metres and reads back in millimetres',
      (WidgetTester tester) async {
    final Project p = Project(name: 'p');
    await tester.pumpWidget(_host(ModelSizeField(
      label: 'Column side',
      module: 'model',
      keyName: 'columnSideM',
      project: p,
      save: (Project q) async => SaveResult.saved(DateTime.now()),
    )));
    await tester.pump();

    await tester.enterText(find.byType(TextField), '400');
    await tester.pump();

    expect(p.numberAt(StorageKey.modelColumnSideM), 0.4);

    await tester.pumpWidget(_host(ModelSizeField(
      label: 'Column side',
      module: 'model',
      keyName: 'columnSideM',
      project: p,
    )));
    await tester.pump();
    expect(find.text('400'), findsOneWidget);
  });

  testWidgets('an emptied field takes the value out, it does not write zero',
      (WidgetTester tester) async {
    final Project p = Project(name: 'p');
    p.put(StorageKey.modelBeamWidthM, 0.25);
    await tester.pumpWidget(_host(ModelSizeField(
      label: 'Beam width',
      module: 'model',
      keyName: 'beamWidthM',
      project: p,
      save: (Project q) async => SaveResult.saved(DateTime.now()),
    )));
    await tester.pump();

    await tester.enterText(find.byType(TextField), '');
    await tester.pump();

    expect(p.numberAt(StorageKey.modelBeamWidthM), isNull);
  });
}
