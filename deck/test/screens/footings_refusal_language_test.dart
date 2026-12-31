// What the footings page says when it refuses, in the language the page is in.
//
// The refusal is the only thing on the page when nothing designs: the column
// design the footings come from names its missing inputs, and those names were
// English sentences printed inside an Arabic page. A page that refuses in a
// language the reader does not read is a page that says nothing.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/screens/foundation/footings_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

/// The building the page's other tests use, with the exposure section left
/// unset: the state in which the column design refuses by name.
Project _project() => Project(
  name: 'قواعد',
  modules: <String, Map<String, dynamic>>{
    'soil': <String, dynamic>{'bearing': 250},
    'model': <String, dynamic>{
      'xSpans': <double>[5, 5],
      'ySpans': <double>[6, 6],
      'floors': 2,
      'storeyHeights': <double>[3.0, 3.0],
      'columnSideM': 0.5,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.14,
    },
    'loads': <String, dynamic>{
      'gConc': 25.0,
      'finishes': 1.995,
      'plaster': 0.4,
      'partitions': 1.0,
      'extra': 0.0,
      'roofFinishes': 2.0,
      'live': 2.0,
      'roofLive': 2.0,
    },
    'slab': <String, dynamic>{'fcu': 30, 'fy': 400},
  },
);

/// The runs of English on a page: three Latin words in a row, at least two of
/// them not a name the app prints on purpose. "not computed yet" is a sentence
/// too, which is why the window is three and not six.
List<String> _englishRuns(List<String> printed) {
    // Three words, not six: "not computed yet" is a sentence too. The Latin
  // names the app prints on purpose - fcu, fy, mm, kN/m2, the symbols the
  // code cites - are listed, and a run needs two words that are not one of
  // them before it counts as English.
  const Set<String> allowed = <String>{
    'fcu', 'fy', 'mm', 'cm', 'm', 'kn', 'mpa', 'n', 'mm2', 'knm', 'kw',
    'soil', 'max', 'min', 'eq', 'uti', 'pu', 'mx', 'my', 'ns', 'as',
    'astm', 'ecp', 'rc', 'ceb', 'fib', 'nscp', 'sbc', 'aci',
  };
  // A Latin sentence that starts with one of these is English however short
  // it is: `not`, `no`, `the` and `is` carry no engineering meaning on an
  // Arabic page, so "not entered" is caught at two words where the three-word
  // window would let it through.
  final RegExp englishStart =
      RegExp(r'\b(not|no|the|is)\b\s+[A-Za-z]', caseSensitive: false);
  final RegExp words = RegExp(r"[A-Za-z][A-Za-z_0-9]*");
  final List<String> english = <String>[];
  for (final String line in printed) {
    if (englishStart.hasMatch(line)) {
      english.add('starts with an English word  ←  $line');
      continue;
    }
    final List<String> hits = words.allMatches(line).map((RegExpMatch m) => m.group(0)!).toList();
    for (int i = 0; i + 2 < hits.length; i++) {
      final List<String> window = hits.sublist(i, i + 3);
      final int real = window
          .where((String w) => w.length > 2 && !allowed.contains(w.toLowerCase()))
          .length;
      if (real >= 2) {
        english.add('${window.join(' ')}  ←  $line');
        break;
      }
    }
  }
  return english;
}

void main() {
  testWidgets('the refusal names the exposure section in Arabic',
      (WidgetTester t) async {
    t.view.physicalSize = const Size(720, 3000);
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
        home: const Scaffold(body: FootingsScreen()),
      ),
    ));
    await t.pumpAndSettle();

    final List<String> printed = t
        .widgetList<Text>(find.byType(Text))
        .map((Text w) => w.data ?? w.textSpan?.toPlainText() ?? '')
        .toList();

    // A refusal is a sentence. A sentence of six Latin words in a row on an
    // Arabic page is a sentence the reader cannot read, and it is what this
    // page printed while nothing designed.
    final List<String> english = _englishRuns(printed);
    // A guard that cannot fire measures nothing: the detector is asked about a
    // sentence that is English, and has to say so.
    expect(_englishRuns(<String>['the footing has no size or no mesh']), isNotEmpty,
        reason: 'the guard can fail');
    expect(_englishRuns(<String>['not entered']), isNotEmpty,
        reason: 'a two-word English phrase is caught by its first word');
    expect(_englishRuns(<String>['kN/m2', 'fcu MPa']), isEmpty,
        reason: 'the Latin names the app prints are not English');
    // ignore: avoid_print
    print('ENGLISH SENTENCES ON THE PAGE: $english');
    expect(english, isEmpty,
        reason: 'the page refuses in Arabic, not in English');

    // And the refusal is on the page: this project designs nothing.
    expect(
        printed.any((String s) =>
            s.contains(tr('Not computed')) || s.contains(tr('missing:')) ||
            s.contains('مفيش قاعدة متصممة')),
        isTrue,
        reason: 'the page says nothing designed');
  });
}
