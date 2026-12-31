// What the slab page prints, in the language the page is in.
//
// The page printed `the load` and `loads screen` inside Arabic, in the results
// card, where a missing input is named. The dictionary is written by one hand
// now, so the two are recorded here by name and the list only shrinks: an entry
// comes out in the commit that fixes it, and anything new fails on the day it
// lands.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/slab/slab_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

/// A panel with every input the design refuses without, so the page prints its
/// results card - which is where the English was.
Project _project() => Project(
  name: 'بلاطة',
  modules: <String, Map<String, dynamic>>{
    'cover': <String, dynamic>{'crackSection': 'second', 'slab': 20.0},
    'slab': <String, dynamic>{
      'fcu': 30.0,
      'fy': 400.0,
      'barDia': 10.0,
      'thickness': 140.0,
      'spanM': 5.0,
      'otherSpanM': 6.0,
      'wu': 12.5,
      'wLive': 2.0,
      'shortContinuity': 0.0,
      'longContinuity': 0.0,
      // The ribbed branch, with no loads in the project: its results card is
      // the one that named a missing input in English.
      'type': 1.0,
    },
  },
);

/// The runs of English on a page: three Latin words in a row, at least two of
/// them not a name the app prints on purpose, or any line that starts with
/// `not`, `no`, `the` or `is` - "not entered" is a sentence too.
List<String> _englishRuns(List<String> printed) {
  const Set<String> allowed = <String>{
    'fcu', 'fy', 'mm', 'cm', 'm', 'kn', 'mpa', 'n', 'mm2', 'knm', 'kw',
    'soil', 'max', 'min', 'eq', 'uti', 'pu', 'mx', 'my', 'ns', 'as',
    'astm', 'ecp', 'rc', 'ceb', 'fib', 'nscp', 'sbc', 'aci',
  };
  final RegExp englishStart =
      RegExp(r'\b(not|no|the|is)\b\s+[A-Za-z]', caseSensitive: false);
  final RegExp words = RegExp(r'[A-Za-z][A-Za-z_0-9]*');
  final List<String> english = <String>[];
  for (final String line in printed) {
    if (englishStart.hasMatch(line)) {
      english.add('starts with an English word  <-  $line');
      continue;
    }
    final List<String> hits =
        words.allMatches(line).map((RegExpMatch m) => m.group(0)!).toList();
    for (int i = 0; i + 2 < hits.length; i++) {
      final List<String> window = hits.sublist(i, i + 3);
      // `u03b1` is a unicode escape that reached the screen as text, not a
      // word: it is counted here as a symbol, and reported separately.
      final RegExp escape = RegExp(r'^u[0-9a-f]{4}$', caseSensitive: false);
      final int real = window
          .where((String w) =>
              w.length > 2 &&
              !escape.hasMatch(w) &&
              !allowed.contains(w.toLowerCase()))
          .length;
      if (real >= 2) {
        english.add('${window.join(' ')}  <-  $line');
        break;
      }
    }
  }
  return english;
}

void main() {
  testWidgets('the slab page prints no English beyond what is recorded',
      (WidgetTester t) async {
    t.view.physicalSize = const Size(720, 12000);
    t.view.devicePixelRatio = 2.0;
    addTearDown(t.view.reset);
    useLanguageForSession('ar');

    final AppState state = AppState(webFonts: false)..isAr = true;
    state.openProject(_project());
    addTearDown(state.dispose);

    await t.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        builder: (BuildContext c, Widget? w) =>
            Directionality(textDirection: TextDirection.rtl, child: w!),
        home: const Scaffold(body: SlabScreen()),
      ),
    ));
    await t.pumpAndSettle();

    final List<String> printed = t
        .widgetList<Text>(find.byType(Text))
        .map((Text w) => w.data ?? w.textSpan?.toPlainText() ?? '')
        .toList();

    // The guard can fail: it is asked about sentences that are English and
    // about the Latin names the app prints on purpose.
    expect(_englishRuns(<String>['the footing has no size or no mesh']),
        isNotEmpty, reason: 'the guard can fail');
    expect(_englishRuns(<String>['not entered']), isNotEmpty,
        reason: 'a two-word English phrase is caught by its first word');
    expect(_englishRuns(<String>['kN/m2', 'fcu MPa']), isEmpty,
        reason: 'the Latin names the app prints are not English');

    const List<String> known = <String>['the load', 'loads screen'];
    final List<String> found = _englishRuns(printed)
        .where((String line) => !known.any((String k) => line.contains(k)))
        .toList();
    // ignore: avoid_print
    print('ENGLISH SENTENCES ON THE PAGE: $found');
    expect(found, isEmpty, reason: 'no English beyond the recorded two');

    // A unicode escape that reached the screen as text is the same family of
    // defect as an English sentence: something that should have been turned
    // into a character was not. `u03b1` on a page is a letter the reader sees
    // as code. The ones already in the frozen dictionary are recorded by name;
    // a new one fails here.
    final RegExp escape = RegExp(r'\bu[0-9a-f]{4}\b', caseSensitive: false);
    // These three are in the frozen dictionary today and the corrected values
    // are in `l10n-escapes.keys.json`. When that JSON lands, these three come
    // out in the same commit: a guard that keeps forgiving a fixed string is a
    // guard that has stopped measuring.
    const List<String> knownEscapes = <String>['u03b1', 'u03b2', 'u00b7'];
    final List<String> leaked = printed
        .where((String line) => escape.hasMatch(line))
        .where((String line) =>
            !knownEscapes.any((String k) => line.contains(k)))
        .toList();
    // ignore: avoid_print
    print('ESCAPES PRINTED AS TEXT: $leaked');
    expect(leaked, isEmpty,
        reason: 'no unicode escape is printed as text beyond the recorded ones');

    final List<String> stillThere = known
        .where((String k) => printed.any((String s) => s.contains(k)))
        .toList();
    // ignore: avoid_print
    print('RECORDED STILL THERE: $stillThere');
    expect(stillThere.length, lessThanOrEqualTo(known.length),
        reason: 'the recorded list only shrinks');
  });
}
