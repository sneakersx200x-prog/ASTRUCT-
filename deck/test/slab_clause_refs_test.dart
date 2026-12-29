// Every clause reference the slab page prints is isolated, so an Arabic
// paragraph cannot reverse it: a reversed clause number sends the engineer to a
// clause that does not exist.
//
//   flutter test test/slab_clause_refs_test.dart
@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';

Future<void> _fonts() async {
  const Map<String, String> faces = <String, String>{
    'Inter': 'assets/fonts/Inter.ttf',
    'IBM Plex Sans Arabic': 'assets/fonts/IBMPlexSansArabic-Regular.ttf',
    'Roboto': 'assets/fonts/Inter.ttf',
    'MaterialIcons': 'test/fixtures/fonts/MaterialIcons-Regular.otf',
  };
  for (final MapEntry<String, String> e in faces.entries) {
    final File f = File(e.value);
    if (!f.existsSync()) continue;
    final FontLoader l = FontLoader(e.key);
    l.addFont(Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())));
    if (e.key == 'Roboto') {
      final File ar = File('assets/fonts/IBMPlexSansArabic-Regular.ttf');
      if (ar.existsSync()) {
        l.addFont(Future<ByteData>.value(ByteData.sublistView(ar.readAsBytesSync())));
      }
    }
    await l.load();
  }
}

String ar(String en) => translations[en] ?? en;

/// A clause number: three or more dash-separated parts, digits, and an optional
/// letter for the item. 6-2-1-3-4-a and 6-2-2-2 both answer; 200 mm does not.
final RegExp _clause = RegExp(r'\d+(?:-\d+){2,}(?:-[a-z])?');

void main() {
  setUpAll(_fonts);

  testWidgets('every clause reference on the slab page is isolated',
      (WidgetTester t) async {
    final Directory dir = Directory('/tmp/refs-projects');
    if (dir.existsSync()) dir.deleteSync(recursive: true);
    dir.createSync(recursive: true);

    t.view.physicalSize = const Size(360, 1500);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);

    final ProjectStore store = ProjectStore(files: IoProjectFiles(dir));
    final AppState state = AppState(
      isAr: true,
      themeMode: ThemeMode.light,
      webFonts: false,
      store: store,
    )..navId = 'projects';
    addTearDown(state.dispose);

    await t.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        home: const AppShell(),
      ),
    ));
    await t.pump(const Duration(milliseconds: 500));

    Future<void> realWait([int rounds = 8]) async {
      for (int i = 0; i < rounds; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
        await t.pump(const Duration(milliseconds: 20));
      }
    }

    await t.tap(find.text(ar('New project')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await t.enterText(find.byType(TextField).first, 'بنود');
    await t.pump();
    await t.tap(find.text(ar('Create')));
    await t.pump();
    await realWait(30);
    await t.pump(const Duration(milliseconds: 400));
    if (state.project == null) {
      await t.tap(find.text('بنود').first);
      await t.pump();
      await realWait();
    }
    state.setNav('slab');
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await realWait();

    await t.tap(find.byKey(const ValueKey<String>('slab-type-1')));
    await t.pump();
    await realWait(4);
    for (final MapEntry<String, String> e in <String, String>{
      'fcu': '30',
      'fy': '420',
      'cover': '25',
      'barDia': '12',
      'thickness': '140',
      'spanM': '4.0',
      'otherSpanM': '5.0',
      'wu': '12.5',
      'wDead': '7.0',
      'wLive': '4.0',
      'ribSpacingMm': '500',
      'ribWidthMm': '120',
      'toppingMm': '60',
      'ribDepthMm': '300',
      'toppingBarMm': '10',
    }.entries) {
      final Finder f = find.byKey(ValueKey<String>(e.key));
      if (f.evaluate().isEmpty) continue;
      await t.enterText(f.first, e.value);
      await t.pump();
      await realWait(3);
    }

    // A ListView builds what it shows: the page is read top to bottom, and the
    // words are collected at each stop.
    List<String> visible() => find
        .descendant(of: find.byType(AppShell), matching: find.byType(Text))
        .evaluate()
        .map((Element e) => (e.widget as Text).data ?? '')
        .where((String s) => s.isNotEmpty)
        .toList();
    final List<String> texts = <String>[...visible()];
    for (int i = 0; i < 6; i++) {
      await t.drag(find.byType(ListView).first, const Offset(0, -400));
      await t.pump();
      await realWait(2);
      texts.addAll(visible());
    }

    final List<String> refs = <String>[];
    final List<String> bare = <String>[];
    for (final String s in texts) {
      for (final RegExpMatch m in _clause.allMatches(s)) {
        refs.add(m.group(0)!);
        final int at = m.start;
        final bool wrapped = at > 0 &&
            m.end < s.length &&
            s[at - 1] == '\u2066' &&
            s[m.end] == '\u2069';
        if (!wrapped) bare.add('${m.group(0)} in «$s»');
      }
    }
    // ignore: avoid_print
    print('REFS n=${texts.length} tail=${texts.length > 12 ? texts.sublist(texts.length - 12) : texts}');
    // ignore: avoid_print
    print('REFS found=${refs.toSet().toList()} bare=$bare');
    expect(refs, isNotEmpty, reason: 'the page prints no clause reference at all');
    expect(bare, isEmpty,
        reason: 'these references are not isolated, so an Arabic paragraph can '
            'reverse them: $bare');
  });
}
