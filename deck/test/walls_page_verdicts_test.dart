// What the wall page says about a wall it has the numbers for.
//
// Two defects this file holds shut:
//   1. a row whose number the page prints above it read "not computed",
//      because the checks were fed from fields the screen never filled;
//   2. a check name on an Arabic screen was an English sentence, and a Latin
//      sentence inside an RTL line reverses the words around it.
//
// The fixture is a wall with every input the engine asks for, so every row has
// a verdict to state and none of them is "field missing".
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/model/model_from_project.dart';
import 'package:astruct/engine/design/walls/wall_engine.dart';
import 'package:astruct/engine/design/walls/walls_inputs_of.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/plate_kernel/bridge/wall_rows.dart';
import 'package:astruct/screens/walls/walls_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/engine/design/walls/walls_for_model.dart';

Project _fixture({bool withLoads = true, bool withDesign = true}) {
  final Project p = Project(name: 'حائط');
  p.modules['slab'] = <String, dynamic>{'fcu': 35.0, 'fy': 400.0};
  // The walls design reads a cover, and a cover needs the exposure section it
  // is raised against: designCoverOrNull answers null without one, and the page
  // then refuses every wall with 'cover is not entered'. The fixture carried
  // neither, so six rows of this file were red for a missing input rather than
  // for a wrong verdict.
  p.modules['cover'] = <String, dynamic>{'column': 25.0, 'crackSection': 'first'};
  p.modules['model'] = <String, dynamic>{
    'xSpans': <double>[4.0, 4.0, 4.0],
    'ySpans': <double>[4.0, 4.0],
    'storeyHeights': <double>[3.0],
    'floors': 1.0,
    'columnSideM': 0.4,
    'beamWidthM': 0.25,
    'slabThicknessM': 0.14,
  };
  p.modules['walls'] = <String, dynamic>{
    'rows': <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'W1',
        'x0': 0.0,
        'y0': 0.0,
        'x1': 4.0,
        'y1': 0.0,
        't': 200.0,
        'h': 3000.0,
        'level': 0,
      },
    ],
    // The bar the walls are detailed to. The page used to read the config's
    // 16 mm default, so no fixture typed it; it is stated here now, at the same
    // 16 mm, because a number the design reads belongs in the project.
    'dc': 16.0,
    'ka': 0.8,
    'cbd': 0.85,
    'verticalBarMm': 12.0,
    'verticalSpacingMm': 200.0,
    'horizontalBarMm': 12.0,
    'horizontalSpacingMm': 200.0,
    'rhoPct': 0.25,
    if (withDesign)
      'design': <String, dynamic>{
        'W1': <String, dynamic>{
          'lf': 2860.0,
          'k': 1.0,
          'support': 1.0,
          'bracing': 1.0,
        },
      },
    if (withLoads)
      'loads': <String, dynamic>{
        'W1': <String, dynamic>{
          'qU': 300.0,
          'pu': 200.0,
          'm2': 150.0,
          'm1': 150.0,
          'seismic': true,
        },
      },
  };
  return p;
}

/// The design the page draws, built the way the page builds it.
WallDesign _design(Project p) {
  final BuildingModel m = modelFor3D(p)!;
  final Map<String, dynamic>? loads =
      (p.modules['walls']!['loads'] as Map?)?.cast<String, dynamic>();
  final Map<String, dynamic>? one =
      (loads?['W1'] as Map?)?.cast<String, dynamic>();
  double? at(String k) => (one?[k] as num?)?.toDouble();
  final List<WallNode> walls = <WallNode>[
    for (final WallNode w in m.walls!)
      w.withLoads(
        qUKn: at('qU'),
        puKn: at('pu'),
        m2Knm: at('m2'),
        m1Knm: at('m1'),
        seismicWall: one?['seismic'] as bool?,
      ),
  ];
  final List<String> refusals = <String>[];
  final List<WallDesign> ds = wallDesignsForModel(
    walls: walls,
    inputs: wallsInputsOf(p, m),
    refusals: refusals,
  );
  expect(
    refusals,
    isEmpty,
    reason: 'the wall was refused: ${refusals.join(' · ')}',
  );
  expect(ds, hasLength(1));
  return ds.single;
}

Check _row(WallDesign d, String id) =>
    d.checks.firstWhere((Check c) => c.id == id);

