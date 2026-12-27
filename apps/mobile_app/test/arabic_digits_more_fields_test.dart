// The number fields that are not on a sheet screen: the settings page, the
// aggregate picker and the aggregate sheet's own size boxes.
//
// Same rule as test/arabic_digits_fields_test.dart: a real field, ٢٥٠ typed into
// it, and the assertion on what the project stored. The names of the fields
// covered here are listed in test/number_boundaries_test.dart.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:astruct/aggregate_iso.dart';
import 'package:astruct/aggregate_screen.dart';
import 'package:astruct/app_state.dart';
import 'package:astruct/design/tokens.dart';
import 'package:astruct/plan_editor/plan_doc.dart';
import 'package:astruct/plan_editor/plan_members_panel.dart';
import 'package:astruct/project_store.dart';
import 'package:astruct/settings_screen.dart';

import 'app_frame.dart';

const String twoFifty = '٢٥٠';

/// Brings a field into view whether the screen scrolls or fits the viewport.
Future<void> reveal(WidgetTester tester, Finder field) async {
  final scrollers = find.byType(Scrollable);
  if (field.evaluate().isNotEmpty || scrollers.evaluate().isEmpty) {
    await tester.ensureVisible(field);
    await tester.pump();
    return;
  }
  await tester.scrollUntilVisible(
    field,
    300,
    scrollable: scrollers.first,
    maxScrolls: 120,
  );
  await tester.pump();
}

void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('astruct-arabic-more');
    AppState.instance.store.dispose();
    AppState.instance.store = ProjectStore(root: tmp);
    AppState.instance.project = Project(name: 'more');
    AppState.instance.setLanguage('en');
  });

  tearDown(() async {
    AppState.instance.store.dispose();
    if (await tmp.exists()) await tmp.delete(recursive: true);
    AppState.instance.store = ProjectStore();
    AppState.instance.project = null;
  });

  testWidgets('the settings page stores the aggregate size typed in Arabic', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 4200);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(appFrame(const SettingsScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));

    // Field: Aggregate size mm.
    final size = find.byKey(const ValueKey('settings-aggregate-size'));
    await reveal(tester, size);
    await tester.enterText(size, twoFifty);
    await tester.pump();
    expect(
      AppState.instance.project!.number('aggregate', 'nominalMaxMm', 0),
      250,
      reason: 'the aggregate size typed as ٢٥٠ must store 250 mm',
    );

    // The same box, a fraction: an aggregate size can be 6.5 mm.
    await tester.enterText(size, '٦٫٥');
    await tester.pump();
    expect(
      AppState.instance.project!.number('aggregate', 'nominalMaxMm', 0),
      6.5,
      reason: '٦٫٥ is six and a half, and this box takes a fraction',
    );
    expect(
      AppState.instance.project!.value<Object?>('aggregate', 'sizeConfirmed'),
      'true',
      reason: 'a number he typed is confirmed by him, whatever its digits',
    );
    // The notifications notice on this page asks the platform on a 3 s timer;
    // a test that ends before it fires fails on the timer, not on the number.
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('the settings page stores a mix number typed in Arabic', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 4200);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(appFrame(const SettingsScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));

    // Field: Mix strength fcuMpa.
    final fcu = find.byKey(const ValueKey('settings-material-mix.fcuMpa'));
    await reveal(tester, fcu);
    await tester.enterText(fcu, twoFifty);
    await tester.pump();
    // The mix block is one map in the project file, not one key per number.
    final mix = AppState.instance.project!
        .value<Map<String, Object?>>('materials', 'mix');
    expect(
      mix?['fcuMpa'],
      250,
      reason: 'a mix strength typed as ٢٥٠ must store 250',
    );
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('the aggregate sheet stores the size it is given', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    double? chosen;
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => SheetScope(
          palette: SheetPalette.light,
          child: child ?? const SizedBox.shrink(),
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async {
                  chosen = await showAggregateIsoSheet(context);
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    // Field: Aggregate nominal size (picker).
    final size = find.byKey(const ValueKey('iso-size'));
    await tester.enterText(size, twoFifty);
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('iso-commit')));
    await tester.pumpAndSettle();

    expect(
      chosen,
      250,
      reason: 'the size typed as ٢٥٠ is the size the picker hands back',
    );

    // The picker again, with a fraction in the box.
    chosen = null;
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('iso-size')), '٦٫٥');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('iso-commit')));
    await tester.pumpAndSettle();
    expect(chosen, 6.5, reason: '٦٫٥ in the picker is six and a half');
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('the aggregate screen stores a typed limit', (tester) async {
    AppState.instance.project = Project(
      name: 'aggregate',
      modules: {
        'app': {'language': 'en', 'theme': 'light'},
        'aggregate': {'nominalMaxMm': 20.0, 'sizeConfirmed': 'true'},
      },
    );
    tester.view.physicalSize = const Size(1080, 4200);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => SheetScope(
          palette: SheetPalette.light,
          child: child ?? const SizedBox.shrink(),
        ),
        home: const AggregateScreen(),
      ),
    );
    await tester.pumpAndSettle();

    // Field: Smallest formwork dimension.
    final formwork = find.byKey(const ValueKey('formwork'));
    await reveal(tester, formwork);
    await tester.enterText(formwork, twoFifty);
    await tester.pump();
    expect(
      AppState.instance.project!.number('aggregate', 'formwork', 0),
      250,
      reason: 'the smallest formwork dimension typed as ٢٥٠ must store 250 mm',
    );
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('the plan editor reads a member dimension typed in Arabic', (
    tester,
  ) async {
    final doc = PlanDoc(
      runs: [
        PlanRun(id: 'W1', a: Offset.zero, b: const Offset(4, 0)),
      ],
      seq: 1,
    );
    double? length;
    double? size;
    tester.view.physicalSize = const Size(1080, 1600);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      appFrame(
        Scaffold(
          body: PlanMembersPanel(
            doc: doc,
            selectedId: 'W1',
            onSelect: (_) {},
            onLength: (_, m) => length = m,
            onSize: (_, m) => size = m,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Field: Member dimension mm (plan editor).
    final field = find.byType(TextField).first;
    await tester.enterText(field, twoFifty);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(
      length,
      closeTo(0.25, 1e-9),
      reason: '250 mm typed in Arabic is a wall 0.25 m long',
    );
    expect(size, isNull, reason: 'a wall is given a length, not a section');
  });
}
