// The durability condition of tables (2-21) to (2-23) on the cover card.
//
// The engine reads `cover/durabilityCondition` and takes the greatest of three
// covers: the fire table's, this table's, and table 4-13's. Nothing on any
// screen wrote the key, so the third cover was absent on every project and the
// engine read a condition nobody had chosen. The row is the only way the value
// gets written, so these tests hold the three things it has to do:
//   · it starts unset, and says so - a cover of zero would read as "nothing is
//     asked for", which is the one thing an unset environment does not mean;
//   · every condition on it prints Arabic, not the id the project stores;
//   · choosing one writes the key the engine reads, and the cover that follows
//     is that row's cover.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/covers/cover_table.dart';
import 'package:astruct/engine/input/covers/durability_table.dart';
import 'package:astruct/engine/input/tools/crack_width.dart' show ExposureSection;
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/screens/inputs_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

/// The row's label as the card paints it: the dictionary's Arabic, not the
/// English key it is written with.
/// The row's label, as the key the card passes to the dictionary.
///
/// A test that writes the Arabic itself is a second copy of the dictionary, so
/// the test names the key and translates it where it uses it. The key is a
/// constant and not a call: a `tr(...)` hidden inside a getter is a translation
/// no guard can read - the finder guard cannot see the literal, and a key that
/// is not in the dictionary would pass the same way.
const String kRowLabelKey = 'Durability condition, tables 2-21 to 2-23';

Future<void> _fonts() async {
  const Map<String, String> faces = <String, String>{
    'Inter': 'assets/fonts/Inter.ttf',
    'IBM Plex Sans Arabic': 'assets/fonts/IBMPlexSansArabic-Regular.ttf',
    'Roboto': 'assets/fonts/Inter.ttf',
    'MaterialIcons': 'test/fixtures/fonts/MaterialIcons-Regular.otf',
  };
  for (final MapEntry<String, String> e in faces.entries) {
    final File f = File(e.value);
    if (!f.existsSync()) continue;
    final FontLoader l = FontLoader(e.key);
    l.addFont(Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())));
    await l.load();
  }
}

Project _project() => Project(
  name: 'فيلا ٣',
  modules: <String, Map<String, dynamic>>{
    'cover': <String, dynamic>{
      'fireHours': 2,
      'slab': 25.0,
      'beam': 30.0,
      'column': 40.0,
      'footing': 40.0,
      'slabThickness': 140.0,
      'exposure': 'carbonation',
      'aggregate': 'carbonate',
      'beamSupport': 'continuous',
      'prestressed': 'no',
    },
    'model': <String, dynamic>{
      'xSpans': <double>[5, 5],
      'ySpans': <double>[6, 6],
      'floors': 1,
      'storeyHeights': <double>[3.0],
      'columnSideM': 0.5,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.14,
    },
    'slab': <String, dynamic>{'fcu': 30.0, 'barDia': 12.0},
  },
);

