// The deflection row on the results board.
//
// The beam engine makes a deflection row per line - the total against L/250
// (Eq 4-74), the instantaneous part under live load against L/360 (Eq 4-76) -
// and the board said «الانحرافات: not verified» over them, with the sentence
// «the after-finishes deflection row is stated and left open in the sheet».
// The rows were made; the board was not reading them.
//
// What this measures: the row carries the count of deflection rows the engine
// made, names the worst span, opens the checks page, and - on a project whose
// beams are not designed - names what it is waiting for instead of a zero.
import 'package:astruct/data/reference_project.dart' show referenceProject;
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/checks_for_model.dart';
import 'package:astruct/screens/results/results_data.dart';
import 'package:astruct/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';

FamilyRow _deflectionsRow(ResultsData data) =>
    data.families.firstWhere((FamilyRow f) => f.id == 'deflections');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the row counts the deflection rows the engine made', () {
    final AppState app = AppState(webFonts: false)..openProject(referenceProject());
    final ResultsData data = ResultsData.read(app);
    final FamilyRow row = _deflectionsRow(data);

    final List<ElementCheck> deflectionRows = checksForModel(app.reading()!)
        .where((ElementCheck e) => e.check.id == 'deflection')
        .toList();
    expect(deflectionRows, isNotEmpty,
        reason: 'the beam design makes a deflection row per line');
    final int withNumbers = deflectionRows
        .where((ElementCheck e) =>
            e.check.verdict != CheckVerdict.notComputed && e.check.value != null)
        .length;
    expect(withNumbers, greaterThan(0),
        reason: 'a designed beam line has a deflection');
    expect(row.value, withNumbers.toDouble(),
        reason: 'the row reads the checks, it does not work them out again');
    expect(row.computed, isTrue);
    expect(row.state, FamilyState.none);
    expect(row.navId, 'checks');
  });

  test('the note names the worst span, in millimetres', () {
    final AppState app = AppState(webFonts: false)..openProject(referenceProject());
    final FamilyRow row = _deflectionsRow(ResultsData.read(app));
    final String? note = row.note;
    expect(note, isNotNull);
    expect(note, contains('mm'));
    expect(note, contains('against'),
        reason: 'the placed value and the limit, side by side');
  });

  // The sentence said "worst" and named the worst of the rows that had a
  // verdict, not the worst of the rows that had a number: on the reference
  // building that printed 4.0 mm against 20.0 over a span that deflects 11.3,
  // because the 11.3 line is the one waiting on cl. 4-3-1-2.
  test('the worst span is the worst of every row that has a number', () {
    final AppState app = AppState(webFonts: false)
      ..openProject(referenceProject());
    final FamilyRow row = _deflectionsRow(ResultsData.read(app));
    final String note = row.note ?? '';
    expect(note, contains('11.3'), reason: 'the largest deflection, not the '
        'largest among the rows that already have a verdict');
    expect(note, contains('20.0'));
    expect(note, contains('X1'));
    expect(note, contains('its verdict is not computed'),
        reason: 'the two numbers beside a not-computed verdict read as the '
            'answer unless the sentence says they are not one');
    expect(note, contains('7 of the 13 spans'),
        reason: 'the reader is told how much of the list is still open');
  });

  test('a project with no beam designed names what it waits for', () {
    final FamilyRow row = _deflectionsRow(
      ResultsData(
        families: ResultsData.familiesForTest(),
      ),
    );
    expect(row.computed, isFalse);
    expect(row.state, FamilyState.unwired);
    expect(row.missing, isNotNull);
    expect(row.missing, isNotEmpty);
  });
}
