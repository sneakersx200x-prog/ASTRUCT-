// A project that has not filled in its inputs is a project the reader must be
// told about by name. `ConcreteQuantities.of` built a message with
// `footings.refusal!` inside a `gapIf(...)` argument - evaluated before the
// test, so a project with no refusal at all threw a null-check and the whole
// reading died instead of reporting the gap.
import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/input/project/gaps.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a project with almost nothing entered still returns a reading', () {
    final Project base = referenceProject();
    final Project bare = Project(
      name: 'bare',
      modules: <String, Map<String, dynamic>>{
        'model': base.modules['model']!,
      },
    );
    final app = AppState();
    app.openProject(bare);
    late final Object? reading;
    expect(() => reading = app.reading(), returnsNormally);
    // And it is a reading, not a silent null: the project has geometry.
    expect(reading, isNotNull);
  });

  test('a gap message is not built when its test is false', () {
    // The message is a closure, so a caller that dereferences a nullable in it
    // cannot throw on the projects its own test excludes. This message throws
    // the moment it is built: if `gapIf` still took a String, the call below
    // would throw before it could return null.
    var built = false;
    final Gap? gap = gapIf(false, () {
      built = true;
      throw StateError('the message was built for a test that is false');
    });
    expect(gap, isNull);
    expect(built, isFalse,
        reason: 'the message ran although its test did not hold');

    // And the true case still produces its sentence.
    final Gap? shown = gapIf(true, () => 'the soil density is not entered');
    expect(shown?.message, 'the soil density is not entered');
  });
}
