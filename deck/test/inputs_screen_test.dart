// The inputs screen shows what the engine returns for the project it was given.
//
// A test that only checks the screen renders a number would pass on the mock
// data and prove nothing. These two check the number against the engine's own
// answer for the same inputs, and check that it moves when the inputs move.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/aggregate/aggregate_engine.dart';
import 'package:astruct/engine/input/covers/cover_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/screens/inputs_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';

ProjectInputs _inputs({
  double aggregateMm = 20,
  double beamWidthMm = 250,
  double beamBarMm = 16,
  double clearSpacingMm = 25,
}) {
  final p = Project(name: 'مشروع اختبار');
  p.setValue('cover', 'aggregateSize', aggregateMm);
  p.setValue('cover', 'aggregate', 'carbonate');
  p.setValue('beam', 'beamBottomBarMm', beamBarMm);
  p.setValue('beam', 'clearSpacing', clearSpacingMm);
  return ProjectInputs(
    project: p,
    beamWidthMm: beamWidthMm,
    columnLeastDimensionMm: 300,
  );
}

/// A project folder that answers on the microtask queue. The disk's own
/// [IoProjectFiles] would leave a real I/O future pending inside the widget
/// test's fake clock, and the test would never complete.
class _MemoryFiles implements ProjectFiles {
  final Map<String, String> files = <String, String>{};

  @override
  String get path => '/memory';

  @override
  Future<void> delete(String name) async {
    files.remove(name);
  }

  @override
  Future<bool> exists(String name) async => files.containsKey(name);

  @override
  Future<List<String>> names() async => files.keys.toList();

  @override
  Future<String> read(String name) async => files[name] ?? '';

  @override
  Future<void> write(String name, String contents) async {
    files[name] = contents;
  }
}

/// What the engine itself says the beam's largest admissible aggregate is.
String _engineAnswer(ProjectInputs i) {
  final r = computeAggregate(
    AggregateInputs(
      nominalMaxMm: i.number('cover', 'aggregateSize', 20),
      kind: AggregateType.carbonate,
      member: AggregateMember.beam,
      smallestFormworkMm: i.beamWidthOf,
      largestBarMm: beamBottomBarMm(i),
      clearSpacingMm: i.number('beam', 'clearSpacing', 0),
    ),
  );
  final v = r.governingLimitMm;
  if (v == null) return '—';
  return v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
}

Future<void> _pump(WidgetTester tester, ProjectInputs i) async {
  // The screen reads its colours from the app's own theme extension, so it is
  // pumped inside the app's theme rather than a bare MaterialApp: a test on a
  // different theme would be testing a screen nobody ships.
  await tester.pumpWidget(
    AppScope(
      state: AppState(),
      child: MaterialApp(
        theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
        // The app lays every page out in the language's direction
        // (lib/app.dart); a host that does not is not the page the user sees.
        builder: (BuildContext c, Widget? child) => Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        ),
        home: Scaffold(body: InputsScreen(inputs: i)),
      ),
    ),
  );
  await tester.pump();
}


/// Every string the screen prints. A finder built from a variable is outside
/// the l10n guard that counts them; reading the widgets is both visible to it
/// and the stronger assertion - it says what the screen printed.
List<String> _printed(WidgetTester tester) => tester
    .widgetList<Text>(find.byType(Text))
    .map((Text w) => w.data ?? w.textSpan?.toPlainText() ?? '')
    .toList();

void main() {
  testWidgets('the number on screen is the engine answer for that project',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final ProjectInputs i = _inputs();
    await _pump(tester, i);

    final String expected = _engineAnswer(i);
    expect(expected, isNot('—'), reason: 'the engine has to be able to answer');
    expect(_printed(tester).contains(expected), isTrue,
        reason: 'the screen shows $expected for these inputs');
    expect(find.text('المدخلات'), findsOneWidget);
  });

  testWidgets('the number moves when the project inputs move',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // A wide beam admits a bigger aggregate than a narrow one, so the limit
    // computed from the formwork has to differ between the two.
    final ProjectInputs wide = _inputs(beamWidthMm: 400, clearSpacingMm: 60);
    final ProjectInputs narrow = _inputs(beamWidthMm: 250, clearSpacingMm: 25);

    final String a = _engineAnswer(wide);
    final String b = _engineAnswer(narrow);
    expect(a, isNot(b), reason: 'two different projects cannot read the same');

    await _pump(tester, wide);
    expect(_printed(tester).contains(a), isTrue,
        reason: 'the wide beam shows $a');

    await _pump(tester, narrow);
    expect(_printed(tester).contains(b), isTrue,
        reason: 'the narrow beam shows $b');
    expect(_printed(tester).contains(a), isFalse,
        reason: 'the number followed the project, it did not stay behind');
  });

  testWidgets('an empty input refuses rather than showing a number',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await _pump(tester, const ProjectInputs.empty());
    expect(find.text('مفيش مدخلات'), findsOneWidget);
    final CoverReadiness covers = coverReadiness(const ProjectInputs.empty());
    expect(covers.complete, isFalse);
  });

  // The field is in the card, not beside it: what it writes is what the four
  // checks below it compare against. A test that only found the field on the
  // screen would pass on a field wired to nothing, which is the defect this
  // card had - `cover/aggregateSize` was read by the engine and written by no
  // screen, so every check was REVIEW on every project.
  testWidgets('the size typed in the card is the size the checks compare',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final AppState app = AppState(
      isAr: true,
      webFonts: false,
      store: ProjectStore(files: _MemoryFiles(), folderPath: '/memory'),
    );
    final Project p = Project(name: 'مشروع اختبار');
    p.setValue('cover', 'aggregate', 'carbonate');
    p.setValue('beam', 'beamBottomBarMm', 16);
    p.setValue('beam', 'clearSpacing', 25);
    final ProjectInputs i = ProjectInputs(
      project: p,
      beamWidthMm: 250,
      columnLeastDimensionMm: 300,
    );

    await tester.pumpWidget(
      AppScope(
        state: app,
        child: MaterialApp(
          theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
          // The app lays every page out in the language's direction
          // (lib/app.dart); a host that does not is not the page the user sees.
          builder: (BuildContext c, Widget? w) =>
              Directionality(textDirection: TextDirection.rtl, child: w!),
          home: Scaffold(body: InputsScreen(inputs: i)),
        ),
      ),
    );
    await tester.pump();

    // Nothing entered yet: every check says so and no limit is printed as if
    // the engineer had typed the number.
    expect(find.textContaining('المقاس الاسمي للركام مش مدخل'), findsWidgets,
        reason: 'with no size the checks refuse, they do not guess');

    await tester.enterText(
        find.byKey(const ValueKey<String>('inputs-aggregate-size')), '20');
    await tester.pump();

    expect(p.maybeNumber('cover', 'aggregateSize'), 20,
        reason: 'the field writes the key the engine reads');
    expect(find.textContaining('المقاس الاسمي للركام مش مدخل'), findsNothing,
        reason: 'the checks now have a size to compare against');
    final String expected = _engineAnswer(i);
    expect(expected, isNot('—'));
    expect(_printed(tester).contains(expected), isTrue,
        reason: 'the card prints the engine answer for the typed size, $expected');
  });
}
