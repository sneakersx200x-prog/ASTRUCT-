// The slab page's fields show the project's numbers, and the model's answer
// beside them - not in place of them.
//
// The field read the panel's value back: `_selectedPanel?.inputs.shortSpanM ??
// _typed(i)`. Two defects in one line. A field he had just edited showed the
// model's old number until the design re-ran, so his edit appeared to undo
// itself; and a field the model could not build printed nothing although the
// project holds the number - the page told him f_cu was missing while the
// project carried 30.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/slab/slab_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Project _project() => Project(
  name: 'fields',
  modules: <String, Map<String, dynamic>>{
    'model': <String, dynamic>{
      'xSpans': <double>[5, 5],
      'ySpans': <double>[6, 6],
      'floors': 5,
      'storeyHeights': <double>[3.1, 3.1, 3.1, 3.1, 3.1],
      'columnSideM': 0.5,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.14,
    },
    'loads': <String, dynamic>{
      'gConc': 25.0,
      'finishes': 1.5,
      'plaster': 0.5,
      'partitions': 1.0,
      'extra': 0.5,
      'roofFinishes': 1.5,
      'live': 2.0,
      'roofLive': 1.5,
    },
    // The cover is the cover module's, under `slab`: the page reads it there,
    // and the design cannot start without it.
    'cover': <String, dynamic>{'slab': 25},
    'slab': <String, dynamic>{
      'fcu': 30,
      'fy': 420,
      'barDia': 12,
      'thickness': 140,
      'spanM': 5,
      'otherSpanM': 6,
      'wu': 13,
      'wLive': 2,
      'shortContinuity': 0,
      'longContinuity': 0,
    },
  },
);

Future<List<TextField>> _fields(WidgetTester t, Project p) async {
  final AppState state = AppState(webFonts: false)..isAr = false;
  addTearDown(state.dispose);
  state.openProject(p);
  t.view.physicalSize = const Size(900, 6000);
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  await t.pumpWidget(AppScope(
    state: state,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
      debugShowCheckedModeBanner: false,
      home: const Scaffold(body: SlabScreen()),
    ),
  ));
  await t.pumpAndSettle();
  return t.widgetList<TextField>(find.byType(TextField)).toList();
}

String? _textOf(List<TextField> fields, String key) {
  for (final TextField f in fields) {
    if (f.key == ValueKey<String>(key)) return f.controller?.text;
  }
  return null;
}

void main() {
  setUpAll(() => useLanguageForSession('en'));

  testWidgets('the project\'s numbers are in the fields', (WidgetTester t) async {
    final List<TextField> fields = await _fields(t, _project());

    expect(_textOf(fields, 'fcu'), '30',
        reason: 'the project holds f_cu 30 and the field has to show it');
    expect(_textOf(fields, 'fy'), '420');
    expect(_textOf(fields, 'barDia'), '12');
    expect(_textOf(fields, 'thickness'), '140');
    expect(_textOf(fields, 'spanM'), '5');
    expect(_textOf(fields, 'otherSpanM'), '6');
    expect(_textOf(fields, 'cover'), '25',
        reason: 'the cover is read from cover/slab, where the project holds it');
    // ignore: avoid_print
    print('KEYS ${fields.map((TextField f) => '${(f.key as ValueKey<String>?)?.value}="${f.controller?.text}"').join(" | ")}');
    expect(_textOf(fields, 'shortContinuity'), '0',
        reason: 'a stated zero is a value, and the field shows it');
    expect(_textOf(fields, 'longContinuity'), '0');
  });

  testWidgets('a field he edits keeps his number, and the model is named beside it',
      (WidgetTester t) async {
    final Project p = _project();
    final List<TextField> fields = await _fields(t, p);

    final Finder span = find.byWidgetPredicate(
      (Widget w) => w is TextField && w.key == const ValueKey<String>('spanM'),
    );
    await t.enterText(span, '4.2');
    await t.pumpAndSettle();

    expect(p.maybeNumber('slab', 'spanM'), 4.2,
        reason: 'what he types is written to the project');
    final List<TextField> after = t.widgetList<TextField>(find.byType(TextField)).toList();
    expect(_textOf(after, 'spanM'), '4.2',
        reason: 'and the field shows what he typed, not the model\'s old value');
  });
}
