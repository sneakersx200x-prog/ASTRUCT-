import 'dart:math' as math;
// The dashboard: the open project, and which screens are wired to an engine.
//
// There is no sample data here. Every number comes from the project the user
// opened, and a screen with no engine says so in words. A dashboard that prints
// a plausible number for a building nobody entered is worse than an empty one:
// it reassures the reader while nothing has been designed.
import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/nav_items.dart';
import '../engine/input/project/project.dart';
import '../engine/design/model/building_model.dart';
import '../engine/results/checks_for_model.dart';
import '../l10n/l10n.dart';
import '../painters/module_mark_painter.dart';
import '../shell/routes.dart';
import '../state/app_state.dart';
import '../theme/text.dart';
import '../theme/tokens.dart';
import '../widgets/pressable.dart';
import '../widgets/section_card.dart';
import 'results/results_panel.dart';
import 'required_inputs_card.dart';

/// A screen and whether it is wired to an engine yet.
class ScreenEntry {
  const ScreenEntry(this.id, this.labelEn);
  final String id;
  final String labelEn;

  /// What the shell does with this id, asked of the one place that answers it.
  /// The list used to carry its own bool, and the two disagreed: the counter
  /// printed a number the app did not match.
  bool get connected => screenFor(id) != null;
}

/// The old tree's twenty-one names, in the workbook's order - the list
/// docs/screens.md holds, kept because `test/shell/routes_test.dart` walks it to
/// hold each name to what the router does with it.
///
/// It is NOT the app's counter, and it must not become one again: it carries
/// names this app has no row for ('beam_line', 'settings', 'design_system') and
/// one spelled differently from the row that exists ('footing' against
/// 'footings'), so counting it printed "13 / 21 connected · 8 Not in this
/// build" on the first screen a reader opens while the sidebar beside it held
/// twenty-five rows that all open a page. The counter asks [Nav.all].
const List<ScreenEntry> kScreens = <ScreenEntry>[
  ScreenEntry('projects', 'Projects'),
  ScreenEntry('inputs', 'Inputs'),
  ScreenEntry('slab', 'Slabs'),
  ScreenEntry('slabs', 'Panel table'),
  ScreenEntry('beams', 'Beams'),
  ScreenEntry('beam_line', 'Beam line'),
  ScreenEntry('column', 'Columns'),
  ScreenEntry('footing', 'Footings'),
  ScreenEntry('combined_footing', 'Combined footing'),
  ScreenEntry('pile_cap', 'Pile cap'),
  ScreenEntry('tie_beams', 'Tie beams'),
  ScreenEntry('tank', 'Water section'),
  ScreenEntry('plan', 'Plan'),
  ScreenEntry('panel', 'Panels'),
  ScreenEntry('loads', 'Loads'),
  ScreenEntry('new_project', 'New project'),
  ScreenEntry('settings', 'Settings'),
  ScreenEntry('frame_loads', 'Frame loads'),
  ScreenEntry('frame_actions', 'Frame actions'),
  ScreenEntry('design_system', 'Design system'),
  ScreenEntry('splash', 'Splash'),
];

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final AppState app = context.app;
    final Project? p = app.project;
    // The nav's own rows, asked one by one. This card counted `kScreens` - the
    // old tree's twenty-one names, several of which are not rows of this app
    // and one of which ('footing') is spelled differently from the row that
    // exists ('footings') - so the first screen a reader opens said
    // "13 / 21 connected · 8 Not in this build" while the sidebar beside it
    // held twenty-five rows that all open a page. He read that as an app with
    // nothing in it, and he was right to: a counter that measures a parallel
    // list is a number about a file, not about the app.
    //
    // Every number below is a fact about the rows the reader can press.

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Text(tr('Project dashboard'), style: ts(context, size: 20, weight: FontWeight.w600)),
        // What the project is waiting for, at the top: the reader opens a
        // project to find out what to do next, and the pages below are the
        // answer to what he has already done. It used to sit under the grid of
        // screens, which is a list of pages and not a list of work.
        if (p != null) const RequiredInputsCard(),
        const SizedBox(height: 14),
        // Every page in the app, drawn with its own icon, on the first screen a
        // reader opens. He asked for a home that leads to everything and said
        // there was none: the tabs carry five, the sidebar carries the rest,
        // and neither is on the phone in front of him.
        _EveryPage(app: app, t: t),
        const SizedBox(height: 14),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => app.setNav(p == null ? 'projects' : 'project'),
          child: SectionCard(
            title: tr('Open project'),
            subtitle: p == null ? tr('No project open') : p.name,
            child: p == null
                ? Text(tr('Open a project to see its numbers'),
                    style: ts(context, size: 12.5, color: t.muted))
                : _ProjectData(p: p, app: app, t: t),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(tr('Projects'),
                    style: ts(context, size: 12.5,
                        weight: FontWeight.w700, color: t.blue)),
                Icon(Icons.chevron_right, size: 18, color: t.blue),
              ],
            ),
          ),
        ),
        if (p != null) ...<Widget>[
          // The board: the answer to what he has already done, under the card
          // that says what is left.
          const ResultsPanel(),
        ],
      ],
    );
  }

  Widget _line(BuildContext context, AppTokens t, String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: <Widget>[
            Expanded(child: Text(label, style: ts(context, size: 13))),
            Text(value, style: ts(context, size: 13.5, weight: FontWeight.w600)),
          ],
        ),
      );
}


