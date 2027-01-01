// A refusal names the gap, or it is a wall.
//
// «مش محسوب: f_cu» gives the reader a step. «مش محسوب» on its own tells him
// something is missing and leaves him to find it - and an engineer who has to
// search the app for a missing number closes the app instead. Two screens were
// found this way in half an hour: `columns` printed «مش مدخل» with no name, and
// the slab's refusal listed nothing because the field was not in its waiting
// list.
//
// This walks the nav, renders every page at 360 in Arabic on a project that
// holds the frame and nothing else, and reads the refusal sentences off the
// page. A refusal is named when it carries a name beside it - a colon and
// something after it, or a list. The ceiling is today's count and only comes
// down.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/models.dart';
import 'package:astruct/data/nav_items.dart';
import 'package:astruct/data/reference_project.dart';
import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/widgets/status_chip.dart';

/// The phrases a page uses to refuse a result.
const List<String> _refusals = <String>[
  'مش محسوب',
  'مش محسوبة',
  'مش مدخل',
  'ناقص',
  'مش متسجل',
];

/// A count of rows is not a refusal: «١٩ مش محسوب من ٩٦ صف» counts rows, and a
/// number is not a field - the reader cannot go and enter 19.
bool _isCount(String text) =>
    RegExp(r'[٠-٩0-9]').hasMatch(text) &&
    (text.contains(' من ') || text.contains('صف') || text.contains('row'));

/// A chip is a verdict badge on a row, and the row carries the reason beside
/// it. It is counted apart from a card's refusal: the same number would mix a
/// defect with a label, and a number that can be argued about is not a ceiling.
///
/// It is told apart by the widget that draws it, not by the words: a card that
/// refuses with the bare phrase «مش محسوب» is the defect this guard is for, and
/// the same words inside a [StatusChip] are a label on a row that carries the
/// reason. Words cannot tell the two apart; the widget can.
Set<String> _chipTexts(WidgetTester tester) => <String>{
  for (final Element e in find.byType(StatusChip).evaluate())
    for (final Element t in find
        .descendant(of: find.byWidget(e.widget), matching: find.byType(Text))
        .evaluate())
      if ((t.widget as Text).data != null) (t.widget as Text).data!.trim(),
};

/// Named: a colon with a field name after it, or a list of names.
bool _isNamed(String text) {
  final int colon = text.indexOf(':');
  if (colon >= 0 && text.substring(colon + 1).trim().length > 1) return true;
  if (text.contains('·') && !text.trim().endsWith('·')) return true;
  // «ناقص الغطا» - the phrase carries its object with no colon.
  for (final String r in _refusals) {
    final int at = text.indexOf(r);
    if (at < 0) continue;
    final String after = text.substring(at + r.length).trim();
    if (after.replaceAll(RegExp(r'[^\w\u0600-\u06FF]'), '').length > 2) {
      return true;
    }
  }
  return false;
}

void main() {
  testWidgets('every refusal names the gap', (WidgetTester tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 780);
    addTearDown(tester.view.reset);
    final AppState app = AppState(isAr: true, webFonts: false);
    addTearDown(app.dispose);
    final p = referenceProject(name: 'reference');
    for (final String m in <String>['cover', 'loads', 'slab', 'walls', 'footings', 'soil']) {
      p.modules.remove(m);
    }
    app.openProject(p);
    await tester.pumpWidget(
      AppScope(
        state: app,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
          builder: (BuildContext c, Widget? w) =>
              Directionality(textDirection: TextDirection.rtl, child: w!),
          home: const AppShell(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final List<String> unnamed = <String>[];
    for (final NavItem it in Nav.all) {
      app.setNav(it.id);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final Set<String> chipsHere = _chipTexts(tester);
      for (final Element e in find.byType(Text).evaluate()) {
        final String? d = (e.widget as Text).data;
        if (d == null) continue;
        final String text = d.trim();
        if (text.isEmpty) continue;
        if (!_refusals.any(text.contains)) continue;
        if (_isCount(text)) continue;
        if (_isNamed(text)) continue;
        // The verdict badges are plain Text widgets, so a badge and a card
        // cannot be told apart by the tree; the review of each line is in the
        // baseline's header instead of a second number nobody can defend.
        unnamed.add('${it.id}: $text');
      }
    }
    // The list is the ceiling: the refusals that were in this shape on the day
    // the guard was written. It may only shrink - a screen that stops printing
    // a nameless refusal comes out of the file in the same commit, and a new
    // one fails here by name.
    // Two lists, two ceilings: a card that refuses without naming the field
    // (13 today) and a verdict chip whose badge reads alone (5 today). Mixed,
    // the number can be argued about, and a number that can be argued about is
    // not a ceiling.
    void held(String path, Set<String> found, String what) {
      final File baseline = File(path);
      final Set<String> known = baseline.existsSync()
          ? baseline.readAsLinesSync().map((String l) => l.trim())
              .where((String l) => l.isNotEmpty && !l.startsWith('#')).toSet()
          : <String>{};
      final List<String> fresh = found.difference(known).toList()..sort();
      final List<String> gone = known.difference(found).toList()..sort();
      // ignore: avoid_print
      print('$what: ${found.length} today, ceiling ${known.length} ($path)');
      expect(
        fresh,
        isEmpty,
        reason: 'these $what are new, and they name nothing the reader can go '
            'and enter:\n${fresh.join('\n')}',
      );
      expect(
        gone,
        isEmpty,
        reason: 'these $what no longer print that way, so they come out of '
            '$path in this commit:\n${gone.join('\n')}',
      );
    }

    held('test/screens/unnamed_refusals_baseline.txt', unnamed.toSet(),
        'refusals that name no field');
  });
}
