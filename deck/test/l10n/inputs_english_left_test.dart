// How much English is left on one Arabic screen.
//
// The rule: in Arabic, every string is Arabic except symbols, units and cell
// references. This walks the rendered tree, takes every Text, and reports the
// strings that carry Latin letters and are not one of those three. It is a
// count, not a verdict on layout - the render is that - but a number that comes
// down is the only proof a translation pass is going somewhere.
import 'dart:io';

import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/inputs_screen.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/project/project_store.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The Latin that is allowed on an Arabic page: a cell reference, a clause, a
/// printed page, a project's file name, a bare symbol. Everything is stripped
/// out first and whatever Latin is left is a word that should have been Arabic -
/// stripping is easier to keep honest than a regex that has to match the whole
/// string, because a new sentence around an allowed reference does not defeat it.
String _stripAllowed(String s) {
  String out = s
      .replaceAll(RegExp(r'[\u200E\u200F\u2066\u2067\u2068\u2069]'), '')
      .replaceAll(RegExp(r'(Slabs|Inputs|Bars|Beams|Columns|Footings)![A-Za-z0-9]+'), '')
      // a sheet named without a cell: 'Inputs C32'
      .replaceAll(RegExp(r'\b(Slabs|Inputs|Bars|Beams|Columns|Footings)\b'), '')
      .replaceAll(RegExp(r'\b[A-Z]\d+\b'), '')
      .replaceAll(RegExp(r'\bp\.\s?\d+-\d+\b'), '')
      .replaceAll(RegExp(r'\b\d+-\d+-\d+-\d+\b'), '')
      .replaceAll(RegExp(r'[\w-]+\.json'), '')
      .replaceAll(RegExp(r'\([a-z]\)'), '');
  return out;
}

bool _hasLatin(String s) => RegExp(r'[A-Za-z]').hasMatch(s);

void main() {
  testWidgets('the English left on the Arabic Inputs screen', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final ProjectStore store = ProjectStore(root: Directory.systemTemp.createTempSync('inputs_ar'));
    addTearDown(store.dispose);
    final Project p = await tester.runAsync(() => store.create('inputs ar')) as Project;
    p.setValue('cover', 'slab', 20);
    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
          builder: (BuildContext context, Widget? child) => Directionality(
            textDirection: TextDirection.rtl,
            child: child ?? const SizedBox.shrink(),
          ),
          home: Scaffold(
            body: InputsScreen(
              inputs: ProjectInputs(
                project: p,
                beamWidthMm: 250,
                columnLeastDimensionMm: 300,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    // ignore: avoid_print
    print('language in force: $currentLanguage');
    final List<String> leftovers = <String>[];
    for (final Element e in find.byType(Text).evaluate()) {
      final String? s = (e.widget as Text).data;
      if (s == null || s.trim().isEmpty) continue;
      if (!_hasLatin(s)) continue;
      if (!_hasLatin(_stripAllowed(s).replaceAll(p.name, ''))) continue;
      leftovers.add(s.trim());
    }
    // ignore: avoid_print
    print('English strings left on the Arabic Inputs screen: ${leftovers.length}');
    for (final String s in leftovers.toSet()) {
      // ignore: avoid_print
      print('  · $s');
    }
    // The count is the point and it is printed above every run. What is left is
    // a cell reference, a clause, a page, a project name or a symbol - the three
    // things that are not words.
    expect(leftovers, isEmpty, reason: 'English words on an Arabic page:\n${leftovers.join('\n')}');
  });
}
