// The card prints the answer and every gate, and a card that is missing a row
// is a question the reader cannot see was asked.
//
// It is also the one place the screen and the sheet read from, so the test walks
// the rows rather than the widgets: a row is a label, a value, the clause it
// came from and which of four kinds it is. The count of gates in the rows must
// equal the register, and a refused run must show its refusal as a refusal.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/seismic/seismic_engine.dart';
import 'package:astruct/engine/design/seismic/seismic_gates.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/results/seismic_rows.dart';
import 'package:astruct/widgets/seismic_card.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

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

void main() {
  setUp(() => useLanguageForSession('ar'));

  test('the card carries one row per gate, and no gate twice', () {
    final SeismicReport r = SeismicActions.run(_stated);
    final List<SeismicRow> rows = seismicRows(r);
    final List<SeismicRow> gateRows = <SeismicRow>[
      for (final SeismicGateSpec s in seismicGateRegister)
        rows.firstWhere((SeismicRow row) => row.label == s.printed),
    ];
    expect(gateRows.length, seismicGateRegister.length,
        reason: 'a gate in the register has no row on the card');
    // Eight and not six: the vertical force E_v and the axial the equilibrium
    // checks use are rows of their own, because the factor they feed changed
    // when the vertical component was formed and a safety factor that moved
    // silently is the thing a checker cannot forgive.
    expect(rows.length, 8 + seismicGateRegister.length,
        reason: 'the eight answers and the gates: the card grew a row nobody '
            'declared or lost one');
  });

  test('every row says which clause and which page it came from', () {
    final List<SeismicRow> rows = seismicRows(SeismicActions.run(_stated));
    final List<String> bare = <String>[
      for (final SeismicRow r in rows)
        if (r.source.trim().isEmpty) r.label,
    ];
    expect(bare, isEmpty,
        reason: 'a number without its clause is a number nobody can check: '
            '$bare');
  });

  test('a refused run prints the refusal as a refusal, not as a number', () {
    // No soil class: the spectrum has no row to read.
    const SeismicInput refused = SeismicInput(
      place: 'القاهرة',
      spectralType: SpectralType.type1,
      importance: ImportanceGroup.ii,
      use: BuildingUse.residential,
      system: StructuralSystem.momentFrames,
      regularInPlan: true,
      regularInElevation: true,
    );
    final SeismicReport report = SeismicActions.run(refused);
    final List<SeismicRow> rows = seismicRows(report);
    final List<SeismicRow> unset = rows
        .where((SeismicRow r) => r.kind == SeismicRowKind.unset)
        .toList();
    expect(unset, isNotEmpty,
        reason: 'a run that stopped on a missing input printed every row as a '
            'number');
    // The gate the run stopped on is the first open row, and its label is the
    // register's line for that key: the card and the run read one list.
    expect(unset.first.label, seismicGateSpecOf('soil')!.printed,
        reason: 'the open question is not the one the run stopped on');
    // The answers are not open questions: they were never computed, and the
    // card says so with a dash rather than a zero.
    expect(
      rows
          .where((SeismicRow r) => r.kind == SeismicRowKind.notComputed)
          .length,
      7,
      reason: 'the answers did not print as not computed on a refused run: '
          'seven, because E_v is notBuilt on a refused run and the axial is '
          'notComputed',
    );
    // And the answers above it are not numbers either.
    final SeismicRow shear = rows.firstWhere(
      (SeismicRow r) => r.label == 'The base shear F_b',
    );
    expect(shear.value, '—',
        reason: 'a refused run printed a base shear');
  });

  testWidgets('the card draws every row it built', (WidgetTester tester) async {
    useLanguageForSession('ar');
    await tester.binding.setSurfaceSize(const Size(360, 3000));
    final SeismicReport report = SeismicActions.run(_stated);
    final AppState state = AppState(webFonts: false)..isAr = true;
    await tester.pumpWidget(
      AppScope(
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
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(seismicGateRegister.first.printed), findsNothing,
        reason: 'the card prints the raw key instead of the sentence');
    expect(find.textContaining('6-8-2-1'), findsWidgets);
  });
}
