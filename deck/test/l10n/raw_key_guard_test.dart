// No identifier reaches the screen.
//
// `ناقص: slabThicknessM` was a storage key printed where the engineer reads the
// answer: the card translated its gap list with `tr`, and `tr` falls back to its
// argument, so a key nobody had written words for went to the screen as itself.
// A guard that scans the source for that pattern cannot tell a key handed to a
// writer from a key printed to a person; this one reads what the pages actually
// print, which is the thing that was wrong.
//
// It fails on a camelCase or snake_case token in any text on any page, with an
// allowlist for the app's own symbols: `beta_p` is a symbol the code prints, and
// `kN` is a unit. Everything else is a name an engineer has no way to read.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/models.dart';
import 'package:astruct/data/nav_items.dart';
import 'package:astruct/data/reference_project.dart';
import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

/// The symbols and units that are Latin on purpose.
const Set<String> _allowed = <String>{
  'kN', 'kNm', 'MPa', 'GPa', 'kNM', 'kNm2', 'mm2', 'beta_p', 'eCP', 'fcu', 'fy',
  's0', 'qU', 'Mu', 'Vu', 'Nu', 'As', 'eE', 'eS', 'ke', 'Wu', 'Wu1', 'Wu2',
};

final RegExp _camel = RegExp(r'\b[a-z][A-Za-z0-9]*[A-Z][A-Za-z0-9]*\b');
final RegExp _snake = RegExp(r'\b[a-z][a-z0-9]*(_[a-z0-9]+)+\b');

/// The Greek letters the design pages print as subscripts: `gamma_c` is a
/// symbol, and a guard that fails on it is a guard people turn off.
const Set<String> _greek = <String>{
  'alpha', 'beta', 'gamma', 'delta', 'epsilon', 'zeta', 'eta', 'theta', 'iota',
  'kappa', 'lambda', 'mu', 'nu', 'xi', 'rho', 'sigma', 'tau', 'phi', 'chi',
  'psi', 'omega',
};

/// Whether a snake token is notation rather than a name.
///
/// `f_cu`, `t_v`, `b_c`, `k_a`, `cb_d`, `q_all` are subscripts on a sheet. A
/// storage key is a word: `beam_width_m` carries a segment of four letters or
/// more that is not a Greek letter's name.
bool _isNotation(String token) {
  final List<String> parts = token.split('_');
  if (_greek.contains(parts.first)) return true;
  return parts.every((String p) => p.length <= 3);
}

/// The identifier-shaped tokens in one piece of text.
List<String> identifiersIn(String s) {
  final List<String> out = <String>[];
  for (final RegExp re in <RegExp>[_camel, _snake]) {
    for (final Match m in re.allMatches(s)) {
      final String token = m.group(0)!;
      if (_allowed.contains(token)) continue;
      if (_snake.hasMatch(token) && _isNotation(token)) continue;
      out.add(token);
    }
  }
  return out;
}

List<String> _ids() {
  final Set<String> ids = <String>{};
  for (final NavGroup g in Nav.groups) {
    for (final NavItem i in g.items) {
      ids.add(i.id);
    }
  }
  return ids.toList()..sort();
}

void main() {
  // The scanner itself, so a guard that stopped matching is a failure and not a
  // silent pass.
  test('the scanner sees a key and not a unit', () {
    expect(identifiersIn('ناقص: slabThicknessM'), <String>['slabThicknessM']);
    expect(identifiersIn('ناقص: beam_width_m'), <String>['beam_width_m']);
    expect(identifiersIn('38 MPa · 0.20 kN/m2 · beta_p'), isEmpty);
    expect(identifiersIn('بند 4-3-2 · ص. 6-7 · ECP 203-2025'), isEmpty);
  });

  for (final bool arabic in <bool>[true, false]) {
    for (final String id in _ids()) {
      testWidgets('$id prints no storage key (${arabic ? 'ar' : 'en'})',
          (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        final AppState state = AppState(webFonts: false, isAr: arabic)..navId = id;
        addTearDown(state.dispose);
        // A project with a real gap list: the defect only shows where the app
        // says what it is waiting for, and an empty app has nothing to say.
        state.openProject(referenceProject(name: 'reference'));
        await tester.pumpWidget(AppScope(
          state: state,
          child: MaterialApp(
            theme: AppTheme.build(Brightness.light, isAr: arabic, webFonts: false),
            debugShowCheckedModeBanner: false,
            home: const AppShell(),
          ),
        ));
        await tester.pump(const Duration(milliseconds: 400));

        final List<String> found = <String>[];
        for (final Element e in find.byType(Text).evaluate()) {
          final Text w = e.widget as Text;
          final String? data = w.data ?? w.textSpan?.toPlainText();
          if (data == null) continue;
          found.addAll(identifiersIn(data));
        }
        expect(found, isEmpty,
            reason: '$id prints identifiers on the screen: ${found.toSet().join(", ")}');
      });
    }
  }
}
