import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_engine.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/slab/slab_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

/// Every number the slab page prints is a number the engine handed it.
///
/// The page beside this one is held to the engine by a field that changes a
/// number. That says the page is wired; it does not say each row prints the
/// value its own row carries. A row that formats a number itself is a second
/// place the number can change, and the columns golden is the price of that: it
/// drew 393.9 while the engine returned 377.1.
///
/// The row's own rule is repeated here on purpose: an empty value, and a value
/// that is only the verdict word, both print as an em dash - so the test asks
/// for the dash where the page prints one, and for the number everywhere else.
const SlabInputs _inputs = SlabInputs(
  fcu: 30,
  fy: 400,
  cover: 20,
  barDiameter: 10,
  thickness: 140,
);

Project _project() => Project(
  name: 'اختبار',
  modules: <String, Map<String, dynamic>>{
    'slab': <String, dynamic>{
      'fcu': 30.0,
      'fy': 400.0,
      'cover': 20.0,
      'barDia': 10.0,
      'thickness': 140.0,
    },
  },
);

final RegExp _bidi = RegExp(r'[\u2066\u2067\u2068\u2069]');

String _cell(Computed r) {
  final String v = r.value.trim();
  if (v.isEmpty) return '—';
  if (v.toUpperCase() == r.state.name.toUpperCase()) return '—';
  return r.unit.isEmpty ? v : '$v ${r.unit}';
}

void main() {
  testWidgets('every computed row prints its own value', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 3000));
    useLanguageForSession('ar');
    final AppState state = AppState(webFonts: false)..isAr = true;
    addTearDown(state.dispose);
    state.openProject(_project());

    await tester.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        builder: (BuildContext c, Widget? w) =>
            Directionality(textDirection: TextDirection.rtl, child: w!),
        home: const Scaffold(body: SlabScreen()),
      ),
    ));
    await tester.pumpAndSettle();

    final List<String> drawn = <String>[];
    for (final Text t in tester.widgetList<Text>(find.byType(Text))) {
      final String? d = t.data ?? t.textSpan?.toPlainText();
      if (d == null || d.isEmpty) continue;
      drawn.add(d.replaceAll(_bidi, '').trim());
    }

    final List<String> missing = <String>[];
    var rows = 0;
    for (final Computed r in _inputs.results) {
      rows++;
      final String want = _cell(r);
      if (!drawn.contains(want)) {
        missing.add('${r.label}: the engine says "$want", the page does not '
            'print it');
      }
    }
    expect(rows, greaterThan(5), reason: 'the engine returned almost no rows');
    expect(missing, isEmpty,
        reason: 'the page prints numbers the engine did not make:\n'
            '${missing.take(8).join('\n')}');
    clearLanguageOverride();
  });
}
