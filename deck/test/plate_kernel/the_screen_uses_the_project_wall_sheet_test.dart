// A plate method can be built, tested and green while the screen calls a
// different one: `wallSheet` takes a list of inputs the caller builds, and
// `wallSheetFromProject` builds that list itself and adds the wall's cut list
// and the refused-wall sheet. The app called the first, so the second's two
// features were never on a sheet - and every test of the second passed.
//
// This is a guard on the wiring, not on the function: it reads the screen and
// refuses the old call.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final String screen =
      File('lib/screens/plates/plate_sheets_screen.dart').readAsStringSync();

  test('the plate screen asks the project for its wall sheet', () {
    expect(screen, contains('wallSheetFromProject('),
        reason: 'the screen must call the project path, which carries the cut '
            'list and keeps a refused wall on its sheet');
    expect(screen, isNot(contains('.wallSheet(')),
        reason: 'a call to wallSheet here is a second path that builds its own '
            'input list, and the two drift: the app lost the wall bars and the '
            'refused wall lost its sheet that way');
  });

  test('the wall sheet it asks for is the register\'s own number', () {
    expect(screen, contains('PlateRegister.wallSchedule'),
        reason: 'S-11 is spelled once, in the register');
  });
}
