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
import '../l10n/l10n.dart';
import '../shell/routes.dart';
import '../state/app_state.dart';
import '../theme/text.dart';
import '../theme/tokens.dart';
import '../widgets/section_card.dart';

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

/// The nineteen screens of the old tree, in the workbook's order - the same
/// nineteen docs/screens.md lists, so the counter's denominator is the list and
/// not a number typed beside it. Connected means the screen exists here and
/// calls an engine that returns what it prints.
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
    // One set, counted once. The rows below are kScreens, so the fraction and
    // the "not in this build" count are both about those rows: a numerator, a
    // denominator that says what it counts, and a label that agrees with the
    // list under it. It used to count the nav - sixteen of sixteen, a fraction
    // that could never be anything but one - and print that beside a count of
    // the old tree's missing rows, so the two numbers described different sets
    // and the line read as a contradiction.
    final int connected = kScreens.where((ScreenEntry e) => e.connected).length;
    final int absent = kScreens.length - connected;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Text(tr('Project dashboard'), style: ts(context, size: 20, weight: FontWeight.w600)),
        const SizedBox(height: 14),
        SectionCard(
          title: tr('Open project'),
          subtitle: p == null ? tr('No project open') : p.name,
          child: p == null
              ? Text(
                  tr('Open a project to see its numbers'),
                  style: ts(context, size: 12.5, color: t.muted),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: _facts(context, t, app, p),
                ),
        ),
        const SizedBox(height: 14),
        SectionCard(
          title: tr('Screens'),
          subtitle: absent == 0
              ? '\u2066$connected / ${kScreens.length}\u2069 ${tr('connected')}'
              : '\u2066$connected / ${kScreens.length}\u2069 ${tr('connected')} · '
                  '$absent ${tr('Not in this build')}',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (final ScreenEntry e in kScreens)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: <Widget>[
                      Expanded(child: Text(tr(e.labelEn), style: ts(context, size: 13))),
                      Text(
                        e.connected ? tr('Connected') : tr('Not in this build'),
                        style: ts(
                          context,
                          size: 11,
                          color: e.connected ? t.green : t.faint,
                        ),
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

  /// The project's own facts, and the word for a fact it does not hold.
  ///
  /// A number the project has not got is not computed. A zero would read as a
  /// building with no floors and no bays, and a dash reads as nothing at all:
  /// both let the reader believe the app looked and found something.
  List<Widget> _facts(BuildContext context, AppTokens t, AppState app, Project p) {
    final double? floors = p.maybeNumber('model', 'floors');
    final List<double> xs = p.numbers('model', 'xSpans', const <double>[]);
    final List<double> ys = p.numbers('model', 'ySpans', const <double>[]);
    return <Widget>[
      _line(context, t, tr('Floors'), floors == null ? tr('Not computed') : '${floors.toInt()}'),
      _line(
        context,
        t,
        tr('Bays'),
        xs.isEmpty || ys.isEmpty ? tr('Not computed') : '${xs.length} × ${ys.length}',
      ),
      if (app.modelGaps.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            '${tr('Missing inputs')}: ${app.modelGaps.map(tr).join(' · ')}',
            style: ts(context, size: 12, color: t.amber),
          ),
        ),
    ];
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
