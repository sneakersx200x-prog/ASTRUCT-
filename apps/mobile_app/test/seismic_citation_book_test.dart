import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/app_state.dart';
import 'package:astruct/project_store.dart';
import 'package:astruct/seismic_card.dart';
import 'package:astruct/seismic_citation.dart';
import 'package:astruct/seismic_engine.dart';

// The book travels with the number.
//
// Every seismic clause in this app is read from ECP 201, chapter 8, and a bare
// «8-6-3-2» reads as 203's - a clause number of a book that has no seismic
// chapter at all, whose chapter 8 is quality control of concrete. The number
// alone is not a citation; the book is half of it.

SeismicInput _cairo({int storeys = 6}) => SeismicInput(
  place: 'القاهرة',
  spectralType: SpectralType.type1,
  soil: SoilClass.c,
  importance: ImportanceGroup.iii,
  use: BuildingUse.residential,
  system: StructuralSystem.momentFrames,
  ductility: DuctilityLevel.limited,
  storeys: [
    for (var k = 0; k < storeys; k++)
      const SeismicStorey(
        heightM: 3,
        deadKN: 1000,
        liveKN: 0,
        elasticDriftM: 0.0018,
      ),
  ],
  planLengthM: 20,
  planWidthM: 20,
  regularInPlan: true,
  regularInElevation: true,
  periodSource: PeriodSource.codeFormula,
  frictionCoefficient: 0.5,
  requiredOverturningFactor: 1.5,
  requiredSlidingFactor: 1.5,
);

void main() {
  setUp(() {
    AppState.instance.project = Project(
      name: 'r',
      modules: {
        'app': {'language': 'ar', 'theme': 'dark'},
      },
    );
  });

  test('a citation carries the book, the clause and the page', () {
    expect(seismicCitation('8-6-3-2', 'p.129'), contains('8-6-3-2'));
    expect(seismicCitation('8-6-3-2', 'p.129'), contains('كود ٢٠١'));
    expect(seismicCitation('8-6-3-2', 'p.129'), contains('p.129'));
    // The other book says so, and never reads as 201.
    expect(seismicCitation('6-8-2-3', 'p.6-84', book: '203'), contains('كود ٢٠٣'));
    expect(
      seismicCitation('6-8-2-3', 'p.6-84', book: '203'),
      isNot(contains('كود ٢٠١')),
    );
  });

  test('every check row the card builds names the book beside the clause', () {
    final report = SeismicActions.run(_cairo());
    expect(report.checks, isNotEmpty);
    for (final row in seismicCheckRows(report)) {
      expect(row.source, contains('كود ٢٠١'), reason: row.source);
    }
    for (final row in seismicChainRows(report)) {
      // A chain row with no clause is not a citation; the ones that carry a
      // clause must carry the book with it.
      if (row.source.contains('p.')) {
        expect(row.source, contains('كود ٢٠١'), reason: row.source);
      }
    }
  });

  test('a refused run names the book on the gate too', () {
    final report = SeismicActions.run(_cairo(storeys: 25));
    expect(report.gates, isNotEmpty);
    final sources = seismicGateRows(report.gates).map((r) => r.value);
    for (final s in sources) {
      if (s.trim().isEmpty) continue;
      expect(s, anyOf(contains('201'), contains('٢٠١')), reason: s);
    }
  });

  test('no seismic screen composes a clause and a page without the book', () {
    // The guard is the source itself: a raw «clause · page» in either file is a
    // citation that lost its book, and there is exactly one place that writes
    // the pair, `seismicCitation`.
    for (final path in [
      'lib/seismic_card.dart',
      'lib/seismic_screen.dart',
    ]) {
      final text = File(path).readAsStringSync();
      expect(
        text.contains('.clause} ·'),
        isFalse,
        reason: '$path composes a clause and a page without the book',
      );
    }
  });
}
