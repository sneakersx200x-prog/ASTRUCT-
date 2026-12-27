// The dashboard: the open project, and which screens are wired to an engine.
//
// There is no sample data here. Every number comes from the project the user
// opened, and a screen with no engine says so in words. A dashboard that prints
// a plausible number for a building nobody entered is worse than an empty one:
// it reassures the reader while nothing has been designed.
import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/nav_items.dart';
import '../data/routed_pages.dart';
import '../engine/input/project/project.dart';
import '../l10n/l10n.dart';
import '../state/app_state.dart';
import '../theme/text.dart';
import '../theme/tokens.dart';
import '../widgets/section_card.dart';

/// One screen of the old application, and the page that replaces it here.
///
/// The list is the old tree's own files - every `*_screen.dart` under
/// `apps/mobile_app/lib`, twenty-seven of them at branch `apps/mobile_app`,
/// commit 098b2317a8, read on 27 Dec 2026 - and not `docs/screens.md`, which
/// lists nineteen and whose line counts are older than the tree it describes.
///
/// [deckPage] is a nav id the shell opens through [kRoutedPages], `splash` for
/// the page the app opens by itself, or null when this screen has no page here.
class OldScreen {
  const OldScreen(this.file, this.lines, this.deckPage);

  /// The file name, printed as it is: a file is not a word to translate.
  final String file;

  /// The file's length when it was read, so a port can be checked against what
  /// it replaced.
  final int lines;

  final String? deckPage;

  bool get ported => deckPage != null;

  /// Ported and reachable: the splash is opened by the app, every other page by
  /// the shell. A page that is ported but not in [kRoutedPages] is not
  /// connected, whatever its file says.
  bool get connected =>
      deckPage == 'splash' || kRoutedPages.containsKey(deckPage ?? '');
}

const List<OldScreen> kOldScreens = <OldScreen>[
  OldScreen('column_screen.dart', 1523, null),
  OldScreen('inputs_screen.dart', 794, 'inputs'),
  OldScreen('plan_screen.dart', 753, 'plan'),
  OldScreen('walls_screen.dart', 741, null),
  OldScreen('frame_loads_screen.dart', 607, null),
  OldScreen('slabs_screen.dart', 585, null),
  OldScreen('building_screen.dart', 584, null),
  OldScreen('punching_screen.dart', 529, null),
  OldScreen('loads_screen.dart', 476, null),
  OldScreen('beam_line_screen.dart', 473, null),
  OldScreen('projects_screen.dart', 471, 'projects'),
  OldScreen('frame_actions_screen.dart', 419, null),
  OldScreen('footing_screen.dart', 414, 'footings'),
  OldScreen('pile_cap_screen.dart', 386, 'pile_cap'),
  OldScreen('bar_schedules_screen.dart', 369, null),
  OldScreen('slab_screen.dart', 361, 'slabs'),
  OldScreen('wall_guide_screen.dart', 322, null),
  OldScreen('combined_footing_screen.dart', 303, null),
  OldScreen('panel_screen.dart', 298, null),
  OldScreen('schedule_screen.dart', 268, null),
  OldScreen('settings_screen.dart', 233, null),
  OldScreen('reports_screen.dart', 233, null),
  OldScreen('beams_screen.dart', 226, null),
  OldScreen('new_project_screen.dart', 213, null),
  OldScreen('design_system_screen.dart', 186, null),
  OldScreen('analysis_screen.dart', 145, null),
  OldScreen('splash_screen.dart', 93, 'splash'),
];

/// The nav ids the shell opens, counted the way the card prints them.
int get routedPageCount => Nav.all.where((NavItem i) => kRoutedPages.containsKey(i.id)).length;

/// The old screens that have a page here and reach it.
int get oldScreensConnected => kOldScreens.where((OldScreen s) => s.connected).length;

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final AppState app = context.app;
    final Project? p = app.project;
    final int routed = routedPageCount;
    final int oldConnected = oldScreensConnected;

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
          subtitle: '\u2066$routed / ${Nav.all.length}\u2069 ${tr('connected')}',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (final NavItem item in Nav.all)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          item.label(context.isAr),
                          style: ts(context, size: 13),
                        ),
                      ),
                      Flexible(
                        child: Text(
                          kRoutedPages.containsKey(item.id)
                              ? tr('Connected')
                              : tr('Not connected'),
                          style: ts(
                            context,
                            size: 11,
                            color: kRoutedPages.containsKey(item.id)
                                ? t.green
                                : t.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        // The old application's own screens, counted against this tree: the
        // number is [oldScreensConnected] out of the list's own length, and the
        // list is the old tree's files rather than a document about them.
        SectionCard(
          title: tr('The old application'),
          subtitle:
              '\u2066$oldConnected / ${kOldScreens.length}\u2069 ${tr('ported')}',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (final OldScreen s in kOldScreens)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(s.file, style: ts(context, size: 12)),
                      ),
                      Flexible(
                        child: Text(
                          s.connected
                              ? tr('Connected')
                              : s.ported
                              ? tr('Ported, not connected')
                              : tr('Not in this app'),
                          style: ts(
                            context,
                            size: 10.5,
                            color: s.connected
                                ? t.green
                                : s.ported
                                ? t.amber
                                : t.muted,
                          ),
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
