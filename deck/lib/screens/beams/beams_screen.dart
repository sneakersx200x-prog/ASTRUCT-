// The beams screen: the building's beam lines, and the design of the one chosen.
//
// It reads the model the way the slab screen reads its panels - the lines come
// from the grid, not from fields on this screen - so the two screens behave the
// same way. A line the engine refuses stays in the table and shows the engine's
// own reason: a line missing from the table is worse than a refused one, because
// the reader cannot tell it was ever there.
import 'package:flutter/material.dart';
import '../../engine/design/beam/beam_engine.dart';
import '../../engine/design/beam/beam_checks.dart';
import '../../engine/design/beam/beam_deflection_for_line.dart';
import '../../engine/results/check.dart';
import '../../engine/results/source_ref.dart';

import '../../engine/design/loads/beam_loads.dart';
import '../../engine/input/tools/bar_schedule.dart';
import '../../engine/design/misc/frame3_for_model.dart';
import '../../engine/design/misc/frame_beam_pass.dart';
import '../../engine/results/lateral_cases.dart';
import '../../engine/design/model/building_model.dart';
import '../../engine/input/project/project_inputs.dart';
import '../../l10n/l10n.dart';
import '../../state/app_state.dart';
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
import '../../widgets/gap_name.dart';
/// How many of the rows the verification tab lists for this beam did not pass.
///
/// The same list the tab reads, so the page and the list cannot disagree about
/// the member: a screen that counted its own rows would be a second opinion on
/// the same beam.
/// The rows the page and the verification tab both count for one beam: the
/// member's own checks plus the deflection row the tab adds beside them.
List<Check> beamRowsFor(BeamLineDesign design, String name) => <Check>[
  ...beamChecks(design.design.result!, elementId: name),
  beamDeflectionCheck(spans: design.deflections, elementId: name),
  // The rows the page asks of the section and the engine's own list does not
  // carry: the moment the section actually carries against the moment it was
  // designed for, the balanced limit, and the crack width. The page built these
  // by hand, so the tab, the card and the page were three sets of rows for one
  // member - the card counted the tab's nine while the page showed a failure
  // the nine did not contain. One list is the fix, and this is that list.
  Check(
    nameKey: 'Moment capacity',
    value: design.design.muCarriedKNm,
    limit: design.design.muKNm,
    unit: 'kNm',
    verdict: design.design.momentCapacityAdequate
        ? CheckVerdict.pass
        : CheckVerdict.fail,
    source: const SourceRef.code('4-2-1-2-3'),
    id: 'moment-capacity',
    elementId: name,
  ),
  Check(
    nameKey: 'Balanced limit',
    value: design.design.muLimKNm,
    limit: design.design.muKNm,
    unit: 'kNm',
    verdict: design.design.insideBalancedLimit
        ? CheckVerdict.pass
        : CheckVerdict.fail,
    source: const SourceRef.code('4-2-1-2-3'),
    id: 'balanced-limit',
    elementId: name,
  ),
  ...crackCardChecksOrRefusal(design.design.crack),
];

int beamRowsNotPassing(List<Check> rows) =>
    rows.where((Check c) => c.verdict != CheckVerdict.pass).length;

