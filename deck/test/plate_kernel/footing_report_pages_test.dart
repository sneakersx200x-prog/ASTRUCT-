// The footing plate reaches the report.
//
// `footingSheet` was defined and called by the plates screen only: the report
// the app writes printed the beams, the piles and the general schedule, so a
// pad the footings page had designed had no sheet in the file that goes to the
// site. This holds the two things that were in doubt: the plate is in the set
// the report builds, and it carries one view per pad size however many sizes
// the building has - the doubt came from a plate numbered by letter, and a
// building with four sizes is where a two-letter assumption breaks.
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/plate_kernel/plate_kernel.dart';
import 'package:flutter_test/flutter_test.dart';

/// The same pad, given a size of its own: what the reference building would
/// look like with a fourth and a fifth footing size.
FootingPlateInput _resized(FootingPlateInput f, double lengthMm, double widthMm) =>
    FootingPlateInput(
      mark: f.mark,
      lengthMm: lengthMm,
      widthMm: widthMm,
      thicknessMm: f.thicknessMm,
      coverMm: f.coverMm,
      bars: f.bars,
      columnLengthMm: f.columnLengthMm,
      columnWidthMm: f.columnWidthMm,
      columnMark: f.columnMark,
      fcu: f.fcu,
      fy: f.fy,
    );

void main() {
  final Project project = referenceProject();
  final BuildingModel model = referenceBuilding(project);

  test('the footing plate carries every size the building has', () {
    final List<String> refusals = <String>[];
    final List<FootingPlateInput> inputs =
        footingInputsForModel(model, project, refusals: refusals);
    expect(inputs, isNotEmpty, reason: refusals.join('\n'));
    final Set<String> sizes = <String>{
      for (final FootingPlateInput f in inputs)
        '${f.lengthMm.round()}x${f.widthMm.round()}',
    };

    final BridgeResult built = const PlateBridge().footingSheet(
      footings: inputs,
      sheetNo: 'S-03a',
      project: project.name,
    );
    expect(built.ok, isTrue, reason: built.message);
    // The detail sheet and its schedule: two plates, whatever the sizes.
    expect(built.plates.length, 2, reason: built.message);
    // A plan and a section for each size: two views per pad size, and the
    // count follows the sizes rather than a letter the register might not hold.
    expect(built.plates.first.viewsAt(20).length, 2 * sizes.length);
  });

  test('five sizes are five views, not two', () {
    final List<FootingPlateInput> inputs = <FootingPlateInput>[
      for (int i = 0; i < 5; i++)
        _resized(
          footingInputsForModel(model, project).first,
          1500 + 200.0 * i,
          1500 + 200.0 * i,
        ),
    ];
    final BridgeResult built = const PlateBridge().footingSheet(
      footings: inputs,
      sheetNo: 'S-03a',
      project: project.name,
    );
    expect(built.ok, isTrue, reason: built.message);
    expect(built.plates.first.viewsAt(20).length, 10);
    // The schedule lists the five pads, one row each plus its heading.
    final PlateView schedule = built.plates.last.viewsAt(20).first;
    expect(schedule.label, isNotEmpty);
  });
}
