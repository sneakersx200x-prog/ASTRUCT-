import 'package:material_ui/material_ui.dart' show Size, TextButton;
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/app_state.dart';
import 'package:astruct/feedback/feedback_entry.dart';
import 'package:astruct/feedback/feedback_screen.dart';
import 'package:astruct/feedback/feedback_store.dart';

import 'app_frame.dart';

FeedbackEntry _entry(int i) => FeedbackEntry(
  id: 'r$i',
  at: DateTime(2026, 12, 25, 14, 12),
  screen: 'Beams',
  subtitle: 'BEAMS / DESIGN',
  language: 'ar',
  theme: 'dark',
  version: '1.18.3',
  build: 34,
  commit: 'b2b77cf',
  shown: const ['عرض الكمرة 250', 'التحقق: القص'],
  log: const [],
  note: 'الشاشة فضيت لما كتبت ٢٥٠',
);

Future<void> _fill(FeedbackStore store, int n) async {
  for (var i = 0; i < n; i++) {
    await store.add(_entry(i));
  }
}

Future<void> _pump(WidgetTester tester, FeedbackStore store) async {
  tester.view.physicalSize = const Size(390, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(appFrame(FeedbackScreen(store: store)));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('past two hundred the page says the count, and offers a delete', (
    tester,
  ) async {
    AppState.instance.setLanguage('ar');
    final store = FeedbackStore(files: _MemoryFiles());
    await tester.runAsync(() => _fill(store, 201));
    await _pump(tester, store);
    await tester.pumpAndSettle();
    expect(find.textContaining('عندك 201 بلاغ'), findsOneWidget);
    // The sentence is a warning, not a cut: the app deletes nothing on its own.
    expect(find.textContaining('مفيش حاجة بتتمسح لوحدها'), findsOneWidget);
    // The delete is offered, and is shut until an export has carried the batch.
    expect(find.text('امسح اللي اتصدّر'), findsOneWidget);
    final del = tester.widget<TextButton>(
      find.widgetWithText(TextButton, 'امسح اللي اتصدّر'),
    );
    expect(del.onPressed, isNull);
  });

  testWidgets('at two hundred there is no banner', (tester) async {
    AppState.instance.setLanguage('ar');
    final store = FeedbackStore(files: _MemoryFiles());
    await tester.runAsync(() => _fill(store, 200));
    await _pump(tester, store);
    await tester.pumpAndSettle();
    expect(find.textContaining('عندك 200 بلاغ'), findsNothing);
    expect(find.textContaining('مفيش حاجة بتتمسح لوحدها'), findsNothing);
  });

  test('a delete takes only what the export carried', () {
    final reports = [_entry(1), _entry(2), _entry(3)];
    // The export carried the first two; the third arrived while it ran.
    final doomed = reportsToDelete(reports, {'r1', 'r2'});
    expect(doomed.map((r) => r.id), ['r1', 'r2']);
    // Nothing exported, nothing to delete.
    expect(reportsToDelete(reports, const {}), isEmpty);
  });
}

class _MemoryFiles implements FeedbackFiles {
  final Map<String, String> files = {};

  @override
  String get folderName => 'memory';

  @override
  Future<List<String>> names() async => files.keys.toList()..sort();

  @override
  Future<String?> read(String name) async => files[name];

  @override
  Future<void> write(String name, String data) async => files[name] = data;

  @override
  Future<void> remove(String name) async => files.remove(name);
}
