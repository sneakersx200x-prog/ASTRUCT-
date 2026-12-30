import 'package:flutter/material.dart';

import '../../engine/design/model/building_model.dart';
import '../../engine/design/schedule/bar_schedules.dart'
    show landingSupportOf, stairCoverFor, stairDetailForSchedule;
import '../../engine/design/stair/stair_detailing.dart' show StairDetail;
import '../../engine/design/stair/stair_drawings.dart'
    show StairDrawing, StairSheets;
import '../../painters/stair_view_painter.dart' show StairViewBox;
import '../../engine/design/stair/stair_engine.dart' show LandingSupport;
import '../../engine/input/project/project.dart';
import '../../engine/design/quantities/stair_quantities.dart';
import '../../engine/design/stair/stair_space.dart' show StairSpaceInput;
import '../../l10n/l10n.dart';
import '../../state/app_state.dart';
import '../../theme/tokens.dart';
import '../../widgets/section_card.dart';

/// The stair: the bay it stands in, the stair that bay allows, and what it
/// holds.
///
/// The page exists because the stair was the one member with no reader. Its
/// geometry was solved in `stair_space.dart`, its bay was a pair of grid
/// indices on the model, and nothing in the app could mark the bay - so the
/// stair counted nothing and no screen said why.
///
/// The grid is the page's input, not its decoration: a stair is a place in the
/// building, and "row 3, column 2" is not a place an engineer says. He taps the
/// bay he means. With no bay marked the page prints a dash and the reason, and
/// never a stair the app placed: a cell the app chose would put a stair he
/// never placed into his bill.
class StairScreen extends StatelessWidget {
  const StairScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final AppState app = context.app;
    final BuildingModel? model = app.model;

    if (model == null) {
      final List<String> gaps = app.modelGaps;
      return ListView(
        padding: const EdgeInsets.all(20),
        children: <Widget>[
          SectionCard(
            title: tr('Stair'),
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
                  tr('no stair bay can be marked until the grid exists: the stair stands in a bay of the plan'),
                  style: TextStyle(color: t.muted),
                ),
              ],
            ),
          ),
        ],
      );
    }

    final StairQuantity stair = stairQuantityFor(model);

    return ListView(
      padding: const EdgeInsets.all(20),
      children: <Widget>[
        SectionCard(
          title: tr('Stair'),
          subtitle: tr('tap the bay the stair stands in'),
          child: _BayGrid(model: model, app: app),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: tr('The support at the landing'),
          subtitle: tr('what carries the landing'),
          child: _LandingSupport(app: app, project: app.project),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: tr('The stair this bay allows'),
          child: stair.volumeM3 == null
              ? _dash(t, stair.missing ?? tr('no stair bay is marked'))
              : _numbers(
                  t,
                  stair,
                  app.project == null ? null : stairCoverFor(app.project!),
                ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: tr('The stair, drawn'),
          subtitle: tr('the plan and the section, from the engine that designs it'),
          child: _StairDrawingCard(model: model, project: app.project),
        ),
      ],
    );
  }

  Widget _dash(AppTokens t, String reason) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      Text('—', style: TextStyle(color: t.faint, fontSize: 18)),
      const SizedBox(width: 10),
      Expanded(child: Text(reason, style: TextStyle(color: t.muted))),
    ],
  );

  /// The cover the stair is detailed to. The card printed the numbers a stair
  /// has and never the cover they were computed with, so a stair detailed to
  /// the environment's 60 read the same as one detailed to the 25 that was
  /// typed: the engineer could not see which table he was building to.
  Widget _numbers(
    AppTokens t,
    StairQuantity stair,
    ({double? mm, String table})? cover,
  ) {
    final List<(String, String)> rows = <(String, String)>[
      (tr('Risers'), stair.risersPerFlight.join(' + ')),
      (tr('Riser'), '${stair.riserMm.toStringAsFixed(0)} mm'),
      (tr('Going'), '${stair.treadMm.toStringAsFixed(0)} mm'),
      (tr('Width'), '${stair.widthMm.toStringAsFixed(0)} mm'),
      (tr('Slope'), '${stair.slopeDeg.toStringAsFixed(1)}°'),
      (tr('Mid landing'), '${stair.midLandingMm.toStringAsFixed(0)} mm'),
      (tr('One run'), '${stair.perRunM3.toStringAsFixed(2)} m3'),
      (tr('Runs'), '${stair.runs}'),
      if (cover != null && cover.mm != null && cover.mm! > 0)
        (
          tr('Cover'),
          '${cover.mm!.toStringAsFixed(0)} mm'
              '${cover.table.isEmpty ? '' : ' - ${cover.table}'}',
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (final (String label, String value) in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Flexible(child: Text(label, style: TextStyle(color: t.muted))),
                const SizedBox(width: 12),
                // A number and its unit read left to right inside an Arabic
                // line. Without this the row printed "m3 1.63" and "mm 163",
                // which is the same defect as a scrambled header.
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 60),
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(value, style: TextStyle(color: t.text)),
                  ),
                ),
              ],
            ),
          ),
        const Divider(height: 22),
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                tr('Concrete'),
                style: TextStyle(color: t.text, fontWeight: FontWeight.w600),
              ),
            ),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                '${stair.volumeM3!.toStringAsFixed(2)} m3',
                style: TextStyle(color: t.text, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          stair.source,
          style: TextStyle(color: t.faint, fontSize: 12),
        ),
      ],
    );
  }
}

