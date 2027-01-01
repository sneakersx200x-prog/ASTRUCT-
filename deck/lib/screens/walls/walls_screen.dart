import '../../engine/design/walls/walls_for_model.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../engine/design/model/building_model.dart';
import '../../engine/design/model/model_from_project.dart';
import '../../engine/design/schedule/bar_schedules.dart'
    show wallElementSchedule;
import '../../engine/design/column/column_bar_of.dart';
import '../../engine/design/walls/wall_engine.dart';
import '../../engine/design/walls/walls_inputs_of.dart';
import '../../painters/wall_section_painter.dart';
import '../../engine/input/project/project.dart';
import '../../engine/input/tools/number_input.dart' show finiteNum;
import '../../engine/results/check.dart';
import '../../l10n/l10n.dart';
import '../../plate_kernel/bridge/wall_rows.dart';
import '../../screens/inputs/soil_section.dart' show ValueEditorScreen;
import '../../state/app_state.dart';
import '../../state/project_store.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/model_size_field.dart';
import '../../widgets/section_card.dart';
import '../../widgets/value_source_badge.dart';
import 'package:astruct/plan_editor/plan_source.dart';

/// الحوائط — the walls the model holds, entered, designed, checked, detailed
/// and drawn.
///
/// The module had an engine, a plate and no page: a wall could not be opened,
/// so nothing said whether its shear had been entered or whether the minimum of
/// 6-8-3-3 was met. This page is the reader and the way in.
///
/// A field nobody has entered prints «مش مدخل» and opens the editor. It never
/// prints a zero: a zero shear passes every shear check there is, and a zero
/// moment gives a wall no moment route at all.
class WallsScreen extends StatefulWidget {
  const WallsScreen({super.key});

  @override
  State<WallsScreen> createState() => _WallsScreenState();
}

/// A wall's size as the page prints it: the numbers the wall has, and the name
/// of each one it does not.
///
/// A null printed as a zero is not a missing value, it is a wall 0 mm thick:
/// "W1 - 0 x 0 x 0 mm" is a dimension a reader could believe, and the card
/// beside it is the only place the truth was. The page says which field is
/// open instead, the same way every row on it does.
String wallSizeLabel(WallInput w) {
  final List<String> numbers = <String>[
    if (w.t != null) w.t!.toStringAsFixed(0),
    if (w.length != null) w.length!.toStringAsFixed(0),
    if (w.height != null) w.height!.toStringAsFixed(0),
  ];
  final List<String> missing = <String>[
    if (w.t == null) tr('the thickness is not stated'),
    if (w.length == null) tr('the length is not stated'),
    if (w.height == null) tr('the height is not stated'),
  ];
  final String size = numbers.isEmpty ? '' : '${numbers.join(' × ')} mm';
  return <String>[
    w.id,
    if (size.isNotEmpty) size,
    ...missing,
  ].join(' — ');
}

class _WallsScreenState extends State<WallsScreen> {
  /// The loads the project holds for one wall: `qU`, `pu`, `m2`, `m1`. Null is
  /// the project not holding one, which is not a zero.
  Map<String, double?> _loads(Project? p, String wallId) {
    final Map<String, dynamic>? loads =
        (p?.modules['walls']?['loads'] as Map?)?.cast<String, dynamic>();
    final Map<String, dynamic>? one =
        (loads?[wallId] as Map?)?.cast<String, dynamic>();
    // Through the one reader: a stored `NaN` is not a number he entered, and the
    // row that shows it says so instead of printing `NaN` under the label.
    double? at(String k) => finiteNum(one?[k] as num?);
    return <String, double?>{
      'qU': at('qU'),
      'pu': at('pu'),
      'm2': at('m2'),
      'm1': at('m1'),
    };
  }