void main() {
  // A refusal is read by an engineer on an Arabic page, and it names the input
  // it is waiting for. An English sentence, or an English name inside an Arabic
  // one, is the failure a reader sees at once - and the reason the names in
  // `WallInputsOfProject.missing` are dictionary keys.
  test('the refusal is Arabic on an Arabic page, names and all', () {
    currentLanguage = 'ar';
    addTearDown(() => currentLanguage = 'en');
    final Project p = _fixture();
    final Map<String, dynamic> walls =
        (p.modules['walls']! as Map).cast<String, dynamic>();
    walls.remove('dc');
    walls.remove('rhoPct');
    final BuildingModel m = modelFor3D(p)!;
    final List<String> refusals = <String>[];
    final List<WallDesign> ds = wallDesignsForModel(
      walls: m.walls!.toList(),
      inputs: wallsInputsOf(p, m),
      refusals: refusals,
    );
    expect(ds, isEmpty);
    final String line = refusals.single;
    expect(line, contains('الحوائط مش محسوبة'));
    expect(line, contains('نسبة التسليح'), reason: 'the name is Arabic');
    expect(line, isNot(contains('not computed')));
    expect(line, isNot(contains('steel ratio')));
  });

  test('every wall row has a verdict when the inputs are there', () {
    final WallDesign d = _design(_fixture());
    for (final String id in <String>[
      'slenderness',
      'axial_6_56',
      'steel_min',
      'moment',
      'mn_interaction',
      'horizontal_area',
      'total_vertical_floor_6_5',
      'shear_65',
      'seismic_concentrated',
    ]) {
      expect(
        _row(d, id).verdict,
        isNot(CheckVerdict.notComputed),
        reason: '$id has its inputs, so it has an answer',
      );
    }
    // The shear is the row the reader saw "not computed" under a printed Q_u.
    // It is a state now and not a value with a limit: it carried the demand as
    // its value, the capacity as its limit and the direction flag the wrong way
    // round, so a screen reading the flag coloured a wall green for being over
    // its capacity. The two numbers live in the sentence.
    expect(_row(d, 'shear_65').verdict, CheckVerdict.pass);
    expect(_row(d, 'shear_65').qualitative, isTrue);
    expect(_row(d, 'shear_65').noteEn, contains('against a capacity of'));
  });

  test('a wall without Q_u says the shear was not entered', () {
    final WallDesign d = _design(_fixture(withLoads: false));
    expect(_row(d, 'shear_65').verdict, CheckVerdict.notComputed);
    expect(_row(d, 'shear_65').hasFillIn, isTrue);
  });

  test('the ends row is the bundle the schedule cuts', () {
    final WallDesign d = _design(_fixture());
    final Check ends = _row(d, 'seismic_concentrated');
    expect(ends.verdict, CheckVerdict.pass);
    // One end: the clause's 0.2 per cent of the gross section.
    expect(ends.value, isNotNull);
    expect(ends.limit, isNotNull);
    expect(ends.value! + 1e-6, greaterThanOrEqualTo(ends.limit!));
    expect(d.endBarCountPerEnd, isNotNull);
    expect(d.endBarDiaMm, isNotNull);
  });

  test('a wall without its design inputs names the fields it waits for', () {
    final WallDesign d = _design(_fixture(withDesign: false));
    for (final String id in <String>['slenderness', 'axial_6_56']) {
      expect(_row(d, id).verdict, CheckVerdict.notComputed);
      expect(_row(d, id).hasFillIn, isTrue, reason: '$id says what is missing');
    }
  });

  test('no wall row carries an English word in Arabic', () {
    final WallDesign d = _design(_fixture());
    final RegExp latinWord = RegExp('[A-Za-z]{2,}');
    for (final Check c in d.checks) {
      final String ar = arOf(c.nameKey);
      expect(
        latinWord.hasMatch(ar),
        isFalse,
        reason: 'the row "${c.id}" reads "$ar" - a name on an Arabic screen is '
            'Arabic, and the clause numbers stay Latin',
      );
    }
  });

  test('a wall with no thickness says so, and never prints a zero', () {
    // The card printed the three dimensions with ?? 0, so a wall drawn and not
    // yet given a thickness read "W1 - 0 x 0 x 0 mm": a dimension a reader
    // could believe, on the line that says which wall the card is about.
    const WallInput full =
        WallInput(id: 'W1', t: 200, length: 4000, height: 3000);
    expect(wallSizeLabel(full), 'W1 — 200 × 4000 × 3000 mm');

    // No dimension reads zero: every number on the line is a number the wall
    // has, and a missing one is a name.
    Iterable<String> numbersOf(String l) =>
        RegExp(r'\d+').allMatches(l).map((RegExpMatch m) => m.group(0)!);

    const WallInput noThickness =
        WallInput(id: 'W2', length: 4000, height: 3000);
    final String label = wallSizeLabel(noThickness);
    expect(label, contains(tr('the thickness is not stated')));
    expect(label, contains('4000'));
    expect(numbersOf(label), isNot(contains('0')));

    const WallInput nothing = WallInput(id: 'W3');
    final String bare = wallSizeLabel(nothing);
    expect(bare, contains(tr('the length is not stated')));
    expect(numbersOf(bare), isNot(contains('0')));
  });

  test('an intersection is REVIEW, and the end rule still runs', () {
    // cl 6-8-3-3-3 (أ) sends concentrated steel to every end, corner and
    // intersection. The paper states the amount for an end and nothing for an
    // intersection, so the wall is REVIEW - not PASS on the numbers it does
    // hold, and not a number chosen here.
    const WallConfig c = WallConfig(
      fcu: 35,
      fy: 400,
      fcd: 15,
      dc: 16,
      dcs: 8,
      ka: 0.8,
      cbd: 0.85,
      cover: 25,
    );
    const WallInput plain = WallInput(
      id: 'W3',
      t: 200,
      length: 4000,
      height: 3000,
      lf: 2860,
      k: 1,
      support: 1,
      bracing: 1,
      rhoPct: 0.25,
      puKn: 200,
      m2Knm: 150,
      m1Knm: 150,
      qU: 300,
      seismicWall: true,
    );
    final WallDesign loose = designWall(plain, c);
    final Check none = loose.checks.firstWhere(
      (Check ch) => ch.id == 'seismic_intersections',
    );
    expect(none.verdict, CheckVerdict.notApplicable);
    expect(loose.verdict, isNot(CheckVerdict.review));

    final WallDesign tee = designWall(
      const WallInput(
        id: 'W3',
        t: 200,
        length: 4000,
        height: 3000,
        lf: 2860,
        k: 1,
        support: 1,
        bracing: 1,
        rhoPct: 0.25,
        puKn: 200,
        m2Knm: 150,
        m1Knm: 150,
        qU: 300,
        seismicWall: true,
        endJoints: <WallEndJoint>[
          WallEndJoint(kind: 'tee', otherIds: <String>['W1']),
          WallEndJoint(kind: 'corner', otherIds: <String>['W2']),
        ],
      ),
      c,
    );
    final Check hit = tee.checks.firstWhere(
      (Check ch) => ch.id == 'seismic_intersections',
    );
    expect(hit.verdict, CheckVerdict.review);
    expect(hit.noteEn, contains('UNDETERMINED'));
    expect(hit.noteEn, contains('W1'));
    // A corner is an end meeting an end: the end rule covers it, and it is not
    // reported as an unread intersection.
    expect(hit.noteEn, isNot(contains('W2')));
    // The minimum the paper does state is not withdrawn because a second
    // condition is unread.
    final Check ends = tee.checks.firstWhere(
      (Check ch) => ch.id == 'seismic_concentrated',
    );
    expect(ends.verdict, CheckVerdict.pass);
    // And the wall as a whole is a question, not a pass.
    expect(tee.verdict, CheckVerdict.review);
  });

  testWidgets('the page draws the Arabic names and the computed verdicts', (
    WidgetTester t,
  ) async {
    t.view.physicalSize = const Size(900, 2100);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);

    final AppState state = AppState(isAr: true, themeMode: ThemeMode.dark);
    addTearDown(state.dispose);
    state.openProject(_fixture());

    await t.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
          builder: (BuildContext context, Widget? child) => Directionality(
            textDirection: TextDirection.rtl,
            child: child ?? const SizedBox.shrink(),
          ),
          home: const Scaffold(body: WallsScreen()),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 300));

    // The bidi isolates the app puts around a clause number are not part of
    // what the reader sees, so they are stripped before comparing.
    String clean(String s) =>
        s.replaceAll(RegExp('[\u2066-\u2069]'), '').trim();
    List<String> onScreen() => <String>[
      for (final Element e in find.byType(Text).evaluate())
        clean((e.widget as Text).data ?? ''),
    ];
    // The page is a ListView, and a ListView builds only what is on screen: a
    // single pass read the top of the page and called everything below it
    // missing. The tie-beam card sat at the bottom and was never built, which
    // is how a wall with tie beams came to say nothing about the six fields it
    // was waiting for. The card is at the top now, and the test reads the page
    // in two passes so neither end of it can go unseen.
    final Set<String> collected = <String>{...onScreen()};
    for (int i = 0; i < 8; i++) {
      await t.drag(find.byType(ListView).first, const Offset(0, -700));
      await t.pump(const Duration(milliseconds: 120));
      collected.addAll(onScreen());
    }
    final List<String> texts = collected.toList();
    // The names are on the page, in Arabic.
    expect(texts, contains('القص، 6-8-3-5'));
    expect(texts, contains('النحافة مقابل حد الجدول 6-13'));
    // The row the reader saw as "not computed" under a printed Q_u is a verdict.
    expect(texts, contains('عدى'));
    // A row nobody could compute is not left standing on its own: it says
    // which field it is waiting for.
    // The card prints the wall's own verdict at the top as well as each row's,
    // so one of these is the header and the rest are rows.
    // The tie beam of cl 6-8-3-7 is a condition on another element: it prints
    // in its own card, with the field it waits for, and it no longer puts «not
    // computed» over a wall whose own rows all pass. The header was the only
    // «مش محسوب» on this page and it is gone.
    expect(texts.where((String s) => s == 'مش محسوب'), isEmpty);
    expect(
      texts,
      contains('محتاج بيانات — الكمرات الرابطة بين حوائط القص'),
      reason: 'the beam still says what it waits for, in its own card',
    );
    expect(texts.where((String s) => s.startsWith('ناقص حقل')).length, 1);
    // The schedule's role is Arabic too.
    expect(
      texts.any((String s) => s.contains('رأسي، كل وش')),
      isTrue,
      reason: 'the schedule line is Arabic on an Arabic page',
    );
  });
}