/// The member's verdict, computed from its rows and never stated beside them.
///
/// The card used to print the fixed claim «كل الفحوصات عدّت» as its name over
/// the count of the rows that did not pass, so a beam with three such rows
/// printed the claim directly above the number three - a verdict wrong in the
/// reassuring direction, and the reader stops at the big sentence. The sentence
/// now comes from the rows, and when it is not all-pass it names how many of
/// each kind, so the sentence and the number describe one set.
///
/// What counts as "not passing" is every verdict that is not pass: a REVIEW row
/// and a NOT COMPUTED row are not passes. The kinds are printed apart because
/// one review and one fail are not the same news.
({String name, String value, CheckVerdict verdict}) beamVerdictFor(
  List<Check> rows,
) {
  if (rows.isEmpty) {
    return (
      name: tr('Not computed'),
      value: tr('no row is computed for this beam'),
      verdict: CheckVerdict.notComputed,
    );
  }
  final int fail = rows.where((Check c) => c.verdict == CheckVerdict.fail).length;
  final int review =
      rows.where((Check c) => c.verdict == CheckVerdict.review).length;
  final int missing =
      rows.where((Check c) => c.verdict == CheckVerdict.notComputed).length;
  final int notPassing = fail + review + missing;
  if (notPassing == 0) {
    return (
      name: tr('All checks pass'),
      value: trf('{0} rows, every one of them a pass',
          <String>['${rows.length}']),
      verdict: CheckVerdict.pass,
    );
  }
  final List<String> kinds = <String>[
    if (fail > 0) '$fail ${tr(CheckVerdict.fail.en)}',
    if (review > 0) '$review ${tr(CheckVerdict.review.en)}',
    if (missing > 0) '$missing ${tr(CheckVerdict.notComputed.en)}',
  ];
  return (
    name: trf('{0} of {1} rows do not pass',
        <String>['$notPassing', '${rows.length}']),
    value: kinds.join(' · '),
    verdict: CheckVerdict.fail,
  );
}

