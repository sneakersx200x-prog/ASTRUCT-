// The beams screen: every beam line of the open project, designed from the
// project's own loads and grades.
//
// It is not a calculator. The design is `designBeamLineWithLoads(model, line)`,
// which reads the line's own spans, the panels beside it, the wall on an
// exterior line and the line's self weight; a line the project cannot design
// comes back with the sentence that says what stopped it, and that sentence is
// printed instead of a section. There is no 30/400 standing in for a grade the
// project does not hold.
//
// The section, the steel and the stirrup spacing on the page are the engine's
// own fields. Nothing here computes a moment or a bar.
import 'package:flutter/material.dart';

import '../../engine/design/loads/beam_loads.dart';
import '../../engine/design/torsion/torsion_input.dart';
import '../../engine/design/model/building_model.dart';
import '../../engine/input/project/project.dart';
import '../../engine/input/project/project_inputs.dart';
import '../../l10n/l10n.dart';
import '../../state/app_state.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/section_card.dart';
import 'building_beams_card.dart';
import 'beam_extras.dart';

class BeamsScreen extends StatelessWidget {
  const BeamsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final AppState app = context.app;
    final Project? project = app.project;
    final BuildingModel? model = app.model;

    if (project == null) {
      return _card(
        context,
        t,
        tr('No project open'),
        tr('Open a project to see its beams'),
      );
    }
    if (model == null) {
      return _card(
        context,
        t,
        tr('Not computed'),
        '${tr('the project has no grid yet')}: '
            '${app.modelGaps.map(tr).join(' · ')}',
      );
    }

    // The grades are the project's, read the way every other page reads them.
    // The model carries no grades of its own, and a beam designed on the
    // engine's own 30/400 is a beam for another building.
    final ProjectInputs inputs = ProjectInputs(
      project: project,
      beamWidthMm: model.beamWidthM * 1000,
      columnLeastDimensionMm: model.columnSideM * 1000,
    );
    final MaterialsReadiness grades = materialsReadiness(inputs);

    final List<BeamLine> lines = <BeamLine>[
      ...model.xLines,
      ...model.yLines,
    ];
    final List<(BeamLine, BeamLineDesign)> designed =
        <(BeamLine, BeamLineDesign)>[];
    final List<(String, String)> refused = <(String, String)>[];
    for (final BeamLine line in lines) {
      final String? why = beamLineRefusal(
        model,
        line,
        fcu: grades.fcu,
        fy: grades.fy,
      );
      if (why != null) {
        refused.add((line.plainName, why));
        continue;
      }
      // The torque the project holds for this line, if any. Null and zero are
      // different answers - nobody entered a torque, or the torque is zero - and
      // the input file is the one place that keeps them apart.
      final BeamTorsionInput? torsion = readBeamTorsion(project, line.plainName);
      final BeamLineDesign? d = designBeamLineWithLoads(
        model,
        line,
        columnWidthM: model.columnSideM,
        fcu: grades.fcu,
        fy: grades.fy,
        torsionKnm: torsion?.tKNm ?? 0,
        torsionType: torsion?.type,
      );
      if (d == null) {
        refused.add((line.plainName, 'the loads are not entered'));
        continue;
      }
      designed.add((line, d));
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        SectionCard(
          title: tr('The beams'),
          subtitle: '${designed.length} / ${lines.length} · '
              '${model.floors} ${tr('floors')}',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (designed.isEmpty)
                Text(
                  tr('Not designed'),
                  style: ts(context, size: 12.5, color: t.amber),
                )
              else ...<Widget>[
                _header(context, t),
                for (final (BeamLine line, BeamLineDesign d) in designed)
                  _row(context, t, line, d),
              ],
            ],
          ),
        ),
        if (refused.isNotEmpty) ...<Widget>[
          const SizedBox(height: 18),
          SectionCard(
            title: tr('Not designed'),
            subtitle: '${refused.length}',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (final (String name, String why) in refused)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          name,
                          style: ts(context, size: 13, weight: FontWeight.w700),
                        ),
                        Text(
                          tr(why),
                          style: ts(context, size: 11.5, color: t.rose),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
        // Four calculations of their own, each with its own inputs: the model
        // holds a rectangular beam line, not a corbel and not a deep beam.
        const SizedBox(height: 18),
        const DoublyReinforcedCard(),
        const SizedBox(height: 18),
        const CorbelCard(),
        const SizedBox(height: 18),
        const DeepBeamCard(),
        const SizedBox(height: 18),
        const SectionPropertiesCard(),
        const SizedBox(height: 18),
        BeamInteractionCard(line: designed.isEmpty ? null : designed.first.$2),
        const SizedBox(height: 18),
        PanelledBeamsCard(fcu: grades.fcu, fy: grades.fy),
        const SizedBox(height: 18),
        StrutAndTieCard(fcu: grades.fcu),
        const SizedBox(height: 18),
        TorsionCard(line: designed.isEmpty ? null : designed.first.$2, beams: designed.isEmpty ? null : designed.first.$1),
        const SizedBox(height: 18),
        // The section, the steel and the span are the first line's design; the
        // nine numbers the project does not hold are the engineer's to type.
        BeamDeflectionCard(
          widthMm: designed.isEmpty ? null : designed.first.$2.design.widthMm,
          depthMm: designed.isEmpty ? null : designed.first.$2.design.depthMm,
          effectiveDepthMm: designed.isEmpty
              ? null
              : designed.first.$2.design.dBottomMm,
          asMm2: designed.isEmpty ? null : designed.first.$2.design.asPosMm2,
          spanMm: designed.isEmpty ? null : designed.first.$1.beams.first.spanM * 1000,
          fcu: grades.fcu,
          fy: grades.fy,
        ),
        const SizedBox(height: 18),
        const BuildingBeamsCard(),
      ],
    );
  }

  Widget _card(
    BuildContext context,
    AppTokens t,
    String title,
    String body,
  ) =>
      ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          SectionCard(
            title: title,
            child: Text(
              body,
              style: ts(context, size: 13, color: t.amber),
            ),
          ),
        ],
      );

  Widget _header(BuildContext context, AppTokens t) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      children: <Widget>[
        for (final (String label, int flex) in <(String, int)>[
          ('Line', 3),
          ('Section', 4),
          ('Span', 3),
          ('Bottom steel', 3),
          ('Top steel', 3),
          ('Stirrups', 3),
        ])
          Expanded(
            flex: flex,
            child: Text(
              tr(label),
              style: ts(context, size: 10, color: t.faint, weight: FontWeight.w700),
            ),
          ),
      ],
    ),
  );

  Widget _row(BuildContext context, AppTokens t, BeamLine line, BeamLineDesign d) {
    String n(double v) => v.toStringAsFixed(v.abs() >= 100 ? 0 : 1);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 7),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: t.border, width: 0.5)),
      ),
      child: Row(
        children: <Widget>[
          for (final (String text, int flex) in <(String, int)>[
            (line.plainName, 3),
            (
              '${d.design.widthMm.toStringAsFixed(0)}×'
                  '${d.design.depthMm.toStringAsFixed(0)}',
              4,
            ),
            ('${line.beams.length} × ${n(line.beams.first.spanM)} m', 3),
            ('${n(d.design.asPosMm2)} mm2', 3),
            ('${n(d.design.asNegMm2)} mm2', 3),
            ('${n(d.design.stirrupSpacingMm)} mm', 3),
          ])
            Expanded(
              flex: flex,
              child: Text(text, style: ts(context, size: 11.5)),
            ),
        ],
      ),
    );
  }
}
