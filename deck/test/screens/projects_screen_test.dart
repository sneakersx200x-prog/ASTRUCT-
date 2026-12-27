// The projects list shows a man his projects.
//
// A project with its grid entered and its loads not is still a project with a
// floor count and two dimensions. The card used to replace that line with the
// design's refusal - "not built yet, the project shows no engineering" - and a
// man looking at his own list read a refusal where his building was. The
// refusal is a mark beside the dimensions now, and it carries its reason.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/screens/projects_screen.dart';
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
  Future<void> write(String name, String contents) async {
    held[name] = contents;
  }

  void put(Project p) => held['${p.id}.json'] = jsonEncode(p.toJson());
}

void main() {
  testWidgets('a project with no loads still shows its dimensions', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final _MemoryFiles files = _MemoryFiles();
    final ProjectStore store = ProjectStore(files: files);
    final (Project villa, _) = await store.create('فيلا ٠٤');
    villa.setValue('model', 'xSpans', <double>[5, 5, 5]);
    villa.setValue('model', 'ySpans', <double>[6, 6]);
    villa.setValue('model', 'floors', 5);
    villa.setValue('model', 'storeyHeights', <double>[3.5, 3.0, 3.0, 3.0, 3.0]);
    villa.setValue('model', 'columnSideM', 0.50);
    villa.setValue('model', 'beamWidthM', 0.25);
    villa.setValue('model', 'slabThicknessM', 0.14);
    villa.modified = DateTime(2026, 12, 27, 16, 57);
    files.put(villa);

    final AppState state = AppState(
      webFonts: false,
      store: ProjectStore(files: files),
    );
    addTearDown(state.dispose);
    state.openProject(await state.store.read('${villa.id}.json'));

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: AppTheme.build(Brightness.light, isAr: false, webFonts: false),
          home: const Scaffold(body: SafeArea(child: ProjectsScreen())),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));

    // The dimensions are the project's own: 3 x 5.0 = 15.0 m wide, 2 x 6.0 =
    // 12.0 m deep, five floors.
    expect(find.textContaining('width 15.0 m', skipOffstage: false), findsOneWidget);
    expect(find.textContaining('depth 12.0 m', skipOffstage: false), findsOneWidget);
    expect(find.textContaining('Floors 5', skipOffstage: false), findsOneWidget);
    // And the mark is beside them, not in their place, with the key that is
    // missing as its reason.
    // The mark says what to do about it, not only how many: a count on its own
    // tells a man something is wrong and leaves him to guess where to fix it.
    expect(find.textContaining('loads missing (11)', skipOffstage: false),
        findsOneWidget);
    expect(find.textContaining('enter them on the loads screen', skipOffstage: false),
        findsOneWidget);
    // The engineer's name for the field, not the key the project stores it
    // under: the same label the loads screen prints for the same input.
    expect(find.textContaining('Concrete unit weight', skipOffstage: false),
        findsOneWidget);
    expect(find.textContaining('loads.gConc', skipOffstage: false), findsNothing);
    // The refusal line the card used to show is gone from this card.
    expect(find.textContaining('no geometry', skipOffstage: false), findsNothing);
  });

  testWidgets('the field name is one widget, so it cannot break mid-name', (
    WidgetTester tester,
  ) async {
    // 320 px: narrow enough that the mark and the name do not share a line. The
    // name must still be one piece of text - «وزن المكعب للخرسانة» is one
    // field, and a layout that breaks it between its two words reads as two.
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final _MemoryFiles files = _MemoryFiles();
    final ProjectStore store = ProjectStore(files: files);
    final (Project villa, _) = await store.create('فيلا ٠٤');
    villa.setValue('model', 'xSpans', <double>[5, 5, 5]);
    villa.setValue('model', 'ySpans', <double>[6, 6]);
    villa.setValue('model', 'floors', 5);
    villa.setValue('model', 'storeyHeights', <double>[3.5, 3.0, 3.0, 3.0, 3.0]);
    villa.setValue('model', 'columnSideM', 0.50);
    villa.setValue('model', 'beamWidthM', 0.25);
    villa.setValue('model', 'slabThicknessM', 0.14);
    files.put(villa);

    final AppState state = AppState(
      webFonts: false,
      store: ProjectStore(files: files),
    );
    addTearDown(state.dispose);
    state.openProject(await state.store.read('${villa.id}.json'));

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
          home: const Scaffold(body: SafeArea(child: ProjectsScreen())),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));

    // One Text holds the whole name. Two Texts - the name split at its space -
    // is the defect: the reader sees two fields where there is one. This test
    // runs in English, where the name is four words and splits just as readily.
    expect(find.textContaining('Concrete unit weight', skipOffstage: false),
        findsOneWidget);
    expect(find.textContaining('Concrete', skipOffstage: false), findsOneWidget);
  });
}
