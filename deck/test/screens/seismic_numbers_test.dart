import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/seismic/seismic_engine.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/results/seismic_rows.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/widgets/seismic_card.dart';

/// The card prints the numbers the rows carry, not numbers of its own.
///
/// The row test beside this one walks the rows the engine built. That says the
/// rows are right; it does not say the card prints them. A card that formats a
/// value itself is a second place the number can change, and the columns golden
/// is the proof of what that costs: it drew 393.9 for a year while the engine
/// returned 377.1, and nobody read it.
const SeismicInput _stated = SeismicInput(
  place: 'القاهرة',
  spectralType: SpectralType.type1,
  soil: SoilClass.c,
  importance: ImportanceGroup.ii,
  use: BuildingUse.residential,
  system: StructuralSystem.momentFrames,
  ductility: DuctilityLevel.limited,
  storeys: <SeismicStorey>[
    SeismicStorey(heightM: 3.2, deadKN: 4200, liveKN: 1400, elasticDriftM: 0.004),
    SeismicStorey(heightM: 3.2, deadKN: 4200, liveKN: 1400, elasticDriftM: 0.007),
    SeismicStorey(heightM: 3.2, deadKN: 3900, liveKN: 900, elasticDriftM: 0.009),
  ],
  planLengthM: 24,
  planWidthM: 14,
  regularInPlan: true,
  regularInElevation: true,
  frictionCoefficient: 0.55,
  requiredOverturningFactor: 1.5,
  requiredSlidingFactor: 1.5,
);

final RegExp _bidi = RegExp(r'[\u2066\u2067\u2068\u2069]');

void main() {
  testWidgets('every row on the card prints its own value', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(430, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    useLanguageForSession('ar');

    final SeismicReport report = SeismicActions.run(_stated);
    final List<SeismicRow> rows = seismicRows(report);

    final AppState state = AppState(webFonts: false)..isAr = true;
    addTearDown(state.dispose);
    await tester.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        builder: (BuildContext c, Widget? w) =>
            Directionality(textDirection: TextDirection.rtl, child: w!),
        home: Scaffold(
          body: SingleChildScrollView(child: SeismicCard(report: report)),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    final List<String> drawn = <String>[];
    for (final Text t in tester.widgetList<Text>(find.byType(Text))) {
      final String? d = t.data ?? t.textSpan?.toPlainText();
      if (d == null || d.isEmpty) continue;
      drawn.add(d.replaceAll(_bidi, ''));
    }

    final List<String> missing = <String>[];
    var numbered = 0;
    for (final SeismicRow r in rows) {
      if (r.value.trim().isEmpty) continue;
      numbered++;
      final String want = r.value.replaceAll(_bidi, '');
      if (!drawn.contains(want)) {
        missing.add('${r.label}: the row says $want, the card does not '
            'print it');
      }
    }
    expect(numbered, greaterThan(8), reason: 'the card printed almost no values');
    expect(missing, isEmpty,
        reason: 'the card prints numbers the rows do not carry:\n'
            '${missing.take(8).join('\n')}');
    clearLanguageOverride();
  });
}
