// The cover is produced, not typed.
//
// ColumnsConfig.coverMm used to be a double with a default of 25, so every
// project that had not chosen a cover was designed on 25 mm and printed a
// section for another building. The field is nullable now, the config names it,
// and a design built on a config that is missing it is empty. This test holds
// both halves: the refusal, and that a config with a cover is not refused.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';

void main() {
  test('a config with no cover names it, and designs nothing', () {
    const ColumnsConfig bare = ColumnsConfig(fcu: 30, fy: 420);
    expect(bare.coverMm, isNull);
    expect(bare.missing, contains(kCoverNotComputed));
    // Nothing is buildable behind no cover: infinity refuses every section
    // rather than passing them all against a cover of zero.
    expect(leastBuildableSectionMm(bare), double.infinity);
    expect(ColumnsDesign(bare, const <ColumnLocation>[]).groups, isEmpty);
  });

  test('a config with a cover is designed on that cover', () {
    const ColumnsConfig given = ColumnsConfig(fcu: 30, fy: 420, coverMm: 40);
    expect(given.missing, isNot(contains(kCoverNotComputed)));
    expect(leastBuildableSectionMm(given), 2 * (40 + 8) + 16);
  });

  test('the reader takes the number the tables produced, not a field on a screen', () {
    final Project bare = Project(name: 'bare');
    expect(durabilityCoverFrom(ProjectInputs(project: bare)), isNull,
        reason: 'a project with no durability value handed the engine a cover');
    final Project read = Project(
      name: 'read',
      modules: <String, Map<String, dynamic>>{
        'cover': <String, dynamic>{'durability': 40.0},
      },
    );
    expect(durabilityCoverFrom(ProjectInputs(project: read)), 40);
  });
}