/// The project's own data, above its results: the two spans in large numbers,
/// the wireframe drawn from the same spans, and the floors.
///
/// Every number here is the project's. A count the engine has not produced is
/// printed as "not computed": a beam count guessed from the spans would be a
/// number about a building nobody designed, and it would sit beside real ones
/// looking just as true.
class _ProjectData extends StatefulWidget {
  const _ProjectData({required this.p, required this.app, required this.t});

  final Project p;
  final AppState app;
  final AppTokens t;

  @override
  State<_ProjectData> createState() => _ProjectDataState();
}

class _ProjectDataState extends State<_ProjectData> {
  /// The design's own answer for the three lines under the plan, from the same
  /// source the board under this card reads: `checksForModel`. They used to be
  /// three `Not computed` literals, so the card said the columns were not
  /// computed while 184 column checks sat two cards below it.
  ///
  /// Cached by the two revisions, because the chain behind it is the whole
  /// design and a rebuild must not pay for it again.
  List<ElementCheck> _rows = const <ElementCheck>[];

  List<ElementCheck> _rowsFor(AppState app) {
    // One list for the whole page: the project card, the required-inputs card
    // and the board read the same computation, so a row cannot be counted in
    // one place and missing in another.
    _rows = app.checkRows();
    return _rows;
  }

  /// How many elements of one kind the design reached, by the key its rows
  /// carry: `Column {0}`, `Footing {0}`, `Slab {0}`.
  String _count(String key) {
    final int n = _rows
        .where((ElementCheck r) => r.elementKey == key)
        .map((ElementCheck r) => r.elementId)
        .toSet()
        .length;
    return n == 0 ? tr('Not computed') : '$n';
  }

  @override
  Widget build(BuildContext context) {
    final Project p = widget.p;
    final AppState app = widget.app;
    final AppTokens t = widget.t;
    _rowsFor(app);
    final List<double> xs = p.numbers('model', 'xSpans', const <double>[]);
    final List<double> ys = p.numbers('model', 'ySpans', const <double>[]);
    final double? floors = p.maybeNumber('model', 'floors');
    final bool hasPlan = xs.isNotEmpty && ys.isNotEmpty;

    // The unit the reader chose, asked of the state that owns it. The metres
    // the project stores are printed as millimetres when that is the answer,
    // so the field is read and not only written - a setting nothing reads is
    // the defect this page was opened for.
    final bool inMm = app.units == 'mm';
    Widget span(String label, List<double> spans) {
      final String value = spans.isEmpty
          ? tr('Not computed')
          : inMm
              ? (spans.first * 1000).round().toString()
              : spans.first.toStringAsFixed(1);
      final String under =
          spans.isEmpty ? tr('Not computed') : '${spans.length} x ${tr('Span')}';
      return Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(label,
                style: ts(context, size: 11, weight: FontWeight.w600, color: t.muted)),
            const SizedBox(height: 2),
            // A span is a number in large type; a span the project has not got
            // is the words 'not computed', and those words at 30 pt run off the
            // card. The number is the one that gets the size.
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: <Widget>[
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(value,
                        maxLines: 1,
                        style: ts(context,
                            size: spans.isEmpty ? 15 : 30,
                            weight: FontWeight.w700,
                            color: spans.isEmpty ? t.muted : t.text)),
                  ),
                ),
                if (spans.isNotEmpty) ...<Widget>[
                  const SizedBox(width: 4),
                  Text(inMm ? 'mm' : 'm',
                      style: ts(context, size: 13, color: t.muted)),
                ],
              ],
            ),
            Text(under, style: ts(context, size: 11, color: t.faint)),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(children: <Widget>[
          span(tr('SPAN X'), xs),
          const SizedBox(width: 16),
          span(tr('SPAN Y'), ys),
        ]),
        const SizedBox(height: 10),
        if (hasPlan)
          SizedBox(
            height: 120,
            child: CustomPaint(
                painter: _Wireframe(xs: xs, ys: ys, ink: t.blue)),
          )
        else
          Text(tr('Not computed'), style: ts(context, size: 12, color: t.muted)),
        const SizedBox(height: 10),
        _Line(
          label: tr('Floors'),
          value: floors == null ? tr('Not computed') : '${floors.toInt()}',
          t: t,
        ),
        // The count is a door, not a dead end: «Footings: not computed» is the
        // line a reader stops at, and what it is waiting for is on the footings
        // page - the soil card, which names every input it does not hold. A
        // count he cannot follow is the app telling him something is wrong and
        // leaving him to find the page himself.
        _Line(
          label: tr('Beams'),
          value: _count('Beam {0}'),
          t: t,
          onTap: () => context.app.setNav('beams'),
        ),
        _Line(
          label: tr('Columns'),
          value: _count('Column {0}'),
          t: t,
          onTap: () => context.app.setNav('columns'),
        ),
        _Line(
          label: tr('Footings'),
          value: _count('Footing {0}'),
          t: t,
          onTap: () => context.app.setNav('footings'),
        ),
      ],
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({
    required this.label,
    required this.value,
    required this.t,
    this.onTap,
  });
  final String label;
  final String value;
  final AppTokens t;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: <Widget>[
              Expanded(
                  child: Text(label,
                      style: ts(context, size: 12.5, color: t.muted))),
              Text(value,
                  style: ts(context,
                      size: 13, weight: FontWeight.w600, color: t.text)),
              if (onTap != null) ...<Widget>[
                const SizedBox(width: 4),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Icon(Icons.chevron_left, size: 16, color: t.muted),
                ),
              ],
            ],
          ),
        ),
      );
}

