// The dashboard: the open project, and which screens are wired to an engine.
//
// There is no sample data here. Every number comes from the project the user
// opened, and a screen with no engine says so in words. A dashboard that prints
// a plausible number for a building nobody entered is worse than an empty one:
// it reassures the reader while nothing has been designed.
import 'package:flutter/material.dart';

import '../engine/input/project/project.dart';
import '../l10n/l10n.dart';
import '../shell/routes.dart';
import '../state/app_state.dart';
import '../theme/text.dart';
import '../theme/tokens.dart';
import '../widgets/section_card.dart';

/// What a screen can do, in the words the counter is allowed to print.
///
/// The rule this list exists to hold, in one line: **a screen that designs on
/// its own numbers is a screen printing an invented number. If it does not read
/// the open project, its state is not `connected` however finished it looks.**
/// Slab, inputs, footings, tie beams and the portal frame were each "connected"
/// by the older flag - they opened, they were routed, they had an engine - and
/// each of them designed on defaults or on a project nobody had opened.
///
/// Two states were not enough. "Connected" has carried three different claims
/// under one word: the id opens a page at all (a route), the page reads the
/// project the reader has open, and the page prints a number an engine
/// computed from those inputs. A route is the weakest of the three and the
/// easiest to mistake for the others - a page that opens on empty fields looks
/// connected in a list and empty in the hand. So each claim is its own state,
/// and the count is of the strongest one only.
enum ScreenState {
  /// Opens, reads the open project, and prints a number an engine computed.
  connected,

  /// Opens, but not on the project the reader has open: it designs on its own
  /// defaults or reads someone else's file.
  opensWithoutProject,

  /// Reads the open project and prints no number from an engine: it carries
  /// inputs, draws, or lists.
  noEngine,

  /// No id opens it in this build.
  notInThisBuild,
}

/// A screen, and the two claims its state is made of.
class ScreenEntry {
  const ScreenEntry(
    this.id,
    this.labelEn, {
    this.readsOpenProject = false,
    this.computes = false,
  });

  final String id;
  final String labelEn;

  /// True when the page reads the project the reader has open. Held by the
  /// page's own test: a screen whose fields come from `context.app.project` or
  /// from the model built off it, and not from a constant.
  final bool readsOpenProject;

  /// True when the page prints a number an engine computed from those inputs.
  final bool computes;

  /// The one question the shell asks, and the counter too.
  bool get routed => screenFor(id) != null;

  ScreenState get state {
    if (!routed) return ScreenState.notInThisBuild;
    if (!readsOpenProject) return ScreenState.opensWithoutProject;
    if (!computes) return ScreenState.noEngine;
    return ScreenState.connected;
  }
}

