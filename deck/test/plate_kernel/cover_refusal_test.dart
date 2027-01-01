import 'package:astruct/plate_kernel/plate_kernel.dart';
import 'package:astruct/plate_kernel/bridge/reference_building.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // A plate that is in the register and not in the pack is a hole. The cover
  // names it and says why, in the bridge's own words: an empty cell is a hole
  // the reader has to chase.
  test('a refused plate is named on the cover with its reason', () {
    final BridgeResult cover = const PlateBridge().coverSheet(
      project: referenceProject(),
      sheetNo: 'S-00',
      refused: <String, String>{'S-11': 'ka is not entered'},
    );
    expect(cover.ok, isTrue, reason: cover.message);
    final String notes = cover.plates.first.notes.join(' ');
    expect(notes, contains('S-11'));
    expect(notes, contains('REFUSED'));
    expect(notes, contains('ka is not entered'),
        reason: 'the missing input is the part a reader acts on');
  });

  // And the state cell says so, without growing the index: the table holds its
  // A4 with the refusal on it.
  test('the cover still holds its sheet with a refusal on it', () {
    final BridgeResult cover = const PlateBridge().coverSheet(
      project: referenceProject(),
      sheetNo: 'S-00',
      refused: <String, String>{'S-11': 'ka is not entered'},
    );
    final LayoutResult r = const LayoutEngine().compose(
      views: cover.plates.first.viewsAt(1),
      viewsAt: cover.plates.first.viewsAt,
      paper: const Paper(size: PaperSize.a4),
      block: cover.plates.first.block,
      notes: cover.plates.first.notes,
    );
    expect(r.ok, isTrue, reason: r.refusals.join('; '));
    expect(r.sheets.first.paper.size, PaperSize.a4);
    expect(r.sheets.first.scaleLabel, 'NOT TO SCALE');
  });

  // S-11 comes from the project, and a project with no wall says so by name
  // rather than drawing an empty sheet.
  test('S-11 refuses by name when the model holds no wall', () {
    final BridgeResult r = const PlateBridge().wallSheetFromProject(
      project: referenceProject(),
      model: plannedReferenceBuilding(referenceProject()),
      sheetNo: 'S-11',
    );
    expect(r.ok, isFalse);
    expect(r.message.toLowerCase(), contains('wall'));
  });
}
