// The beams screen: the building's beam lines, and the design of the one chosen.
//
// It reads the model the way the slab screen reads its panels - the lines come
// from the grid, not from fields on this screen - so the two screens behave the
// same way. A line the engine refuses stays in the table and shows the engine's
// own reason: a line missing from the table is worse than a refused one, because
// the reader cannot tell it was ever there.
import 'package:flutter/material.dart';

import '../../engine/design/loads/beam_loads.dart';
import '../../engine/design/model/building_model.dart';
import '../../engine/input/project/project_inputs.dart';
import '../../l10n/l10n.dart';
import '../../state/app_state.dart';
import '../../state/project_store.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../engine/results/check.dart';
import '../../engine/results/crack_card.dart';
import '../../widgets/beam_section_drawing.dart';
import '../../widgets/check_row.dart';
import '../../widgets/design_screen.dart';
import '../../widgets/model_size_field.dart';
import '../../widgets/section_card.dart';
import '../../engine/input/project/crack_section.dart';
import '../../engine/input/project/project.dart';
import '../../engine/design/torsion/torsion_engine.dart';
import '../../engine/design/torsion/torsion_input.dart';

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
    final BeamLineDesign? design = designBeamLineWithLoads(model, line);
    final String? refusalKey = design == null ? beamLineRefusalKey(model, line) : null;
    // The placeholders a refusal carries are its own: the grade refusal names
    // the grades the project is missing, and the torsion one names the torque
    // the line is carrying. Filling both with the grades put a list of missing
    // grades in the middle of a sentence about torsion.
    final BeamTorsionInput? storedTorsion =
        readBeamTorsion(app.project, line.name);
    final String refusalArg = refusalKey == 'beams.torsion_type'
        ? (storedTorsion == null ? '—' : storedTorsion.tKNm.toStringAsFixed(1))
        : _missingGrades(model);
    final String? refusal = refusalKey == null
        ? null
        : tr(refusalKey).replaceAll('{0}', refusalArg).replaceAll('{1}', '—');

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
        // The crack width the design already computes, and printed nowhere:
        // the number, the limit it is held to, and where each of the two came
        // from. A computed check with no row is a check the engineer never saw.
        // Where the crack width's limit comes from, shown here and changed
        // there: the section is a property of the building's environment, so
        // it is one field on the project, and this screen only reads it. The
        // key goes to the place it is set.
        SectionCard(
          title: tr('Exposure section, Table 4-11'),
          subtitle: tr('the limit the crack width is held to'),
          child: Row(
            children: <Widget>[
              Expanded(
                // Two facts, two lines: which section, and the limit it sets.
                // «2 · 0.20 mm» on one line is a section and a width glued
                // together and read as one measurement.
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      projectExposureSection(app.project) == null
                          ? tr('Not set')
                          : tr('Section {0}').replaceAll(
                              '{0}',
                              ltrIsolate(
                                '${projectExposureSection(app.project)!.number}',
                              ),
                            ),
                      style: ts(context, size: 12.5),
                    ),
                    if (projectExposureSection(app.project) != null)
                      Text(
                        tr('the limit {0}').replaceAll(
                          '{0}',
                          ltrIsolate(
                            '${projectExposureSection(app.project)!.wMaxMm.toStringAsFixed(2)} mm',
                          ),
                        ),
                        style: ts(context, size: 11.5, color: t.muted),
                      ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => app.setNav('inputs'),
                child: Text(tr('Change in inputs')),
              ),
            ],
          ),
        ),
        SectionCard(
          title: tr('Crack width'),
          subtitle: tr('clause 4-3-2, eq [4-83], printed p.4-67'),
          // The design's own refusal is said once, above, where the drawing
          // would be. A card that repeats the same sentence a third time is
          // noise: the reader meets the same reason three times and reads the
          // app as repeating itself. This card says what is its own - the crack
          // rows, or nothing at all when there is no design to check.
          child: design == null
              ? Text(
                  tr('Not computed'),
                  style: ts(context, size: 12.5, color: t.amber),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    for (final Check c in crackCardChecksOrRefusal(design.design.crack))
                      CheckRow(
                        name: tr(c.nameKey),
                        // No number where none was computed: a zero beside
                        // «not computed» is read as the result.
                        value: c.value == null
                            ? ''
                            : '${c.value!.toStringAsFixed(3)}'
                                  '${c.limit == null ? '' : ' / ${c.limit!.toStringAsFixed(2)}'}'
                                  ' ${c.unit}',
                        verdict: c.verdict.label(),
                        verdictColor: c.verdict.isFailure
                            ? t.rose
                            : c.verdict == CheckVerdict.review
                            ? t.warn
                            : null,
                        note: c.note(),
                      ),
                  ],
                ),
        ),
        SectionCard(
          title: tr('Torsion'),
          subtitle: tr('clause 4-2-3, p.4-43'),
          // The three states, each with its own sentence: a torque nobody
          // entered, a zero somebody stated, and a torque that is designed.
          // The card used to hold none of them - the engine designed every
          // beam for a torque of zero and said nothing, so a beam carrying a
          // cantilever's torque and a beam carrying none printed the same page.
          child: _TorsionCard(
            project: app.project,
            lineName: line.name,
            onSaved: () => setState(() {}),
          ),
        ),
        SectionCard(
          title: tr('Beam width'),
          subtitle: tr('the width the design starts from'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              ModelSizeField(
                label: tr('Beam width'),
                module: 'model',
                keyName: 'beamWidthM',
                project: app.project,
                onSaved: () => setState(() {}),
              ),
              const SizedBox(height: 8),
              // cl 4-2-4-1 compares the reaction against the concrete under the
              // bearing, so the check needs the length the beam actually bears
              // on. The column in the model is not that length: a 300 x 600
              // column carrying a beam on its 300 face bears on 300, and a beam
              // landing on a wall bears on something else again. The engine
              // holds the row in REVIEW until this is entered, so the field is
              // the only writer of `beam/supportWidthMm`.
              ModelSizeField(
                label: tr('Bearing width of the support'),
                module: 'beam',
                keyName: 'supportWidthMm',
                factor: 1,
                project: app.project,
                onSaved: () => setState(() {}),
              ),
            ],
          ),
        ),
        SectionCard(
          title: tr('Beam cover'),
          // The cover the cover rule compares the section against. It was read
          // from `cover/beam` and written by no screen in the app, so the rule
          // compared every beam against the placeholder 25 mm. It is typed
          // here, where the beam it belongs to is designed: a number compared
          // against a design must come from outside that design.
          child: ModelSizeField(
            key: const ValueKey<String>('beams-cover'),
            label: tr('Beam cover'),
            module: 'cover',
            keyName: 'beam',
            factor: 1,
            project: app.project,
            onSaved: () => setState(() {}),
          ),
        ),
        SectionCard(
          title: tr('Clear spacing between bars'),
          subtitle: tr('the gap the detailing leaves between the bars'),
          child: ModelSizeField(
            label: tr('Clear spacing between bars'),
            module: 'beam',
            keyName: 'clearSpacing',
            // Millimetres stored as millimetres: the aggregate check reads this
            // number in mm, and this field is the only writer of
            // `beam/clearSpacing`. Without it the row sat in REVIEW for ever.
            factor: 1,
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
          // Said once above, in the drawing's place, with the engine's own
          // words. This card prints the design or stays empty - never the same
          // sentence again.
          child: design == null
              ? Text(
                  tr('Not computed'),
                  style: ts(context, size: 12.5, color: t.amber),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _row(context, t, tr('Design load'), design.designLoadKNm, 'kN/m'),
                    // A cantilever's load is wu x this width and not a panel
                    // share, so the width is on the row in both cases: a load
                    // built on a width is a different statement from a load read
                    // off a panel edge, and the reader is entitled to the width
                    // whether the panel over it spans one way or two.
                    if (design.cantileverWidthM > 0)
                      _row(
                        context,
                        t,
                        tr('beams.cantilever_width'),
                        design.cantileverWidthM,
                        'm',
                      ),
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
    // Each identifier is isolated: inside an Arabic sentence the bidi
    // algorithm lays out a Latin run by the line's direction, and the bracket
    // after «(f_cu · f_y)» came out on the wrong side of it.
    // The whole group is one Latin run: isolated name by name, the brackets
    // around them still laid out by the Arabic line, and the pair came out with
    // its closing bracket after the first name. The brackets move in here, so
    // the isolate covers them too.
    final names = <String>[
      if (m.fcu == null) 'f_cu',
      if (m.fy == null) 'f_y',
    ];
    return ltrIsolate('(${names.join(' · ')})');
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


/// The torque a line carries, and which of the three states it is in.
///
/// The entry lives in the project's `torsion` module under the line's name, so
/// it is saved with the project and survives a reload. Clearing the field
/// removes the entry rather than writing a zero: "nobody entered a torque" and
/// "the torque is zero" are two different facts and the sentence below says
/// which one the line is holding.
class _TorsionCard extends StatefulWidget {
  const _TorsionCard({
    required this.project,
    required this.lineName,
    this.onSaved,
  });

  final Project? project;
  final String lineName;
  final VoidCallback? onSaved;

  @override
  State<_TorsionCard> createState() => _TorsionCardState();
}

class _TorsionCardState extends State<_TorsionCard> {
  late final TextEditingController _c = TextEditingController(
    text: _plain(readBeamTorsion(widget.project, widget.lineName)?.tKNm),
  );

  static String _plain(double? v) => v == null
      ? ''
      : (v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2));

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _save() {
    final Project? p = widget.project;
    if (p == null) return;
    context.app.noteValueWritten();
    ProjectStore().save(p);
    widget.onSaved?.call();
  }

  void _write(String raw) {
    final Project? p = widget.project;
    setState(() {});
    if (p == null) return;
    final String text = raw.trim().replaceAll(',', '.');
    if (text.isEmpty) {
      clearBeamTorsion(p, widget.lineName);
    } else {
      final double? typed = double.tryParse(text);
      if (typed == null) return;
      // The type is kept: a torque that changes does not change which kind of
      // torsion it is, and clearing it here would send a designed torque back
      // to REVIEW on every keystroke.
      writeBeamTorsion(
        p,
        widget.lineName,
        BeamTorsionInput(
          tKNm: typed,
          type: readBeamTorsion(p, widget.lineName)?.type,
        ),
      );
    }
    _save();
  }

  void _setType(TorsionType? v) {
    final Project? p = widget.project;
    if (p == null) return;
    final BeamTorsionInput? now = readBeamTorsion(p, widget.lineName);
    if (now == null) return;
    writeBeamTorsion(
      p,
      widget.lineName,
      BeamTorsionInput(tKNm: now.tKNm, type: v),
    );
    _save();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final BeamTorsionInput? v = readBeamTorsion(widget.project, widget.lineName);
    final bool hasTorque = v != null && v.tKNm > 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(child: Text(tr('Torque T'), style: ts(context, size: 12.5))),
            SizedBox(
              width: 96,
              child: TextField(
                key: const ValueKey<String>('beams-torsion'),
                controller: _c,
                textAlign: TextAlign.center,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                style: ts(context, size: 13.5, weight: FontWeight.w600),
                decoration: InputDecoration(
                  isDense: true,
                  contentPadding: const EdgeInsets.only(top: 4, bottom: 10),
                  hintText: tr('not defined'),
                  hintStyle: ts(context, size: 11, color: t.amber),
                ),
                onChanged: _write,
              ),
            ),
            const SizedBox(width: 6),
            SizedBox(
              width: 40,
              child: Text('kN.m', style: ts(context, size: 11, color: t.faint)),
            ),
          ],
        ),
        if (hasTorque) ...<Widget>[
          const SizedBox(height: 8),
          Text(tr('Which torsion'), style: ts(context, size: 12.5)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              for (final (TorsionType? type, String label) in <(TorsionType?, String)>[
                (TorsionType.compatibility, 'Compatibility'),
                (TorsionType.equilibrium, 'Equilibrium'),
              ])
                ChoiceChip(
                  key: ValueKey<String>('beams-torsion-${type!.name}'),
                  label: Text(tr(label)),
                  selected: v.type == type,
                  onSelected: (_) => _setType(type),
                ),
            ],
          ),
        ],
        const SizedBox(height: 8),
        Text(
          tr(torsionInputLine(v)),
          style: ts(
            context,
            size: 11.5,
            color: v == null || v.needsType ? t.amber : t.muted,
          ),
        ),
      ],
    );
  }
}
