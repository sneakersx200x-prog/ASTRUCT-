// An Arabic note is the dictionary's answer, not an English sentence in the
// Arabic field.
//
// The bearing row carried `noteAr:` with English in it. It looked translated -
// the field was filled, and the row printed a sentence - and it could never be
// anything but English. It was also worded differently from `noteEn` beside it,
// so a test that compared the two would have passed it too.
//
// The signal that a row asked the dictionary is the isolate `arf` puts around
// what it returns: a hand-written English sentence has none, and an Arabic entry
// still gets one. That is what these hold.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/checks_for_model.dart';
import 'package:astruct/engine/results/project_reading.dart';
import 'package:astruct/plate_kernel/bridge/reference_building.dart';

final RegExp _arabic = RegExp(r'[\u0600-\u06FF]');

void main() {
  test('the notes that print on an Arabic screen are asked of the dictionary',
      () {
    final Project p = referenceProject();
    final BuildingModel m = referenceBuilding(p);
    final List<ElementCheck> rows =
        checksForModel(ProjectReading.read(project: p, model: m));
    final Map<String, Check> firstOf = <String, Check>{};
    for (final ElementCheck e in rows) {
      firstOf.putIfAbsent(e.check.id, () => e.check);
    }
    for (final String id in <String>[
      'bearing',
      'face_positive_of_negative',
      'span_resistance_of_face',
    ]) {
      final Check? c = firstOf[id];
      expect(c, isNotNull, reason: 'the row $id is on the board');
      expect(c!.noteEn, isNotEmpty, reason: '$id has a note to say');
      expect(c.noteAr, isNotEmpty, reason: '$id carries an Arabic note');
      // The field is either Arabic, or the English sentence asked of the
      // dictionary and not yet in it - which is the same sentence, isolates
      // aside. What it may not be is a second English sentence written by hand:
      // the bearing row's was, and it said "caller's reading:" where the note
      // beside it said "caller's reading,".
      expect(
        _arabic.hasMatch(c.noteAr) || c.noteAr.contains(c.noteEn),
        isTrue,
        reason: '$id noteAr is neither Arabic nor the same sentence: '
            '"${c.noteAr}" against "${c.noteEn}"',
      );
    }
  });
}
