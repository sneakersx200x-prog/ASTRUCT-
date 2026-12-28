// The beams screen: the building's beam lines, and the design of the one chosen.
//
// It reads the model the way the slab screen reads its panels - the lines come
// from the grid, not from fields on this screen - so the two screens behave the
// same way. A line the engine refuses stays in the table and shows the engine's
// own reason: a line missing from the table is worse than a refused one, because
// the reader cannot tell it was ever there.
import 'package:flutter/material.dart';

import '../../engine/design/beam/beam_design.dart';
import '../../engine/design/loads/beam_loads.dart';
import '../../engine/design/model/building_model.dart';
import '../../engine/input/project/project_inputs.dart';
import '../../engine/design/misc/frame3_for_model.dart';
import '../../engine/results/lateral_cases.dart';
import '../../l10n/l10n.dart';
import '../../state/app_state.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/beam_section_drawing.dart';
import '../../widgets/design_screen.dart';
import '../../widgets/model_size_field.dart';
import '../../widgets/section_card.dart';

class BeamsScreen extends StatefulWidget {
  const BeamsScreen({super.key, this.model, this.gaps = const <String>[]});

  /// The open project's model, or null. Given in a test.
  final BuildingModel? model;

  /// What the project is missing when [model] is null.
  final List<String> gaps;

  @override
  State<BeamsScreen> createState() => _BeamsScreenState();
}

class _BeamsScreenState extends State<BeamsScreen> {
  int _selected = 0;

  /// The frame's moment on each beam line, by line name, solved once for the
  /// model on screen.
  ///
  /// The beams are designed on their gravity envelope, and the frame they stand
  /// in has a moment for every one of them: 24 of 51 beams on his building
  /// carry a different moment once a wind case is in the solve. The frame is
  /// solved once per model and not per build, because a space frame is seconds
  /// of work and a screen that solves it on every scroll is a screen that hangs.
  BuildingModel? _frameFor;
  Map<String, double> _frameMomentKNm = const <String, double>{};

  Map<String, double> _frameMoments(BuildingModel model, AppState app) {
    if (identical(_frameFor, model)) return _frameMomentKNm;
    _frameFor = model;
    _frameMomentKNm = const <String, double>{};
    final double? fcu = app.project?.value<double>('slab', 'fcu');
    if (fcu == null) return _frameMomentKNm;
    final Frame3Envelope e = frame3Envelope(
      model,
      fcuMpa: fcu,
      lateralCases: app.project == null
          ? const <LateralCase>[]
          : lateralCasesOf(app.project!).cases,
    );
    final Map<String, double> out = <String, double>{};
    for (final BeamEnvelopeMoment b in e.beamMoments) {
      final String body = b.label.substring(2);
      final int at = body.lastIndexOf('@');
      if (at <= 0) continue;
      final String lineName = body.substring(0, at);
      final double? prev = out[lineName];
      if (prev == null || b.maxMomentKNm > prev) out[lineName] = b.maxMomentKNm;
    }
    _frameMomentKNm = out;
    return out;
  }

