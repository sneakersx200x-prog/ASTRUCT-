import 'dart:convert';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_export.dart';
import 'package:flutter_test/flutter_test.dart';

/// The export is the project, or it is nothing.
///
/// The reason this file is strict: if the signing key is lost, the projects on
/// the phone leave as a file and come back into a fresh install. A field that
/// goes missing on the way out and comes back as a default is a project that
/// looks whole and computes different numbers - on a phone, with his work in it.
Project _project({String id = 'p1', String name = 'عمارة النيل'}) {
  final Project p = Project(
    name: name,
    id: id,
    created: DateTime(2026, 12, 1, 9, 30, 15, 250),
    modified: DateTime(2026, 12, 27, 22, 14, 3, 900),
    sourceBuild: 'deck-1.0-44',
    sourceSha: 'abc123',
  );
  p.modules['model'] = <String, dynamic>{
    'floors': 5,
    'storeyHeights': <double>[3.1, 3.2, 3.2, 3.0, 3.4],
    'storeyHeightM': 3.1,
    'slabThicknessMm': 140,
    'concreteGrade': 'C30',
    'hasBasement': true,
    'note': 'الدور الأرضي مشغول',
    'empty': null,
  };
  p.modules['loads'] = <String, dynamic>{
    'superDeadKnM2': 2.5,
    'liveKnM2': 3.0,
    'wallKnM': <double>[0.0, 12.5, 12.5, 12.5, 9.0],
  };
  p.modules['settings'] = <String, dynamic>{
    'language': 'ar',
    'units': 'metric',
    'coverMm': 25,
  };
  return p;
}

void main() {
  test('a project comes back with the same numbers, field by field', () {
    final Project before = _project();
    final String file = encodeProject(before, at: DateTime(2026, 12, 28, 11));
    final ExportRead read = decodeExport(file);
    expect(read.ok, isTrue, reason: read.failure?.sentence);
    final Project after = read.projects!.single;
    // The whole document, not a sample of it: a comparison of the fields a test
    // remembered to list is how a field goes missing and nobody notices.
    expect(after.toJson(), equals(before.toJson()));
  });

  test('the same holds for every project on the phone in one file', () {
    final List<Project> all = <Project>[
      _project(id: 'p1', name: 'عمارة النيل'),
      _project(id: 'p2', name: 'فيلا المعادي'),
      _project(id: 'p3', name: 'سور المصنع'),
    ];
    all[1].modules['model']!['floors'] = 3;
    final ExportRead read =
        decodeExport(encodeAll(all, at: DateTime(2026, 12, 28, 11)));
    expect(read.ok, isTrue, reason: read.failure?.sentence);
    expect(read.projects!.length, 3);
    for (var i = 0; i < all.length; i++) {
      expect(read.projects![i].toJson(), equals(all[i].toJson()),
          reason: 'project ${all[i].name}');
    }
  });

  test('a missing field is refused by its name', () {
    // Each of these is a field the project is made of. The file is broken, not
    // a project with a default: the test names the field it took out, so a
    // failure here says which field the file lost.
    for (final String field in const <String>[
      'schema',
      'engine',
      'id',
      'name',
      'created',
      'modified',
      'modules',
    ]) {
      final Map<String, dynamic> body =
          jsonDecode(encodeProject(_project())) as Map<String, dynamic>;
      final Map<String, dynamic> project =
          (body['projects'] as List).first as Map<String, dynamic>;
      project.remove(field);
      final ExportRead read = decodeExport(jsonEncode(body));
      expect(read.ok, isFalse, reason: 'a file without $field was accepted');
      expect(read.failure!.sentence, contains(field),
          reason: 'the refusal has to name the field it is missing');
    }
  });

  test('a field of the wrong shape is refused, and says which', () {
    final Map<String, dynamic> body =
        jsonDecode(encodeProject(_project())) as Map<String, dynamic>;
    ((body['projects'] as List).first as Map<String, dynamic>)['modules'] =
        <String>['not', 'a', 'map'];
    final ExportRead read = decodeExport(jsonEncode(body));
    expect(read.ok, isFalse);
    expect(read.failure!.sentence, contains('modules'));
  });

  test('a file that is not one of ours is not an empty project', () {
    expect(decodeExport('{"projects":[]}').failure!.reason, 'notaexport');
    expect(decodeExport('[]').failure!.reason, 'notaexport');
    expect(decodeExport('<html>').failure!.reason, 'notjson');
    expect(
      decodeExport(
        jsonEncode(<String, Object?>{
          'astruct': kExportMarker,
          'format': kExportFormat,
          'projects': <Object?>[],
        }),
      ).failure!.reason,
      'noprojects',
    );
    expect(
      decodeExport(
        jsonEncode(<String, Object?>{
          'astruct': kExportMarker,
          'format': kExportFormat + 1,
          'projects': <Object?>[],
        }),
      ).failure!.reason,
      'format',
    );
  });

  group('importing asks before it replaces anything', () {
    test('a project that is not here is added without a question', () {
      final ImportPlan plan = planImport(<Project>[_project()], <Project>[]);
      expect(plan.steps.single.action, ImportAction.added);
      expect(plan.needsConfirmation, isFalse);
    });

    test('an older copy of a project on the phone is a question, not a swap',
        () {
      final Project onPhone = _project();
      final Project fromFile = _project()
        ..modified = DateTime(2026, 12, 20, 8);
      final ImportPlan plan =
          planImport(<Project>[fromFile], <Project>[onPhone]);
      expect(plan.steps.single.action, ImportAction.replaced);
      expect(plan.steps.single.incomingIsNewer, isFalse,
          reason: 'the file is older than what is on the phone');
      expect(plan.needsConfirmation, isTrue);
    });

    test('a newer copy is still a question: it overwrites his file', () {
      final Project onPhone = _project()..modified = DateTime(2026, 12, 20, 8);
      final Project fromFile = _project();
      final ImportPlan plan =
          planImport(<Project>[fromFile], <Project>[onPhone]);
      expect(plan.steps.single.incomingIsNewer, isTrue);
      expect(plan.needsConfirmation, isTrue);
    });

    test('a different project with the same name is a clash as well', () {
      final Project onPhone = _project(id: 'p1');
      final Project fromFile = _project(id: 'other');
      final ImportPlan plan =
          planImport(<Project>[fromFile], <Project>[onPhone]);
      expect(plan.steps.single.action, ImportAction.named);
      expect(plan.needsConfirmation, isTrue);
    });
  });
}
