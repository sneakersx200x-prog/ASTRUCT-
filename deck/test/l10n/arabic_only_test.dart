// What reaches an Arabic page has Arabic in it.
//
// The badge on the slab screen printed REVIEW and CODEVERIFIED: the screen took
// the enum's name instead of the dictionary's word, and the guard that looks for
// English on an Arabic page did not see it, because that guard looks for three
// Latin words in a row and a badge is one. This test asks the other question:
// a line the page shows in Arabic must carry an Arabic letter, unless it is a
// number, a unit the dictionary states, or a symbol the code's equations use.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/screens/slab/slab_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

/// Symbols the sheets print as themselves: the code's own letters and the
/// quantities the equations are written with. They are not English, they are the
/// notation, and a page that translated them would be a page the engineer could
/// not match to the code.
const Set<String> kNotation = <String>{
  'fcu', 'fy', 'L', 'B', 't', 'd', 'D', 'W', 'As', 'Pu', 'Mu', 'Q', 'R', 'ke',
  'H0', 'Ld', 'b_o', 'd1', 'Mx', 'My', 'P', 'V', 'N', 'E', 'I', 'a', 'b', 'c',
  'sl_k', 'rho_s', 'Ln', 'L1', 'L2', 'C', 'M', 'T', 'K', 'x', 'y', 'z',
  'ECP', 'φ', 'α', 'β', 'μ', 'π', 'Δ', 'Σ',
};

final RegExp _arabic = RegExp(r'[\u0600-\u06FF]');
final RegExp _latinWord = RegExp(r"[A-Za-z][A-Za-z0-9_']*");

/// True when the line is a number, a unit, or notation - the three things an
/// Arabic page is allowed to carry without an Arabic letter.
bool isAllowed(String line) {
  if (_arabic.hasMatch(line)) return true;
  final String bare = line
      .replaceAll(RegExp(r'[\u2066-\u2069\u202a-\u202e]'), '')
      .trim();
  if (bare.isEmpty) return true;
  // A line of digits, punctuation and comparison signs is a number.
  if (RegExp(r'^[0-9.,×/÷%+\-–—≤≥<>=()~\s\u00b2\u00b3]+$').hasMatch(bare)) {
    return true;
  }
  final Set<String> units = <String>{
    ...unitMap.keys.map((String k) => k.trim()),
    ...unitMap.values.map((String v) => v.trim()),
  };
  for (final RegExpMatch m in _latinWord.allMatches(bare)) {
    final String w = m.group(0)!;
    if (kNotation.contains(w) || units.contains(w)) continue;
    // A unit written with the words around it, e.g. 'kN/m2', 'mm2/m'.
    if (units.any((String u) => u.isNotEmpty && bare.contains(u) && u.contains(w))) {
      continue;
    }
    return false;
  }
  return true;
}

void main() {
  test('no dictionary line translates one Latin line into another', () {
    // A key equal to its value is the dictionary saying "this is notation, print
    // it as it is" - q_u, M cap sc x, cl 4-2-5-3-1. The leak is an entry that
    // takes an English line and hands back a different English line, which is a
    // sentence nobody translated wearing a translation's clothes.
    final List<String> leaks = <String>[];
    for (final MapEntry<String, String> e in translations.entries) {
      String bare(String x) => x
          .replaceAll(RegExp(r'[\u2066-\u2069\u202a-\u202e\u200e\u200f]'), '')
          .replaceAll(RegExp(r'[^A-Za-z0-9]'), '')
          .toLowerCase();
      if (bare(e.key) == bare(e.value)) continue;
      if (isAllowed(e.value)) continue;
      leaks.add('${e.key} -> ${e.value}');
    }
    expect(leaks, isEmpty,
        reason: 'these Arabic entries carry no Arabic letter and are not a '
            'number, a unit or notation:\n${leaks.take(20).join('\n')}');
  });

  test('the check itself sees a badge', () {
    expect(isAllowed('REVIEW'), isFalse);
    expect(isAllowed('CODEVERIFIED'), isFalse);
    expect(isAllowed('مراجعة'), isTrue);
    expect(isAllowed('0.6'), isTrue);
    expect(isAllowed('210.0 mm²/m'), isTrue);
    expect(isAllowed('1.6 ≤ 1.7 N/mm²'), isTrue);
    expect(isAllowed('fcu'), isTrue);
  });

  testWidgets('the slab page in Arabic carries no English line', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 1400));
    useLanguageForSession('ar');
    final AppState st = AppState(webFonts: false)..isAr = true;
    await tester.pumpWidget(AppScope(
      state: st,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        builder: (BuildContext c, Widget? w) =>
            Directionality(textDirection: TextDirection.rtl, child: w!),
        home: Scaffold(
          body: SlabScreen(
            project:
                Project(name: 'x', modules: <String, Map<String, dynamic>>{
              'slab': <String, dynamic>{
                'fcu': 30.0,
                'fy': 400.0,
                'cover': 20.0,
                'barDia': 10.0,
                'thickness': 140.0,
              },
            }),
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    final List<String> leaks = <String>[];
    for (final Element e in find.byType(Text).evaluate()) {
      final String line = (e.widget as Text).data ?? '';
      if (line.trim().isEmpty) continue;
      if (isAllowed(line)) continue;
      leaks.add(line);
    }
    clearLanguageOverride();
    expect(leaks, isEmpty,
        reason: 'English lines on the Arabic slab page:\n${leaks.take(20).join('\n')}');
  });
}
