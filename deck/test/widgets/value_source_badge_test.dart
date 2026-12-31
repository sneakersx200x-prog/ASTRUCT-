// The badge prints whose number it is, and the three answers are three
// different words: a default that reads as a typed number is a number nobody
// stands behind.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/widgets/value_source_badge.dart';

Widget _host(Widget child) {
  final AppState s = AppState(webFonts: false)..isAr = false;
  return AppScope(
    state: s,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
      home: Scaffold(body: Center(child: child)),
    ),
  );
}

void main() {
  setUpAll(() => useLanguageForSession('en'));

  testWidgets('three sources print three words', (WidgetTester t) async {
    // A fourth source would print nothing at all: the switch in the badge has
    // no default, so the compiler stops it - and this line stops it here with
    // a sentence rather than a build error somewhere else.
    expect(ValueSource.values.length, 3,
        reason: 'a new source needs its own word in the badge');
    final Map<ValueSource, String> printed = <ValueSource, String>{};
    for (final ValueSource s in ValueSource.values) {
      await t.pumpWidget(_host(ValueSourceBadge(s)));
      await t.pumpAndSettle();
      printed[s] = t
          .widgetList<Text>(find.byType(Text))
          .map((Text w) => w.data ?? '')
          .where((String x) => x.isNotEmpty)
          .first;
    }
    // ignore: avoid_print
    print('BADGES: $printed');
    expect(printed.values.toSet().length, ValueSource.values.length,
        reason: 'every source has its own word, not two sharing one');
    expect(printed[ValueSource.engineDefault], tr('default'));
    expect(printed[ValueSource.typed], tr('typed by hand'));
    expect(printed[ValueSource.computed], tr('computed'));
  });
}
