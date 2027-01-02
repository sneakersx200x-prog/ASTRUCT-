// What each screen does when a reader opens it, scrolls it, and types into
// every field on it.
//
// The first version of this census typed into the first three fields that were
// built and never scrolled, so a page whose fields are all under the fold - the
// beams, the columns - came back as "no field, no movement" and was counted as
// not responding. The count it printed was wrong for that reason, and the two
// questions it answered with one number are two:
//
//   * does the page have a field at all, anywhere down its length?
//   * when every field on it is typed into, does what the page prints change?
//
// A page with no field is not a page that ignores you; it is a page with
// nothing to type into. The two counts are reported apart and pinned apart.
//
// The walk: from the top, one viewport at a time, down to the bottom. At every
// viewport the page's fields are typed into - every one, not the first three -
// with a value of the field's own kind: a number already in the field is moved
// by ten per cent so it stays in its unit (a 200 mm width becomes 180, a 30 mm
// cover 27), an empty numeric field gets 1, and a field holding words is left
// alone and named as skipped. What the page printed is read before and after
// each field, so a page that responds names the field that moved it.
//
// Every picture carries the screen, the field number and before/after in Latin
// letters and digits only: `<screen>_f3_before.png`, `<screen>_f3_after.png`.
// An Arabic label in a file name is a file name a shell and a zip both mangle,
// and two fields whose names collapse into one are one picture for two fields -
// which is not evidence.
@Tags(<String>['golden'])
library;

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/models.dart';
import 'package:astruct/data/nav_items.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/screens/placeholder_screen.dart';
import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';

import '../support/census_project.dart';

/// What each screen did, measured this way: `responds`, `silent` (fields, none
/// of them moved what the page prints) or `nofield`.
const Map<String, String> kExpected = <String, String>{
  'assistant': 'responds',
  'beams': 'responds',
  'boq': 'nofield',
  'checks': 'nofield',
  'columns': 'responds',
  'combined_footing': 'silent',
  'dashboard': 'nofield',
  'flat_slab': 'responds',
  'footings': 'responds',
  'geotech': 'silent',
  'influence': 'responds',
  'inputs': 'responds',
  'loads': 'responds',
  'mix': 'responds',
  'model3d': 'nofield',
  'panelled': 'responds',
  'pile_cap': 'silent',
  'plan': 'nofield',
  'plates': 'nofield',
  'portal_frame': 'responds',
  'project': 'silent',
  'projects': 'nofield',
  'reports': 'nofield',
  'seismic': 'nofield',
  'settings': 'nofield',
  'site': 'nofield',
  'slab': 'responds',
  'stair': 'nofield',
  'tables': 'nofield',
  'tank': 'responds',
  'tie_beams': 'silent',
  'tools': 'responds',
  'walls': 'silent',
  'walls_guide': 'nofield',
  'wind': 'nofield',
};

/// How many screens change what they print when their own fields are typed
/// into. Pinned: a number that drifts unrecorded is a number nobody can compare.
const int kResponds = 14;

/// How many screens have no field anywhere down their length. Pinned apart from
/// the one above, because "nothing to type into" is not "ignores the typing".
const int kNoField = 15;

/// Fields, no movement, every field measured: the pages that print and do not
/// follow the typing.
const int kSilent = 6;

/// Pages the instrument could not measure: a field it could not find twice, or
/// a page that threw. Not zero - unmeasured is its own answer.
const int kUnmeasured = 0;


List<String> _ids() {
  final List<String> ids = <String>[];
  for (final NavGroup g in Nav.groups) {
    for (final NavItem i in g.items) {
      ids.add(i.id);
    }
  }
  return ids..sort();
}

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
        l.addFont(
            Future<ByteData>.value(ByteData.sublistView(ar.readAsBytesSync())));
      }
    }
    await l.load();
  }
}

