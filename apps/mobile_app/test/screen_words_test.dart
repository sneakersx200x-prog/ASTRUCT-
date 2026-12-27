import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'app_frame.dart';

// The dump reads what the reader can see, not what happens to be in the tree.
// Offstage, a hidden Visibility and Opacity(0) all keep their text findable, so
// a test could pass on a sentence the user never sees - the opposite failure of
// the one the helper was written for, and just as wrong.
void main() {
  testWidgets('a word in the tree but not on the screen is not read', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            children: const [
              Text('this one is on the screen'),
              Offstage(child: Text('offstage')),
              Visibility(visible: false, child: Text('hidden visibility')),
              Opacity(opacity: 0, child: Text('transparent')),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final words = (await screenWords(tester)).join('\n');
    expect(words, contains('this one is on the screen'));
    expect(words, isNot(contains('offstage')));
    expect(words, isNot(contains('hidden visibility')));
    expect(words, isNot(contains('transparent')));
  });
}
