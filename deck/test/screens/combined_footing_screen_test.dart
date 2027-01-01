// The combined footing screen: the input is the project's, and a number nobody
// entered is named rather than filled.
//
// The engine was complete and unreachable - `CombinedFootingDesign.tryFrom` had
// no caller in `lib` and the input had no project module - so this file holds
// the two things that were missing:
//
//   the numbers survive the page: every edit is written to `combinedFooting`,
//   and reading the project back gives the same input;
//   the six the project must state - the two dead loads, the bearing pressure,
//   the soil modulus and the two grades - come back null when nobody typed
//   them, so the design refuses and the screen names them. E_soil decides
//   whether the footing is analysed as rigid or flexible: a default there is an
//   assumption a man builds from.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/foundation/combined_footing_engine.dart';
import 'package:astruct/engine/input/project/combined_footing_input.dart';
import 'package:astruct/engine/input/project/combined_footing_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/painters/combined_footing_sketch_painter.dart';
import 'package:astruct/screens/foundation/combined_footing_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/theme/field_text.dart';

class _MemoryFiles implements ProjectFiles {
  final Map<String, String> held = <String, String>{};
  @override
  String get path => '(memory)';
  @override
  Future<void> delete(String name) async => held.remove(name);
  @override
  Future<bool> exists(String name) async => held.containsKey(name);
  @override
  Future<List<String>> names() async => held.keys.toList();
  @override
  Future<String> read(String name) async => held[name]!;
  @override
  Future<void> write(String name, String contents) async =>
      held[name] = contents;
}