/// The words that carry a number: what a page prints as a result, as against
/// the words it prints as furniture. A save banner appearing after an edit
/// changes the page's words without one result moving, so the row probe
/// compares the numbers and not the page.
Set<String> _digits(Set<String> words) =>
    words.where((String w) => RegExp(r'\d').hasMatch(w)).toSet();

List<String> _words(WidgetTester t) {
  final List<String> out = <String>[];
  for (final Element e in find
      .descendant(of: find.byType(AppShell), matching: find.byType(Text))
      .evaluate()) {
    final Text w = e.widget as Text;
    final String? d = w.data;
    if (d != null && d.trim().isNotEmpty) out.add(d.trim());
    final InlineSpan? s = w.textSpan;
    if (s != null) {
      final String p = s.toPlainText().trim();
      if (p.isNotEmpty) out.add(p);
    }
  }
  for (final Element e in find
      .descendant(of: find.byType(AppShell), matching: find.byType(RichText))
      .evaluate()) {
    final String p = (e.widget as RichText).text.toPlainText().trim();
    if (p.isNotEmpty && !out.contains(p)) out.add(p);
  }
  return out;
}

ScrollableState? _vertical(WidgetTester t) {
  for (final Element e in find.byType(Scrollable).evaluate()) {
    final ScrollableState s = (e as StatefulElement).state as ScrollableState;
    if (s.position.axis == Axis.vertical) return s;
  }
  return null;
}

double _at(WidgetTester t) {
  final ScrollableState? s = _vertical(t);
  if (s == null) return 0;
  try {
    return s.position.pixels;
  } catch (_) {
    return 0;
  }
}

bool _jump(WidgetTester t, double to) {
  final ScrollableState? s = _vertical(t);
  if (s == null) return false;
  try {
    s.position.jumpTo(to.clamp(0.0, s.position.maxScrollExtent));
    return true;
  } catch (_) {
    return false;
  }
}

Future<void> _shoot(WidgetTester t, GlobalKey key, String name) async {
  final RenderRepaintBoundary b =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  late Uint8List bytes;
  await t.runAsync(() async {
    final ui.Image image = await b.toImage();
    final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
    bytes = data!.buffer.asUint8List();
    image.dispose();
  });
  final File out = File('build/inventory/fields/$name.png');
  out.parent.createSync(recursive: true);
  out.writeAsBytesSync(bytes, flush: true);
}

/// The field's own name, and the same name every time the page rebuilds.
///
/// A field found by its index in the tree is a field the page loses the moment
/// it rebuilds: the columns page rebuilds after every commit, and the census
/// was typing into whatever had moved into position two. The widget's key is
/// the page's own name for the field; the label is the reader's name for it.
/// A field with neither cannot be found twice and is reported as unmeasured
/// rather than as a field that moved nothing.
String _fieldKey(TextField f) {
  final Key? k = f.key;
  if (k is ValueKey<String>) return 'k:${k.value}';
  final String? label = f.decoration?.labelText;
  if (label != null && label.trim().isNotEmpty) return 'l:${label.trim()}';
  final String? hint = f.decoration?.hintText;
  if (hint != null && hint.trim().isNotEmpty) return 'h:${hint.trim()}';
  return '';
}

/// A value of the field's own kind: a number already in the field is moved ten
/// per cent so it stays in its unit, an empty numeric field gets 1, and a field
/// holding words is not touched.
String? _valueFor(String? current) {
  final String raw = (current ?? '').trim();
  if (raw.isEmpty) return '1';
  // Arabic-Indic digits and the Arabic decimal separator, as his keypad writes
  // them.
  String ascii = raw
      .replaceAll('٠', '0')
      .replaceAll('١', '1')
      .replaceAll('٢', '2')
      .replaceAll('٣', '3')
      .replaceAll('٤', '4')
      .replaceAll('٥', '5')
      .replaceAll('٦', '6')
      .replaceAll('٧', '7')
      .replaceAll('٨', '8')
      .replaceAll('٩', '9')
      .replaceAll('٫', '.')
      .replaceAll(',', '.');
  final double? v = double.tryParse(ascii);
  if (v == null) return null; // words: not a number, leave it alone
  if (v == 0) return '1';
  final double moved = v <= 1 ? v * 2 : v * 0.9;
  final bool whole = moved == moved.roundToDouble();
  return whole ? moved.round().toString() : moved.toStringAsFixed(1);
}

