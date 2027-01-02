// The tie beams screen: the member that ties one footing to the next.
//
// The app had no tie beam until this screen. The workbook has one, and it is an
// estimate: `Footings` E62 to E66 multiply a length by the two section inputs
// into a volume, and take the steel as 100 kg per cubic metre (`Tables` C85).
// Its own label says «تقديري», and `BOQ` B30 prints the split by bar diameter
// as OPEN. This screen prints both numbers side by side and says which is
// which, because a reader who sees only one of them will price the wrong one.
//
// Three states, never mixed:
//   the design did not run - the sentence naming the input that stopped it;
//   pairs that were not tied - each named with its reason;
//   rows - one per tie, with its clear length, its moment, its bars and its
//   weight.
//
// The clause box carries a dash, not a number: ECP 203-2025 prints no
// foundation tie-beam clause, and the coupling-beam clause of the shear walls
// is not this member's. The one clause this screen does stand on is
// cl 6-7-1 item 2, printed p.6-69, for the minimum steel, and it is named where
// it is used.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../painters/tie_beam_sketch_painter.dart';
import '../../engine/design/column/column_engine.dart';
import '../../engine/design/column/columns_config_of.dart';
import '../../engine/input/project/project_inputs.dart';
import '../../engine/design/foundation/footing_engine.dart';
import '../../engine/design/foundation/footing_from_columns.dart';
import '../../engine/design/model/footings_for_3d.dart';
import '../../engine/results/project_reading.dart' hide footingsConfigOf;
import '../../engine/design/foundation/tie_beam_engine.dart';
import '../../engine/design/model/building_model.dart';
import '../../engine/input/project/project.dart';
import '../../l10n/l10n.dart';
// context.tokens is AppContext in state/app_state.dart; theme/tokens.dart holds
// the AppTokens class and not the getter.
import '../../state/app_state.dart';
import '../../theme/field_text.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/section_card.dart';
import '../../engine/input/tools/number_input.dart';

/// One field the engineer sets on this screen.
class TieBeamField {
  const TieBeamField(this.key, this.labelEn, this.unit, this.start);

  final String key;
  final String labelEn;
  final String unit;

  /// The sheet's own value, or null when it must be entered.
  final double? start;

  bool get hasDefault => start != null;
}

/// The sheet's cells: `Inputs` C98 and C99, and the grades the rest of the
/// project is designed on.
const List<TieBeamField> kTieBeamFields = <TieBeamField>[
  TieBeamField('width', 'Tie beam width (Inputs C98)', 'mm', 250),
  TieBeamField('depth', 'Tie beam depth (Inputs C99)', 'mm', 500),
  TieBeamField('cover', 'Cover to the link', 'mm', 50),
  TieBeamField('fcu', 'Concrete fcu', 'MPa', 30),
  TieBeamField('fy', 'Steel fy', 'MPa', 400),
];

/// The table's headers, in the order the row prints its cells, with the width
/// each one takes. Kept as one list so the guard reads the same words the
/// screen prints: `Tie` and `Between` were handed to `tr` from inside a loop,
/// where no scan of `tr(<a literal>)` calls can see them, and an Arabic page printed
/// them in English.
const List<(String, int)> kTieBeamTableHeaders = <(String, int)>[
  ('Tie beam', 2),
  ('Between', 3),
  ('Clear length', 2),
  ('M', 2),
  ('Bars', 3),
  ('Weight', 2),
];

/// The six cells of one row, in the headers' order.
///
/// Every number carries its unit. The moment used to print as `41.2` under a
/// header that says `M`, leaving the reader to take kN·m from the neighbours,
/// and the weight printed a bare number under `kg`, a header that is a unit in
/// a table of words.
List<String> tieBeamRowCells(TieBeamRun r) => <String>[
  r.id,
  '${r.fromColumn}-${r.toColumn} ${r.axis}',
  '${r.clearLengthM.toStringAsFixed(2)} ${unitOf('m')}',
  '${r.momentKNm.toStringAsFixed(1)} ${unitOf('kN·m')}',
  '${r.barCount}T${r.barMm.toStringAsFixed(0)}',
  '${r.steelKg.toStringAsFixed(1)} ${unitOf('kg')}',
];

class TieBeamsScreen extends StatefulWidget {
  const TieBeamsScreen({super.key, this.footings, this.model});

  /// The footings the ties run between. Null is a design that did not run: the
  /// screen says which input it is waiting for instead of drawing an empty
  /// table.
  final FootingsDesign? footings;

  /// The building, for its columns' positions. Read only when [footings] is
  /// given: the ties are between footings, not between grid lines.
  final BuildingModel? model;

  @override
  State<TieBeamsScreen> createState() => _TieBeamsScreenState();
}