AppState _app(Project p) => AppState(
      webFonts: false,
      store: ProjectStore(files: _MemoryFiles()),
    )..openProject(p);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() => currentLanguage = 'en');

  test('a project that states nothing has no footing, and says why', () {
    final CombinedFootingProject footing = CombinedFootingProject.read(
      Project(name: 'empty'),
    );
    final CombinedFootingInput i = footing.input;
    expect(i.dead1Kn, isNull);
    expect(i.dead2Kn, isNull);
    expect(i.qAllKnm2, isNull, reason: 'no bearing pressure is invented');
    expect(i.eSoilKnm2, isNull,
        reason: 'E_soil decides rigid against flexible: never defaulted');
    expect(i.fcu, isNull);
    expect(i.fy, isNull);
    expect(CombinedFootingDesign.tryFrom(i), isNull,
        reason: 'an input with nothing stated is not a design');
    expect(i.missing, isNotEmpty);
  });

  test('the six are named, one at a time', () {
    final CombinedFootingInput i =
        CombinedFootingProject.read(Project(name: 'empty')).input;
    final String all = i.missing.join(' | ');
    expect(all, contains('bearing pressure'));
    expect(all, contains('soil modulus'));
    expect(all, contains('f_cu'));
    expect(all, contains('f_y'));
  });

  test('what is written to the project is what is read back', () {
    final Project p = Project(name: 'combined');
    final CombinedFootingInput typed = const CombinedFootingInput(
      dead1Kn: 820,
      dead2Kn: 640,
      qAllKnm2: 180,
      eSoilKnm2: 18000,
      fcu: 30,
      fy: 420,
      spacingMm: 4800,
      widthMm: 2200,
    );
    CombinedFootingProject(input: typed).saveTo(p);
    final CombinedFootingInput back = CombinedFootingProject.read(p).input;
    expect(back.dead1Kn, 820);
    expect(back.dead2Kn, 640);
    expect(back.qAllKnm2, 180);
    expect(back.eSoilKnm2, 18000);
    expect(back.fcu, 30);
    expect(back.fy, 420);
    expect(back.spacingMm, 4800);
    expect(back.widthMm, 2200);
    expect(back.missing, isEmpty);
    final CombinedFootingDesign? design = CombinedFootingDesign.tryFrom(back);
    expect(design, isNotNull,
        reason: 'with the six stated the engine designs');
    expect(design!.lengthMm, greaterThan(0));
    expect(design.i.thicknessMm, greaterThan(0));
  });

  test('clearing a number leaves it null, not zero', () {
    final Project p = Project(name: 'combined');
    const CombinedFootingInput typed = CombinedFootingInput(
      dead1Kn: 820,
      dead2Kn: 640,
      qAllKnm2: 180,
      eSoilKnm2: 18000,
      fcu: 30,
      fy: 420,
    );
    CombinedFootingProject(input: typed).saveTo(p);
    CombinedFootingProject(input: typed.copyWith()).saveTo(p);
    p.clear(CombinedFootingProject.module, 'eSoil');
    final CombinedFootingInput back = CombinedFootingProject.read(p).input;
    expect(back.eSoilKnm2, isNull,
        reason: 'a cleared soil modulus is not a soil modulus of zero');
    expect(CombinedFootingDesign.tryFrom(back), isNull);
  });

  testWidgets('the screen opens, names the missing soil modulus, and draws no footing',
      (WidgetTester tester) async {
    final Project p = Project(name: 'combined');
    const CombinedFootingInput typed = CombinedFootingInput(
      dead1Kn: 820,
      dead2Kn: 640,
      qAllKnm2: 180,
      // eSoilKnm2 deliberately not entered.
      fcu: 30,
      fy: 420,
    );
    CombinedFootingProject(input: typed).saveTo(p);

    await tester.pumpWidget(
      AppScope(
        state: _app(p),
        child: MaterialApp(
          theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
          builder: (BuildContext c, Widget? child) => Directionality(
            textDirection: TextDirection.rtl,
            child: child ?? const SizedBox.shrink(),
          ),
          debugShowCheckedModeBanner: false,
          home: const Scaffold(body: CombinedFootingScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // The page now opens on the drawing card, so the refusal card is below the
    // fold and a ListView has not built it. "Draws no footing" is checked on
    // the painter itself: the card is there, and the footing's length is null,
    // so no outline is drawn while the soil modulus is missing.
    final Finder plan = find.byWidgetPredicate(
      (Widget w) => w is CustomPaint && w.painter is CombinedFootingSketchPainter,
    );
    expect(plan, findsOneWidget, reason: 'the card draws the two columns');
    final CombinedFootingSketchPainter painter =
        tester.widget<CustomPaint>(plan).painter! as CombinedFootingSketchPainter;
    expect(painter.lengthMm, isNull,
        reason: 'no footing is drawn while an input is missing');

    await tester.scrollUntilVisible(find.text(tr('Not computed')), 200,
        scrollable: find.byType(Scrollable).first);
    await tester.pump();

    expect(find.text(tr('Not computed')), findsWidgets);
    final String expected = trf('missing: {0}', <String>[
      tr('the soil modulus E_soil, measured by a plate load test or read off '
          'the soil report'),
    ]);
    expect(find.text(expected), findsOneWidget,
        reason: 'the row names E_soil rather than filling it in');
    expect(find.text(tr('The design')), findsNothing,
        reason: 'no design is printed while an input is missing');
  });

  // ── The sixteen fields, one at a time ─────────────────────────────────────
  //
  // `all_writes_persist_test.dart` types into the first field of every page and
  // asks whether the project got the number. On this page it answered no, on
  // 1 January 2027, and the reason was not the project: the field wrote on the
  // keyboard's done key and on a tap outside, and nothing wrote while a man was
  // typing. A number typed and left by the back arrow went nowhere, and the
  // design printed on the same page never moved while he typed - sixteen
  // fields, not one printed number changed, because none of the sixteen
  // reached the project at all.
  //
  // One field is not the measurement this page needs. A page can wire its first
  // field and leave the fifteen under it reading nothing, and the guard above
  // would stay green over them. So this types into all sixteen by the key each
  // field carries, and asks the project for each one by name.
  const Map<String, double> typed = <String, double>{
    'dead1': 820,
    'dead2': 640,
    'p1': 1500,
    'p2': 1200,
    'spacing': 4800,
    'c1x': 600,
    'c1y': 600,
    'c2x': 500,
    'c2y': 500,
    'qAll': 180,
    'eSoil': 18000,
    'fcu': 30,
    'fy': 420,
    'thickness': 900,
    'width': 2200,
    'cover': 80,
  };

  Finder fieldFor(String key) =>
      find.byKey(ValueKey<String>('combined-footing-$key'));

  Future<void> open(WidgetTester tester, AppState app) async {
    await tester.pumpWidget(
      AppScope(
        state: app,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
          home: const Scaffold(body: CombinedFootingScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('all sixteen fields reach the project, and come back on the page',
      (WidgetTester tester) async {
    // One tall frame, so the whole page is built and no field is off the bottom
    // of a list this test then reads as empty.
    tester.view.physicalSize = const Size(1400, 4200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final Project p = Project(name: 'combined');
    final AppState app = _app(p);
    addTearDown(app.dispose);

    await open(tester, app);

    expect(kCombinedFootingFields.length, 16,
        reason: 'the page states sixteen fields; this test types into all of '
            'them and would silently cover fewer if the list shrank');
    expect(find.byType(TextField), findsNWidgets(16));

    for (final MapEntry<String, double> e in typed.entries) {
      await tester.enterText(fieldFor(e.key), '${e.value}');
      await tester.pumpAndSettle();
      expect(p.maybeNumber(CombinedFootingProject.module, e.key), e.value,
          reason: '${e.key}: the field took ${e.value} and the project did not '
              'get it');
    }

    // Closed and opened again: the number is the project's, not the widget's.
    await tester.pumpWidget(const SizedBox.shrink());
    await open(tester, app);

    for (final MapEntry<String, double> e in typed.entries) {
      final TextField f = tester.widget<TextField>(fieldFor(e.key));
      expect(f.controller?.text, fieldText(e.value),
          reason: '${e.key}: the page opened again without the number he typed');
    }
  });

  testWidgets('a number typed on the page moves the design printed under it',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1400, 4200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final Project p = Project(name: 'combined');
    final AppState app = _app(p);
    addTearDown(app.dispose);

    await open(tester, app);
    for (final MapEntry<String, double> e in typed.entries) {
      await tester.enterText(fieldFor(e.key), '${e.value}');
      await tester.pumpAndSettle();
    }

    String lengthRow(CombinedFootingDesign d) =>
        '${d.lengthMm.toStringAsFixed(0)} ${unitOf('mm')}';
    final CombinedFootingDesign before = CombinedFootingDesign.tryFrom(
      CombinedFootingProject.read(p).input,
    )!;
    expect(find.text(lengthRow(before)), findsOneWidget,
        reason: 'the design card prints the length the engine computed');

    // The width is the one number that moves the length: the area is the loads
    // over the net pressure, and the length is that area over the width.
    await tester.enterText(fieldFor('width'), '2600');
    await tester.pumpAndSettle();

    final CombinedFootingDesign after = CombinedFootingDesign.tryFrom(
      CombinedFootingProject.read(p).input,
    )!;
    expect(after.lengthMm, isNot(before.lengthMm),
        reason: 'the engine reads the new width');
    expect(find.text(lengthRow(after)), findsOneWidget,
        reason: 'the page prints the design the new number makes, on the '
            'keystroke, with no button pressed');
    expect(find.text(lengthRow(before)), findsNothing,
        reason: 'the old length is off the page');
  });
}
