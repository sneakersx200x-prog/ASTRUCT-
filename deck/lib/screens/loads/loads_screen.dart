// The areal load chain: what a square metre of floor carries, and the one number
// the rest of the app designs on.
//
// The engine does the arithmetic and names the cell each step lands in
// (Loads!C23 to C35). This page is the inputs and the chain, in the sheet's own
// order, and it prints "not computed" until every input is the engineer's: a
// load that was never entered is not a zero, and a zero would be inherited by
// every footing under it.
import 'package:flutter/material.dart';

import '../../design/sheet_field.dart';
import '../../design/sheet_value.dart';
import '../../engine/design/loads/loads_combinations.dart';
import '../../engine/design/loads/loads_engine.dart';
import '../../engine/design/model/loads_of_project.dart';
import 'dart:math' as math;

import '../../engine/input/loads/live_load_table.dart';
import '../../engine/input/project/case_contract.dart';
import '../../engine/input/project/project.dart';
import '../../engine/input/project/wind_inputs.dart';
import '../../engine/input/project/wind_project.dart';
import '../../engine/input/project/seismic_inputs.dart';
import '../../engine/input/project/seismic_project.dart';
import '../../l10n/l10n.dart';
import '../../state/app_state.dart';
import '../../state/project_store.dart';
import '../../theme/field_text.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/section_card.dart';
import '../../engine/input/tools/number_input.dart';

/// The seven facts about the building the chain reads, in the sheet's order.
const List<(String, String)> kLoadFields = <(String, String)>[
  ('finishes', 'Floor finishes'),
  ('plaster', 'Soffit plaster'),
  ('partitions', 'Partitions'),
  ('extra', 'Other dead load'),
  ('roofFinishes', 'Roof finishes'),
  ('live', 'Live load, floors'),
  ('roofLive', 'Live load, roof'),
];

class LoadsScreen extends StatefulWidget {
  const LoadsScreen({super.key, this.project, this.save});

  final Project? project;
  final Future<SaveResult> Function(Project)? save;

  @override
  State<LoadsScreen> createState() => _LoadsScreenState();
}

class _LoadsScreenState extends State<LoadsScreen> {
  static const String _module = 'loads';

  late final Map<String, TextEditingController> _c = <String, TextEditingController>{
    // The concrete's own weight. A fact about the material, not a choice: it is
    // shown, it is editable, and it is the only field here with a start value.
    'gConc': TextEditingController(text: '25'),
    for (final (String key, String _) in kLoadFields)
      key: TextEditingController(text: ''),
    // The wall's own weight, in the model but not in the chain's seven: the
    // chain adds what a square metre of floor carries, and the wall is a line
    // on the beam, not a layer on the slab.
    'wallKnm2': TextEditingController(text: ''),
    // The wall's height in metres: the load model multiplies the weight above
    // by this into the line the beams are designed under, and it was read with
    // the reference building's 2.96 standing in for a number nobody entered.
    'wallHeightM': TextEditingController(text: ''),
  };

  /// The project this page last read its fields from. The identity, not a
  /// flag: a page opened before the project exists has to load when it arrives,
  /// and a page whose project is replaced has to load the new one.
  Project? _loadedFor;

