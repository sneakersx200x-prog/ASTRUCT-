// The columns screen: the design the column engine returns, and the reason when
// it returns none.
//
// The engine refuses a project with no grades by leaving the design empty, and a
// group whose sizing loop never settled is named rather than dropped. A column
// missing from the table reads as a column the building does not have, so every
// group stays listed with its state beside it.
import 'package:flutter/material.dart';

import '../../engine/design/column/column_engine.dart';
import '../../engine/design/model/building_model.dart';
import '../../engine/input/project/project_inputs.dart';
import '../../engine/input/text/l10n.dart';
import '../../state/app_state.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/design_screen.dart';
import '../../widgets/model_size_field.dart';
import '../../widgets/section_card.dart';

class ColumnsScreen extends StatefulWidget {
  const ColumnsScreen({super.key, this.model, this.config, this.gaps = const <String>[]});

  final BuildingModel? model;

  /// The configuration to design with. Null means the project's own grades,
  /// with the engine's other settings as they stand.
  final ColumnsConfig? config;

  final List<String> gaps;

  @override
  State<ColumnsScreen> createState() => _ColumnsScreenState();
}

class _ColumnsScreenState extends State<ColumnsScreen> {
  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final AppState app = context.app;
    final BuildingModel? model = widget.model ?? app.model;
    final List<String> gaps = widget.gaps.isNotEmpty ? widget.gaps : app.modelGaps;

    if (model == null) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          SectionCard(
            title: tr('Columns'),
            subtitle: tr('Not computed'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  '${tr('missing')}: ${gaps.map(tr).join(' · ')}',
                  style: ts(context, size: 12.5, color: t.amber),
                ),
                const SizedBox(height: 10),
                // The column's own side, typed here because this is where its
                // design is read: the section it sizes is the answer to it.
                ModelSizeField(
                  label: tr('Column side'),
                  module: 'model',
                  keyName: 'columnSideM',
                  project: app.project,
                  onSaved: () => setState(() {}),
                ),
              ],
            ),
          ),
        ],
      );
    }

    final MaterialsReadiness m = materialsReadiness(model.inputs);
    // The project's own building facts, from the model: its floors, its storey
    // heights, the column cover card and its deepest beam. A config that
    // arrives without them is not a config of this building.
    final ColumnsConfig config = columnsConfigForModel(
      model,
      widget.config ?? ColumnsConfig(fcu: m.fcu, fy: m.fy),
    );
    final ColumnsDesign design = modelColumnDesign(model, config);
    final String? refusal = config.missing.isNotEmpty
        ? '${tr('missing')}: ${config.missing.map(tr).join(' · ')}'
        : design.convergenceRefusal;

    return DesignScreen(
      titleEn: 'Columns',
      subtitle: '${arCount(design.groups.length, one: tr('group one'), two: tr('two groups'), few: tr('column groups'), many: tr('group many'))}',
      statusWord: refusal != null ? tr('Not computed') : null,
      statusColor: refusal != null ? t.amber : null,
      drawingHeight: refusal != null ? 54 : 190,
      drawing: refusal != null
          ? Text(
              refusal,
              textAlign: TextAlign.center,
              style: ts(context, size: 12.5, color: t.amber),
            )
          : Center(
              child: Text(
                '${ltrIsolate('${design.groups.length} ×')} ${tr('groups')}',
                style: ts(context, size: 18, weight: FontWeight.w600, color: t.muted),
              ),
            ),
      sections: <Widget>[
        SectionCard(
          title: tr('Column side'),
          subtitle: tr('the side the design starts from'),
          child: ModelSizeField(
            label: tr('Column side'),
            module: 'model',
            keyName: 'columnSideM',
            project: app.project,
            onSaved: () => setState(() {}),
          ),
        ),
        SectionCard(
          title: tr('Column groups'),
          subtitle: '${design.groups.length}',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (final ColumnGroupResult g in design.groups)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(
                    children: <Widget>[
                      SizedBox(
                        width: 52,
                        child: Text(g.code, style: ts(context, size: 13, weight: FontWeight.w600)),
                      ),
                      Expanded(
                        child: Text(
                          '${tr('group')} ${g.group} · '
                          '${ltrIsolate('${g.groupHeightM.toStringAsFixed(2)} m')}',
                          style: ts(context, size: 11.5, color: t.muted),
                        ),
                      ),
                      Text(
                        g.settled ? tr('settled') : tr('not settled'),
                        style: ts(context, size: 10.5, color: g.settled ? t.muted : t.amber),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
