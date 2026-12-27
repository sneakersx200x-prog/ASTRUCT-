// The empty pages are a work map, and a work map that is not checked rots.
//
// Each of these pages says what is already in the repo and what is still
// missing. Three things can go wrong without a sound: a path can be moved and
// the page keeps pointing at it, a sentence can be typed in English only and
// the Arabic screen shows it as it is, and a page can be left with the generic
// sentence because a placeholder is expected to say nothing useful.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/models.dart';
import 'package:astruct/data/module_status.dart';
import 'package:astruct/data/nav_items.dart';
import 'package:astruct/engine/input/text/l10n.dart' show translations;
import 'package:astruct/screens/placeholder_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

/// The nav ids whose page is the placeholder today.
///
/// `slabs` is in this list on this branch and not on `deck-main`: the solid
/// slab screen exists there and not here. The entry is written for the branch
/// it ships on, and a page that never shows costs nothing.
const List<String> _placeholderIds = <String>[
  'layout',
  'loads',
  'slabs',
  'beams',
  'columns',
  'footings',
  'boq',
  'mix',
  'reports',
  'tables',
];

const String _genericEn =
    'This module screen is the next step. Cards, charts and tokens from the '
    'dashboard are reusable here.';

void main() {
  test('every page that falls to the placeholder says what it waits for', () {
    final Set<String> ids = Nav.all.map((NavItem i) => i.id).toSet();

    expect(
      ids.containsAll(_placeholderIds),
      isTrue,
      reason:
          'an id here is not in the nav any more, so its sentence is written '
          'for a page nobody can open: '
          '${_placeholderIds.where((String id) => !ids.contains(id)).toList()}',
    );

    final List<String> silent = _placeholderIds
        .where((String id) => !moduleStatus.containsKey(id))
        .toList();
    expect(
      silent,
      isEmpty,
      reason:
          'these pages still show the generic sentence, so the reader is not '
          'told whether the engine or the screen is the missing half: $silent',
    );
  });

  test('no page claims a file the repo does not hold', () {
    final List<String> problems = <String>[];
    moduleStatus.forEach((String id, ModuleStatus s) {
      if (s.evidence.isEmpty) {
        problems.add('$id: the sentence rests on no file at all');
      }
      for (final String path in s.evidence) {
        if (FileSystemEntity.typeSync(path) == FileSystemEntityType.notFound) {
          problems.add('$id: $path is not in the repo');
        }
      }
    });
    expect(
      problems,
      isEmpty,
      reason:
          'a page that says the engine is there, about a file that has moved, '
          'sends the reader looking for something that is not where the page '
          'said.\n${problems.join('\n')}',
    );
  });

  test('every sentence on a page is a dictionary key with Arabic in it', () {
    final List<String> problems = <String>[];
    void check(String where, String en) {
      final String? ar = translations[en];
      if (ar == null) {
        problems.add(
          '$where: not a key of l10n.dart, so an Arabic screen shows this '
          'English sentence as it is:\n    $en',
        );
      } else if (ar == en) {
        problems.add('$where: the dictionary maps this sentence to itself');
      }
      if (en == _genericEn) {
        problems.add('$where: this is the sentence the map exists to replace');
      }
    }

    moduleStatus.forEach((String id, ModuleStatus s) {
      check('$id.exists', s.exists);
      check('$id.missing', s.missing);
    });
    check('label', 'Still missing');

    expect(problems, isEmpty, reason: problems.join('\n'));
  });

  testWidgets('the page shows what the module waits for', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      AppScope(
        state: AppState(webFonts: false),
        child: MaterialApp(
          theme: AppTheme.build(Brightness.light, isAr: false),
          home: Scaffold(body: PlaceholderScreen(item: Nav.byId('beams'))),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.textContaining('The beam engine is in the repo'),
      findsOneWidget,
    );
    expect(find.text('Still missing'), findsOneWidget);
    expect(find.textContaining('The screen: the section'), findsOneWidget);
    expect(
      find.textContaining('This module screen is the next step'),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('an Arabic screen reads Arabic, not the English key', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      AppScope(
        state: AppState(webFonts: false, isAr: true),
        child: MaterialApp(
          theme: AppTheme.build(Brightness.light, isAr: true),
          home: Scaffold(body: PlaceholderScreen(item: Nav.byId('beams'))),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('الناقص'), findsOneWidget);
    expect(
      find.textContaining('محرك الكمرات موجود'),
      findsOneWidget,
    );
    expect(find.textContaining('The beam engine is in the repo'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a page with no entry still says something', (
    WidgetTester tester,
  ) async {
    // The fallback is not dead code: an id that is added to the nav without a
    // sentence lands here, and it has to read as a page, not as a blank.
    const NavItem unknown = NavItem(
      'nothing',
      Icons.help_outline,
      'Nothing',
      'لا شيء',
    );
    await tester.pumpWidget(
      AppScope(
        state: AppState(webFonts: false),
        child: MaterialApp(
          theme: AppTheme.build(Brightness.light, isAr: false),
          home: const Scaffold(body: PlaceholderScreen(item: unknown)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.textContaining('This module screen is the next step'),
      findsOneWidget,
    );
    expect(find.text('Still missing'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