  @override
  void dispose() {
    for (final TextEditingController c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final Project? p0 = context.app.project;
    if (p0 == null || identical(_loadedFor, p0)) return;
    _loadedFor = p0;
    final Project? p = widget.project ?? context.app.project;
    if (p == null) return;
    for (final String key in _c.keys) {
      final double? v = p.maybeNumber(_module, key);
      if (v != null) _c[key]!.text = fieldText(v);
    }
    // A number on the screen that the project does not hold is a number nobody
    // saved. The concrete's weight starts at 25 in the field, and it was never
    // written: the load model stayed incomplete, and every page below this one
    // refused with "the loads are not entered" while this page showed a load.
    if (p.maybeNumber(_module, 'gConc') == null) {
      final double? start = parseFieldNumber(_c['gConc']!.text.trim());
      if (start != null) {
        p.setValue(_module, 'gConc', start);
        // No revision bump here: this runs while the page is first built, and
        // notifying a listener during a build is the setState-during-build
        // assertion. Nothing below has read the number yet.
        (widget.save ?? context.app.saveProject)(p);
      }
    }
  }


  double? _num(String key) {
    final String raw = _c[key]!.text.trim();
    if (raw.isEmpty) return null;
    return parseFieldNumber(raw.replaceAll(',', '.'));
  }

  /// The slab's thickness is the model's, not this page's: two homes for one
  /// thickness are two answers to the same question.
  double? get _slabThicknessMm {
    final double? m = context.app.model?.slabThicknessM;
    if (m == null || m <= 0) return null;
    return m * 1000;
  }

  /// The building's use, when the project states one on the seismic page.
  ///
  /// It is the one answer that gives alpha in (3-5), and alpha is the same
  /// answer that gives psi_EI in table 8-7: a default of 0.25 on a hospital
  /// halves the live load in every seismic combination, so there is no default.
  /// Null here means the seismic equations are not listed, and the card says so.
  BuildingUse? get _buildingUse {
    final Project? p = widget.project ?? context.app.project;
    if (p == null) return null;
    return decodeSeismicInput(p.value<String>(kSeismicModule, kSeismicInputKey))
        ?.use;
  }

  void _persist(String key, String raw) {
    final Project? p = widget.project ?? context.app.project;
    if (p == null) return;
    final double? v = parseFieldNumber(raw.trim().replaceAll(',', '.'));
    if (v == null) {
      p.clear(_module, key);
    } else {
      p.setValue(_module, key, v);
    }
    // A load typed here is a footing sized again: the pages that cache a design
    // are told, so the number on them is this project's and not the last read.
    context.app.noteValueWritten();
    // The app's one store, so a failure lands in AppState.lastSave and the
    // shell's banner says so.
    (widget.save ?? context.app.saveProject)(p);
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    // The chain's inputs are read from the project in one place, the same one
    // the engine reads: this page held its own copy of them and left the floor
    // out, so a hollow floor was weighed as solid concrete here and as hollow
    // in every design below it.
    final LoadsInputs? inputs = loadsInputsOf(
      widget.project ?? context.app.project,
      tSlabMm: _slabThicknessMm,
    );
    final LoadsResult? r = inputs == null ? null : computeLoads(inputs);
    final ServiceRatio? ratio = r == null ? null : serviceRatioOf(r);
    final LoadsCombinationReport? combos =
        r == null ? null : loadsCombinationsOf(chain: r, use: _buildingUse);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        SectionCard(
          title: tr('LOADS'),
          subtitle: tr('what a square metre of floor carries'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _field('Concrete unit weight', 'gConc', unit: 'kN/m3'),
              _readOnly(
                context,
                t,
                '${tr('Slab thickness')} · ${tr('from the model')}',
                _slabThicknessMm == null
                    ? SheetValue.missingValue
                    : '${fieldText(_slabThicknessMm!)} mm',
              ),
              const SizedBox(height: 8),
              for (final (String key, String label) in kLoadFields)
                _field(label, key, unit: 'kN/m2'),
              // The roof's own number against the row table (4-1) gives it.
              // The row is chosen by the slope and the two questions beside it
              // on the wind page; this says whether the entered load meets it,
              // and never changes the number the engineer typed.
              _readOnly(
                context,
                t,
                tr('The roof row, table (4-1)'),
                _roofRowText(),
              ),
              const SizedBox(height: 8),
              // The wall the model carries as a line load. `loads/wallKnm2` was
              // read by the load model and written by no screen in the app, so
              // every project designed its walls on the reference building's
              // 11.024 / 2.96 - a weight nobody entered, multiplied by the wall
              // height into the line the beams are designed under.
              //
              // It is not one of [kLoadFields]: those seven are the areal chain,
              // and a field the chain does not add would make the page demand
              // an input the chain never reads.
              _field('Wall weight', 'wallKnm2', unit: 'kN/m2'),
              _field('Wall height', 'wallHeightM', unit: 'm'),
              // The two the model falls back on. The sheet's C43 wall is
              // 11.024 kN over 2.96 m, and `AppState.model` and the plate
              // bridge both use it when the project holds neither - a
              // conservative assumption, since a beam carrying a wall it did
              // not know about is under-designed. It is written here because an
              // assumption that is not named is a number nobody can audit.
              if (_num('wallKnm2') == null || _num('wallHeightM') == null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    trf('not entered: the wall is weighed at the sheet\'s C43 '
                        'numbers, {0} kN/m2 over {1} m, until you enter it',
                        <String>['3.72', '2.96']),
                    style: ts(context, size: 11.5, color: t.amber),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: tr('THE CHAIN'),
          subtitle: r == null
              ? tr('not computed')
              : tr('every step, in the cell the sheet stores it in'),
          child: r == null
              ? _waiting(context, t, inputs)
              : _chain(context, r, ratio),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: tr('LOAD COMBINATIONS'),
          subtitle: combos == null
              ? tr('not computed')
              : trf('clause {0}, printed on pages 3-2 to 3-4',
                  <String>[combos.clause]),
          child: combos == null
              ? Text(
                  tr('the chain is not computed, so there is nothing to '
                      'combine'),
                  style: ts(context, size: 12, color: t.muted),
                )
              : _combinations(context, t, combos),
        ),
        const SizedBox(height: 12),
        Text(
          tr('The factors are the code\'s, not the project\'s: 1.4 on the dead load '
              'and 1.6 on the live one, and they are not editable here.'),
          style: ts(context, size: 11.5, color: t.faint),
        ),
      ],
    );
  }

  /// The label this page gives each field the chain can be waiting for.
  ///
  /// The seven areal loads are [kLoadFields]; the floor's parts are the slab
  /// page's own labels, and the spacing says which meaning it carries there:
  /// the clear space e for a hollow-block panel, the centre spacing S for a
  /// waffle.
  String _labelOf(String key) {
    for (final (String k, String label) in kLoadFields) {
      if (k == key) return label;
    }
    final bool waffle =
        (widget.project ?? context.app.project)?.maybeNumber('slab', 'type') ==
            2;
    return switch (key) {
      'tSlab' => 'Slab thickness',
      'toppingMm' => 'Topping ts',
      'ribWidthMm' => 'Rib width b',
      'ribSpacingMm' =>
        waffle ? 'Rib spacing S, centres' : 'Clear space between ribs e',
      'ribDepthMm' => 'Overall depth t',
      'blockKnm3' => 'Block density',
      _ => key,
    };
  }

  /// The inputs the chain is still missing, by the name the page gives them.
  ///
  /// The list is the chain's, not this page's: the engine names the field that
  /// stopped it and this page prints the label. A page that counts only the
  /// fields it holds cannot name a field it does not hold - a hollow floor with
  /// no block density left the list empty, and the page said "not computed"
  /// without saying what for.
  Widget _waiting(BuildContext context, AppTokens t, LoadsInputs? inputs) {
    final List<String> waiting = <String>[
      if (_num('gConc') == null) tr('Concrete unit weight'),
      if (_slabThicknessMm == null) tr('Slab thickness'),
      if (inputs != null)
        for (final String key in inputs.waitingFor) tr(_labelOf(key)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(tr('nothing is computed until these are entered'),
            style: ts(context, size: 12, color: t.muted)),
        const SizedBox(height: 6),
        for (final String w in waiting)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Text('· $w', style: ts(context, size: 12, color: t.amber)),
          ),
      ],
    );
  }

