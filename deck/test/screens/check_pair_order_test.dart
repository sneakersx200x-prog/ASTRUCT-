// A check row prints what is asked for first, then what is available, and it
// prints it that way on the screen - not only in the string.
//
// Two rows, because the rule puts a different field first on each kind:
//
//   ceiling (the aggregate must stay under a limit)   value / limit
//   floor   (the clear spacing must reach a minimum)  minimum / value
//
// One row would pass on a screen that prints the same fields in the same order
// on both, and that screen prints a failing floor as a passing row.
//
// Both languages, because the two halves of the defect live on different sides
// of the direction: in Arabic the pair is laid out right to left and printed
// backwards, and the wrong field order was hidden by that flip on the floor row;
// in English there is no flip, so the ceiling row was right before this change
// and the floor row was not. A test in one language proves half of it.
//
// The first version of this test passed on the broken screen, because it pumped
// a bare MaterialApp and the paragraph was left to right. It now wraps the
// screen in the app's own Directionality, and it was checked against the old
// code before it counted: it fails there, on both languages.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/aggregate/aggregate_engine.dart';
import 'package:astruct/engine/input/covers/cover_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/inputs_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

ProjectInputs _inputs() {
  final Project p = Project(name: 'مشروع اختبار');
  p.put(StorageKey.coverAggregateSize, 20.0);
  p.put(StorageKey.coverAggregate, 'carbonate');
  p.put(StorageKey.beamBottomBarMm, 16.0);
  p.put(StorageKey.beamClearSpacing, 25.0);
  return ProjectInputs(
    project: p,
    beamWidthMm: 250,
    columnLeastDimensionMm: 300,
  );
}

AggregateResult _engine(ProjectInputs i) => computeAggregate(
      AggregateInputs(
        nominalMaxMm: i.numberOr(StorageKey.coverAggregateSize, 20),
        kind: AggregateType.carbonate,
        member: AggregateMember.beam,
        smallestFormworkMm: i.beamWidthOf,
        largestBarMm: 16,
        clearSpacingMm: i.numberOr(StorageKey.beamClearSpacing, 0),
      ),
    );

String _show(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

/// The row that carries this pair: two numbers and a slash, once the isolates
/// are stripped, matching the two numbers given.
Finder _rowWith(String first, String second) => find.byElementPredicate((Element e) {
      final Widget w = e.widget;
      if (w is! Text || w.data == null) return false;
      final String bare = w.data!
          .replaceAll('\u2066', '')
          .replaceAll('\u2069', '')
          .replaceAll('\u2068', '');
      // Only the pair itself: a row's sentence carries the same two numbers,
      // and matching that would measure the words instead of the pair.
      if (!RegExp(r'^\d+(?:\.\d+)? / \d+(?:\.\d+)?$').hasMatch(bare)) return false;
      final List<RegExpMatch> n = RegExp(r'\d+(?:\.\d+)?').allMatches(bare).toList();
      return n.length == 2 && n[0].group(0) == first && n[1].group(0) == second;
    });

void main() {
  late ProjectInputs inputs;
  late AggregateResult result;

  setUp(() {
    inputs = _inputs();
    result = _engine(inputs);
  });

  Future<void> pump(WidgetTester tester, {required bool arabic}) async {
    tester.view.physicalSize = const Size(1200, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    useLanguageForSession(arabic ? 'ar' : 'en');
    final AppState state = AppState(isAr: arabic);
    addTearDown(state.dispose);
    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: AppTheme.build(Brightness.light, isAr: arabic, webFonts: false),
          // The app wraps the whole tree in this, and it is the half that
          // matters: a pair laid out in a left-to-right paragraph cannot show
          // the Arabic half of the defect, and the Arabic paragraph cannot show
          // that the English half stays right.
          builder: (BuildContext c, Widget? child) => Directionality(
            textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
            child: child ?? const SizedBox.shrink(),
          ),
          home: Scaffold(body: InputsScreen(inputs: inputs)),
        ),
      ),
    );
    await tester.pump();
  }

  /// The two numbers of one row, the order they print in, and whether the
  /// asked-for number is the one on the left.
  void expectOrder(WidgetTester tester, String first, String second, String why) {
    final Finder row = _rowWith(first, second);
    expect(row, findsOneWidget, reason: why);

    final Text text = tester.widget<Text>(row);
    final List<RegExpMatch> nums =
        RegExp(r'\d+(?:\.\d+)?').allMatches(text.data!).toList();
    expect(nums[0].group(0), first, reason: why);
    expect(nums[1].group(0), second, reason: why);

    final RenderParagraph para = tester.renderObject<RenderParagraph>(row);
    double leftOf(RegExpMatch m) {
      final List<TextBox> boxes = para.getBoxesForSelection(
        TextSelection(baseOffset: m.start, extentOffset: m.end),
      );
      expect(boxes, isNotEmpty, reason: 'no glyph box for ${m.group(0)}');
      return boxes.first.left;
    }

    expect(leftOf(nums[0]), lessThan(leftOf(nums[1])),
        reason: '$why - the pair prints ${nums[1].group(0)} / ${nums[0].group(0)} '
            'on a row that reads ${nums[0].group(0)} / ${nums[1].group(0)}');
  }

  for (final bool arabic in <bool>[true, false]) {
    final String page = arabic ? 'Arabic page' : 'English page';

    testWidgets('$page: a ceiling row asks for the value first, under its limit',
        (WidgetTester tester) async {
      await pump(tester, arabic: arabic);

      final AggregateCheck cap = result.checks.firstWhere((AggregateCheck c) => c.id == 'cap');
      expect(cap.atMost, isTrue);
      expect(cap.state, CheckState.pass, reason: '20 mm is under the 38 mm cap');

      expectOrder(tester, _show(cap.actualMm), _show(cap.limitMm!),
          '$page - the aggregate size comes first, the cap it must stay under second');
    });

    testWidgets('$page: a floor row asks for the minimum first, over what he has',
        (WidgetTester tester) async {
      await pump(tester, arabic: arabic);

      final AggregateCheck spacing =
          result.checks.firstWhere((AggregateCheck c) => c.id == 'spacing');
      expect(spacing.atMost, isFalse);
      expect(spacing.state, CheckState.fail,
          reason: '25 mm of clear spacing is under the 30 mm required');

      // The minimum he is asked for comes first, then the spacing he has: a
      // failing row must not print the two the other way round and read as a pass.
      expectOrder(tester, _show(spacing.limitMm!), _show(spacing.actualMm),
          '$page - the required minimum comes first, the spacing he has second');
    });
  }
}
