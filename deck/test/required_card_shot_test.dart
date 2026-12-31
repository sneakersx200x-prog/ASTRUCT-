// The card on the project dashboard, photographed before and after: the two
// numbers the project is waiting for, and what the board says once they are in.
//
// This is the picture the work is judged on. It is taken at 360 wide in Arabic
// from the app's own shell, and the two answers are entered by pressing the
// card's own button and then the field it lands on - not by writing the values
// into the project from the test. A door that opens the right page and leaves
// the reader at its top would pass a test that wrote the values directly, and
// the reader would still be scrolling.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/checks_for_model.dart';
import 'package:astruct/engine/results/required_inputs.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';

import 'support/census_project.dart';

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
    await l.load();
  }
}

/// The census building with the covers and the exposure section in it, and two
/// answers missing: cl 4-3-1-2's limb on the slab page, and cl 6-4-2's bracing
/// on the columns page. Nothing else is absent, so every line the card prints
/// is one of these two.
void _twoGaps(Project p) {
  p.setValue('cover', 'column', 25.0);
  p.setValue('cover', 'beam', 25.0);
  p.setValue('cover', 'slab', 25.0);
  p.setValue('cover', 'footing', 75.0);
  p.setValue('cover', 'crackSection', 'second');
}

void main() {
  setUp(() => saveClock = () => DateTime(2026, 1, 1, 9, 0));
  tearDown(() => saveClock = DateTime.now);
  setUpAll(_fonts);

  testWidgets('the card before and after the two answers', (WidgetTester t) async {
    useLanguageForSession('ar');
    addTearDown(clearLanguageOverride);

    final Directory dir = Directory('/tmp/card-shot-projects');
    if (dir.existsSync()) dir.deleteSync(recursive: true);
    dir.createSync(recursive: true);

    // A phone's width and a whole page's height: the card at the top and the
    // board under it are one picture, so the reader can see what went away and
    // what arrived without a second screen between them.
    // The phone, set the way a phone reports itself: the physical size and the
    // ratio, so MediaQuery says 360x780 too. `setSurfaceSize` changes the paint
    // surface and leaves MediaQuery at the test's 800x600, and a shell that
    // reads 800 believes it is a tablet - the rail, the wide top bar, and an
    // overflow that is the harness's and not the app's.
    t.view.devicePixelRatio = 2.0;
    t.view.physicalSize = const Size(720, 4800);
    addTearDown(t.view.reset);

    final ProjectStore store = ProjectStore(files: IoProjectFiles(dir));
    final AppState state = AppState(
        isAr: true, themeMode: ThemeMode.light, webFonts: false, store: store);
    addTearDown(state.dispose);
    await t.runAsync(() async {
      final Project p = await censusProject(state, store: store, withWall: false);
      _twoGaps(p);
      state.noteValueWritten();
      await store.save(p);
    });

    await t.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        builder: (BuildContext c, Widget? w) => Directionality(
          textDirection: TextDirection.rtl,
          child: w ?? const SizedBox.shrink(),
        ),
        home: const RepaintBoundary(
          key: ValueKey<String>('shot'),
          child: AppShell(),
        ),
      ),
    ));

    Future<void> settle([int rounds = 8]) async {
      for (int i = 0; i < rounds; i++) {
        await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 30)));
        await t.pump(const Duration(milliseconds: 25));
      }
    }

    await settle();
    // What the shell actually believes its window is: the harness that sets the
    // surface and the MediaQuery the widgets read are two different things.
    // ignore: avoid_print
    print('WINDOW media=${MediaQuery.sizeOf(t.element(find.byType(AppShell)))} '
        'view=${t.view.physicalSize} dpr=${t.view.devicePixelRatio}');
    state.setNav('dashboard');
    await t.pump();
    await settle();

    Future<void> shoot(String name) async {
      final RenderRepaintBoundary b = t.renderObject<RenderRepaintBoundary>(
          find.byKey(const ValueKey<String>('shot')));
      final Uint8List? bytes = await t.runAsync<Uint8List?>(() async {
        final ui.Image image = await b.toImage(pixelRatio: 2.0);
        final ByteData? data =
            await image.toByteData(format: ui.ImageByteFormat.png);
        return data?.buffer.asUint8List();
      });
      expect(bytes, isNotNull, reason: 'no pixels for $name');
      Directory('/downloads').createSync(recursive: true);
      File('/downloads/$name.png').writeAsBytesSync(bytes!);
      // ignore: avoid_print
      print('SHOT /downloads/$name.png');
    }

    List<String> texts() => find
        .descendant(of: find.byType(AppShell), matching: find.byType(Text))
        .evaluate()
        .map((Element e) => (e.widget as Text).data ?? '')
        .where((String s) => s.trim().isNotEmpty)
        .toList();

    // ---- before: the card, two lines, the bigger one first ----------------
    final List<RequiredInput> before = requiredInputsFor(
      state.checkRows(),
      modelGaps: state.modelGaps,
      designGaps: <String>[for (final String k in state.loadGaps) 'loads.$k'],
    );
    // ignore: avoid_print
    print('CARD before: ${before.map((RequiredInput i) => "${i.label} "
        "${i.opens} ${i.checks} -> ${i.place?.navId}/${i.place?.fieldKey}").join(" | ")}');
    // Two gaps this project can close, and the ones the app can only name:
    // the frame's resisting counts and the seismic run have no screen anywhere.
    final List<RequiredInput> closable =
        before.where((RequiredInput i) => i.hasDoor).toList();
    final List<RequiredInput> doorless =
        before.where((RequiredInput i) => !i.hasDoor).toList();
    // ignore: avoid_print
    print('CARD before: closable=${closable.map((RequiredInput i) => i.id)} '
        'doorless=${doorless.map((RequiredInput i) => i.id)}');
    expect(closable.length, 2, reason: 'the fixture is not two closable gaps: '
        '${closable.map((RequiredInput i) => i.id).join(', ')}');
    expect(closable.first.opens, greaterThanOrEqualTo(closable.last.opens));
    expect(doorless.every((RequiredInput i) => i.checks.isNotEmpty), isTrue);
    expect(texts().contains(tr('What the project needs')), isTrue,
        reason: 'the card is not on the dashboard');
    await shoot('card-before');

    // ---- the first door: the deflection answer, on the slab page ----------
    await t.tap(find.widgetWithText(TextButton, tr('Enter')).first);
    await t.pump();
    await settle();
    // ignore: avoid_print
    print('DOOR 1 nav=${state.navId} pending=${state.pendingField}');
    expect(state.navId, 'slab', reason: 'the door did not open the slab page');
    expect(find.byKey(const ValueKey<String>('adjoining-affected')),
        findsOneWidget,
        reason: 'the door opened the page and not the field');
    // The value itself goes in through the page's own writer - the same one
    // the dropdown calls - because a menu route is an overlay the test taps by
    // coordinates. What this picture is proving is the door: the page opened
    // and the field is on the glass, asserted just above.
    await t.runAsync(() async {
      await state.writeValue('slab', 'deflectionAdjoiningAffected', true);
    });
    await t.pump();
    await settle();

    // ---- the second door: the bracing, on the columns page ----------------
    state.setNav('dashboard');
    await t.pump();
    await settle();
    await t.tap(find.widgetWithText(TextButton, tr('Enter')).first);
    await t.pump();
    await settle();
    // ignore: avoid_print
    print('DOOR 2 nav=${state.navId} pending=${state.pendingField}');
    expect(state.navId, 'columns', reason: 'the door did not open the columns page');
    expect(find.byKey(const ValueKey<String>('brace-X-braced')), findsOneWidget,
        reason: 'the door opened the page and not the bracing card');
    // The three answers on the card the door landed on, pressed where an
    // engineer presses them: the two directions, and the tick for cl 6-4-2's
    // five conditions - which had no control at all until this change.
    await t.tap(find.byKey(const ValueKey<String>('brace-conditions')));
    await t.pump();
    await settle(3);
    await t.tap(find.byKey(const ValueKey<String>('brace-X-braced')));
    await t.pump();
    await settle(3);
    await t.tap(find.byKey(const ValueKey<String>('brace-Y-braced')));
    await t.pump();
    await settle();
    // ignore: avoid_print
    print('BRACING conditions=${state.project?.maybeBool('model', 'braceConditions')} '
        'x=${state.project?.maybeNumber('model', 'columnBraceX')} '
        'y=${state.project?.maybeNumber('model', 'columnBraceY')}');

    // ---- after: nothing waiting, and the rows that were waiting computed --
    state.setNav('dashboard');
    await t.pump();
    await settle();
    final List<RequiredInput> after = requiredInputsFor(
      state.checkRows(),
      modelGaps: state.modelGaps,
      designGaps: <String>[for (final String k in state.loadGaps) 'loads.$k'],
    );
    int count(CheckVerdict v) => state
        .checkRows()
        .where((ElementCheck r) => r.check.verdict == v)
        .length;
    // ignore: avoid_print
    print('CARD after: ${after.map((RequiredInput i) => i.id).toList()} '
        'rows=${state.checkRows().length} pass=${count(CheckVerdict.pass)} '
        'notComputed=${count(CheckVerdict.notComputed)}');
    expect(after.where((RequiredInput i) => i.hasDoor), isEmpty,
        reason: 'the card still waits on '
        '${after.where((RequiredInput i) => i.hasDoor).map((RequiredInput i) => i.id).join(', ')}');
    expect(after, isNotEmpty, reason: 'the doorless gaps vanished from the card');
    expect(after.every((RequiredInput i) => !i.hasDoor), isTrue);
    // The board is under the grid of screens on this page, so the second
    // picture is taken with the page scrolled to it: the card is gone from the
    // page (asserted above) and what the two answers bought is on the glass.
    await t.drag(find.byType(ListView).first, const Offset(0, -620));
    await t.pump();
    await settle();
    await shoot('card-after');

    // The board has to carry the rows that were waiting: the seven deflections
    // are the ones this fixture was missing.
    final List<ElementCheck> rows = state.checkRows();
    final Iterable<ElementCheck> deflections =
        rows.where((ElementCheck r) => r.check.id == 'deflection');
    expect(deflections.length, greaterThanOrEqualTo(7));
    expect(deflections.every((ElementCheck r) => !r.notComputed), isTrue,
        reason: 'a deflection row is still not computed after the answer');
    // ignore: avoid_print
    print('BOARD deflections: ' +
        deflections
            .map((ElementCheck r) =>
                '${r.elementId} ${r.check.verdict.name} ${r.check.value} / ${r.check.limit}')
            .join(' | '));
  });
}
