// What a full conversation costs to open.
//
// The conversation is kept as questions and re-asked on open, so a page with
// fifty questions used to run the engine fifty times before it drew anything -
// which is the freeze the user reports as "the app hangs". This measures the
// open itself: wall clock around the pump, with a fifty-question thread on the
// project. It prints the number instead of asserting one, because a test that
// fails on a slow machine is a test people delete.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/assistant/assistant_answer.dart';
import 'package:astruct/assistant/assistant_index.dart';
import 'package:astruct/assistant/assistant_screen.dart';
import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Future<void> _fonts() async {
  for (final MapEntry<String, String> e in <String, String>{
    'Inter': 'assets/fonts/Inter.ttf',
    'IBM Plex Sans Arabic': 'assets/fonts/IBMPlexSansArabic-Regular.ttf',
    'MaterialIcons':
        '/tmp/tc/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  }.entries) {
    final File f = File(e.value);
    if (!f.existsSync()) continue;
    final FontLoader loader = FontLoader(e.key);
    loader.addFont(Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())));
    await loader.load();
  }
}

const List<String> _questions = <String>[
  'ليه S1 فشل؟', 'والحديد؟', 'والبلاطة؟', 'إيه الناقص؟', 'والبند؟',
];

void main() {
  setUpAll(_fonts);

  test('what the index costs and what fifty replays cost', () {
    final AppState state = AppState(webFonts: false, isAr: true);
    state.openProject(referenceProject(name: 'reference'));
    addTearDown(state.dispose);
    final Stopwatch build = Stopwatch()..start();
    final AssistantIndex index = AssistantIndex.build(state);
    build.stop();
    final Stopwatch replays = Stopwatch()..start();
    AssistantContext ctx = const AssistantContext();
    for (int i = 0; i < 50; i++) {
      final AssistantReply r = askInContext(index, _questions[i % _questions.length],
          arabic: true, context: ctx);
      ctx = r.context;
    }
    replays.stop();
    // ignore: avoid_print
    print('COST index=${build.elapsedMilliseconds}ms replays50=${replays.elapsedMilliseconds}ms');
    expect(index.hasProject, isTrue);
  });

  testWidgets('a fifty-question conversation opens in ... ms',
      (WidgetTester tester) async {
    final AppState state = AppState(webFonts: false, isAr: true);
    final Project p = referenceProject(name: 'reference');
    final List<String> thread = <String>[
      for (int i = 0; i < 50; i++) _questions[i % _questions.length],
    ];
    p.setValue('assistant', 'thread', thread);
    state.openProject(p);
    addTearDown(state.dispose);

    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final Stopwatch watch = Stopwatch()..start();
    await tester.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        home: const Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(body: AssistantScreen()),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    watch.stop();
    // ignore: avoid_print
    print('OPEN-COST cold ${watch.elapsedMilliseconds} ms for 50 questions');

    // The second open of the same conversation on the same values: the index is
    // built once per project state, so this one is the page and nothing else.
    final Stopwatch warm = Stopwatch()..start();
    await tester.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        home: const Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(body: AssistantScreen()),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    warm.stop();
    // ignore: avoid_print
    print('OPEN-COST warm ${warm.elapsedMilliseconds} ms for the same 50');
    expect(find.byType(AssistantScreen), findsOneWidget);
    expect(warm.elapsedMilliseconds, lessThan(200));
  });
}
