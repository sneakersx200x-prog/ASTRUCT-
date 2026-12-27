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
import '../engine/input/text/l10n.dart';
import '../state/app_state.dart';
import '../theme/text.dart';
import '../theme/tokens.dart';
import '../widgets/section_card.dart';

/// A screen and whether it is wired to an engine yet.
class ScreenEntry {
  const ScreenEntry(this.id, this.labelEn, this.connected);
  final String id;
  final String labelEn;
  final bool connected;
}

/// The screens that call an engine and print what it returned. This is the only
/// hand-written list left: the screens themselves come from [Nav], so a screen
/// added to the sidebar appears here without anyone remembering to add it, and
/// the counter cannot drift from the navigation it counts.
const Set<String> kConnectedScreenIds = <String>{'projects', 'inputs', 'slabs'};

/// One row per navigation item, in the sidebar's order.
List<ScreenEntry> get kScreens => <ScreenEntry>[
      for (final NavGroup g in Nav.groups)
        for (final NavItem i in g.items) ScreenEntry(i.id, i.en, kConnectedScreenIds.contains(i.id)),
    ];

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final AppState app = context.app;
    final Project? p = app.project;
    final int connected = kScreens.where((ScreenEntry e) => e.connected).length;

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
                  children: <Widget>[
                    _line(context, t, tr('Floors'), '${p.maybeNumber('model', 'floors')?.toInt() ?? '—'}'),
                    _line(
                      context,
                      t,
                      tr('Bays'),
                      ltrIsolate(
                        '${p.numbers('model', 'xSpans', const <double>[]).length} × '
                        '${p.numbers('model', 'ySpans', const <double>[]).length}',
                      ),
                    ),
                    if (app.modelGaps.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          '${tr('Missing inputs')}: ${app.modelGaps.map(tr).join(' · ')}',
                          style: ts(context, size: 12, color: t.amber),
                        ),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: 14),
        SectionCard(
          title: tr('Screens'),
          subtitle: '\u2066$connected / ${kScreens.length}\u2069 ${tr('connected')}',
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
                        e.connected ? tr('Connected') : tr('Not connected'),
                        style: ts(
                          context,
                          size: 11,
                          color: e.connected ? t.green : t.muted,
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