  Future<void> _write(
    BuildContext context,
    Project p,
    String wallId,
    String key,
    Object? value,
  ) async {
    p.modules['walls'] ??= <String, dynamic>{};
    final Map<String, dynamic> wallsModule = p.modules['walls']!;
    wallsModule['loads'] ??= <String, dynamic>{};
    final Map<String, dynamic> loads =
        wallsModule['loads'] as Map<String, dynamic>;
    loads[wallId] ??= <String, dynamic>{};
    final Map<String, dynamic> one =
        (loads[wallId] as Map).cast<String, dynamic>();
    if (value == null) {
      one.remove(key);
    } else {
      one[key] = value;
    }
    // The app's own store: a store made here would carry its own write
    // chain, and two chains writing one file is the race that fails the
    // second save.
    final SaveResult r = await context.app.store.save(p);
    if (!context.mounted) return;
    if (r.ok) {
      setState(() {});
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('the change was not saved'))),
      );
    }
  }

  /// One wall-level design input, under the walls module's `design` map: Lf, k,
  /// the support case and the bracing class. They are not loads - they do not
  /// come from the analysis - so they are not kept beside them.
  Future<void> _writeDesign(
    BuildContext context,
    Project p,
    String wallId,
    String key,
    Object? value,
  ) async {
    p.modules['walls'] ??= <String, dynamic>{};
    final Map<String, dynamic> wallsModule = p.modules['walls']!;
    wallsModule['design'] ??= <String, dynamic>{};
    final Map<String, dynamic> design =
        wallsModule['design'] as Map<String, dynamic>;
    design[wallId] ??= <String, dynamic>{};
    final Map<String, dynamic> one =
        (design[wallId] as Map).cast<String, dynamic>();
    if (value == null) {
      one.remove(key);
    } else {
      one[key] = value;
    }
    // The app's own store: a store made here would carry its own write
    // chain, and two chains writing one file is the race that fails the
    // second save.
    final SaveResult r = await context.app.store.save(p);
    if (!context.mounted) return;
    if (r.ok) {
      setState(() {});
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('the change was not saved'))),
      );
    }
  }

  /// One wall-level design input, read back the way the engine reads it.
  double? _design(Project? p, String wallId, String key) {
    final Map<String, dynamic>? design =
        (p?.modules['walls']?['design'] as Map?)?.cast<String, dynamic>();
    final Map<String, dynamic>? one =
        (design?[wallId] as Map?)?.cast<String, dynamic>();
    return finiteNum(one?[key] as num?);
  }

  Future<void> _editDesign(
    BuildContext context,
    Project p,
    WallNode w,
    String key,
    String label,
    String unit,
    String clause,
  ) async {
    final double? next = await Navigator.of(context).push<double>(
      MaterialPageRoute<double>(
        fullscreenDialog: true,
        builder: (BuildContext c) => ValueEditorScreen(
          title: label,
          unit: unit,
          cell: clause,
          initial: _design(p, w.id, key),
        ),
      ),
    );
    if (next == null || !context.mounted) return;
    await _writeDesign(context, p, w.id, key, next);
  }

  Future<void> _edit(
    BuildContext context,
    Project p,
    WallNode w,
    String key,
    String label,
    String unit,
    String clause,
  ) async {
    final double? next = await Navigator.of(context).push<double>(
      MaterialPageRoute<double>(
        fullscreenDialog: true,
        builder: (BuildContext c) => ValueEditorScreen(
          title: label,
          unit: unit,
          cell: clause,
          initial: _loads(p, w.id)[key],
        ),
      ),
    );
    if (next == null || !context.mounted) return;
    await _write(context, p, w.id, key, next);
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final AppState app = context.app;
    // The walls the plan holds, not the model AppState builds for the slab and
    // beam screens: that one carries no walls, and a wall page reading it would
    // say the building has none.
    final BuildingModel? model = modelFor3D(app.project);

    if (model == null) {
      final List<String> gaps = app.modelGaps;
      return ListView(
        padding: const EdgeInsets.all(20),
        children: <Widget>[
          SectionCard(
            title: tr('Walls'),
            // The grid's gaps were printed as storage keys - xSpans, ySpans,
            // columnSideM - which is the app's vocabulary, not the reader's.
            // The page now says where the grid is set, and names the element
            // that cannot exist without it.
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  tr('the project holds no grid yet'),
                  style: TextStyle(color: t.muted),
                ),
                const SizedBox(height: 6),
                Text(
                  tr('set the spans, the floors and the storey heights on Project data'),
                  style: TextStyle(color: t.muted),
                ),
                const SizedBox(height: 6),
                Text(
                  tr('no wall can be drawn until the grid exists: the walls come from the plan'),
                  style: TextStyle(color: t.muted),
                ),
              ],
            ),
          ),
        ],
      );
    }

    final Project? project = app.project;
    // The plan's walls as the model holds them, and no loads pasted on here:
    // the loads come from the project through `wallsInputsOf`, which is the one
    // reader the page, the plate and the bar schedule share. A second paste at
    // this screen is how the plate came to design a wall for no shear while the
    // page showed one.
    final List<WallNode> walls = <WallNode>[
      for (final WallNode w in model.walls ?? const <WallNode>[]) w,
    ];

    if (walls.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(20),
        children: <Widget>[
          // An empty page says what is missing and where to go and add it. A
          // wall is drawn, not typed: the plan editor is the only page that
          // writes one, and a reader who has never opened it has no way to
          // guess that from «the model holds no wall yet».
          SectionCard(
            title: tr('Walls'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  // The model holding no wall is not the same as the plan
                  // holding none: a row whose coordinate is not a number never
                  // reaches the model, and a page that says "no wall yet" over
                  // a plan with walls on it is a lie the reader cannot see
                  // through. The rows are counted from the project.
                  wallRows(project).isEmpty
                      ? tr('the model holds no wall yet: draw the walls on the '
                          'plan and they arrive here')
                      : tr('the plan holds {0} wall rows and none of them '
                              'reached the model: a coordinate is not a number')
                          .replaceAll('{0}', '${wallRows(project).length}'),
                  style: TextStyle(color: t.muted, height: 1.45),
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    key: const ValueKey<String>('walls-open-plan'),
                    onPressed: () => context.app.setNav('plan'),
                    icon: const Icon(Icons.architecture, size: 18),
                    label: Text(tr('Draw the walls on the plan')),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    // The bar the walls are detailed to: the column design's when there is one,
    // and a field on this page when there is not. A refusal with nowhere to
    // answer it is a dead page.
    final double? columnBar = columnBarFor(project, model);
    final WallInputsOfProject inputs = wallsInputsOf(project, model);
    final List<String> refusals = <String>[];
    final List<WallDesign> designs = wallDesignsForModel(
      walls: walls,
      inputs: inputs,
      refusals: refusals,
      project: project,
    );

    return ListView(
      padding: const EdgeInsets.all(20),
      children: <Widget>[
        // A row that is a condition on another element gets its own card, and
        // it comes FIRST: the reader is told what is still waiting for a field
        // before he reads a wall's verdicts, and the wall keeps its own
        // verdict - one number cannot say both. It sat under the schedule and
        // the drawing, where a page that builds lazily never reached it: the
        // wall with tie beams said nothing about the six fields it was missing.
        // A row that is a condition on another element gets its own card: the
        // reader is told what is still waiting for a field, and the wall keeps
        // its own verdict. One number cannot say both.
        for (final Check c in designs
            .expand((WallDesign d) => d.checks)
            .where((Check c) => c.otherElement))
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: SectionCard(
              title: tr('Needs data: tie beams between coupled shear walls'),
              subtitle: tr(
                'not part of this wall: cl 6-8-3-7 is checked once the six '
                'fields are entered',
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(tr(c.nameKey), style: ts(context, size: 14)),
                  if (c.noteAr.isNotEmpty || c.noteEn.isNotEmpty)
                    Text(
                      // The engine's own sentence, with the clause inside it:
                      // set raw, the reference reorders in the Arabic paragraph.
                      ltrRefs(isArabic ? c.noteAr : c.noteEn),
                      style: TextStyle(color: t.muted, fontSize: 12),
                    ),
                  if (c.hasFillIn)
                    Text(
                      '${tr('field missing')}: ${c.fillIn()}',
                      style: TextStyle(color: t.warn, fontSize: 12),
                    ),
                ],
              ),
            ),
          ),
        SectionCard(
          title: tr('Walls'),
          subtitle: trf('{0} walls in the model', <String>['${walls.length}']),
          child: designs.isEmpty
              ? _reason(t, refusals)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    for (int i = 0; i < designs.length; i++)
                      _wall(context, t, designs[i], walls[i], project),
                  ],
                ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: tr('The column bar the walls are detailed to'),
          subtitle: columnBar != null
              ? trf(
                  'the column design chose {0} mm, so the walls are detailed to it',
                  <String>[columnBar.toStringAsFixed(0)],
                )
              : tr(
                  'no column design has chosen a bar yet: type the bar the '
                  'walls are detailed to, and the walls design on it',
                ),
          child: columnBar != null
              ? const SizedBox.shrink()
              : ModelSizeField(
                  key: const ValueKey<String>('walls-dc'),
                  label: tr('Bar diameter, mm'),
                  module: 'walls',
                  keyName: 'dc',
                  project: project,
                  factor: 1,
                  onSaved: () => setState(() {}),
                ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: tr('The steel, as the schedule cuts it'),
          subtitle: tr('the same rows the plate and the bill are cut from'),
          child: designs.isEmpty
              ? _reason(t, refusals)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    for (final WallDesign d in designs)
                      _schedule(context, t, d),
                  ],
                ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: tr('The drawing'),
          subtitle: tr('the wall plate is exported from the plates page'),
          child: Text(
            tr(
              "the plate carries the shear state as a note, in the engine's "
              'own words',
            ),
            style: TextStyle(color: t.muted),
          ),
        ),
      ],
    );
  }

  Widget _reason(AppTokens t, List<String> refusals) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('—', style: TextStyle(color: t.faint, fontSize: 18)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              ltrRefs(
                refusals.isEmpty
                    ? tr('the walls are not computed')
                    : refusals.join('\n'),
              ),
              style: TextStyle(color: t.muted),
            ),
          ),
        ],
      );

  /// One wall: its loads, its steel, and every check the engine ran on it.
  /// The wall's face and thickness, with the numbers it was drawn for under it.
  Widget _drawing(BuildContext context, AppTokens t, WallDesign d) {
    final double? thickness = d.input.t;
    final double? height = d.input.height;
    if (thickness == null || height == null) {
      return Text(
        tr('the wall has no thickness or height yet: draw it on the plan and '
            'the section follows'),
        style: TextStyle(color: t.muted, fontSize: 12),
      );
    }
    final double length = d.input.length ?? 3000;
    final double vDia = d.barDiaMm ?? 0;
    final double vSpacing = d.barSpacingMm ?? 0;
    final double hDia = d.horizontalBarDiaMm ?? 0;
    final double hSpacing = d.horizontalBarSpacingMm ?? 0;
    final double eDia = d.endBarDiaMm ?? 0;
    final int eCount = d.endBarCountPerEnd ?? 0;
    final String call = <String>[
      '${tr('Thickness')} ${thickness.toStringAsFixed(0)}',
      '${tr('Cover')} ${d.coverMm.toStringAsFixed(0)}',
      if (vDia > 0 && vSpacing > 0)
        '${tr('Vertical')} Ø${vDia.toStringAsFixed(0)}@${vSpacing.toStringAsFixed(0)}',
      if (hDia > 0 && hSpacing > 0)
        '${tr('Horizontal')} Ø${hDia.toStringAsFixed(0)}@${hSpacing.toStringAsFixed(0)}',
      if (eCount > 0 && eDia > 0)
        '$eCountØ${eDia.toStringAsFixed(0)} ${tr('at each end')}',
    ].join(' · ');
    // The face keeps the wall's proportion and takes the card's width: a
    // drawing parked in a corner at a fixed 190 px left most of the card empty
    // and its own dimensions unreadable.
    final double aspect = (math.min(length, 4000) / height).clamp(0.8, 3.2);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints c) {
            final double h = (c.maxWidth / aspect).clamp(160.0, 500.0);
            return SizedBox(
              height: h,
              child: CustomPaint(
            painter: WallSectionPainter(
              thicknessMm: thickness,
              heightMm: height,
              lengthMm: length,
              coverMm: d.coverMm,
              verticalDiaMm: vDia,
              verticalSpacingMm: vSpacing,
              horizontalDiaMm: hDia,
              horizontalSpacingMm: hSpacing,
              endBarDiaMm: eDia,
              endBarCount: eCount,
              callLabel: call,
              tokens: t,
              // The call line is Arabic: drawn in the page's own family, not
              // the painter's Latin default, or it comes out as empty boxes.
              fontFamily: DefaultTextStyle.of(context).style.fontFamily ??
                  Theme.of(context).textTheme.bodyMedium?.fontFamily ??
                  'Inter',
            ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _wall(
    BuildContext context,
    AppTokens t,
    WallDesign d,
    WallNode node,
    Project? project,
  ) {
    // Q_u is computed now, and this field is the override: it says so, and it
    // says who wrote the number that is in it. A typed number and the
    // analysis's share are both on the card, and the design uses one of them.
    // Where the number came from, as a badge rather than a sentence. The label
    // says what the item is; the source says whether the number is the
    // analysis's or the engineer's. Two facts in one line is why the line was
    // crowded and neither was read.
    // No number, no badge. The badge separates two numbers that both exist -
    // the analysis's and the engineer's - and a dash in a box next to "not
    // entered" is an empty frame beside a sentence that already said it.
    // Every row declares whether the analysis writes it and whether the
    // engineer typed over it. The badge and the line under the title are both
    // generated from this list, so a value the analysis starts computing says
    // so on its own: a sentence typed by hand describing a state that moves is
    // the defect this list exists to prevent.
    final List<
      (
        String,
        String,
        double?,
        String,
        String,
        bool,
        bool,
      )
    >
    loads = <(String, String, double?, String, String, bool, bool)>[
      // Q_u: the share of the storey shear the analysis computed, and the
      // engineer's override when he typed one.
      (
        'qU',
        tr('Shear force'),
        d.input.qU,
        'kN',
        '8-7-3-2-3',
        true,
        d.input.qUOverridden,
      ),
      ('pu', tr('P_u'), d.input.puKn, 'kN', '6-5', false, true),
      ('m2', tr('M2'), d.input.m2Knm, 'kN·m', '6-5', false, true),
      ('m1', tr('M1'), d.input.m1Knm, 'kN·m', '6-5', false, true),
    ];
    // The line under the title, from the rows themselves: what the analysis
    // computes, and that everything else is the engineer's.
    final List<String> byAnalysis = <String>[
      for (final (String key, String label, double? value, String unit,
              String clause, bool fromAnalysis, bool overridden) in loads)
        if (fromAnalysis) label,
    ];

    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Flexible(
                child:
                    Text(wallSizeLabel(d.input), style: ts(context, size: 15)),
              ),
              const SizedBox(width: 8),
              // The wall's own verdict, not the worst row's alone: a wall whose
              // rows are inside their limits but whose intersection rule the
              // paper does not state is REVIEW, and the card says so where the
              // reader looks first.
              // Beside the title, not at the far end of the card: an Expanded
              // title pushed the verdict to the opposite edge, so the two facts
              // the card leads with were read as two separate things.
              Text(
                d.verdict.label(),
                style: TextStyle(
                  color: _colour(t, d.verdict),
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ],
          ),
          // The wall itself, before its numbers: a face with the mesh the
          // design chose and the bars it concentrated at the ends, and the
          // thickness the face cannot show. A page of rows describes a wall
          // nobody can build from.
          const SizedBox(height: 10),
          _drawing(context, t, d),
          const SizedBox(height: 6),
          // What the analysis writes, and that the rest is the engineer's. The
          // absence of a badge on the other rows is a fact the card states, not
          // something the reader has to wonder about - and the sentence is
          // built from the rows, so a value the analysis starts computing
          // appears here without anyone editing it.
          if (byAnalysis.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                trf(
                  'The analysis computes {0}; the rest is typed by hand',
                  <String>[byAnalysis.join(' · ')],
                ),
                style: TextStyle(color: t.faint, fontSize: 11),
              ),
            ),
          for (final (
                String key,
                String label,
                double? value,
                String unit,
                String clause,
                bool fromAnalysis,
                bool overridden,
              ) in loads)
            InkWell(
              onTap: project == null
                  ? null
                  : () =>
                      _edit(context, project, node, key, label, unit, clause),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                // A minimum width on the label, not a share of the row. At 360
                // the label ended at x=84.3 and its number began at x=233.5:
                // 149 px of a 278 px row empty, and a reader crossing the
                // screen to learn what the number belonged to. A number beside
                // the wrong label is a design error; numbers that do not line
                // up vertically is a screen that looks less tidy. The minimum
                // is a number on the screen, not a principle: 110 covers the
                // short labels, and a long one takes the row.
                // The hint is not in the row. Inside it, it took the label
                // column's width - 60 px - so a sentence wrapped once per word
                // and its last word fell onto a line of its own: «رقمك انت» and
                // «على» are the same defect. Under the row it has the whole
                // card, and it is the line that says whether the number above
                // was computed or typed by hand, so it has to read in one go.
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                  children: <Widget>[
                    ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 60),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(label, style: TextStyle(color: t.muted)),
                          // An override does not hide the analysis: the number
                          // the engineer's governs over is printed under it, so
                          // he can see what he is overriding.
                          if (key == 'qU' &&
                              d.input.qUOverridden &&
                              d.input.qUShare != null)
                            Directionality(
                              textDirection: TextDirection.ltr,
                              child: Text(
                                '${d.input.qUShare!.qUKn.toStringAsFixed(1)} kN '
                                '${tr('computed')}',
                                style: TextStyle(color: t.faint, fontSize: 11),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        value == null
                            ? tr('not entered')
                            : '${value.toStringAsFixed(0)} $unit',
                        style: TextStyle(
                          color: value == null ? t.muted : t.text,
                        ),
                      ),
                    ),
                    // The source, beside the number it belongs to, and only on
                    // a row the analysis writes: a row that is the engineer's
                    // by nature says nothing, because a badge on every row is
                    // a badge nobody reads. No number, no badge either.
                    if (fromAnalysis && value != null) ...<Widget>[
                      const SizedBox(width: 8),
                      ValueSourceBadge(
                        overridden ? ValueSource.typed : ValueSource.computed,
                      ),
                    ],
                  ],
                    ),
                  ],
                ),
              ),
            ),
          // The wall-level design inputs: Lf, k, the support case and the
          // bracing class. Without them the slenderness and the axial capacity
          // have nothing to compare against, and the page says which field it
          // is waiting for instead of a verdict on a number nobody entered.
          for (final (String key, String label, String unit, String clause)
              in <(String, String, String, String)>[
            (
              'lf',
              tr('Lf, the clear distance between horizontal supports'),
              'mm',
              '6-5, Eq 6-54 and 6-55',
            ),
            ('k', tr('k from Eq 6-56'), '', '6-56'),
            (
              'support',
              tr(
                'the support case (1 = more than one horizontal support, '
                '2 = a single one)',
              ),
              '',
              '6-5',
            ),
            (
              'bracing',
              tr('the bracing class (1 = restrained at both ends, '
                  '2 = free to rotate)'),
              '',
              'Table 6-13',
            ),
          ])
            InkWell(
              onTap: project == null
                  ? null
                  : () => _editDesign(
                      context, project, node, key, label, unit, clause),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: <Widget>[
                    // Flexible, and the label wraps inside it. The label of
                    // this row is a sentence - «حالة الركيزة (1 = أكتر من
                    // ركيزة أفقية، 2 = ركيزة واحدة)» - and an inflexible column
                    // took its intrinsic width, so the row was 23 px wider than
                    // a 360 phone and the yellow stripe printed over the four
                    // rows beside it. The minimum stays 60: a short label keeps
                    // its column, a long one takes the width it needs and wraps
                    // rather than running off the screen.
                    Flexible(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minWidth: 60),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(label, style: TextStyle(color: t.muted)),
                            Text(
                              // The clause is Latin and digits inside an Arabic
                              // page: left alone, bidi reorders it, and
                              // '6-5, Eq 6-54 and 6-55' printed as
                              // 'Eq 6-54 and 6-55 ,6-5' with the comma adrift.
                              ltrIsolate(clause),
                              style: TextStyle(color: t.faint, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        _design(project, node.id, key) == null
                            ? tr('not entered')
                            : '${_design(project, node.id, key)!.toStringAsFixed(0)} $unit',
                        style: TextStyle(
                          color: _design(project, node.id, key) == null
                              ? t.muted
                              : t.text,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  tr('Part of the seismic system'),
                  style: TextStyle(color: t.muted),
                ),
              ),
              Switch(
                value: d.input.seismicWall ?? false,
                onChanged: project == null
                    ? null
                    : (bool v) =>
                        _write(context, project, node.id, 'seismic', v),
              ),
              Text(
                d.input.seismicWall == null
                    ? tr('not entered')
                    : (d.input.seismicWall! ? tr('yes') : tr('no')),
                style: TextStyle(color: t.muted, fontSize: 12),
              ),
            ],
          ),
          const Divider(height: 18),
          for (final Check c in d.checks.where((Check c) => !c.otherElement))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(tr(c.nameKey), style: ts(context, size: 14)),
                        if (c.noteAr.isNotEmpty || c.noteEn.isNotEmpty)
                          Text(
                            isArabic ? c.noteAr : c.noteEn,
                            style: TextStyle(color: t.muted, fontSize: 12),
                          ),
                        // A row nobody could compute is not a row that failed:
                        // it says which field it is waiting for, in the same
                        // line the verdict sits on.
                        // The tie-beam row already lists the fields it waits
                        // for inside its note; repeating them under it is the
                        // same sentence twice.
                        if (c.hasFillIn &&
                            !(isArabic ? c.noteAr : c.noteEn)
                                .contains(c.fillIn()))
                          Text(
                            '${tr('field missing')}: ${c.fillIn()}',
                            style: TextStyle(color: t.warn, fontSize: 12),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    c.verdict.label(),
                    style: TextStyle(
                      color: _colour(t, c.verdict),
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _schedule(BuildContext context, AppTokens t, WallDesign d) {
    final rows = wallElementSchedule(
      d,
      fcu: context.app.project?.maybeNumber('slab', 'fcu'),
      fy: context.app.project?.maybeNumber('slab', 'fy'),
    ).rows;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(d.input.id, style: ts(context, size: 14)),
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '${row.mark} — ${tr(row.role)}',
                      style: TextStyle(color: t.muted),
                    ),
                  ),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      row.diameterMm <= 0
                          ? tr('not placed')
                          // Ø, not ⌀: the diameter sign U+2300 is not in the
                          // app's fonts and prints as an empty box, which is a
                          // bar call that says nothing.
                          : 'Ø${row.diameterMm.toStringAsFixed(0)}'
                              '${row.spacingMm > 0 ? ' @ ${row.spacingMm.toStringAsFixed(0)}' : ''}'
                              ' × ${row.count}',
                      style: TextStyle(
                        color: row.diameterMm <= 0 ? t.muted : t.text,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Color _colour(AppTokens t, CheckVerdict v) => switch (v) {
        CheckVerdict.pass => t.muted,
        CheckVerdict.fail => t.rose,
        CheckVerdict.review => t.warn,
        // «مش منطبق» and the other states a row can carry are verdicts too: a
        // verdict printed in the faintest ink is a row that says nothing. The
        // faint colour is for a hint, not for an answer.
        _ => t.muted,
      };
}
