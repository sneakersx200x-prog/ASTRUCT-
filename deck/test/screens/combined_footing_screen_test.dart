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
}
