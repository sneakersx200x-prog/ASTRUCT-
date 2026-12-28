import 'package:astruct/diagnostics/project_transfer.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_export.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/export_file.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// The two buttons that decide whether his work survives a lost key.
class _MemoryFiles implements ProjectFiles {
  final Map<String, String> files = <String, String>{};

  @override
  String get path => '/memory';

  @override
  Future<void> delete(String name) async => files.remove(name);

  @override
  Future<bool> exists(String name) async => files.containsKey(name);

  @override
  Future<List<String>> names() async => files.keys.toList();

  @override
  Future<String> read(String name) async => files[name]!;

  @override
  Future<void> write(String name, String contents) async {
    files[name] = contents;
  }
}

Project _p(String id, String name, {DateTime? modified}) => Project(
      name: name,
      id: id,
      created: DateTime(2026, 12, 1),
      modified: modified ?? DateTime(2026, 12, 20, 10),
    )..modules['model'] = <String, dynamic>{'floors': 4};

void main() {
  late _MemoryFiles files;
  late ProjectStore store;
  late List<(String, String)> saved;
  PickedText? toPick;

  setUp(() {
    files = _MemoryFiles();
    store = ProjectStore(files: files);
    saved = <(String, String)>[];
    toPick = null;
  });

  Future<void> pump(WidgetTester tester) async {
    final AppState state = AppState(isAr: true, webFonts: false, store: store);
    addTearDown(state.dispose);
    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
          darkTheme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
          themeMode: ThemeMode.dark,
          home: Scaffold(
            body: ProjectTransfer(
              store: store,
              now: DateTime(2026, 12, 28, 11, 5),
              save: (String name, String text) async {
                saved.add((name, text));
                return const ExportResult(ExportPlace.downloads);
              },
              pick: () async => toPick ?? const PickedText.cancelled(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }


  testWidgets('the labels fit inside their buttons on a phone',
      (WidgetTester tester) async {
    // A button whose text is cut in three lines, or split inside a word, is a
    // button nobody reads. The check is on the box the text occupies, not on
    // the text existing: "found it on screen" was true of the broken one too.
    tester.view.physicalSize = const Size(1080, 2340); // 360 x 780 at 3x
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await pump(tester);

    for (final String label in <String>['صدّر كل المشاريع', 'استورد مشاريع']) {
      final Finder text = find.text(label);
      expect(text, findsOneWidget);
      final Size textSize = tester.getSize(text);
      final Size buttonSize = tester.getSize(
        find.ancestor(of: text, matching: find.byType(OutlinedButton)),
      );
      expect(textSize.width, lessThanOrEqualTo(buttonSize.width),
          reason: '"$label" is wider than its button');
      expect(textSize.height, lessThan(buttonSize.height),
          reason: '"$label" is taller than its button');
      // One line: a wrapped label on a phone is the failure this test exists for.
      final RenderParagraph paragraph =
          tester.renderObject<RenderParagraph>(text);
      expect(paragraph.didExceedMaxLines, isFalse);
      expect(textSize.height, lessThan(24),
          reason: '"$label" took more than one line');
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('every project leaves in one file, named with the day',
      (WidgetTester tester) async {
    await store.writeAsIs(_p('a', 'عمارة النيل'));
    await store.writeAsIs(_p('b', 'فيلا المعادي'));
    await pump(tester);

    await tester.tap(find.text('صدّر كل المشاريع'));
    await tester.pumpAndSettle();

    expect(saved.length, 1);
    expect(saved.single.$1, 'astruct-projects-2026-12-28-1105.json');
    final ExportRead back = decodeExport(saved.single.$2);
    expect(back.ok, isTrue, reason: back.failure?.sentence);
    expect(back.projects!.length, 2);
    expect(find.textContaining('مجلد التنزيلات'), findsOneWidget);
  });

  testWidgets('a phone with no projects says so instead of writing an empty file',
      (WidgetTester tester) async {
    await pump(tester);
    await tester.tap(find.text('صدّر كل المشاريع'));
    await tester.pumpAndSettle();
    expect(saved, isEmpty);
    expect(find.text('مفيش مشروع يتصدّر.'), findsOneWidget);
  });

  testWidgets('an import of projects that are not here needs no question',
      (WidgetTester tester) async {
    toPick = PickedText(encodeAll(<Project>[_p('a', 'عمارة')]));
    await pump(tester);

    await tester.tap(find.text('استورد مشاريع'));
    await tester.pumpAndSettle();

    expect(find.text('أستبدل مشاريع على الموبايل؟'), findsNothing);
    expect(files.files.containsKey('a.json'), isTrue);
    expect(find.textContaining('اتضاف: 1'), findsOneWidget);
  });

  testWidgets('an older copy is a question, and Cancel writes nothing',
      (WidgetTester tester) async {
    await store.writeAsIs(_p('a', 'عمارة', modified: DateTime(2026, 12, 25)));
    final Project older = _p('a', 'عمارة', modified: DateTime(2026, 12, 2));
    older.modules['model']!['floors'] = 9;
    toPick = PickedText(encodeAll(<Project>[older]));
    await pump(tester);

    await tester.tap(find.text('استورد مشاريع'));
    await tester.pumpAndSettle();

    expect(find.text('أستبدل مشاريع على الموبايل؟'), findsOneWidget);
    expect(find.textContaining('أقدم من النسخة'), findsOneWidget);
    await tester.tap(find.text('إلغاء'));
    await tester.pumpAndSettle();

    final Project onPhone = await store.read('a.json');
    expect(onPhone.modules['model']!['floors'], 4,
        reason: 'Cancel has to leave the phone exactly as it was');
  });

  testWidgets('Replace writes the file he agreed to', (WidgetTester tester) async {
    await store.writeAsIs(_p('a', 'عمارة', modified: DateTime(2026, 12, 25)));
    final Project older = _p('a', 'عمارة', modified: DateTime(2026, 12, 2));
    older.modules['model']!['floors'] = 9;
    toPick = PickedText(encodeAll(<Project>[older]));
    await pump(tester);

    await tester.tap(find.text('استورد مشاريع'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('استبدال'));
    await tester.pumpAndSettle();

    final Project onPhone = await store.read('a.json');
    expect(onPhone.modules['model']!['floors'], 9);
    expect(find.textContaining('اتبّدل: 1'), findsOneWidget);
  });

  testWidgets('a file that is not a project file says why', (WidgetTester tester) async {
    toPick = const PickedText('{"hello":1}');
    await pump(tester);
    await tester.tap(find.text('استورد مشاريع'));
    await tester.pumpAndSettle();
    expect(find.textContaining('ده مش ملف مشاريع'), findsOneWidget);
    expect(files.files, isEmpty);
  });
}