  /// The bars a steel area needs, from the same area the design prints: the
  /// screen reads the number, it does not keep one of its own.
  int _barCount(double areaMm2, double barMm) {
    final double one = 3.141592653589793 * barMm * barMm / 4;
    if (one <= 0) return 1;
    final int n = (areaMm2 / one).round();
    return n < 1 ? 1 : n;
  }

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
            title: tr('Beams'),
            subtitle: tr('Not computed'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  '${tr('missing')}: ${gaps.map(tr).join(' · ')}',
                  style: ts(context, size: 12.5, color: t.amber),
                ),
                const SizedBox(height: 10),
                ModelSizeField(
                  label: tr('Beam width'),
                  module: 'model',
                  keyName: 'beamWidthM',
                  project: app.project,
                  onSaved: () => setState(() {}),
                ),
              ],
            ),
          ),
        ],
      );
    }

    final List<BeamLine> lines = model.beamLines;
    if (_selected >= lines.length) _selected = 0;
    final BeamLine line = lines[_selected];
    final Map<String, double> frameMoment = _frameMoments(model, app);
    final BeamLineDesign? design = designBeamLineWithLoads(
      model,
      line,
      frameBeamMomentKNm: frameMoment[line.name],
    );
    final String? refusalKey = design == null ? beamLineRefusalKey(model, line) : null;
    final String? refusal = refusalKey == null
        ? null
        : tr(refusalKey).replaceAll('{0}', _missingGrades(model)).replaceAll('{1}', '—');

    return DesignScreen(
      titleEn: 'Beams',
      subtitle: '${arCount(lines.length, en: "beam line", enPlural: "beam lines", one: tr('beam line one'), two: tr('two beam lines'), few: tr('beam line few'), many: tr('beam line many'))} · ${tr('from the grid')}',
      statusWord: design == null ? tr('Not computed') : null,
      statusColor: design == null ? t.amber : null,
      // A refused line shows the engine's reason where the drawing would be,
      // and the card shrinks to it: a 190-point empty box with a dash in it
      // reads as a hang, not as a refusal.
      drawingHeight: design == null ? 54 : 190,
      drawing: design == null
          ? Text(
              refusal ?? tr('Not computed'),
              textAlign: TextAlign.center,
              style: ts(context, size: 12.5, color: t.amber),
            )
          : BeamSectionDrawing(
              widthMm: design.design.widthMm,
              depthMm: design.design.depthMm,
              coverMm: design.inputs.coverMm,
              barDiaMm: design.inputs.bottomBarMm,
              barCount: _barCount(design.design.asPosMm2, design.inputs.bottomBarMm),
              topBarCount: _barCount(design.design.asNegMm2, design.inputs.topBarMm),
              stirrupDiaMm: design.design.stirrupBarMm,
              stirrupLegs: design.design.stirrupLegs.toInt(),
              stirrupSpacingMm: design.design.stirrupSpacingMm,
            ),
      drawingCaption: design == null
          ? null
          : beamSectionCaption(
              widthMm: design.design.widthMm,
              depthMm: design.design.depthMm,
              coverMm: design.inputs.coverMm,
              barDiaMm: design.inputs.bottomBarMm,
              barCount: _barCount(design.design.asPosMm2, design.inputs.bottomBarMm),
              topBarCount: _barCount(design.design.asNegMm2, design.inputs.topBarMm),
              stirrupDiaMm: design.design.stirrupBarMm,
              stirrupLegs: design.design.stirrupLegs.toInt(),
              stirrupSpacingMm: design.design.stirrupSpacingMm,
              scaleDenominator: 10,
            ),
      sections: <Widget>[
        SectionCard(
          title: tr('Beam width'),
          subtitle: tr('the width the design starts from'),
          child: ModelSizeField(
            label: tr('Beam width'),
            module: 'model',
            keyName: 'beamWidthM',
            project: app.project,
            onSaved: () => setState(() {}),
          ),
        ),
        SectionCard(
          title: tr('Beam lines'),
          subtitle: '${lines.length}',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (int i = 0; i < lines.length; i++)
                InkWell(
                  onTap: () => setState(() => _selected = i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Row(
                      children: <Widget>[
                        SizedBox(
                          width: 44,
                          child: Text(lines[i].name,
                              style: ts(context,
                                  size: 13,
                                  weight: i == _selected ? FontWeight.w700 : FontWeight.w500)),
                        ),
                        Expanded(
                          child: Text(
                            '${arCount(lines[i].beams.length, en: "bay", enPlural: "bays", one: tr('bay'), two: tr('two bays'), few: tr('spans'), many: tr('bay many'))} · '
                            '${ltrIsolate('${lines[i].totalSpanM.toStringAsFixed(2)} m')}',
                            style: ts(context, size: 11.5, color: t.muted),
                          ),
                        ),
                        if (designBeamLineWithLoads(model, lines[i]) == null)
                          Text(tr('refused'), style: ts(context, size: 10.5, color: t.amber)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        SectionCard(
          title: tr('Design'),
          subtitle: line.name,
          child: design == null
              ? Text(
                  // The engine's own reason, not a FAIL: a beam with no grade is
                  // not a beam that failed, it is a beam that was not computed.
                  refusal ?? tr('Not computed'),
                  style: ts(context, size: 12.5, color: t.amber),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _row(context, t, tr('Design load'), design.designLoadKNm, 'kN/m'),
                    _row(context, t, tr('Depth'), design.design.depthMm, 'mm'),
                    _row(context, t, tr('Bottom steel'), design.design.asPosMm2, 'mm²'),
                    _row(context, t, tr('Top steel'), design.design.asNegMm2, 'mm²'),
                    _row(context, t, tr('Minimum steel'), design.design.asMinMm2, 'mm²'),
                    _row(context, t, tr('Stirrup spacing'), design.design.stirrupSpacingMm, 'mm'),
                  ],
                ),
        ),
      ],
    );
  }

  String _missingGrades(BuildingModel model) {
    final m = materialsReadiness(model.inputs);
    return <String>[if (m.fcu == null) 'f_cu', if (m.fy == null) 'f_y'].join(' · ');
  }

  Widget _row(BuildContext context, AppTokens t, String label, double value, String unit) {
    // The number and its unit are isolated together: split by the RTL paragraph
    // they read as a unit with no number and a number with no unit.
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: <Widget>[
          Expanded(child: Text(label, style: ts(context, size: 13))),
          Text(
            '\u2066${value.toStringAsFixed(1)} $unit\u2069',
            style: ts(context, size: 13.5, weight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