/// The plan as the project's spans draw it: one rectangle per bay, to scale.
class _Wireframe extends CustomPainter {
  _Wireframe({required this.xs, required this.ys, required this.ink});
  final List<double> xs, ys;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final double totalX = xs.fold<double>(0, (double a, double b) => a + b);
    final double totalY = ys.fold<double>(0, (double a, double b) => a + b);
    if (totalX <= 0 || totalY <= 0) return;
    final double s = math.min(size.width / totalX, size.height / totalY);
    final double w = totalX * s, h = totalY * s;
    final double ox = (size.width - w) / 2, oy = (size.height - h) / 2;
    final Paint p = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawRect(Rect.fromLTWH(ox, oy, w, h), p);
    double x = ox;
    for (final double span in xs) {
      x += span * s;
      canvas.drawLine(Offset(x, oy), Offset(x, oy + h), p);
    }
    double y = oy;
    for (final double span in ys) {
      y += span * s;
      canvas.drawLine(Offset(ox, y), Offset(ox + w, y), p);
    }
  }

  @override
  bool shouldRepaint(_Wireframe old) => old.xs != xs || old.ys != ys;
}

/// The app's own rows, as tiles.
///
/// The list is [Nav.all] and not a list written here: a page added to the
/// sidebar is on this screen the moment it has a row, and a page removed leaves
/// with its row. A hand-written grid would be the third list of screens in this
/// file, and the first two already drifted from the router.
class _EveryPage extends StatelessWidget {
  const _EveryPage({required this.app, required this.t});

  final AppState app;
  final AppTokens t;

  @override
  Widget build(BuildContext context) {
    final bool ar = context.isAr;
    return SectionCard(
      // The dictionary's own word: a key that is not in it prints English on an
      // Arabic page, which is the defect this screen was opened for.
      title: tr('Screens'),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: <Widget>[
          for (final NavItem item in Nav.all)
            Pressable(
              onTap: () => app.setNav(item.id),
              radius: 12,
              color: app.navId == item.id ? t.surfaceAlt : t.surface,
              border: Border.all(
                  color: app.navId == item.id ? t.blue : t.border),
              child: SizedBox(
                width: 92,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Column(
                    children: <Widget>[
                      // The element the module designs, drawn at 24, where the
                      // module has one: a slab is a strip with two layers of
                      // steel, a column is a square with four bars. The rest
                      // keep their icon - a mark invented for a page whose
                      // element is not known is a picture of nothing - and the
                      // list of which ones those are is in the report, not in a
                      // drawing nobody can check.
                      SizedBox(
                        width: 24,
                        height: 24,
                        child: hasModuleMark(item.id)
                            ? CustomPaint(
                                painter: ModuleMarkPainter(
                                  id: item.id,
                                  ink: navIdRouted(item.id) ? t.blue : t.faint,
                                  steel: navIdRouted(item.id) ? t.rose : t.faint,
                                ),
                              )
                            : Icon(item.icon, size: 20, color: t.muted),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        item.label(ar),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: ts(context, size: 11, color: t.text),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
