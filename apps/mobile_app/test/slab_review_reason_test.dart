import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:astruct/app_state.dart';
import 'package:astruct/project_store.dart';
import 'package:astruct/design/sheet_scaffold.dart';
import 'package:astruct/slab_screen.dart';

import 'app_frame.dart';

// REVIEW on the slab sheet is a finding, not a mood: the badge says how many
// panels ask, and the line under the list says which panel asks first and what
// the check found, in its own numbers.

void main() {
  tearDown(() => AppState.instance.project = null);

  Future<void> open(WidgetTester tester, {String? thickness}) async {
    AppState.instance.project = Project(
      name: 'بلاطة رقيقة',
      modules: {
        'model': {
          'xSpans': [5, 5, 5],
          'ySpans': [6, 6],
          'floors': 5,
          'storeyHeightM': 3.1,
        },
        'slab': {
          'fcu': 30,
          'fy': 400,
          'cover': 20,
          'barDia': 10,
        },
      },
    );
    // The thickness is the model's one number, not this module's own: the
    // screen writes it through setSlabThicknessMm, and a fixture that writes
    // 'slab': {'thickness': 60} into the project designs the panels at the
    // app's 140 and then compares that 140 against itself.
    if (thickness != null) {
      AppState.instance.setSlabThicknessMm(double.parse(thickness));
    }
    // The seven loads are his facts now: a project opens without them and the
    // panels refuse with a reason instead of designing on the app's numbers.
    enterLoads();
    tester.view.physicalSize = const Size(360 * 3, 900 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      appFrame(const SlabScreen(), brightness: Brightness.light),
    );
    await tester.pumpAndSettle();
    await tester.pumpAndSettle();
    // The state is checked before it is compared: a test that builds a state
    // and does not confirm it landed compares a result with itself and passes.
    if (thickness != null) {
      final shown = (await screenWords(tester)).join('\n');
      expect(
        shown,
        contains('t $thickness vs'),
        reason: 'the $thickness mm fixture did not reach the sheet',
      );
    }
  }

  testWidgets('a slab under the thickness Eq 4-82 asks shows REVIEW and why', (
    tester,
  ) async {
    // 60 mm on a 5 by 6 m panel: under the code floor and under the required
    // thickness, so the sheet must not read as a pass.
    await open(tester, thickness: '60');
    // The page, read the whole way down: a list builds only what it can see.
    final texts = await screenWords(tester);
    expect(texts.where((t) => t.trim() == 'REVIEW'), isNotEmpty);
    final reason = texts.firstWhere(
      (t) => RegExp(r'S\d+: ').hasMatch(t),
      orElse: () => '',
    );
    expect(reason, isNotEmpty, reason: 'the reason names the panel: $texts');
    expect(reason, contains('mm'));
  });

  testWidgets('a panel that carries its thickness is PARTIAL, not REVIEW', (
    tester,
  ) async {
    await open(tester, thickness: '140');
    // The page, read the whole way down: a list builds only what it can see.
    final texts = await screenWords(tester);
    // 140 mm carries the thickness, so the sheet is not REVIEW: what is left is
    // the deflection path the app does not compute, which is PARTIAL and says
    // so with the panel's own L/t.
    expect(texts.where((t) => t.trim() == 'REVIEW'), isEmpty);
    expect(texts.where((t) => t.trim() == 'PARTIAL'), isNotEmpty);
    // The rule: a page with rows that were not computed never says WORKING,
    // whatever its computed rows say. The chip is the exact word; the rows
    // carry their own.
    expect(
      texts.where((t) => t.trim() == 'WORKING'),
      isEmpty,
      reason: 'the strip may not claim WORKING over inputs that are not set',
    );
    // And the word carries its reason: a PARTIAL with no sentence beside it
    // says there is something without saying what, which sends the reader
    // hunting - worse than a word that claims too much.
    final sheet = tester.widget<SheetScaffold>(find.byType(SheetScaffold));
    expect(sheet.stateWord, 'PARTIAL');
    expect(sheet.stateHint, contains('Not computed:'));
    expect(
      sheet.stateHint,
      isNot(contains('what a panel asks is written on its own row')),
      reason: 'the hint names the input, it is not the generic line',
    );
    expect(
      texts.firstWhere((t) => t.contains('L/t'), orElse: () => ''),
      isNotEmpty,
    );
  });
}