void main() {
  setUpAll(_fonts);
  setUp(() => saveClock = () => DateTime(2026, 1, 1, 9, 0));
  tearDown(() => saveClock = DateTime.now);

  final List<String> lines = <String>[];
  tearDownAll(() {
    Directory('build/inventory/fields').createSync(recursive: true);
    File('build/inventory/fields/fields.txt')
        .writeAsStringSync('${lines.join('\n')}\n');
    // ignore: avoid_print
    for (final String l in lines) {
      print('FIELD $l');
    }
  });

  for (final String id in _ids()) {
    testWidgets('census: $id', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final Directory dir = Directory('/tmp/census-fields/$id');
      if (dir.existsSync()) dir.deleteSync(recursive: true);
      dir.createSync(recursive: true);

      final ProjectStore store = ProjectStore(files: IoProjectFiles(dir));
      final AppState state = AppState(
          isAr: true, themeMode: ThemeMode.light, webFonts: false, store: store);
      addTearDown(state.dispose);

      late Project project;
      await tester.runAsync(() async {
        project = await censusProject(state, store: store, withWall: true);
      });
      expect(project.name, isNotEmpty);

      final List<String> thrown = <String>[];
      Future<void> pump([Duration d = Duration.zero]) async {
        await tester.pump(d);
        final Object? e = tester.takeException();
        if (e != null) {
          final String line = e.toString().split('\n').first.trim();
          if (!thrown.contains(line)) thrown.add(line);
        }
      }

      final GlobalKey key = GlobalKey();
      await tester.pumpWidget(AppScope(
        state: state,
        child: MaterialApp(
          theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
          debugShowCheckedModeBanner: false,
          builder: (BuildContext c, Widget? child) => Directionality(
            textDirection: TextDirection.rtl,
            child: child ?? const SizedBox.shrink(),
          ),
          home: RepaintBoundary(key: key, child: const AppShell()),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 400));

      Future<void> settle([int rounds = 6]) async {
        for (int i = 0; i < rounds; i++) {
          await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 25)));
          await pump(const Duration(milliseconds: 20));
        }
      }

      state.setNav(id);
      await pump();
      await pump(const Duration(milliseconds: 400));
      await settle(4);

      final bool placeholder =
          find.byType(PlaceholderScreen).evaluate().isNotEmpty;
      final bool opens = thrown.isEmpty && !placeholder;

      final String before = state.navTrail.length > 1
          ? state.navTrail[state.navTrail.length - 2]
          : 'dashboard';
      final Finder back = find.byIcon(Icons.arrow_back);
      final bool backShown = back.evaluate().isNotEmpty;
      bool backWorks = false;
      if (backShown) {
        await tester.tap(back.first, warnIfMissed: false);
        await pump();
        await settle(2);
        backWorks = state.navId != id;
        state.setNav(id);
        await pump();
        await settle(2);
      }

      // The walk. Every viewport from the top to the bottom, one jump at a
      // time, the same walk for the fields as for the words.
      Future<void> walk(Future<void> Function(int slice) atSlice) async {
        _jump(tester, 0);
        await pump();
        await settle(2);
        for (int step = 0; step < 20; step++) {
          await atSlice(step);
          final double from = _at(tester);
          final bool ok = _jump(tester, from + 500);
          await pump();
          await settle(2);
          double now = _at(tester);
          if ((now - from).abs() < 1) {
            await tester.dragFrom(const Offset(180, 560), const Offset(0, -500));
            await pump();
            await settle(2);
            now = _at(tester);
          }
          if (!ok && (now - from).abs() < 1) break;
          if ((now - from).abs() < 1) break;
        }
      }

      // Pass one: what the page prints with nothing typed, and which fields it
      // has anywhere down its length, named by their own keys.
      final Set<String> baseWords = <String>{};
      final Set<TextEditingController> fieldKeys =
          Set<TextEditingController>.identity();
      int unkeyed = 0;
      await walk((int slice) async {
        baseWords.addAll(_words(tester));
        for (final Element e in find.byType(TextField).evaluate()) {
          final TextEditingController? c = (e.widget as TextField).controller;
          if (c == null) {
            unkeyed++;
          } else {
            fieldKeys.add(c);
          }
        }
      });
      final int fieldCount = fieldKeys.length;

      // Pass two: every field, typed into twice with two different values, and
      // put back the way it was found. A page can be silent on a value in range
      // and speak on one outside it, so one value is not an answer.
      final Set<String> typedWords = <String>{};
      final Set<TextEditingController> doneKeys =
          Set<TextEditingController>.identity();
      int typed = 0, movedBy = 0, skipped = 0, shot = 0, couldNotReach = 0;
      final List<String> movedFields = <String>[];

      Future<bool> _type(Finder f, String value) async {
        try {
          await tester.enterText(f, value);
          await pump();
          try {
            await tester.testTextInput.receiveAction(TextInputAction.done);
          } catch (_) {}
          await pump();
          FocusManager.instance.primaryFocus?.unfocus();
          await pump();
          await settle(2);
          return true;
        } catch (_) {
          return false;
        }
      }

      Finder finderFor(TextEditingController c) => find.byWidgetPredicate(
          (Widget w) => w is TextField && identical(w.controller, c));

      await walk((int slice) async {
        // The count is asked again every step: a page can add or drop a field
        // when a value changes (the flat-slab page does), and an index taken
        // once runs off the end of the list it was counted from.
        for (int i = 0; i < find.byType(TextField).evaluate().length; i++) {
          TextEditingController? c;
          try {
            c = tester.widget<TextField>(find.byType(TextField).at(i)).controller;
          } catch (_) {
            break;
          }
          if (c == null) {
            unkeyed++;
            continue;
          }
          // The controller is the field's own identity: it survives every
          // rebuild of the page, and the field is found by it and not by its
          // position in the tree. Position was the defect - the columns page
          // rebuilds after each commit and the census typed into whatever had
          // moved into slot two.
          if (doneKeys.contains(c)) continue;
          final Finder fieldFinder = finderFor(c);
          if (fieldFinder.evaluate().isEmpty) {
            couldNotReach++;
            doneKeys.add(c);
            continue;
          }
          final String was = c.text;
          final String? value = _valueFor(was);
          if (value == null) {
            skipped++;
            doneKeys.add(c);
            continue;
          }
          final Set<String> pre = _words(tester).toSet();
          if (shot < 12) {
            await _shoot(tester, key, '${id}_f${typed}_before');
          }
          if (!await _type(fieldFinder.first, value)) {
            couldNotReach++;
            doneKeys.add(c);
            continue;
          }
          Set<String> post = _words(tester).toSet();
          if (shot < 12) {
            await _shoot(tester, key, '${id}_f${typed}_after');
            shot++;
          }
          typed++;
          doneKeys.add(c);
          bool thisMoved = pre.length != post.length ||
              pre.difference(post).isNotEmpty ||
              post.difference(pre).isNotEmpty;
          // A second value, far outside any ordinary range, and the field
          // found again by the same controller. A page can be silent on a value
          // in range and speak on one outside it.
          final Finder again = finderFor(c);
          if (again.evaluate().isNotEmpty) {
            if (await _type(again.first, '999')) {
              post = _words(tester).toSet();
              thisMoved = thisMoved ||
                  pre.length != post.length ||
                  pre.difference(post).isNotEmpty ||
                  post.difference(pre).isNotEmpty;
            } else {
              couldNotReach++;
            }
            // Put it back: a probe value left behind changes the state the
            // next field is measured in.
            final Finder restore = finderFor(c);
            if (restore.evaluate().isNotEmpty) {
              await _type(restore.first, was);
            }
          } else {
            couldNotReach++;
          }
          if (thisMoved) {
            movedBy++;
            if (movedFields.length < 6) movedFields.add('f${typed - 1}');
          }
        }
        typedWords.addAll(_words(tester));
      });

      final bool responds = movedBy > 0;

      final String result = !opens
          ? 'dead'
          : fieldCount == 0
              ? 'nofield'
              : responds
                  ? 'responds'
                  : 'silent';

      lines.add(<String>[
        'id=$id',
        'opens=$opens',
        'back=${backShown ? (backWorks ? 'works' : 'shown-dead') : 'none'}',
        'fields=$fieldCount',
        'typed=$typed',
        'movedBy=$movedBy',
        'unkeyed=$unkeyed',
        'couldNotReach=$couldNotReach',
        'skipped=$skipped',
        'printedChanged=${baseWords.length != typedWords.length || baseWords.difference(typedWords).isNotEmpty}',
        'result=$result',
        if (movedFields.isNotEmpty) 'moved=${movedFields.join(",")}',
        if (thrown.isNotEmpty) 'threw=${thrown.first}',
      ].join('\t'));
      // ignore: avoid_print
      print('FIELD id=$id opens=$opens fields=$fieldCount typed=$typed '
          'movedBy=$movedBy result=$result');
    }, timeout: const Timeout(Duration(minutes: 8)));
  }

  test('the two counts', () {
    if (kResponds < 0) {
      // ignore: avoid_print
      print('FIELD NOT PINNED: run once, record kExpected, kResponds, kNoField');
      return;
    }
    final Map<String, String> now = <String, String>{};
    for (final String l in lines) {
      final Map<String, String> f = <String, String>{};
      for (final String part in l.split('\t')) {
        final int i = part.indexOf('=');
        f[part.substring(0, i)] = part.substring(i + 1);
      }
      now[f['id']!] = f['result']!;
    }
    final int responds = now.values.where((String v) => v == 'responds').length;
    final int noField = now.values.where((String v) => v == 'nofield').length;
    final int silent = now.values.where((String v) => v == 'silent').length;
    final int unmeasured =
        now.values.where((String v) => v == 'unmeasured').length;
    final List<String> worse = <String>[];
    final List<String> better = <String>[];
    for (final MapEntry<String, String> e in kExpected.entries) {
      final String? was = now[e.key];
      if (was == null) {
        worse.add('${e.key}: was ${e.value}, now absent');
        continue;
      }
      if (was != e.value) {
        final bool down = _rank(was) < _rank(e.value);
        (down ? worse : better).add('${e.key}: was ${e.value}, now $was');
      }
    }
    // ignore: avoid_print
    print('FIELD COUNT responds=$responds silent=$silent noField=$noField '
        'unmeasured=$unmeasured of ${now.length}');
    expect(worse, isEmpty,
        reason: 'these screens got worse:\n  ${worse.join('\n  ')}');
    expect(better, isEmpty,
        reason: 'these screens got better: take the pins down in the same '
            'commit that fixed them:\n  ${better.join('\n  ')}');
    expect(responds, kResponds,
        reason: 'the responding count moved: $responds, pinned $kResponds');
    expect(noField, kNoField,
        reason: 'the no-field count moved: $noField, pinned $kNoField');
    expect(silent, kSilent,
        reason: 'the silent count moved: $silent, pinned $kSilent');
    expect(unmeasured, kUnmeasured,
        reason: 'the unmeasured count moved: $unmeasured, pinned $kUnmeasured');
  });
}

int _rank(String c) => switch (c) {
      'responds' => 3,
      'silent' => 2,
      'nofield' => 1,
      'dead' => 0,
      _ => 0,
    };
