// `notesSheet` was built and tested and no screen called it, so S-01 was not in
// any set the app exported: the first sheet a reader opens was missing, and
// every test of the method passed because the method works.
//
// This guards the wiring: the screen asks for the general notes, at the
// register's number, from the one function that composes them.
import 'dart:io';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/plate_kernel/plate_kernel.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final String screen =
      File('lib/screens/plates/plate_sheets_screen.dart').readAsStringSync();

  test('the plate screen prints the general notes', () {
    expect(screen, contains('notesSheet('),
        reason: 'S-01 is in the register and in the bridge; without this call '
            'the pack ships without it');
    expect(screen, contains('PlateRegister.generalNotes'),
        reason: 'the number is spelled once, in the register');
  });

  test('the notes are the project\'s own numbers, not a typed list', () {
    final Project p = referenceProject();
    final List<String> notes = generalNotesFor(p);
    expect(notes, isNotEmpty);
    final String all = notes.join(' ');
    expect(all, contains('fcu'));
    expect(all, contains('fy'));
    expect(all, contains('millimetres'));
  });
}