/// What carries the landing edge, and the dash when nothing says.
///
/// The engine refuses a stair whose landing stands on nothing and it refuses it
/// by name. A refusal that names an input no screen can take is a dead end, so
/// the input is here, in the project, where he can see it and change it - and
/// until he does, the page prints the same dash and the same sentence the bill's
/// steel row prints, never a zero and never a stair the app placed.
class _LandingSupport extends StatelessWidget {
  const _LandingSupport({required this.app, required this.project});

  final AppState app;
  final Project? project;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final Project? p = project;
    if (p == null) {
      return Text(
        tr('the project holds no grid yet'),
        style: TextStyle(color: t.muted),
      );
    }
    final LandingSupport stated = landingSupportOf(p);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final LandingSupport s in const <LandingSupport>[
              LandingSupport.beam,
              LandingSupport.wall,
              LandingSupport.slabOnly,
            ])
              ChoiceChip(
                key: ValueKey<String>('stair-landing-${s.name}'),
                label: Text(switch (s) {
                  LandingSupport.beam => tr('a beam'),
                  LandingSupport.wall => tr('a wall'),
                  LandingSupport.slabOnly => tr('the landing alone'),
                  LandingSupport.notStated => tr('not stated'),
                }),
                selected: stated == s,
                onSelected: (bool _) =>
                    app.writeValue('stair', 'landingSupport', s.name),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          tr(
            'the reference details carry a beam there, and a stair carried by '
            'nothing is not designed',
          ),
          style: TextStyle(color: t.faint, fontSize: 12, height: 1.35),
        ),
        if (stated == LandingSupport.notStated) ...<Widget>[
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('—', style: TextStyle(color: t.faint, fontSize: 18)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  tr('the support at the landing level, a beam or a wall'),
                  style: TextStyle(color: t.muted),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// The plan's grid, one cell per bay, the marked bay filled.
class _BayGrid extends StatelessWidget {
  const _BayGrid({required this.model, required this.app});

  final BuildingModel model;
  final AppState app;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final int nx = model.xSpans.length;
    final int ny = model.ySpans.length;
    if (nx == 0 || ny == 0) {
      return Text(tr('the project holds no grid yet'),
          style: TextStyle(color: t.muted));
    }
    final double totalX = model.xSpans.fold<double>(0, (double a, double b) => a + b);
    final double totalY = model.ySpans.fold<double>(0, (double a, double b) => a + b);

    // One scale for both axes: the plan is drawn as a plan, not stretched to
    // fill the card. A grid drawn 20% tall makes a bay look like a room, and the
    // reader taps the cell he sees instead of the cell the building has.
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        final double scale = c.maxWidth / totalX;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SizedBox(
              width: totalX * scale,
              height: totalY * scale,
              child: Column(
                children: <Widget>[
                  for (int j = ny - 1; j >= 0; j--)
                    SizedBox(
                      height: model.ySpans[j] * scale,
                      child: Row(
                        children: <Widget>[
                          for (int i = 0; i < nx; i++)
                            SizedBox(
                              width: model.xSpans[i] * scale,
                              child: _Cell(
                                key: ValueKey<String>('stair-bay-$i-$j'),
                                name: '${_axisLetter(i)}${j + 1}',
                                size:
                                    '${model.xSpans[i].toStringAsFixed(1)}×${model.ySpans[j].toStringAsFixed(1)}',
                                marked: model.stairI == i && model.stairJ == j,
                                onTap: () {
                                  // One save for the pair: a project that holds
                                  // the column and not the row would be a
                                  // half-marked bay, and the model reads it as
                                  // no bay at all.
                                  final Project? p = app.project;
                                  if (p == null) return;
                                  p.setValue('model', 'stairJ', j);
                                  app.writeValue('model', 'stairI', i);
                                },
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                '${totalX.toStringAsFixed(1)} × ${totalY.toStringAsFixed(1)} m',
                style: TextStyle(color: t.faint, fontSize: 12),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// One bay. Every cell has an edge, marked or not: the grid is the page's only
/// input, and a cell the reader cannot see is a cell he cannot press.
/// The letter a grid column carries: A, B, ... Z, then AA.
///
/// A bay is named the way an engineer names it - "B2" is column B, row 2 - and
/// the cell has to carry that name: six identical rectangles with a plus in
/// them were a page that could not be read, and the man tapping did not know
/// which bay he was marking.
String _axisLetter(int i) {
  String out = '';
  int n = i;
  do {
    out = String.fromCharCode(65 + n % 26) + out;
    n = n ~/ 26 - 1;
  } while (n >= 0);
  return out;
}

class _Cell extends StatelessWidget {
  const _Cell({
    super.key,
    required this.name,
    required this.size,
    required this.marked,
    required this.onTap,
  });

  /// The bay's own name, "B2", and its size in metres, "5.0×6.0".
  final String name;
  final String size;
  final bool marked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    return Padding(
      padding: const EdgeInsets.all(2),
      child: Material(
        color: marked ? t.blue.withValues(alpha: 0.20) : t.surfaceAlt,
        shape: RoundedRectangleBorder(
          side: BorderSide(
            color: marked ? t.blue : t.borderStrong,
            width: marked ? 1.6 : 1.0,
          ),
          borderRadius: BorderRadius.circular(4),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(4),
          // A bay carries its own name and its own size. An unmarked cell with
          // a plus in it said "this is a button" and nothing else: the man
          // pressing it could not tell B2 from C1, and the dimensions of the
          // whole grid printed under it named no cell at all. The marked one
          // keeps the word, so the choice is read back off the grid.
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: const EdgeInsets.all(2),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      name,
                      textDirection: TextDirection.ltr,
                      style: TextStyle(
                        color: marked ? t.blue : t.text,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      size,
                      textDirection: TextDirection.ltr,
                      style: TextStyle(color: t.faint, fontSize: 10),
                    ),
                    if (marked)
                      Text(tr('stair'),
                          style: TextStyle(color: t.blue, fontSize: 10)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The stair the engine details, drawn with the painter the stair's own sheets
/// use: one drawing of one stair, so the page and the sheet cannot disagree.
///
/// A stair the engine refuses is drawn as nothing and said in words, and a
/// project with no grade says which grade is missing: an empty box reads as a
/// stair with no steel rather than as a page that could not draw.
class _StairDrawingCard extends StatelessWidget {
  const _StairDrawingCard({required this.model, required this.project});

  final BuildingModel model;
  final Project? project;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final Project? p = project;
    final double? fcu = model.inputs.maybeNumber('slab', 'fcu');
    final double? fy = model.inputs.maybeNumber('slab', 'fy');
    if (p == null || fcu == null || fy == null) {
      // A drawing that waits for an input is not a drawing that failed: the
      // card says what it needs and offers the page that holds it.
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            p == null
                ? tr('needs a project: open one and the stair is drawn')
                : tr('needs the concrete grade f_cu: enter it on Inputs'),
            style: TextStyle(color: t.amber, fontSize: 12.5, height: 1.4),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            key: const ValueKey<String>('stair-open-inputs'),
            onPressed: () => context.app.setNav(p == null ? 'projects' : 'inputs'),
            icon: const Icon(Icons.tune, size: 18),
            label: Text(p == null
                ? tr('Open a project')
                : tr('Enter the concrete grade')),
          ),
        ],
      );
    }
    // The room the stair has is the bay the plan marks - the same call the
    // bill and the plate make. The card used to take the module's default
    // opening, so the drawing on the page was a stair for a room nobody had
    // chosen while the numbers beside it were the marked bay's: two stairs on
    // one screen, and the engineer builds from the picture.
    final StairSpaceInput? room = stairSpaceInputFor(model);
    if (room == null) {
      return Text(
        tr('no stair bay is marked on the plan: tap the bay the stair stands in'),
        style: TextStyle(color: t.amber, fontSize: 12.5, height: 1.4),
      );
    }
    final StairDetail? detail = stairDetailForSchedule(
      project: p,
      fcu: fcu,
      fy: fy,
      spaceInput: room,
    );
    if (detail == null) {
      // A refusal that names the missing field and gives the way to it. The
      // page said what was missing and has no field of its own, so the reader
      // was told a thing he could not do from where he stood.
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            '${tr('Not drawn')}: ${tr('the project has not typed a slab cover, and the stair is detailed to it')}',
            style: TextStyle(color: t.amber, fontSize: 12.5, height: 1.4),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            key: const ValueKey<String>('stair-open-cover'),
            onPressed: () => context.app.setNav('inputs'),
            icon: const Icon(Icons.tune, size: 18),
            label: Text(tr('Open the cover card')),
          ),
        ],
      );
    }
    if (detail.refused) {
      return Text(
        '${tr('Not drawn')}: ${detail.refusal ?? tr('the stair is refused')}',
        style: TextStyle(color: t.amber, fontSize: 12.5),
      );
    }
    final StairSheets sheets = StairDrawing.sheets(detail);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        StairViewBox(view: sheets.plan, height: 240),
        const SizedBox(height: 12),
        StairViewBox(view: sheets.side, height: 240),
      ],
    );
  }
}
