// Every contributor to the governing cover cites a clause.
//
// A fourth contributor sat here fed zero from its only caller, with the source
// written as `clause not identified (TODO)`. It printed nothing and claimed a
// row the print does not have. A contributor with no clause is a contributor
// nobody can check, so the list is held to the rule here.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/covers/cover_governs.dart';
import 'package:astruct/engine/input/covers/cover_inputs.dart';
import 'package:astruct/engine/input/covers/durability_table.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';

void main() {
  test('every contributor cites a clause', () {
    final GoverningCover g = coverGoverns(
      fireMm: 25,
      durabilityMm: 45,
      largestBarMm: 20,
    );
    expect(g.contributors, isNotEmpty);
    for (final CoverContributor c in g.contributors) {
      expect(c.source.trim(), isNotEmpty, reason: '${c.what} has no source');
      expect(c.source.toLowerCase().contains('todo'), isFalse,
          reason: '${c.what} still says TODO');
      expect(c.source.toLowerCase().contains('not identified'), isFalse,
          reason: '${c.what} cites no clause');
    }
  });

  test('no bond contributor is printed', () {
    final GoverningCover g = coverGoverns(
      fireMm: 25,
      durabilityMm: 45,
      largestBarMm: 20,
    );
    expect(g.contributors.map((c) => c.what), isNot(contains('التماسك')));
  });

  test('an unset durability condition is a missing choice, not a zero', () {
    final Project p = Project(name: 't');
    p.setValue('cover', 'slab', 25);
    final CoverInputs c = coverInputs(ProjectInputs(project: p));
    expect(c.unsetChoices, contains('Durability condition'));

    p.setValue('cover', kDurabilityConditionKey, 'chlorides_wet_dry_cycles');
    final CoverInputs c2 = coverInputs(ProjectInputs(project: p));
    expect(c2.unsetChoices, isNot(contains('Durability condition')));
  });
}
