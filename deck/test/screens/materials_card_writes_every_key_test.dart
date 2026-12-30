// The materials card is the only writer of the module's keys, so this test is
// the list: every key `MaterialInputs.read` reads is on the card, except the mix
// block, which the mix screen owns. A key that a reader reads and no card writes
// is a number the bill is computed from without anyone entering it.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/materials/material_inputs.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';
import 'package:astruct/screens/inputs/materials_section.dart';

void main() {
  test('the card writes every materials key but the mix block', () {
    final Set<StorageKey> written = <StorageKey>{
      for (final f in MaterialsSection.numberFields) f.$1,
      for (final f in MaterialsSection.choiceFields) f.$1,
    };
    final Set<StorageKey> read = <StorageKey>{
      MaterialInputs.openingsKey,
      MaterialInputs.externalBrickKey,
      MaterialInputs.internalBrickKey,
      MaterialInputs.brickWasteKey,
      MaterialInputs.externalThicknessKey,
      MaterialInputs.internalThicknessKey,
      MaterialInputs.wallHeightKey,
      MaterialInputs.internalLengthKey,
      MaterialInputs.plasterKey,
      MaterialInputs.floorMortarKey,
      MaterialInputs.sandFillKey,
      MaterialInputs.masonryMortarKey,
      MaterialInputs.plasterMortarKey,
    };
    expect(written, read);
    expect(written.contains(MaterialInputs.mixKey), isFalse);
  });
}