  Widget _chain(BuildContext context, LoadsResult r, ServiceRatio? ratio) {
    final List<(String, double, String)> rows = <(String, double, String)>[
      ('Self weight of the slab', r.selfWeight, 'C27'),
      ('Superimposed dead', r.superDead, 'C25'),
      ('Dead load, floor', r.deadFloor, 'C28'),
      ('Dead load, roof', r.deadRoof, 'C29'),
      ('Live load, floor', r.liveFloor, 'C30'),
      ('Live load, roof', r.liveRoof, 'C31'),
      ('Ultimate, floor', r.ultimateFloor, 'C32'),
      ('Ultimate, roof', r.ultimateRoof, 'C33'),
      ('Ultimate, governing', r.ultimate, 'C34'),
      ('Service', r.service, 'C35'),
    ];
    return Column(
      children: <Widget>[
        for (final (String label, double v, String cell) in rows)
          SheetValue(
            label: tr(label),
            value: v.toStringAsFixed(2),
            unit: 'kN/m2',
            source: 'Loads!$cell',
          ),
        if (ratio != null)
          SheetValue(
            label: tr('Service to ultimate ratio'),
            value: ratio.ratio.toStringAsFixed(4),
            source: ratio.capped
                ? trf('capped at {0}: the raw ratio was {1}',
                    <String>[ServiceRatio.cap.toStringAsFixed(1), ratio.raw.toStringAsFixed(4)])
                : tr('computed from this project\'s two totals'),
          ),
      ],
    );
  }

