// Every scaled drawing says the coarsest scale it may print at.
//
// The field was `maxScaleDenominator = 200` by default, so a drawing that never
// declared a limit could print at 1:200 - a beam section at 1:200 puts its bars
// a fifth of a millimetre apart, and the only check on the sheet was the size
// of its words. The sheet printed a detail nobody can read and passed.
//
// Two things are held here. A scaled view that declares nothing is refused by
// name, not given a default; and a beam section - a drawing with steel in it -
// never comes out coarser than 1:20, whatever paper is asked for.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/plate_kernel/plate_kernel.dart';
import 'package:astruct/plate_kernel/bridge/reference_building.dart';
import 'package:astruct/state/app_state.dart';

void main() {
  test('a scaled view that declares no maximum is refused by name', () {
    final LayoutResult result = const LayoutEngine().compose(
      views: <PlateView>[
        PlateView(
          label: 'A DRAWING NOBODY SIZED',
          view: View(
            name: 'probe',
            title: 'probe',
            scaleDenominator: 20,
            entities: const <Ent>[],
          ),
        ),
      ],
      paper: const Paper(size: PaperSize.a1),
      block: const TitleBlock(
        project: '', title: 'PROBE', sheetNo: 'S-99', revision: 'A',
      ),
    );
    expect(result.sheets, isEmpty,
        reason: 'a view with no declared maximum was placed anyway');
    expect(result.refusals.join(' '), contains('A DRAWING NOBODY SIZED'),
        reason: 'the refusal has to name the view, not just say no');
  });

  test('a beam section never prints coarser than 1:20', () {
    final Project project = referenceProject();
    final AppState state = AppState(isAr: false, webFonts: false);
    state.openProject(project);
    final BuildingModel model = state.model!;
    final List<BeamRow> beams = beamRowsForModel(model);
    final BridgeResult built =
        const PlateBridge().beamSheet(
          rows: beams,
          sheetNo: 'S-08',
          project: project.name,
        );
    for (final PaperSize p in <PaperSize>[PaperSize.a2, PaperSize.a3]) {
      final ExportResult out =
          const PlateExporter().write(built.plates, size: p);
      final Set<String> scales = <String>{
        for (final SheetLayout sh in out.sheets)
          for (final String s in sh.scaleLabel.split(',')) s.trim(),
      };
      for (final String coarse in <String>['1:50', '1:100', '1:200']) {
        expect(scales, isNot(contains(coarse)),
            reason: 'S-08 printed a sheet at $coarse on ${p.code}: scales are '
                '${scales.join(', ')}');
      }
    }
  });
}
