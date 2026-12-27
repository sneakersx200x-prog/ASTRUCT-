// The review line, photographed on both screens that carry the exposure choice.
//
// A project that holds `model/exposureClass` (a number) and `cover/exposure` (a
// name) that disagree is not resolved by the code: the two screens say so, in
// one line, and nothing feeds a cover until he chooses. These shots are the
// proof that the line is on the screen and that it goes away when he picks.

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:astruct/aggregate_screen.dart';
import 'package:astruct/app_state.dart';
import 'package:astruct/app_theme.dart';
import 'package:astruct/cover_inputs.dart';
import 'package:astruct/cover_writer.dart';
import 'package:astruct/inputs_screen.dart';
import 'package:astruct/l10n.dart';
import 'package:astruct/project_store.dart';

import 'app_frame.dart';

const String kReviewLine =
    'This project came from a file that held two different exposure classes. '
    'Pick the one to keep. Until you pick, the designs that read the cover '
    'report no exposure class.';

Future<void> _loadFonts() async {
  for (final entry in {
    'Manrope': 'assets/fonts/Manrope.ttf',
    'NotoSansArabic': 'assets/fonts/NotoSansArabic-Regular.ttf',
    'IBMPlexSansArabic': 'assets/fonts/IBMPlexSansArabic-Regular.ttf',
  }.entries) {
    final file = File(entry.value);
    if (!file.existsSync()) continue;
    final loader = FontLoader(entry.key);
    loader.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
    await loader.load();
  }
}

Future<void> _pump(WidgetTester t, Widget screen) async {
  t.view.physicalSize = const Size(1290, 2796);
  t.view.devicePixelRatio = 3.0;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: appTheme(Brightness.dark),
      debugShowCheckedModeBanner: false,
      builder: (c, child) => appSheetScope(c, child),
      home: screen,
    ),
  );
  await t.pump();
  await t.pump(const Duration(milliseconds: 300));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await _loadFonts();
  });

  setUp(() {
    AppState.instance.project = null;
    AppState.instance.startProjectIfNone('exposure review');
    enterDesignInputs();
    AppState.instance.store.dispose();
    AppState.instance.store = ProjectStore(root: Directory.systemTemp.createTempSync('exposure'));
  });

  tearDown(() {
    AppState.instance.store.dispose();
    AppState.instance.store = ProjectStore();
    AppState.instance.project = null;
  });

  testWidgets('the cover card says the two choices disagree', (t) async {
    final p = AppState.instance.project!;
    p.setValue('model', 'exposureClass', 2); // chlorides
    p.setValue('cover', 'exposure', 'carbonation');

    expect(coverReadinessFromAppState().exposureNeedsReview, isTrue);

    await _pump(t, const InputsScreen());
    expect(find.text(kReviewLine), findsOneWidget);

    await expectLater(
      find.byType(InputsScreen),
      matchesGoldenFile('goldens/exposure_review_card.png'),
    );

    // He chooses on the card: the line goes, and the two screens agree again.
    final current = coverInputsFromAppState();
    writeCoverInputs(
      current.withDurability(ExposureClass.carbonation, current.durabilityCoverMm),
      only: {'exposure'},
    );
    await t.pumpWidget(const SizedBox());
    await t.pump();
    await _pump(t, const InputsScreen());
    expect(find.text(kReviewLine), findsNothing);
    expect(coverReadinessFromAppState().exposureNeedsReview, isFalse);

    await expectLater(
      find.byType(InputsScreen),
      matchesGoldenFile('goldens/exposure_chosen_card.png'),
    );
  });

  testWidgets('the aggregate screen says it too', (t) async {
    final p = AppState.instance.project!;
    p.setValue('model', 'exposureClass', 2);
    p.setValue('cover', 'exposure', 'carbonation');

    await _pump(t, const AggregateScreen());
    // The sheet is long and the exposure block is below the fold: scroll to it.
    await t.dragUntilVisible(
      find.text(kReviewLine),
      find.byType(Scrollable).first,
      const Offset(0, -260),
    );
    await t.pump();
    expect(
      find.text(kReviewLine),
      findsOneWidget,
      reason: 'the same sentence, from the same state',
    );

    await expectLater(
      find.byType(AggregateScreen),
      matchesGoldenFile('goldens/exposure_review_aggregate.png'),
    );

    // And the choice that ends it, made here rather than on the cover card.
    // The chips used to write the class with a bare touch and leave the flag
    // standing: the class was chosen, and the app went on saying the project
    // had none - the column design, the beam list and the bar schedules all
    // read that flag. No golden after this point: the line is gone and the
    // picture is the ordinary screen.
    // The chip's own label, isolate marks and all: the same call the screen
    // makes, so the finder cannot drift from the widget.
    await t.tap(find.text(trf('section {0}', [ltrIsolate('3')])));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text(kReviewLine), findsNothing);
    expect(coverReadinessFromAppState().exposureNeedsReview, isFalse);
    expect(coverReadinessFromAppState().unset, isNot(contains('exposure class')));
    expect(
      AppState.instance.project!.value<num>('model', 'exposureClass'),
      3,
      reason: 'the chip wrote the class it shows',
    );
  });
}