Future<AppState> _pump(WidgetTester tester, Project project) async {
  await tester.binding.setSurfaceSize(const Size(390, 2400));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final AppState s = AppState(webFonts: false)..isAr = true;
  s.openProject(project);
  await tester.pumpWidget(
    AppScope(
      state: s,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        builder: (BuildContext c, Widget? w) =>
            Directionality(textDirection: TextDirection.rtl, child: w!),
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: InputsScreen(
              inputs: ProjectInputs(project: project, beamWidthMm: 250),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
  return s;
}

Finder _row() => find.ancestor(
  of: find.text(tr('Durability condition, tables 2-21 to 2-23')),
  matching: find.byType(DropdownButtonFormField<String>),
);

void main() {
  setUpAll(_fonts);

  setUp(() {
    useLanguageForSession('ar');
  });

  testWidgets('the row is on the card, and it starts not set', (
    WidgetTester tester,
  ) async {
    final Project p = _project();
    await _pump(tester, p);

    expect(_row(), findsOneWidget, reason: 'the card carries no durability row');
    // The closed field says it is not set. It does not print a cover, and it
    // does not print zero.
    // Two: the closed field's value, and the helper line under it. Both say
    // the same word, and neither says a number.
    expect(
      // The word is the card's, read from the dictionary rather than typed: a
      // test that spells the Arabic itself is a second copy of it.
      find.descendant(of: _row(), matching: find.text(tr('not set'))),
      findsWidgets,
      reason: 'an unset condition does not read as "not set"',
    );
    expect(
      projectDurabilityCondition(p),
      isNull,
      reason: 'the project gained a condition nobody chose',
    );
  });

  testWidgets('choosing a condition writes the key, and its cover follows', (
    WidgetTester tester,
  ) async {
    final Project p = _project();
    await _pump(tester, p);

    await tester.tap(_row());
    await tester.pumpAndSettle();
    // The Arabic of the row the print calls "wet and dry cycles with chlorides".
    const String item =
        'دورات بلل وجفاف مع كلوريدات، كباري ورصف طرق وممرات طائرات ومواقف';
    expect(find.text(item), findsWidgets, reason: 'the item prints no Arabic');
    await tester.tap(find.text(item).last);
    await tester.pumpAndSettle();

    expect(
      p.value<String>('cover', kDurabilityConditionKey),
      'chlorides_wet_dry_cycles',
      reason: 'the row did not write the key the engine reads',
    );
    final DurabilityCondition? chosen = projectDurabilityCondition(p);
    expect(chosen, isNotNull);
    // Table (2-22), wet and dry cycles with chlorides: 60 mm reinforced.
    expect(chosen!.coverReinforcedMm, 60);
  });

  test('the durability cover is a floor, and it is named when it governs', () {
    // Table (2-22), wet and dry cycles with chlorides, asks 60 mm. A member
    // typed at 25 with a fire cover of 30 is designed at 60, and the row says
    // the environment table is the one that set it - a cover of 60 that came
    // from a clause is a different fact from one the engineer typed.
    final DesignCover d = designCover(
      typedMm: 25,
      section: ExposureSection.second,
      column: CoverColumn.general,
      fcu: 30,
      largestBarMm: 12,
      fireMm: 30,
      durabilityMm: 60,
    );
    expect(d.mm, 60);
    expect(d.governs, CoverGoverns.durability);
    expect(d.durabilityMm, 60);
    // With no condition chosen the floor is zero, and zero is not a
    // requirement: the fire clause governs and nothing is invented.
    final DesignCover none = designCover(
      typedMm: 25,
      section: ExposureSection.second,
      column: CoverColumn.general,
      fcu: 30,
      largestBarMm: 12,
      fireMm: 30,
    );
    expect(none.mm, 30);
    expect(none.governs, CoverGoverns.fire);
    expect(none.durabilityMm, 0);
  });

  testWidgets('a chosen condition moves the cover the card prints', (
    WidgetTester tester,
  ) async {
    // The row writes the key; this is the number that has to follow it. A row
    // that writes a key nothing reads is an input that changes nothing.
    final Project p = _project();
    p.setValue('cover', kDurabilityConditionKey, 'chlorides_wet_dry_cycles');
    await _pump(tester, p);

    expect(
      find.textContaining('60'),
      findsWidgets,
      reason: 'the card still prints a cover below the condition it holds',
    );
  });

  test('every condition prints Arabic, and none prints its id', () {
    expect(kDurabilityConditions, hasLength(12));
    for (final DurabilityCondition c in kDurabilityConditions) {
      final String text = tr(c.id);
      expect(
        text,
        isNot(c.id),
        reason: '${c.id} has no Arabic in the dictionary, so the row would '
            'print the id the project stores',
      );
      expect(
        RegExp(r'[\u0600-\u06FF]').hasMatch(text),
        isTrue,
        reason: '${c.id} prints "$text", which is not Arabic',
      );
    }
  });
}
