// What the walls page says when a wall input is a number that is not one.
//
// Measured on 1abf35c4d before this file: 19 wall inputs, none refused by name.
// Six took the page down with `Unsupported operation: Infinity or NaN toInt` -
// and the page reached the screen with no text on it at all, which a reader sees
// as a screen still loading - and thirteen designed a wall on NaN, one of them
// printing `NaN kN` under the shear he is checking.
//
// Every case below asserts the same three things, because a refusal sentence
// alone does not prove the page survived: the build did not throw, there is
// text on the page, and the field is refused by name or shown as not entered.
// A `NaN` printed anywhere on the page fails the case.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/screens/walls/walls_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Project _fixture() {
  final Project p = Project(name: 'حائط');
  p.modules['slab'] = <String, dynamic>{'fcu': 35.0, 'fy': 400.0};
  p.modules['model'] = <String, dynamic>{
    'xSpans': <double>[4.0, 4.0, 4.0],
    'ySpans': <double>[4.0, 4.0],
    'storeyHeights': <double>[3.0],
    'floors': 1.0,
    'columnSideM': 0.4,
    'beamWidthM': 0.25,
    'slabThicknessM': 0.14,
  };
  p.modules['walls'] = <String, dynamic>{
    'rows': <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'W1',
        'x0': 0.0,
        'y0': 0.0,
        'x1': 4.0,
        'y1': 0.0,
        't': 200.0,
        'h': 3000.0,
        'level': 0,
      },
    ],
    'dc': 16.0,
    'ka': 0.8,
    'cbd': 0.85,
    'verticalBarMm': 12.0,
    'verticalSpacingMm': 200.0,
    'horizontalBarMm': 12.0,
    'horizontalSpacingMm': 200.0,
    'rhoPct': 0.25,
    'design': <String, dynamic>{
      'W1': <String, dynamic>{
        'lf': 2860.0,
        'k': 1.0,
        'support': 1.0,
        'bracing': 1.0,
      },
    },
    'loads': <String, dynamic>{
      'W1': <String, dynamic>{
        'qU': 300.0,
        'pu': 200.0,
        'm2': 150.0,
        'm1': 150.0,
        'seismic': true,
      },
    },
  };
  return p;
}

/// Every wall input the engine reads, and where it is kept.
const Map<String, List<String>> _inputs = <String, List<String>>{
  'slab.fcu': <String>['slab', 'fcu'],
  'slab.fy': <String>['slab', 'fy'],
  'walls.dc': <String>['walls', 'dc'],
  'walls.ka': <String>['walls', 'ka'],
  'walls.cbd': <String>['walls', 'cbd'],
  'walls.verticalBarMm': <String>['walls', 'verticalBarMm'],
  'walls.verticalSpacingMm': <String>['walls', 'verticalSpacingMm'],
  'walls.horizontalBarMm': <String>['walls', 'horizontalBarMm'],
  'walls.horizontalSpacingMm': <String>['walls', 'horizontalSpacingMm'],
  'walls.rhoPct': <String>['walls', 'rhoPct'],
  'design.W1.lf': <String>['walls', 'design', 'W1', 'lf'],
  'design.W1.k': <String>['walls', 'design', 'W1', 'k'],
  'design.W1.support': <String>['walls', 'design', 'W1', 'support'],
  'design.W1.bracing': <String>['walls', 'design', 'W1', 'bracing'],
  'loads.W1.qU': <String>['walls', 'loads', 'W1', 'qU'],
  'loads.W1.pu': <String>['walls', 'loads', 'W1', 'pu'],
  'loads.W1.m2': <String>['walls', 'loads', 'W1', 'm2'],
  'loads.W1.m1': <String>['walls', 'loads', 'W1', 'm1'],
};

void main() {
  testWidgets('the page says which wall field is not entered, and stays up', (
    WidgetTester t,
  ) async {
    for (final MapEntry<String, List<String>> e in _inputs.entries) {
      final Project p = _fixture();
      Map<String, dynamic> cur = p.modules;
      for (int i = 0; i < e.value.length - 1; i++) {
        cur = cur[e.value[i]] as Map<String, dynamic>;
      }
      cur[e.value.last] = double.nan;

      t.view.physicalSize = const Size(900, 2100);
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.reset);
      final AppState state = AppState(isAr: true, themeMode: ThemeMode.dark);
      addTearDown(state.dispose);
      state.openProject(p);
      await t.pumpWidget(
        AppScope(
          state: state,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
            builder: (BuildContext context, Widget? child) => Directionality(
              textDirection: TextDirection.rtl,
              child: child ?? const SizedBox.shrink(),
            ),
            home: const Scaffold(body: WallsScreen()),
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 300));

      // The page is a ListView and builds only what is on screen, so it is read
      // in passes: the row that says what a field is waiting for is often below
      // the fold, and a single pass would call the page silent.
      String clean(String s) => s.replaceAll(RegExp('[\u2066-\u2069]'), '').trim();
      final Set<String> texts = <String>{
        for (final Element el in find.byType(Text).evaluate())
          clean((el.widget as Text).data ?? ''),
      };
      for (int i = 0; i < 8; i++) {
        if (find.byType(ListView).evaluate().isEmpty) break;
        await t.drag(find.byType(ListView).first, const Offset(0, -700));
        await t.pump(const Duration(milliseconds: 120));
        texts.addAll(<String>[
          for (final Element el in find.byType(Text).evaluate())
            clean((el.widget as Text).data ?? ''),
        ]);
      }

      expect(
        t.takeException(),
        isNull,
        reason: '${e.key}: the page threw instead of saying what it waits for',
      );
      expect(
        texts,
        isNotEmpty,
        reason: '${e.key}: the page reached the screen with nothing on it',
      );
      expect(
        texts.where((String s) => s.contains('NaN')),
        isEmpty,
        reason: '${e.key}: a NaN is printed on the page',
      );
      expect(
        texts.any((String s) => s.contains('مش مدخل')),
        isTrue,
        reason: '${e.key}: no row names the field it is waiting for',
      );
    }
  });

  // The row's own thickness is not a NaN in the project: a wall row with no
  // thickness is read at the sheet's 250 mm start, so the page showed a wall
  // 250 mm thick that he never said was 250 mm thick, and the design ran on it.
  testWidgets('a wall row with no thickness is refused, not designed at 250', (
    WidgetTester t,
  ) async {
    t.view.physicalSize = const Size(900, 2100);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    final Project p = _fixture();
    final List<dynamic> rows = p.modules['walls']!['rows'] as List<dynamic>;
    (rows[0] as Map<String, dynamic>).remove('t');
    final AppState state = AppState(isAr: true, themeMode: ThemeMode.dark);
    addTearDown(state.dispose);
    state.openProject(p);
    await t.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
          builder: (BuildContext context, Widget? child) => Directionality(
            textDirection: TextDirection.rtl,
            child: child ?? const SizedBox.shrink(),
          ),
          home: const Scaffold(body: WallsScreen()),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 300));
    String clean(String s) => s.replaceAll(RegExp('[\u2066-\u2069]'), '').trim();
    final List<String> texts = <String>[
      for (final Element el in find.byType(Text).evaluate())
        clean((el.widget as Text).data ?? ''),
    ];
    expect(t.takeException(), isNull);
    expect(
      texts.any((String s) => s.contains('الحوائط مش محسوبة')),
      isTrue,
      reason: 'the wall was designed on a thickness nobody entered: $texts',
    );
    expect(
      texts.any((String s) => s.contains('السماكة مش محددة')),
      isTrue,
      reason: 'the refusal does not name the thickness',
    );
  });
}
