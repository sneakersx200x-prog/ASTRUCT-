// What the wall page refuses for, named.
//
// The walls module computed on no project at all, and the reason was not the
// wall engine: the refusal said `cover`, and the cover was not the field that
// was missing. The wall's cover is the project's `cover/column` raised to جدول
// (٤-١٣) through the exposure section, and a project without
// `cover/crackSection` has no cover the table can enter - so the page named a
// field the reader had already filled and never named the one he had not.
//
// These tests are on the census project, which is a fixture and not the user's
// building: they say what the code reads, not what his walls are.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/walls/walls_inputs_of.dart';
import 'package:astruct/engine/input/project/crack_section.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/tools/crack_width.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';

import '../support/census_project.dart';

Future<Project> _census(WidgetTester t, String folder) async {
  final Directory dir = Directory(folder);
  if (dir.existsSync()) dir.deleteSync(recursive: true);
  dir.createSync(recursive: true);
  final ProjectStore store = ProjectStore(files: IoProjectFiles(dir));
  final AppState state = AppState(
      isAr: true, themeMode: ThemeMode.light, webFonts: false, store: store);
  addTearDown(state.dispose);
  late Project project;
  await t.runAsync(() async {
    project = await censusProject(state, store: store, withWall: true);
  });
  return project;
}

void main() {
  testWidgets('a project with no exposure section is refused for that, not '
      'for a cover it has not been asked for', (WidgetTester t) async {
    final Project p = await _census(t, '/tmp/walls_cover_a');
    final List<String> missing = wallsInputsOf(p, null).missing;
    expect(missing, contains('Exposure condition, Table 4-11 — on the Inputs screen, in the cover card'));
    expect(missing, isNot(contains('the cover — on the Inputs screen, in the cover card')));
  });

  testWidgets('with the section and the cover both entered the wall has a '
      'cover to design on', (WidgetTester t) async {
    final Project p = await _census(t, '/tmp/walls_cover_b');
    p.setValue('cover', kCrackSectionKey, ExposureSection.second.name);
    p.setValue('cover', 'column', 30);
    final WallInputsOfProject inputs = wallsInputsOf(p, null);
    expect(inputs.exposureSection, ExposureSection.second);
    // Raised to جدول (٤-١٣) for a wall with a 12 mm vertical bar: never below
    // the typed 30 mm.
    expect(inputs.coverMm, isNotNull);
    expect(inputs.coverMm, greaterThanOrEqualTo(30));
    expect(inputs.missing, isNot(contains('the cover — on the Inputs screen, in the cover card')));
    expect(inputs.missing, isNot(contains('Exposure condition, Table 4-11 — on the Inputs screen, in the cover card')));
  });

  testWidgets('a section with no cover typed is refused for the cover', (
    WidgetTester t,
  ) async {
    final Project p = await _census(t, '/tmp/walls_cover_c');
    p.setValue('cover', kCrackSectionKey, ExposureSection.second.name);
    final WallInputsOfProject inputs = wallsInputsOf(p, null);
    // The calculator's 25 mm placeholder is not the building's cover: a wall
    // designed on it is a wall designed on a number nobody entered.
    expect(inputs.coverMm, isNull);
    expect(inputs.missing, contains('the cover — on the Inputs screen, in the cover card'));
  });
}
