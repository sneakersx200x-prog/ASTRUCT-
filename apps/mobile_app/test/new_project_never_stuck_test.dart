// "I cannot add a project" has two shapes, and this file holds both of them.
//
// The first is a screen that stays on «Saving…»: the write never answers, no
// message appears, and the button never comes back. He cannot tell a slow disk
// from a broken app, so the only thing he can do is close it. Every create path
// must end in one of two states - the project, or a sentence with the reason
// and a live button - and that is what the first test asserts.
//
// The second is a project that is opened and not saved: `startProjectIfNone`
// made one in memory, so a project he started by opening a module was not in
// the Projects list and was gone when the app closed. The second test asks the
// folder, not the state.

import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:astruct/app_state.dart';
import 'package:astruct/new_project_screen.dart';
import 'package:astruct/project_store.dart';

/// A store whose create never answers, which is what a disk that has stopped
/// looks like from the screen.
class _SilentStore extends ProjectStore {
  @override
  Future<Project> createWithGeometry({
    required String name,
    required List<double> xSpans,
    required List<double> ySpans,
    required int floors,
    required double storeyHeightM,
  }) => Completer<Project>().future;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    AppState.instance.store.dispose();
    AppState.instance.store = ProjectStore();
    AppState.instance.project = null;
  });

  testWidgets('a create that never answers ends in a message, not in Saving…', (
    t,
  ) async {
    final silent = _SilentStore();
    addTearDown(silent.dispose);

    await t.pumpWidget(MaterialApp(home: NewProjectScreen(store: silent)));
    await t.pump();
    await t.enterText(find.byType(TextField).first, 'مشروع الاختبار');
    await t.pump();

    await t.tap(find.byType(FilledButton));
    await t.pump();
    expect(
      find.text('Saving…'),
      findsOneWidget,
      reason: 'the tap starts the write, and the screen says it is writing',
    );

    // The store's own deadline is 20 s; the screen must have ended by then.
    await t.pump(const Duration(seconds: 25));
    await t.pump();

    expect(
      find.text('Saving…'),
      findsNothing,
      reason: 'a create with no answer is not allowed to sit on Saving…',
    );
    expect(
      find.textContaining('not saved in time'),
      findsOneWidget,
      reason: 'it says what happened, in words he can act on',
    );
    expect(
      t.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNotNull,
      reason: 'the button comes back, so he can try again',
    );
  });

  testWidgets('a project started by opening a module reaches the folder', (
    t,
  ) async {
    late Directory dir;
    await t.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('started-project');
    });
    addTearDown(() async {
      await t.runAsync(() => dir.delete(recursive: true));
    });

    AppState.instance.store.dispose();
    AppState.instance.store = ProjectStore(root: dir);
    AppState.instance.project = null;

    // Inside runAsync: the store's write is real file I/O, and a future started
    // in the test's fake clock never gets to the disk.
    final p = (await t.runAsync(() async {
      final started = AppState.instance.startProjectIfNone('مشروع من موديول');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      return started;
    }))!;
    expect(AppState.instance.project, same(p));

    // Fire-and-forget is the point: the tile pushes the screen at once, so the
    // assertion waits for the write rather than for the call.
    final listed = await t.runAsync(() async {
      final deadline = DateTime.now().add(const Duration(seconds: 10));
      while (DateTime.now().isBefore(deadline)) {
        final list = await AppState.instance.store.list();
        if (list.any((q) => q.id == p.id)) return list;
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      return <Project>[];
    });

    expect(
      listed!.any((q) => q.id == p.id),
      isTrue,
      reason:
          'a project started by opening a module is in the Projects list, so '
          'closing the app does not lose it',
    );
  });
}