/// The screens the app carries, in the old tree's order with the pages written
/// since it, so the counter's denominator is a list of names and not a number
/// typed beside it.
///
/// This is the one list. The sidebar's rows live in `lib/data/nav_items.dart`
/// and the ids the shell opens in `lib/shell/routes.dart`; a test holds every
/// nav id and every routed id inside this list, so a page cannot be added in
/// one place and missing from the count in another. `docs/screens.md` used to
/// carry a third copy with its own statuses, and it said sixteen were missing
/// long after they had landed.
const List<ScreenEntry> kScreens = <ScreenEntry>[
  // The old tree, in its own order.
  ScreenEntry('projects', 'Projects'),
  ScreenEntry('inputs', 'Inputs', readsOpenProject: true, computes: true),
  ScreenEntry('slab', 'Slabs', readsOpenProject: true, computes: true),
  ScreenEntry('slabs', 'Panel table', readsOpenProject: true, computes: true),
  ScreenEntry('beams', 'Beams', readsOpenProject: true, computes: true),
  ScreenEntry('beam_line', 'Beam line'),
  ScreenEntry('column', 'Columns (the old id)', readsOpenProject: true, computes: true),
  ScreenEntry('columns', 'Columns', readsOpenProject: true, computes: true),
  ScreenEntry('footings', 'Footings', readsOpenProject: true, computes: true),
  ScreenEntry('combined_footing', 'Combined footing'),
  ScreenEntry('pile_cap', 'Pile cap', readsOpenProject: true, computes: true),
  ScreenEntry('tie_beams', 'Tie beams', readsOpenProject: true, computes: true),
  ScreenEntry('plan', 'Plan', readsOpenProject: true),
  ScreenEntry('panel', 'Panels'),
  ScreenEntry('loads', 'Loads'),
  ScreenEntry('new_project', 'New project'),
  ScreenEntry('settings', 'Settings'),
  ScreenEntry('frame_loads', 'Frame loads'),
  ScreenEntry('frame_actions', 'Frame actions'),
  ScreenEntry('design_system', 'Design system'),
  ScreenEntry('splash', 'Splash'),
  // The pages written after the old tree, and the ones that compute and were
  // not being counted at all.
  ScreenEntry('dashboard', 'Dashboard', readsOpenProject: true),
  ScreenEntry('project', 'Project data', readsOpenProject: true),
  ScreenEntry('model3d', 'Model 3D', readsOpenProject: true),
  ScreenEntry('walls_guide', 'Wall guide'),
  ScreenEntry('flat_slab', 'Flat slabs', readsOpenProject: true, computes: true),
  ScreenEntry('seismic', 'Seismic', readsOpenProject: true, computes: true),
  ScreenEntry(
    'portal_frame',
    'Portal frame',
    readsOpenProject: true,
    computes: true,
  ),
  // The sidebar's rows that open nothing yet. They are counted, because the
  // fraction's denominator has to be the rows the reader can see: a row left
  // out of the list is a row the card cannot report as missing. None of them is
  // routed, so each one reads "not in this build", and the day a route lands the
  // state moves on its own.
  ScreenEntry('layout', 'Grid & layout'),
  ScreenEntry('boq', 'Quantities (BOQ)'),
  ScreenEntry('mix', 'Concrete mix'),
  ScreenEntry('reports', 'Reports'),
  ScreenEntry('tables', 'Code tables'),
];

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final AppState app = context.app;
    final Project? p = app.project;
    // One set, counted once, and the count is of the strongest state only: a
    // page that opens, reads the project the reader has open, and prints a
    // number an engine computed. The three weaker answers are counted beside it
    // in their own words, so the fraction never has to carry a meaning the
    // reader has to guess.
    final int connected = kScreens
        .where((ScreenEntry e) => e.state == ScreenState.connected)
        .length;
    final int withoutProject = kScreens
        .where((ScreenEntry e) => e.state == ScreenState.opensWithoutProject)
        .length;
    final int withoutEngine = kScreens
        .where((ScreenEntry e) => e.state == ScreenState.noEngine)
        .length;
    final int absent = kScreens
        .where((ScreenEntry e) => e.state == ScreenState.notInThisBuild)
        .length;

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
          subtitle:
              '\u2066$connected / ${kScreens.length}\u2069 ${tr('connected')}',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // What the number counts, in words, above the rows it counts:
              // a fraction whose definition lives in the reader's head is a
              // fraction that can mean anything and be defended.
              Text(
                tr('connected = the page reads the open project and prints a '
                    'number an engine computed'),
                style: ts(context, size: 11.5, color: t.muted),
              ),
              const SizedBox(height: 4),
              Text(
                '$withoutProject ${tr('Opens without a project')} · '
                '$withoutEngine ${tr('No engine')} · '
                '$absent ${tr('Not in this build')}',
                style: ts(context, size: 11.5, color: t.faint),
              ),
              const SizedBox(height: 8),
              for (final ScreenEntry e in kScreens)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: <Widget>[
                      Expanded(child: Text(tr(e.labelEn), style: ts(context, size: 13))),
                      Text(
                        switch (e.state) {
                          ScreenState.connected => tr('Connected'),
                          ScreenState.opensWithoutProject =>
                            tr('Opens without a project'),
                          ScreenState.noEngine => tr('No engine'),
                          ScreenState.notInThisBuild => tr('Not in this build'),
                        },
                        style: ts(
                          context,
                          size: 11,
                          color: switch (e.state) {
                            ScreenState.connected => t.green,
                            ScreenState.opensWithoutProject => t.amber,
                            ScreenState.noEngine => t.faint,
                            ScreenState.notInThisBuild => t.faint,
                          },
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