  /// Every equation of the clause, with this project's answer beside it.
  ///
  /// The value is the engine's: `runCombinations` applies the factors and the
  /// (3-1) floor, and the envelope takes the largest and the smallest. What
  /// this page adds is the reason a line has no number - a case the project
  /// does not have, or (3-2)'s own condition - because a combination that
  /// silently disappears is worse than one that is visibly missing.
  Widget _combinations(
    BuildContext context,
    AppTokens t,
    LoadsCombinationReport report,
  ) {
    final List<Widget> rows = <Widget>[];
    for (final LoadsCombinationRow row in report.rows) {
      rows.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: <Widget>[
                  // A formula, not a sentence: trKey returns it as written.
                  Expanded(
                    child: Text(
                      trKey(row.equation),
                      style: ts(context, size: 12.5, tnum: true),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    row.produced
                        ? row.value!.toStringAsFixed(2)
                        : SheetValue.missingValue,
                    textAlign: TextAlign.end,
                    style: ts(context,
                        size: 13,
                        weight: FontWeight.w600,
                        tnum: true,
                        color: row.produced ? t.text : t.muted),
                  ),
                  if (row.produced)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(start: 4),
                      child: Text('kN/m2',
                          style: ts(context, size: 10.5, color: t.muted)),
                    ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  _rowNote(row),
                  style: ts(context,
                      size: 10.5,
                      color: row.produced ? t.faint : t.amber),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (report.governingValue != null)
          SheetValue(
            label: tr('the largest value'),
            value: report.governingValue!.toStringAsFixed(2),
            unit: 'kN/m2',
            source: trf('equation {0}',
                <String>[report.governingCombination ?? '']),
          ),
        if (report.smallestValue != null)
          SheetValue(
            label: tr('the smallest value'),
            value: report.smallestValue!.toStringAsFixed(2),
            unit: 'kN/m2',
            source: trf('equation {0}',
                <String>[report.smallestCombination ?? '']),
          ),
        const SizedBox(height: 6),
        for (final Widget row in rows) row,
        if (report.alpha == null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              tr('The building use is not entered on Seismic, so alpha is not '
                  'known and the seismic equations are not listed: alpha is '
                  '0.25 residential, 0.50 general, 1.00 long-term loads, and it '
                  'has no default.'),
              style: ts(context, size: 11, color: t.amber),
            ),
          ),
      ],
    );
  }

  /// Why a row has the number it has, in one line.
  String _rowNote(LoadsCombinationRow row) {
    if (row.missing.isNotEmpty) {
      return trf('not produced: this project has no {0} case',
          <String>[row.missing.map((LoadCaseType t) => t.symbol).join(', ')]);
    }
    if (row.conditionNotMet) {
      return tr('not produced: its condition is not met - the live load is '
          'above three quarters of the dead load');
    }
    if (row.isFloor) {
      return tr('a floor on 3-10, not a combination of its own');
    }
    final String eq = trf('equation {0}', <String>[row.id]);
    if (row.floorGoverns) {
      return '$eq · ${tr('raised by the 3-1 floor')}';
    }
    return eq;
  }

  Widget _field(String label, String key, {String unit = ''}) => SheetField(
    // The id the required-inputs card carries: `loads.live` opens this field
    // and nothing else on the page.
    key: ValueKey<String>('load-$key'),
    label: tr(label),
    unit: unit,
    hint: tr('not stated'),
    controller: _c[key]!,
    onChanged: (String raw) {
      _persist(key, raw);
      setState(() {});
    },
  );

  /// The roof's live load against the row table (4-1) gives it.
  ///
  /// The row is chosen by three inputs, all entered on the wind page: the slope
  /// in degrees, whether the roof can be walked on, and whether it is rigid. A
  /// missing one is named rather than defaulted - the row moves with each of
  /// them, so no default is the safe one.
  String _roofRowText() {
    final Project? p = widget.project ?? context.app.project;
    final WindPage? page =
        decodeWindPage(p?.value<String>(kWindModule, kWindInputKey));
    final WindInputs? saved = page?.inputs;
    if (saved == null) return _roofRowMissing('the roof slope');
    final WindInputs w = saved;
    final double? deg = w.roofSlopeDeg;
    if (deg == null || deg <= 0) return _roofRowMissing('the roof slope');
    final RoofAccess? access = w.roofAccess;
    if (access == null || access == RoofAccess.notStated) {
      return _roofRowMissing('whether the roof can be walked on');
    }
    final RoofRigidity? rigidity = w.roofRigidity;
    if (rigidity == null || rigidity == RoofRigidity.notStated) {
      return _roofRowMissing('whether the roof is rigid');
    }
    final LiveLoadRow? row = LiveLoadTable.roofRow(
      tanSlope: math.tan(deg * math.pi / 180),
      accessible: access == RoofAccess.accessible,
      rigid: rigidity == RoofRigidity.rigid,
    );
    if (row == null) return tr('the roof row is not read');
    return switch (LiveLoadTable.check(row, _num('roofLive'))) {
      LiveLoadVerdict.ok => trf('{0} meets the roof row', <String>[tr(row.en)]),
      LiveLoadVerdict.belowTable => tr('below the roof row'),
      _ => tr('the roof row is not read'),
    };
  }

  String _roofRowMissing(String what) =>
      trf('not read: {0} is not entered', <String>[tr(what)]);

  Widget _readOnly(BuildContext context, AppTokens t, String label, String value) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: <Widget>[
            Expanded(child: Text(label, style: ts(context, size: 12.5))),
            // The value can be a sentence - "not read: the roof row is not
            // entered" - and a bare Text takes whatever width it needs and
            // overflows the row by 151 px on a phone. It wraps inside its own
            // share of the row instead, and the label keeps the rest.
            Flexible(
              child: Text(value,
                  textAlign: TextAlign.end,
                  style: ts(context, size: 12.5, color: t.muted)),
            ),
          ],
        ),
      );
}
