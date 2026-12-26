@Tags(['golden'])
library;

// The pile cap's input boxes when the value is not entered.
//
// A box that prints 0 for a grade nobody typed is a grade of zero on the page,
// and the reader cannot tell it from one he entered. The box is empty now, and
// the strip above names the input: an empty box and a zero are two different
// things on this screen, and they look different.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:astruct/pile_cap_engine.dart';
import 'package:astruct/pile_cap_project.dart';
import 'package:astruct/pile_cap_screen.dart';

Future<void> _loadFonts() async {
  for (final e in {
    'Manrope': 'assets/fonts/Manrope.ttf',
    'NotoSansArabic': 'assets/fonts/NotoSansArabic-Regular.ttf',
    'MaterialIcons': 'test/fixtures/fonts/MaterialIcons-Regular.otf',
  }.entries) {
    final f = File(e.value);
    if (!f.existsSync()) continue;
    final l = FontLoader(e.key);
    l.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    await l.load();
  }
}

/// The box that carries [label], so its text can be read without guessing at
/// a position on the page.
Finder _fieldFinder(String label) => find.ancestor(
  of: find.text(label),
  matching: find.byType(TextFormField),
);

FormFieldState<String> _field(WidgetTester t, String label) {
  final finder = _fieldFinder(label);
  expect(finder, findsOneWidget, reason: 'no field labelled $label');
  return t.state<FormFieldState<String>>(finder);
}

void main() {
  setUpAll(_loadFonts);

  Future<void> open(WidgetTester t, PileCapInput input) async {
    PileCapProject.resetShared();
    PileCapProject.shared.update(input);
    t.view.physicalSize = const Size(360, 1400);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: PileCapScreen()));
    await t.pumpAndSettle();
    await t.tap(find.text('INPUTS'));
    await t.pumpAndSettle();
  }

  testWidgets('no grade entered: the box is empty, not zero', (t) async {
    await open(t, const PileCapInput(maxAggregateMm: 20));
    expect(_field(t, 'fcu N/mm²').value, '');
    expect(_field(t, 'fy N/mm²').value, '');
    // The strip names them, so the empty box is not the only sign.
    expect(find.textContaining('f_cu'), findsWidgets);
    expect(find.textContaining('f_y'), findsWidgets);
    await t.scrollUntilVisible(
      _fieldFinder('fcu N/mm²'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await t.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/pile_cap_empty_grade_360.png'),
    );
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('a grade entered: the box prints it', (t) async {
    await open(
      t,
      const PileCapInput(fcu: 30, fy: 400, maxAggregateMm: 20),
    );
    expect(_field(t, 'fcu N/mm²').value, '30');
    expect(_field(t, 'fy N/mm²').value, '400');
    expect(find.textContaining('f_cu'), findsNothing);
  });
}