/// The bars of one beam line as they are actually laid out.
///
/// Top-level and taking numbers rather than a design, so the escalated case can
/// be tested with the numbers that produce it: a 250 x 500 beam whose sheet
/// diameter does not stand in two rows is the case the page used to draw wrong.
///
/// The aggregate is the project's own and stays null when the project holds
/// none: the clause's 1.5 D limb then drops out and the row says so, exactly as
/// the schedule does. A default here would check the bars against another
/// building's aggregate.
({BeamBarLayout bottom, BeamBarLayout top}) beamLayoutsFor({
  required double widthMm,
  required double coverMm,
  required double stirrupMm,
  required double? aggregateMm,
  required double bottomBarMm,
  required double topBarMm,
  required double asPosMm2,
  required double asNegMm2,
  required double asMinMm2,
}) => (
  bottom: beamBarLayout(
    requiredMm2: asPosMm2,
    widthMm: widthMm,
    coverMm: coverMm,
    stirrupMm: stirrupMm,
    nominalMaxAggMm: aggregateMm,
    sheetMm: <double>[bottomBarMm],
  ),
  top: beamBarLayout(
    requiredMm2: asNegMm2 > asMinMm2 ? asNegMm2 : asMinMm2,
    widthMm: widthMm,
    coverMm: coverMm,
    stirrupMm: stirrupMm,
    nominalMaxAggMm: aggregateMm,
    sheetMm: <double>[topBarMm],
  ),
);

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

  /// The bars as they are laid out, from the one function that lays them out.
  ///
  /// The page used to divide the steel area by one bar's area and print the
  /// input's diameter, so a beam whose sheet diameter could not be laid out was
  /// drawn at the diameter it could not use, at a count the layout never
  /// produced: the schedule said Ø20 and the page said Ø16. Same inputs the
  /// schedule passes, same function, one answer.
  ({BeamBarLayout bottom, BeamBarLayout top}) _layouts(BeamLineDesign d) =>
      beamLayoutsFor(
        widthMm: d.design.widthMm,
        coverMm: d.inputs.coverMm,
        stirrupMm: d.design.stirrupBarMm,
        aggregateMm: context.app.project?.maybeNumber('cover', 'aggregateSize'),
        bottomBarMm: d.inputs.bottomBarMm,
        topBarMm: d.inputs.topBarMm,
        asPosMm2: d.design.asPosMm2,
        asNegMm2: d.design.asNegMm2,
        asMinMm2: d.design.asMinMm2,
      );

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
                  '${tr('missing')}: ${gaps.map(gapName).join(' · ')}',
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
    // The frame's envelope, not gravity alone: `designBeamLineWithLoads` has no
    // frame, so a beam under wind or seismic was sized as if the case were not
    // there. One solve for the building, looked up per line - the frame is
    // solved once, not once per line.
    final MaterialsReadiness grades = materialsReadiness(model.inputs);
    final Map<String, BeamLineDesign> onFrame = beamDesignsFor(
      model,
      fcu: grades.fcu,
      fy: grades.fy,
      lateralCases: app.project == null
          ? const <LateralCase>[]
          : lateralCasesOf(app.project!, model: model).cases,
    );
    final BeamLineDesign? design = onFrame[line.name] ??
        designBeamLineWithLoads(model, line);
    // The rows the verification tab lists for this beam, from the same
    // `beamChecks` the tab calls: the element's verdict is the worst of them,
    // and the count says how many did not pass. The page and the list cannot
    // disagree about the member.
    final List<Check> beamRows = design?.design.result == null
        ? const <Check>[]
        : beamRowsFor(design!, line.name);
    final String? refusalKey = design == null ? beamLineRefusalKey(model, line) : null;
    final String? refusal = refusalKey == null
        ? null
        : tr(refusalKey).replaceAll('{0}', _missingGrades(model)).replaceAll('{1}', '—');

    // cl 6-3-1-7 and cl 4-2-4-1, as the engine's own data: the unbraced length
    // against its limit, and the reaction against the concrete's bearing. The
    // engine has computed both since it was written; the page never showed
    // either, so the only reader of the two checks was a test.
    final LateralSlenderness? lateral = design?.design.result?.lateral;
    final BearingAtSupport? bearing = design?.design.result?.bearing;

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
              barDiaMm: _layouts(design).bottom.diameterMm,
              barCount: _layouts(design).bottom.count,
              topBarCount: _layouts(design).top.count,
              stirrupDiaMm: design.design.stirrupBarMm,
              stirrupLegs: design.design.stirrupLegs.toInt(),
              stirrupSpacingMm: design.design.stirrupSpacingMm,
              // The section is the engine's and the cover is the project's:
              // the drawing says which is which.
              sourceNote: <String>[
                'the section chosen by the engine · the cover from the '
                    'project, table 4-13',
                if (_layouts(design).bottom.escalated != null)
                  _layouts(design).bottom.escalated!,
                if (_layouts(design).top.escalated != null)
                  _layouts(design).top.escalated!,
              ].join(' · '),
            ),
      drawingCaption: design == null
          ? null
          : beamSectionCaption(
              widthMm: design.design.widthMm,
              depthMm: design.design.depthMm,
              coverMm: design.inputs.coverMm,
              barDiaMm: _layouts(design).bottom.diameterMm,
              barCount: _layouts(design).bottom.count,
              topBarCount: _layouts(design).top.count,
              stirrupDiaMm: design.design.stirrupBarMm,
              stirrupLegs: design.design.stirrupLegs.toInt(),
              stirrupSpacingMm: design.design.stirrupSpacingMm,
              scaleDenominator: 10,
            ),
      sections: <Widget>[
        // The beam's own verdict, from the same rows the verification tab
        // lists. The page coloured every row and said nothing about the member:
        // a beam with one red row read like a beam with none, and the reader
        // had to scan the page to find out whether anything had failed.
        SectionCard(
          title: tr('This beam'),
          subtitle: tr('one verdict for every row it is checked on'),
          child: Builder(
            builder: (BuildContext c) {
              if (design == null) {
                return CheckRow(
                  name: tr('Not computed'),
                  value: tr('no row is computed for this beam'),
                  verdict: tr(CheckVerdict.notComputed.en),
                );
              }
              // The sentence, the count and the colour all come from the rows
              // the verification tab lists. Nothing on this card is written by
              // hand, so it cannot claim a pass over a row that did not.
              final ({String name, String value, CheckVerdict verdict}) v =
                  beamVerdictFor(beamRows);
              return CheckRow(
                name: v.name,
                value: v.value,
                verdict: tr(v.verdict.en),
              );
            },
          ),
        ),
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
                    // The two questions the flexure check used to answer with
                    // one name, and neither of them was on this screen: the
                    // report printed both and the page printed the crack only.
                    // «Does this section carry the moment it was designed for»
                    // and «is it inside the balanced limit» are different
                    // questions, and a reader who sees one PASS beside a
                    // capacity under its demand is reading a verdict on a
                    // question nobody asked.
                    CheckRow(
                      name: tr('Moment capacity'),
                      value: '${design.design.muCarriedKNm.toStringAsFixed(1)}'
                          ' / ${design.design.muKNm.toStringAsFixed(1)} kNm',
                      verdict: design.design.momentCapacityAdequate
                          ? tr('PASS')
                          : tr('FAIL'),
                      verdictColor: design.design.momentCapacityAdequate
                          ? null
                          : t.rose,
                      note: design.design.muKNm <= 0
                          ? tr('the moment the section carries, over the '
                              'moment it was designed for')
                          // A section carrying 82.9 against 82.6 is a number,
                          // and the engineer should not have to divide it: at
                          // or under 105 per cent the row says the utilisation
                          // out loud, because a beam on its limit is a decision
                          // the reader has to see.
                          : design.design.muCarriedKNm <
                                  1.05 * design.design.muKNm
                              ? trf('the moment the section carries, over the '
                                  'moment it was designed for · utilisation {0}%',
                                  <String>[
                                    (100 *
                                            design.design.muKNm /
                                            design.design.muCarriedKNm)
                                        .toStringAsFixed(0),
                                  ])
                              : tr('the moment the section carries, over the '
                                  'moment it was designed for'),
                    ),
                    CheckRow(
                      name: tr('Balanced limit'),
                      value: '${design.design.muLimKNm.toStringAsFixed(1)}'
                          ' / ${design.design.muKNm.toStringAsFixed(1)} kNm',
                      verdict: design.design.insideBalancedLimit
                          ? tr('PASS')
                          : tr('FAIL'),
                      verdictColor: design.design.insideBalancedLimit
                          ? null
                          : t.rose,
                      note: tr('the balanced limit of the section as '
                          'detailed, over the design moment: over-reinforcement'),
                    ),
                    // Two checks, not two details: a beam that is not held
                    // against lateral movement is not a beam with a footnote.
                    // They sit with the section's own rows, above the crack,
                    // because they are asked of the section the design landed
                    // on and they can refuse it.
                    CheckRow(
                      name: tr('Lateral stability'),
                      // No number where no check was made: a blank beside
                      // REVIEW reads as a check with nothing to say, and a zero
                      // reads as a pass.
                      value: lateral == null
                          ? ''
                          : '${lateral.unbracedMm.toStringAsFixed(0)}'
                                ' / ${lateral.limitMm.toStringAsFixed(0)} mm',
                      verdict: lateral == null
                          ? tr('REVIEW')
                          : (lateral.ok ? tr('PASS') : tr('FAIL')),
                      verdictColor: lateral == null
                          ? t.warn
                          : (lateral.ok ? null : t.rose),
                      note: lateral == null
                          ? tr('cl 6-3-1-7: not checked, the unbraced lateral '
                              'length is not held')
                          : trf('cl 6-3-1-7: the unbraced length of the '
                              'compression zone against the clause limit, {0}',
                              <String>[lateral.term]),
                    ),
                    CheckRow(
                      name: tr('Bearing at the support'),
                      value: bearing == null
                          ? ''
                          : '${bearing.reactionKN.toStringAsFixed(1)}'
                                ' / ${bearing.capacityKN.toStringAsFixed(1)} kN',
                      verdict: bearing == null || (design.design.result?.supportWidthAssumed ?? false)
                          ? tr('REVIEW')
                          : (bearing.ok ? tr('PASS') : tr('FAIL')),
                      verdictColor: bearing == null
                          ? t.warn
                          : (bearing.ok && !(design.design.result?.supportWidthAssumed ?? false)
                              ? null
                              : t.warn),
                      // A row standing on an assumed width is a REVIEW even
                      // when the comparison inside it holds: the number is the
                      // app's, not the engineer's, and the note names the field
                      // that settles it.
                      note: bearing == null
                          ? tr('cl 4-2-4-1: not checked, the support width is '
                              'not entered')
                          : (design.design.result?.supportWidthAssumed ?? false)
                              ? trf('cl 4-2-4-1: the reaction at the support '
                                  'against the concrete bearing capacity, on {0} '
                                  'mm assumed from the column: the verdict '
                                  'changes when the width is entered',
                                  <String>[
                                    (design.design.result?.supportWidthMm ?? 0).toStringAsFixed(0),
                                  ])
                              : tr('cl 4-2-4-1: the reaction at the support '
                                  'against the concrete bearing capacity'),
                    ),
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
                    // What suffices, when the crack width is over its limit.
                    // The depth search above picks the section on flexure and
                    // shear and the crack comes after it, so a beam could print
                    // a red row with nothing on the page saying what would fix
                    // it. The number is computed by re-running the check on a
                    // deeper section; when no depth passes, the row says so
                    // rather than naming a number nobody computed.
                    if (design.design.crackFixDepthMm != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          trf('the crack needs a depth of {0} mm: the same bars in a deeper section', <String>[
                            ltrIsolate(design.design.crackFixDepthMm!.toStringAsFixed(0)),
                          ]),
                          style: ts(context, size: 12.5, color: t.amber),
                        ),
                      )
                    else if (design.design.crack?.width?.passes == false)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          tr('no depth inside the search brings this beam inside its crack limit'),
                          style: ts(context, size: 12.5, color: t.rose),
                        ),
                      ),
                  ],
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
                    // What chose the depth, in the engine's key and the
                    // reader's language: a card that shows the numbers and not
                    // the condition behind them is a result with no reason, and
                    // the reason is the thing that moves when an input does.
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text('${tr('Governing')}: ',
                              style: ts(context, size: 13, color: t.muted)),
                          Expanded(
                            child: Text(
                              design.design.governingKey.isEmpty
                                  ? tr('not recorded')
                                  : trf(design.design.governingKey,
                                      design.design.governingArgs),
                              style: ts(context, size: 13),
                            ),
                          ),
                        ],
                      ),
                    ),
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
                    // The hogging face has its own floor, taken on its own
                    // depth. It is a separate row because it is a separate
                    // number: a card that printed one "Minimum steel" was the
                    // bottom face's, and the top face's was invisible.
                    _row(context, t, tr('Minimum steel, top face'),
                        design.design.asMinTopMm2, 'mm²'),
                    if ((design.design.asNegMm2 - design.design.asMinTopMm2).abs() < 1e-6)
                      _row(
                          context,
                          t,
                          tr('The clause floor governs the top steel here; the '
                              'moment alone needs'),
                          design.design.asNegFlexMm2,
                          'mm²'),
                    _row(context, t, tr('Minimum steel'), design.design.asMinMm2, 'mm²'),
                    _row(context, t, tr('Stirrup spacing'), design.design.stirrupSpacingMm, 'mm'),
                    // The torque is a state, not a number: absent, stated zero,
                    // or designed. Printed as a bare 0 it read as a design for
                    // no torsion, and the beam's torsion steel was never
                    // designed for anything.
                    if (torsionStateLine(torsionKnm: design.inputs.torsionKNm)
                        case final String state when state.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          tr(state),
                          style: ts(context, size: 10.5, color: t.warn, height: 1.4),
                        ),
                      ),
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
