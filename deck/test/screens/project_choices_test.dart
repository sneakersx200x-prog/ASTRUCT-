// A choice has to be inside the range the field's unit allows.
//
// The grades field is declared in MPa and offered 250 and 300, which are the
// numbers Egypt says for concrete in kg/cm2 - 250 kg/cm2 is 24.5 MPa. Pressing
// one of those would have designed a column on 250 MPa. The choices are MPa now,
// and this test is the fence: a value outside the unit's range fails here rather
// than in a section.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/screens/project_data/project_data_screen.dart';

void main() {
  test('concrete grades are MPa, in the range concrete has', () {
    for (final double v in kConcreteGradesMpa) {
      expect(v, inInclusiveRange(20, 60), reason: '$v MPa is not a concrete grade');
    }
    // The kg/cm2 numbers must not be reachable from this list.
    expect(kConcreteGradesMpa, isNot(contains(250)));
    expect(kConcreteGradesMpa, isNot(contains(300)));
  });

  test('steel grades are MPa, in the range steel has', () {
    for (final double v in kSteelGradesMpa) {
      expect(v, inInclusiveRange(240, 600), reason: '$v MPa is not a steel grade');
    }
  });

  test('bar diameters are millimetres a bar can be', () {
    for (final double v in kBarDiametersMm) {
      expect(v, inInclusiveRange(6, 40));
    }
  });

  // The cover is not chosen on this page any more: the code produces it from
  // the exposure class and the fire period. What is chosen here is the period,
  // and it has to be a period the fire table is written for.
  test('the fire periods are hours the table has a row for', () {
    expect(kFirePeriodsHours, isNotEmpty);
    for (final double v in kFirePeriodsHours) {
      expect(v, inInclusiveRange(0.5, 4));
    }
  });
}
