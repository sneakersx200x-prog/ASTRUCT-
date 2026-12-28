// The site layout: a plot in, a suggested column grid out.
//
// The engine (lib/engine/design/layout/layout_engine.dart) places the grid,
// measures every bay against the slab thickness the project holds, and says why
// each choice was made. This page is the plot it reads and the suggestion it
// prints, in the engine's own order.
//
// The plot is the project's own buildable polygon - the outline with every
// edge's setback applied, which is the polygon a column may stand in - and the
// thickness, the floors and the column side are the model's. The live load and
// the two grades are the project's. This page keeps no second copy of any of
// them: a thickness with two homes is two answers to the same question.
//
// What it does keep is the three facts nobody else in the app states: the
// smallest bay the engineer will accept, and the ground's slope and the
// direction it falls in. All three are optional, and the engine says so in its
// own reasons when none is entered.
//
// Nothing is computed while a number the engine needs is missing. A grid placed
// on a thickness nobody entered is a grid about another building, and the
// engine refuses it rather than defaulting one - so this page prints what it is
// waiting for, by the engine's own name for it, and no number at all.
import 'package:flutter/material.dart';

import '../../design/sheet_field.dart';
import '../../design/sheet_value.dart';
import '../../engine/design/layout/layout_engine.dart';
import '../../engine/design/model/building_model.dart';
import '../../engine/input/project/project.dart';
import '../../engine/input/project/site_geometry.dart';
import '../../l10n/l10n.dart';
import '../../state/app_state.dart';
import '../../state/project_store.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/section_card.dart';

/// The three facts about the plot that no other page holds, in the order the
/// engine reads them. Every one is optional: with no smallest bay the engine
/// applies no lower limit, and with no slope it states no level and says why.
const List<(String, String)> kLayoutOwnFields = <(String, String)>[
  ('minBayM', 'Smallest bay you set'),
  ('slopePercent', 'Ground slope'),
  ('slopeDirectionDeg', 'Direction the ground falls'),
];

/// One of this page's own rows: the key the project stores it under, the words
/// the reader sees, and the box it is typed into.
class _OwnField {
  _OwnField(this.key, this.label) : controller = TextEditingController(text: '');

  final String key;
  final String label;
  final TextEditingController controller;
}

class LayoutScreen extends StatefulWidget {
  const LayoutScreen({super.key, this.project});

  final Project? project;

  @override
  State<LayoutScreen> createState() => _LayoutScreenState();
}

class _LayoutScreenState extends State<LayoutScreen> {
  static const String _module = 'layout';

  late final List<_OwnField> _rows = <_OwnField>[
    for (final (String key, String label) in kLayoutOwnFields)
      _OwnField(key, label),
  ];

  bool _loaded = false;

  @override
  void dispose() {
    for (final _OwnField f in _rows) {
      f.controller.dispose();
    }
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    final Project? p = widget.project ?? context.app.project;
    if (p == null) return;
    for (final _OwnField f in _rows) {
      final double? v = p.maybeNumber(_module, f.key);
      if (v != null) f.controller.text = _text(v);
    }
  }