class _TieBeamsScreenState extends State<TieBeamsScreen> {
  late final List<TextEditingController> _c = <TextEditingController>[
    for (final TieBeamField f in kTieBeamFields)
      TextEditingController(text: f.start == null ? '' : fieldText(f.start!)),
  ];

  /// The project module the tie-beam numbers live in.
  static const String _module = 'tieBeams';

  /// True once the fields have been read back from the project.
  /// The project this page last read its fields from. The identity, not a
  /// flag: a page opened before the project exists has to load when it arrives,
  /// and a page whose project is replaced has to load the new one.
  Project? _loadedFor;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The numbers are the project's. In the controllers alone they were gone
    // when the page closed, and the ties the sheet prints were designed on the
    // app's starting values instead.
    final Project? p0 = context.app.project;
    if (p0 == null || identical(_loadedFor, p0)) return;
    _loadedFor = p0;
    final AppState app = context.app;
    final Project? p = app.project;
    if (p == null) return;
    for (int i = 0; i < kTieBeamFields.length; i++) {
      final TieBeamField f = kTieBeamFields[i];
      final double? v = p.maybeNumber(_module, f.key);
      if (v != null) {
        _c[i].text = fieldText(v);
      } else if (f.start != null) {
        Future<void>.microtask(() => app.writeValue(_module, f.key, f.start));
      }
    }
  }


  @override
  void dispose() {
    for (final TextEditingController c in _c) {
      c.dispose();
    }
    super.dispose();
  }

  /// A field by its name, not by its place in the list. A number inserted
  /// anywhere above a field moves every field under it, and the screen goes on
  /// printing plausible numbers for another member's inputs.
  double? _byKey(String key) {
    final int i = kTieBeamFields.indexWhere((TieBeamField f) => f.key == key);
    if (i < 0) return null;
    return _value(i);
  }

  double? _value(int i) =>
      parseFieldNumber(_c[i].text.trim().replaceAll(',', '.'));

  List<TieBeamField> get _missing => <TieBeamField>[
    for (int i = 0; i < kTieBeamFields.length; i++)
      if (_value(i) == null) kTieBeamFields[i],
  ];

  /// The config the engine is asked to design on, or null while a field it
  /// needs is empty: a tie designed on a width nobody entered is a tie for
  /// another building.
  TieBeamConfig? get _config {
    if (_missing.isNotEmpty) return null;
    return TieBeamConfig(
      widthMm: _byKey('width')!,
      depthMm: _byKey('depth')!,
      coverMm: _byKey('cover')!,
      fcu: _byKey('fcu'),
      fy: _byKey('fy'),
    );
  }

  /// The pads this page designs when no caller handed it any: the project's
  /// column design, turned into footings the way the footings page turns it.
  ///
  /// Null while the column design is still running off the main isolate - a
  /// page that sized pads from a design that does not exist yet would draw
  /// ties between footings nobody sized - and the page says which it is.
  FootingsDesign? _ownPads(AppState app, BuildingModel? model) {
    final Project? project = app.project;
    if (model == null || project == null) return null;
    final ColumnsConfig columnsConfig = columnsConfigOf(
      model: model,
      project: project,
      fcu: materialsReadiness(model.inputs).fcu,
      fy: materialsReadiness(model.inputs).fy,
    );
    final ColumnsDesign? columns = app.columnsDesignFor(columnsConfig);
    if (columns == null) return null;
    final FootingsFromColumns out = footingsFromColumns(columns);
    if (out.inputs.isEmpty) return null;
    return FootingsDesign(footingsConfigOf(project), out.inputs);
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final BuildingModel? model = widget.model;
    final TieBeamConfig? config = _config;
    // The footings the ties run between. A caller can hand them in, and until
    // now that was the only way they arrived: the route opens this page with
    // none, so a reader who opened the tie beams before the footings page got
    // «مش محسوب» twice and a page that did nothing - the order he opened two
    // pages in was part of the result. The page sizes its own pads from the
    // project's own column design now, which is the same chain the footings
    // page runs, so it works on its own.
    final FootingsDesign? footings =
        widget.footings ?? _ownPads(context.app, model);

    // The footings come from the design when the caller has one, and from the
    // pads the model already carries when it does not: either way the ties run
    // between real footings, and a building with neither says so.
    List<TieBeamPoint>? points;
    List<(String, String)> refused = const <(String, String)>[];
    if (footings != null && model != null) {
      final fromDesign = tieBeamPoints(model, footings);
      points = fromDesign.points;
      refused = fromDesign.refused;
    } else if (model != null) {
      points = tieBeamPointsFromModel(model);
    }
    final TieBeamDesign? design = points == null || config == null
        ? null
        : designTieBeams(points, config: config);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        // The drawing first: the page opens on the member, not on its fields.
        // It is the section as the fields hold it - b and h - and it carries no
        // design number, because the clause that governs a tie has not been
        // read on paper yet and a drawing with bars on it would be a design
        // made up on the way.
        SectionCard(
          title: tr('DRAWING'),
          subtitle: tr('The tie section as the fields hold it: b and h, and '
              'nothing the engine has not computed'),
          child: SizedBox(
            height: 190,
            child: CustomPaint(
              size: Size.infinite,
              painter: TieBeamSketchPainter(
                bMm: _byKey('width'),
                hMm: _byKey('depth'),
                t: t,
                labelStyle: ts(context, size: 11),
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        SectionCard(
          title: tr('The section and the materials'),
          subtitle: tr('From the sheet and the project'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (int i = 0; i < kTieBeamFields.length; i++)
                _field(context, i, t),
            ],
          ),
        ),
        const SizedBox(height: 18),
        if (points == null)
          SectionCard(
            title: tr('Not computed'),
            subtitle: tr('The tie beams are measured between footings'),
            child: Text(
              tr(
                'No footing has reached this screen: the ties run between the '
                'pads the Footings page designs, and without them there is no '
                'clear length to measure',
              ),
              style: ts(context, size: 13, color: t.amber),
            ),
          )
        else if (config == null)
          SectionCard(
            title: tr('Not computed'),
            subtitle: tr('A field the design needs is empty'),
            child: Text(
              '${tr('missing')}: '
              '${_missing.map((TieBeamField f) => tr(f.labelEn)).join(' · ')}',
              style: ts(context, size: 12.5, color: t.amber),
            ),
          )
        else if (design != null && design.missing.isNotEmpty)
          SectionCard(
            title: tr('Not computed'),
            subtitle: tr('The design is refused'),
            child: Text(
              design.missing.map(tr).join(' · '),
              style: ts(context, size: 13, color: t.rose),
            ),
          ),
        if (refused.isNotEmpty)
          SectionCard(
            title: tr('No tie here'),
            subtitle: '${refused.length}',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (final (String pair, String why) in refused)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          pair,
                          style: ts(context, size: 13, weight: FontWeight.w700),
                        ),
                        Text(tr(why), style: ts(context, size: 11.5, color: t.rose)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        if (design != null && design.designed) ...<Widget>[
          SectionCard(
            title: tr('The estimate and the design'),
            subtitle: '${design.count}',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _summary(
                  context,
                  t,
                  tr('Ties'),
                  '${design.count}',
                  tr('one per pair of neighbouring footings'),
                ),
                _summary(
                  context,
                  t,
                  tr('Clear length'),
                  '${design.lengthM.toStringAsFixed(3)} m',
                  tr('between the footing faces, not the grid'),
                ),
                _summary(
                  context,
                  t,
                  tr('Concrete'),
                  '${design.concreteM3.toStringAsFixed(3)} m3',
                  '${design.config.widthMm.toStringAsFixed(0)} x '
                      '${design.config.depthMm.toStringAsFixed(0)} mm',
                ),
                _summary(
                  context,
                  t,
                  tr('Sheet rate, estimate'),
                  '${design.sheetSteelKg.toStringAsFixed(1)} kg',
                  tr(
                    'the sheet\'s 100 kg/m3: an estimate, not a design '
                    '(estimated, BOQ B30 OPEN)',
                  ),
                ),
                _summary(
                  context,
                  t,
                  tr('Designed steel'),
                  '${design.steelKg.toStringAsFixed(1)} kg',
                  '${design.steelRateKgM3.toStringAsFixed(1)} kg/m3',
                ),
                _summary(
                  context,
                  t,
                  tr('The difference'),
                  '${(design.steelKg - design.sheetSteelKg).toStringAsFixed(2)} kg '
                      '(${((design.steelKg - design.sheetSteelKg) / design.sheetSteelKg * 100).toStringAsFixed(1)} %)',
                  tr(
                    'the estimate less the design: the sheet never sized a bar '
                    'here, so the gap is the rate, not an error in the member',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SectionCard(
            title: tr('The ties'),
            subtitle: '${design.count}',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _header(context, t),
                for (final TieBeamRun r in design.runs) _row(context, t, r),
                // The engine sizes every tie on its own weight and says so in
                // its own note; the note was written and read by nobody, so the
                // page printed a bar with no word about where it came from. A
                // minimum read as a design is the defect, not the number.
                if (design.runs.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      tr(
                        'the tie is sized on its own weight: the soil above it '
                        'and the seismic axial force are not in this number, so '
                        'this reinforcement is the clause minimum and not an '
                        'analysis',
                      ),
                      style: ts(context, size: 10.5, color: t.warn, height: 1.4),
                    ),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 18),
        SectionCard(
          title: tr('The clause this member stands on'),
          subtitle: tr('Read from the printed copy'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _clause(
                context,
                t,
                tr('Foundation tie beam'),
                '6-7-5-2, p.6-77',
                tr(
                  'the width of a tie is not less than 1/20 of its clear span, '
                  'subject to the slenderness limit of 6-7-1-3, and it need '
                  'not exceed 450 mm. The design takes the tie as part of the '
                  'resisting system, under 6-8',
                ),
              ),
              _clause(
                context,
                t,
                tr('Shear-wall coupling beams'),
                '6-8-3-7, p.6-93',
                tr(
                  'a different member: the tie between two coupled shear walls, '
                  'read on p.6-93 and p.6-94 (figure 6-44, Eq 6-66). It is not '
                  'the tie between two footings',
                ),
              ),
              _clause(
                context,
                t,
                tr('Minimum steel'),
                '6-7-1, item 2, p.6-69',
                tr(
                  '0.25 % of the concrete section for mild steel, 0.15 % rising '
                  'to 0.18 % for ribbed steel at f_cu 30 to 40, and never fewer '
                  'than five 12 mm bars per metre',
                ),
              ),
              _clause(
                context,
                t,
                tr('Seismic axial force'),
                tr('not computed'),
                tr(
                  'a tie beam between footings exists to carry the frame\'s '
                  'lateral action into the ground, and that force needs a '
                  'lateral analysis per member. This design carries the tie\'s '
                  'own weight only, and says so',
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _field(BuildContext context, int i, AppTokens t) {
    final TieBeamField f = kTieBeamFields[i];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: <Widget>[
          Expanded(child: Text(tr(f.labelEn), style: ts(context, size: 13))),
          if (f.hasDefault)
            Text(tr('default'), style: ts(context, size: 9.5, color: t.faint)),
          const SizedBox(width: 8),
          SizedBox(
            width: 96,
            child: TextField(
              key: ValueKey<String>(f.key),
              controller: _c[i],
              textAlign: TextAlign.center,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\u0660-\u0669\-]')),
              ],
              style: ts(context, size: 14, weight: FontWeight.w600),
              decoration: const InputDecoration(isDense: true),
              onChanged: (String raw) {
                // Written as it is typed. An emptied field is cleared, not read
                // as zero: a tie with no depth is not a tie of depth 0.
                final double? v =
                    parseFieldNumber(raw.trim().replaceAll(',', '.'));
                context.app.writeValue(_module, f.key, v);
                setState(() {});
              },
            ),
          ),
          const SizedBox(width: 6),
          SizedBox(
            width: 46,
            child: Text(f.unit, style: ts(context, size: 11, color: t.muted)),
          ),
        ],
      ),
    );
  }

  Widget _summary(
    BuildContext context,
    AppTokens t,
    String label,
    String value,
    String note,
  ) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          flex: 4,
          child: Text(label, style: ts(context, size: 13)),
        ),
        Expanded(
          flex: 3,
          child: Text(
            value,
            style: ts(context, size: 13, weight: FontWeight.w700),
          ),
        ),
        Expanded(
          flex: 6,
          child: Text(note, style: ts(context, size: 11, color: t.muted)),
        ),
      ],
    ),
  );

  Widget _clause(
    BuildContext context,
    AppTokens t,
    String subject,
    String reference,
    String text,
  ) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                subject,
                style: ts(context, size: 12.5, weight: FontWeight.w700),
              ),
            ),
            Text(reference, style: ts(context, size: 12, color: t.blue)),
          ],
        ),
        const SizedBox(height: 2),
        Text(text, style: ts(context, size: 11.5, color: t.muted)),
      ],
    ),
  );

  Widget _header(BuildContext context, AppTokens t) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      children: <Widget>[
        for (final (String label, int flex) in kTieBeamTableHeaders)
          Expanded(
            flex: flex,
            child: Text(
              tr(label),
              style: ts(
                context,
                size: 10,
                color: t.faint,
                weight: FontWeight.w700,
              ),
            ),
          ),
      ],
    ),
  );

  Widget _row(BuildContext context, AppTokens t, TieBeamRun r) {
    final List<String> cells = tieBeamRowCells(r);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 7),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: t.border, width: 0.5)),
      ),
      child: Row(
        children: <Widget>[
          for (int i = 0; i < cells.length; i++)
            Expanded(
              flex: kTieBeamTableHeaders[i].$2,
              child: Text(cells[i], style: ts(context, size: 12)),
            ),
        ],
      ),
    );
  }
}
