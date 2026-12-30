// Every line of the footings screen, in Arabic, with no English sentence left
// in it.
//
// The screen composes several of its notes in English in the engine and prints
// them here: the refusal that names the missing field, the ratio note, the
// missing-value list. The dictionary holds both languages, so a note that skips
// tr() prints in English while every line around it is Arabic - which is what
// one screenshot showed and no test did: the test read the dictionary, and the
// dictionary was right.
@Tags(<String>['golden'])
library;

import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/screens/foundation/footings_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// A run of Latin the screen is allowed to print: a unit, a code, an
/// identifier. Written out, so a reader can see the rule instead of guessing it.
const Set<String> kAllowed = <String>{
  'mm', 'cm', 'm', 'km', 'MPa', 'kPa', 'kN', 'kg', 't', 'm2', 'm3',
  'kN/m2', 'kN/m3', 'kNm', 'fcu', 'fy', 'boq', 'BOQ',
};

bool _allowed(String run) {
  final String t = run.trim();
  if (t.isEmpty || t.length <= 4) return true;
  if (kAllowed.contains(t)) return true;
  if (t.contains('_')) return true;
  return RegExp(r'[0-9.\-@Ø×/]').hasMatch(t);
}

void main() {
  testWidgets('no English sentence is printed on the Arabic footings screen',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    useLanguageForSession('ar');
    final AppState s = AppState(webFonts: false)..isAr = true;
    await tester.pumpWidget(AppScope(
      state: s,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
        builder: (BuildContext c, Widget? w) =>
            Directionality(textDirection: TextDirection.rtl, child: w!),
        home: Scaffold(body: FootingsScreen()),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 300));

    final List<String> english = <String>[];
    for (final Text w in tester.widgetList<Text>(find.byType(Text))) {
      final String t = w.data ?? w.textSpan?.toPlainText() ?? '';
      if (t.isEmpty) continue;
      for (final RegExpMatch m
          in RegExp(r'[A-Za-z][A-Za-z0-9_./\-]*').allMatches(t)) {
        if (_allowed(m.group(0)!)) continue;
        english.add(t);
        break;
      }
    }
    expect(english, isEmpty,
        reason: 'these lines print in English on an Arabic screen:\n'
            '${english.take(10).join('\n')}');
  });
}