  static String _text(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  String _raw(String key) {
    for (final _OwnField f in _rows) {
      if (f.key == key) return f.controller.text.trim();
    }
    return '';
  }

  double? _num(String key) {
    final String raw = _raw(key);
    if (raw.isEmpty) return null;
    return double.tryParse(raw.replaceAll(',', '.'));
  }

  void _persist(String key, String raw) {
    final Project? p = widget.project ?? context.app.project;
    if (p == null) return;
    final double? v = double.tryParse(raw.trim().replaceAll(',', '.'));
    if (v == null) {
      p.clear(_module, key);
    } else {
      p.setValue(_module, key, v);
    }
    // The pages that cache a design key on the project's write stamp, and this
    // one tells them to look: a span typed here is a footing the results page
    // must size again.
    context.app.noteValueWritten();
    ProjectStore().save(p);
  }

  /// The plot the grid is clipped to: the site's own polygon with every edge's
  /// setback applied. A column outside the setback does not exist in the
  /// building, and a grid that crosses it puts a column in the street.
  SiteGeometry? get _site => context.app.model?.siteGeometry;

  /// The inputs the engine is given, or null while the project holds no plot to
  /// lay out. The numbers it needs that the project does not hold stay null, so
  /// the engine names them instead of this page inventing one.
  SiteInput? get _input {
    final BuildingModel? m = context.app.model;
    final SiteGeometry? g = _site;
    if (m == null || g == null) return null;
    final Project? p = widget.project ?? context.app.project;
    return SiteInput(
      boundary: g.buildable,
      floors: m.floors,
      liveLoadKnm2: p?.maybeNumber('loads', 'live'),
      slabThicknessMm: m.slabThicknessM * 1000,
      fyMpa: p?.maybeNumber('slab', 'fy'),
      fcuMpa: p?.maybeNumber('slab', 'fcu'),
      minBayM: _num('minBayM'),
      slopePercent: _num('slopePercent'),
      slopeDirectionDeg: _num('slopeDirectionDeg'),
      columnSideM: m.columnSideM,
      openings: <List<SitePoint>>[
        for (final BuildingOpening o in m.openings)
          <SitePoint>[
            for (final (double x, double y) in o.points) SitePoint(x, y),
          ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final BuildingModel? m = context.app.model;
    final SiteGeometry? g = _site;
    final SiteInput? input = _input;
    // The engine refuses a layout whose inputs are not the engineer's, so it is
    // asked only when there is nothing to refuse.
    final LayoutSuggestion? s =
        input != null && input.isComplete ? suggestColumnLayout(input) : null;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        _plotCard(context, t, m, g, input),
        const SizedBox(height: 12),
        SectionCard(
          title: tr('THE GRID'),
          subtitle: s == null
              ? tr('not computed')
              : tr('every choice, and the rule it came from'),
          child: s == null ? _waiting(context, t, input) : _grid(context, s),
        ),
        if (s != null) ...<Widget>[
          const SizedBox(height: 12),
          SectionCard(
            title: tr('THE PANELS'),
            subtitle: tr(
                'the governing panel, and the three conditions it was checked against'),
            child: _panels(context, t, s),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: tr('THE COLUMNS'),
            subtitle: tr('the area each one carries, and the live load on it'),
            child: _columns(context, s),
          ),
          const SizedBox(height: 12),
          SectionCard(title: tr('WHY'), child: _reasons(context, t, s)),
          const SizedBox(height: 12),
          SectionCard(title: tr('WARNINGS'), child: _warnings(context, t, s)),
          const SizedBox(height: 12),
          SectionCard(title: tr('ORIENTATIONS TRIED'), child: _trials(context, s)),
          if (s.combinedFootingPairs.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            SectionCard(
              title: tr('COMBINED FOOTINGS'),
              subtitle: tr('the pairs whose footings cannot stand apart'),
              child: _pairs(context, s),
            ),
          ],
        ],
      ],
    );
  }

  /// The plot as the engine read it, and the numbers it is given that this page
  /// does not own. A row with no number says so: the model's thickness is here
  /// or the model is not, and the reader can see which.
  Widget _plotCard(BuildContext context, AppTokens t, BuildingModel? m,
      SiteGeometry? g, SiteInput? input) {
    final Project? p = widget.project ?? context.app.project;
    final double? live = p?.maybeNumber('loads', 'live');
    final double? fy = p?.maybeNumber('slab', 'fy');
    final double? fcu = p?.maybeNumber('slab', 'fcu');

    return SectionCard(
      title: tr('SITE LAYOUT'),
      subtitle: tr('the plot the grid stands on'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (m == null || g == null)
            Text(
              tr('The project holds no plot yet: enter its spans, floors and '
                  'slab thickness on Inputs'),
              style: ts(context, size: 12, color: t.amber),
            )
          else ...<Widget>[
            SheetValue(
              label: tr('The plot'),
              value: g.areaM2.toStringAsFixed(1),
              unit: 'm2',
            ),
            SheetValue(
              label: tr('Buildable area, after setbacks'),
              value: g.buildableAreaM2.toStringAsFixed(1),
              unit: 'm2',
            ),
            SheetValue(
              label: tr('Floors'),
              value: '${m.floors}',
            ),
            SheetValue(
              label: tr('Slab thickness'),
              value: (m.slabThicknessM * 1000).toStringAsFixed(0),
              unit: 'mm',
              source: tr('Model'),
            ),
            SheetValue(
              label: tr('Live load'),
              value: live == null ? SheetValue.missingValue : live.toStringAsFixed(2),
              unit: live == null ? '' : 'kN/m2',
            ),
            SheetValue(
              label: tr('Concrete grade fcu'),
              value: fcu == null ? SheetValue.missingValue : fcu.toStringAsFixed(0),
              unit: fcu == null ? '' : 'MPa',
            ),
            SheetValue(
              label: tr('Steel grade fy'),
              value: fy == null ? SheetValue.missingValue : fy.toStringAsFixed(0),
              unit: fy == null ? '' : 'MPa',
            ),
          ],
          const SizedBox(height: 8),
          for (final _OwnField f in _rows) _field(f),
          if (input != null && input.slopePercent == null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                tr('The ground slope is not entered, so no level is stated: the '
                    'columns carry no base offset and the plot has no fall. This '
                    'is not flat ground - it is ground nobody described. Enter 0 '
                    'if the ground is level.'),
                style: ts(context, size: 11.5, color: t.faint),
              ),
            ),
        ],
      ),
    );
  }

