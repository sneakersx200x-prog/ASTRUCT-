// The crack row on the slab page, and the field it waits for.
//
// cl. 4-3-2 p.4-66 and Eq 4-83 to 4-85 p.4-67 apply to every panel, and the
// limit is Table 4-12 through the exposure section. The section has no default:
// a page that printed a width against nothing, or against the loosest class,
// would pass a slab that is over its limit. So the page prints the width and
// the limit when the section is there, and names the field when it is not.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/crack_section.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/slab/slab_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';

class _MemoryFiles implements ProjectFiles {
  final Map<String, String> held = <String, String>{};
  @override
  String get path => '(memory)';
  @override
  Future<void> delete(String name) async => held.remove(name);
  @override
  Future<bool> exists(String name) async => held.containsKey(name);
  @override
  Future<List<String>> names() async => held.keys.toList();
  @override
  Future<String> read(String name) async => held[name]!;
  @override
  Future<void> write(String name, String contents) async => held[name] = contents;
}

Future<List<String>> _page(WidgetTester tester, {required bool withSection}) async {
  final _MemoryFiles files = _MemoryFiles();
  final AppState app = AppState(webFonts: false, store: ProjectStore(files: files))
    ..isAr = false;
  final (Project project, SaveResult saved) = await app.createProject(
    'crack',
    xSpans: const <double>[4, 4],
    ySpans: const <double>[5, 5],
    floors: 3,
    storeyHeightM: 3.0,
    columnSideM: 0.5,
    beamWidthM: 0.25,
    slabThicknessM: 0.14,
  );
  expect(saved.ok, isTrue);
  project.setValue('slab', 'type', 0.0);
  project.setValue('slab', 'thickness', 140.0);
  project.setValue('slab', 'spanM', 4.0);
  project.setValue('slab', 'otherSpanM', 5.0);
  project.setValue('slab', 'wu', 12.0);
  project.setValue('slab', 'wLive', 3.0);
  project.setValue('slab', 'fcu', 30.0);
  project.setValue('slab', 'fy', 400.0);
  project.setValue('slab', 'barDia', 12.0);
  project.setValue('slab', 'shortContinuity', 0.0);
  project.setValue('slab', 'longContinuity', 0.0);
  project.setValue('cover', 'slab', 20.0);
  project.setValue('cover', 'column', 25.0);
  project.setValue('cover', 'beam', 25.0);
  if (withSection) {
    project.setValue('cover', kCrackSectionKey, 'second');
  }
  project.setValue('loads', 'gConc', 25.0);
  project.setValue('loads', 'finishes', 1.995);
  project.setValue('loads', 'plaster', 0.4);
  project.setValue('loads', 'partitions', 1.0);
  project.setValue('loads', 'extra', 0.0);
  project.setValue('loads', 'live', 3.0);
  project.setValue('loads', 'roofLive', 1.0);
  project.setValue('loads', 'roofFinishes', 1.5);

  await tester.binding.setSurfaceSize(const Size(1200, 5000));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(AppScope(
    state: app,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: SlabScreen(
          project: project,
          save: (Project q) async => SaveResult.saved(DateTime(2026, 12, 31)),
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
  return tester
      .widgetList<Text>(find.byType(Text))
      .map((Text w) => w.data ?? w.textSpan?.toPlainText() ?? '')
      .toList();
}

void main() {
  setUpAll(() => useLanguageForSession('en'));

  testWidgets('with an exposure section the page prints the width and its limit',
      (WidgetTester tester) async {
    final List<String> texts = await _page(tester, withSection: true);
    expect(
      texts.any((String t) => t.contains('0.20') && t.contains('mm')),
      isTrue,
      reason: 'the limit from Table 4-12, section 2, has to be on the page: '
          '${texts.where((String t) => t.contains("mm")).join(" | ")}',
    );
    expect(
      texts.where((String t) => t == 'Crack width').length,
      1,
      reason: 'one crack row for the panel',
    );
  });

  testWidgets('with no exposure section the row says so instead of passing',
      (WidgetTester tester) async {
    final List<String> texts = await _page(tester, withSection: false);
    expect(
      texts.where((String t) => t == 'Crack width').length,
      1,
      reason: 'the row is on the page either way - a row that disappears reads '
          'as a member with nothing to check',
    );
    expect(
      texts.any((String t) => t.contains('not computed')),
      isTrue,
      reason: 'no section, no limit, and the row says it is not computed',
    );
  });
}
