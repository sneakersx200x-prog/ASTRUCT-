// الكميات اللي بتستنى شاشة تانية: الحوائط، ومواد المشروع، والتكلفة.
//
// كل كارت هنا بياخد حقلًا من `AppState` ممكن يكون `null`، والكارت بيقول
// «مفيش حاجة لسه» بدل ما يرسم أو يحسب على صفر. الحقل بيتfill من الشاشة اللي
// بتملك المدخل — شاشة الحوائط للحوائط، وشاشة النتائج لجدول الكميات — والكارت
// هنا بيقرا وما بيكتبش.
import 'package:flutter/material.dart';

import '../../engine/design/model/building_model.dart';
import '../../engine/design/model/model_walls.dart';
import '../../engine/design/quantities/project_cost.dart';
import '../../engine/design/quantities/project_materials.dart';
import '../../engine/design/quantities/quantity_board.dart';
import '../../engine/design/quantities/wall_quantities.dart';
import '../../engine/design/walls/wall_engine.dart' show WallInput;
import '../../engine/input/materials/material_inputs.dart';
import '../../engine/input/project/project.dart';
import '../../l10n/l10n.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/engine_card.dart';
import '../../widgets/section_card.dart';
import '../../state/app_state.dart';

/// The walls the project holds, as the drawing will need them.
class WallsOnModelCard extends StatelessWidget {
  const WallsOnModelCard({super.key, required this.walls});

  final List<WallInput>? walls;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final List<WallNode>? placed = modelWalls(walls);
    final List<String> unplaced = unplacedWalls(walls);
    return SectionCard(
      title: tr('The walls on the plan'),
      subtitle: tr('what the walls screen has placed, and what it has not'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (walls == null || walls!.isEmpty)
            Text(
              tr('No walls are recorded yet: the walls screen has not written '
                 'any rows, and nothing here draws a wall of its own'),
              style: ts(context, size: 12.5, color: t.muted),
            )
          else ...<Widget>[
            engineLine(context, t, 'Walls that can be drawn', '${placed?.length ?? 0}'),
            engineLine(context, t, 'Walls with no place', '${unplaced.length}'),
            if (unplaced.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  '${tr('No place')}: ${unplaced.join(' · ')}',
                  style: ts(context, size: 11.5, color: t.amber),
                ),
              ),
            if (placed == null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  tr('None of the rows says where it stands, so the plan shows '
                     'nothing'),
                  style: ts(context, size: 11.5, color: t.muted),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// The wall areas and volumes, from the walls screen's own inputs.
class WallQuantitiesCard extends StatelessWidget {
  const WallQuantitiesCard({super.key, required this.inputs});

  final WallInputs? inputs;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final WallQuantities? q = inputs?.compute();
    return SectionCard(
      title: tr('The walls, measured'),
      subtitle: tr('the walls screen\'s inputs, through the wall quantities'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (q == null)
            Text(
              tr('No wall inputs yet: the perimeter and the thicknesses belong '
                 'to the walls screen, and nothing is measured without them'),
              style: ts(context, size: 12.5, color: t.muted),
            )
          else ...<Widget>[
            engineLine(context, t, 'External wall area', '${q.externalAreaM2.toStringAsFixed(1)} m²'),
            engineLine(context, t, 'Internal wall area', '${q.internalAreaM2.toStringAsFixed(1)} m²'),
            engineLine(context, t, 'External volume', '${q.externalVolumeM3.toStringAsFixed(2)} m³'),
            engineLine(context, t, 'Internal volume', '${q.internalVolumeM3.toStringAsFixed(2)} m³'),
            engineLine(context, t, 'Plaster area', '${q.plasterAreaM2.toStringAsFixed(1)} m²'),
          ],
        ],
      ),
    );
  }
}

/// The project's materials, on the bill of quantities the results screen
/// computed.
class MaterialsOnBoardCard extends StatelessWidget {
  const MaterialsOnBoardCard({
    super.key,
    required this.model,
    required this.board,
    required this.project,
  });

  final BuildingModel? model;
  final QuantityBoard? board;
  final Project? project;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final QuantityBoard? b = board;
    final BuildingModel? m = model;
    final ProjectMaterials? materials = b == null || m == null
        ? null
        : projectMaterials(
            model: m,
            board: b,
            inputs: MaterialInputs.read(project),
          );
    return SectionCard(
      title: tr('The materials on the bill'),
      subtitle: tr('the bill\'s concrete, through the materials takeoff'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (b == null)
            Text(
              tr('No bill yet: the quantities board is the results screen\'s, '
                 'and the materials are read off its concrete'),
              style: ts(context, size: 12.5, color: t.muted),
            )
          else if (materials == null || !materials.computed)
            Text(
              '${tr('Not computed')}: '
              '${(materials?.missing ?? <String>[tr('the model is not entered')]).join(' · ')}',
              style: ts(context, size: 12.5, color: t.amber),
            )
          else ...<Widget>[
            engineLine(
              context,
              t,
              'Concrete, with waste',
              '${materials.concreteVolumeM3?.toStringAsFixed(2) ?? tr('not computed')} m³',
            ),
            engineLine(
              context,
              t,
              'Cement',
              '${materials.takeoff!.cementBags.toStringAsFixed(0)} ${tr('bags')}',
            ),
            engineLine(
              context,
              t,
              'Sand',
              '${materials.takeoff!.sandTotalM3.toStringAsFixed(2)} m³',
            ),
            engineLine(
              context,
              t,
              'Aggregate',
              '${materials.takeoff!.gravelM3.toStringAsFixed(2)} m³',
            ),
          ],
        ],
      ),
    );
  }
}

/// The cost card, on the same bill and the prices the project holds.
class CostOnBoardCard extends StatelessWidget {
  const CostOnBoardCard({
    super.key,
    required this.board,
    required this.project,
  });

  final QuantityBoard? board;
  final Project? project;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final QuantityBoard? b = board;
    final CostCard? card = b == null
        ? null
        : CostCard.of(board: b, materials: null, project: project);
    return SectionCard(
      title: tr('The cost'),
      subtitle: tr('the bill against the prices you entered'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (card == null)
            Text(
              tr('No bill yet: the cost is read off the quantities board, and '
                 'the board is the results screen\'s'),
              style: ts(context, size: 12.5, color: t.muted),
            )
          else if (card.noPrices)
            Text(
              tr('No price is entered: the app does not know market prices, so '
                 'every price here is yours, typed'),
              style: ts(context, size: 12.5, color: t.amber),
            )
          else ...<Widget>[
            engineLine(
              context,
              t,
              'Total of the priced lines',
              card.total == null ? tr('not computed') : card.total!.toStringAsFixed(0),
            ),
            engineLine(context, t, 'Lines with no price', '${card.unpricedCount}'),
            engineLine(context, t, 'Lines with no quantity', '${card.noQuantityCount}'),
          ],
        ],
      ),
    );
  }
}