  /// What the grid is still waiting for: the engine's own list, in the order a
  /// person would fix it, and no number beside any of them.
  Widget _waiting(BuildContext context, AppTokens t, SiteInput? input) {
    final List<String> problems =
        input == null ? const <String>[] : input.problems();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(tr('the engine will not place a grid until these are entered'),
            style: ts(context, size: 12, color: t.muted)),
        const SizedBox(height: 6),
        for (final String problem in problems)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Text('· ${tr(problem)}',
                style: ts(context, size: 12, color: t.amber)),
          ),
      ],
    );
  }

  Widget _grid(BuildContext context, LayoutSuggestion s) {
    final String baysU =
        s.baysU.map((double b) => b.toStringAsFixed(2)).join(' × ');
    final String baysV =
        s.baysV.map((double b) => b.toStringAsFixed(2)).join(' × ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SheetValue(
          label: tr('Grid angle'),
          value: '${s.angleDeg.toStringAsFixed(1)}°',
        ),
        SheetValue(label: tr('Bays across x'), value: baysU, unit: 'm'),
        SheetValue(label: tr('Bays across y'), value: baysV, unit: 'm'),
        SheetValue(label: tr('Columns'), value: '${s.columnCount}'),
        SheetValue(
          label: tr('Longest bay'),
          value: s.longestBayM.toStringAsFixed(2),
          unit: 'm',
        ),
        SheetValue(
          label: tr('Largest short span'),
          value: s.maxShortSpanM.toStringAsFixed(2),
          unit: 'm',
        ),
        SheetValue(
          label: tr('beta_p at that span'),
          value: s.governingBetaP.toStringAsFixed(2),
        ),
        SheetValue(
          label: tr('Smallest spacing allowed'),
          value: s.minSpacingM.toStringAsFixed(2),
          unit: 'm',
        ),
        SheetValue(
          label: tr('The closest pair'),
          value: s.closestPairM.toStringAsFixed(2),
          unit: 'm',
          source: s.closestPair,
        ),
        SheetValue(
          label: tr('Candidates merged'),
          value: '${s.mergedCandidates}',
        ),
        SheetValue(
          label: tr('Dropped near the boundary'),
          value: '${s.droppedNearBoundary}',
        ),
        SheetValue(
          label: tr('Grid positions inside an opening'),
          value: '${s.columnsInOpening}',
        ),
      ],
    );
  }

  /// Every panel the grid made, and the three conditions the governing one was
  /// checked against: the equation route, the span to depth route, and the
  /// table's waiver.
  Widget _panels(BuildContext context, AppTokens t, LayoutSuggestion s) {
    final LayoutPanel? g = s.governingPanel;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final LayoutPanel p in s.panels)
          SheetValue(
            label: '${p.i}-${p.j} · ${p.shortSpanM.toStringAsFixed(2)} × '
                '${p.longSpanM.toStringAsFixed(2)}',
            value: p.thicknessRequiredMm.toStringAsFixed(0),
            unit: 'mm',
            state: p.thicknessOk
                ? tr('the thickness you entered carries it')
                : tr('the thickness you entered does not carry it'),
            stateColor: p.thicknessOk ? null : t.amber,
          ),
        if (g != null) ...<Widget>[
          const SizedBox(height: 8),
          SheetValue(
            label: tr('Eq 4-82, the two-way route'),
            value: g.eqThicknessMm.toStringAsFixed(0),
            unit: 'mm',
          ),
          SheetValue(
            label: tr('span to depth'),
            value: g.ratioThicknessMm.toStringAsFixed(0),
            unit: 'mm',
          ),
          SheetValue(
            label: tr('Table 4-10 waiver'),
            value: g.waiverThicknessMm.toStringAsFixed(0),
            unit: 'mm',
            state: g.waiverApplies ? tr('applies') : tr('does not apply'),
          ),
        ],
      ],
    );
  }

  Widget _columns(BuildContext context, LayoutSuggestion s) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final LayoutColumn c in s.columns)
          SheetValue(
            label: '${c.id} · ${tr(c.kind)}',
            value: c.tributaryM2.toStringAsFixed(2),
            unit: 'm2',
            source: '${tr('Live load')} ${c.liveLoadKN.toStringAsFixed(1)} kN · '
                '${tr('Distance to the boundary')} '
                '${c.edgeDistanceM.toStringAsFixed(2)} m',
          ),
      ],
    );
  }

  /// Why the grid is where it is. Every sentence is the engine's own, in the
  /// dictionary, with its numbers filled in: a sentence composed here would be
  /// English inside an Arabic page.
  Widget _reasons(BuildContext context, AppTokens t, LayoutSuggestion s) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (final LayoutReason r in s.reasons)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(trf(r.template, r.args), style: ts(context, size: 12)),
                Text(trKey(r.source), style: ts(context, size: 10.5, color: t.faint)),
              ],
            ),
          ),
      ],
    );
  }

  Widget _warnings(BuildContext context, AppTokens t, LayoutSuggestion s) {
    if (s.warnings.isEmpty) {
      return Text(tr('nothing to warn about'), style: ts(context, size: 12, color: t.muted));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (final LayoutWarning w in s.warnings)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  trf(w.template, w.args),
                  style: ts(context, size: 12, color: w.severe ? t.amber : t.text),
                ),
                if (w.severe)
                  Text(tr('cannot stand as it is'),
                      style: ts(context, size: 10.5, color: t.amber)),
              ],
            ),
          ),
      ],
    );
  }

  Widget _trials(BuildContext context, LayoutSuggestion s) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final OrientationTrial o in s.trials)
          SheetValue(
            label: '${tr('Orientation')} ${o.angleDeg.toStringAsFixed(1)}°',
            value: '${o.columns}',
            source: '${tr('Longest bay')} ${o.longestBayM.toStringAsFixed(2)} m',
          ),
      ],
    );
  }

  Widget _pairs(BuildContext context, LayoutSuggestion s) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final ColumnPair p in s.combinedFootingPairs)
          SheetValue(
            label: '${p.a} - ${p.b}',
            value: p.distanceM.toStringAsFixed(2),
            unit: 'm',
            source: trf('the footings need {0} m between their centres',
                <String>[s.minSpacingM.toStringAsFixed(2)]),
          ),
      ],
    );
  }

  Widget _field(_OwnField f) => SheetField(
    label: tr(f.label),
    hint: tr('not stated'),
    controller: f.controller,
    onChanged: (String raw) {
      _persist(f.key, raw);
      setState(() {});
    },
  );
}
