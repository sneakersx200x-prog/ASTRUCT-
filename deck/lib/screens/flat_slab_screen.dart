import 'package:flutter/material.dart';

import '../design/sheet_field.dart';
import '../design/sheet_value.dart';
import '../engine/design/slab/flat_slab.dart';
import '../l10n/l10n.dart';
import '../engine/results/check.dart';
import '../painters/flat_slab_section_painter.dart';
import '../engine/input/project/project.dart';
import '../state/app_state.dart';
import '../theme/field_text.dart';
import '../widgets/section_card.dart';
import '../engine/input/tools/number_input.dart';

/// The flat slab, on one page, in the shape the slab screen already has.
///
/// Five tabs, in the order the solid slab uses: the section, the materials, the
/// loads, the numbers, and the checks. The flat slab is a different method, not
/// a different app, so a reader who knows one page knows this one.
///
/// Every number on the page comes from [flatSlabDesign] as a [Check]. The screen
/// does not compute, translate a state, or fill in a blank: a row the engine did
/// not compute is printed as not computed, with the sentence that says why.
class FlatSlabScreen extends StatefulWidget {
  const FlatSlabScreen({super.key, this.initial});

  /// Given in a test, built from the fields otherwise.
  final FlatSlabInput? initial;

  @override
  State<FlatSlabScreen> createState() => _FlatSlabScreenState();
}

class _FlatSlabScreenState extends State<FlatSlabScreen> {
  late final Map<String, TextEditingController> _c = {
    'spanX': TextEditingController(text: '6.0'),
    'spanY': TextEditingController(text: '5.0'),
    'columnX': TextEditingController(text: '400'),
    'columnY': TextEditingController(text: '400'),
    'thickness': TextEditingController(text: '200'),
    'cover': TextEditingController(text: '25'),
    'barDia': TextEditingController(text: '12'),
    'fcu': TextEditingController(text: '30'),
    'fy': TextEditingController(text: '420'),
    'dead': TextEditingController(text: '5.0'),
    'live': TextEditingController(text: '3.0'),
    'panelsX': TextEditingController(text: '3'),
    'adjacentDiff': TextEditingController(text: ''),
    'nonAdjacentDiff': TextEditingController(text: ''),
    'edgeBay': TextEditingController(text: ''),
    'interiorBay': TextEditingController(text: ''),
    'panelsY': TextEditingController(text: '3'),
    'dropWidth': TextEditingController(text: ''),
    'dropDepth': TextEditingController(text: ''),
    'midspanLength': TextEditingController(text: ''),
  };

  int _tab = 0;

  /// The project module the twenty numbers live in.
  static const String _module = 'flatSlab';

  /// True once the fields have been read back from the project.
  /// The project this page last read its fields from. The identity, not a
  /// flag: a page opened before the project exists has to load when it arrives,
  /// and a page whose project is replaced has to load the new one.
  Project? _loadedFor;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The numbers are the project's, not this page's. Held in the controllers
    // alone they were gone the moment he left the page, and every sheet that
    // reads the project was designed on the app's suggestions instead.
    final Project? p0 = context.app.project;
    if (p0 == null || identical(_loadedFor, p0)) return;
    _loadedFor = p0;
    final AppState app = context.app;
    final Project? p = app.project;
    if (p == null) return;
    for (final String key in _c.keys) {
      final double? v = p.maybeNumber(_module, key);
      if (v != null) {
        _c[key]!.text = fieldText(v);
        _touched.add(key);
      }
    }
  }

  /// Writes one field into the project as it is typed. An emptied field is
  /// cleared, not read as zero: a zero thickness is a number somebody typed.
  void _persist(String key, String raw) {
    final double? v = parseFieldNumber(raw.trim().replaceAll(',', '.'));
    context.app.writeValue(_module, key, v);
  }

  /// The fields the engineer has actually written in. A field he has not touched
  /// holds a suggested default, and the screen says "default" beside it: a
  /// number he did not type must not read as a number he did.
  final Set<String> _touched = <String>{};

  /// The panel's edge type. Interior until the engineer says otherwise, and the
  /// card says "default" beside it: a default nobody sees is a number the reader
  /// thinks he chose.
  FlatSlabEdge _edge = FlatSlabEdge.interior;
  bool _edgeChosen = false;

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  double _v(String k) => parseFieldNumber(_c[k]!.text.trim()) ?? 0;

  /// The fields the engine cannot design without. A field left empty is not a
  /// zero: a panel with no thickness is a panel nobody described, and a design
  /// on 0 mm prints a number that reads as an answer. The page names the empty
  /// ones and draws nothing until they are filled.
  static const List<String> _required = <String>[
    'spanX', 'spanY', 'thickness', 'cover', 'barDia', 'columnX', 'columnY',
    'fcu', 'fy', 'live', 'dead',
  ];

  /// The labels of the empty required fields, in the page's language. A field
  /// whose text is not a number is empty here too: "abc" and "NaN" are not a
  /// thickness, and a design on the zero either of them used to become is a
  /// number the engineer never gave.
  List<String> get _missingRequired => <String>[
        for (final String k in _required)
          if (parseFieldNumber(_c[k]!.text) == null) tr(_label(k)),
      ];

  String _label(String key) {
    switch (key) {
      case 'spanX':
        return 'Span L1';
      case 'spanY':
        return 'Span L2';
      case 'thickness':
        return 'Thickness t';
      case 'cover':
        return 'Clear cover';
      case 'barDia':
        return 'Main bar db';
      case 'columnX':
        return 'Column across L1';
      case 'columnY':
        return 'Column across L2';
      case 'fcu':
        return 'Concrete grade';
      case 'fy':
        return 'Steel grade';
      case 'live':
        return 'Live load';
      default:
        return 'Dead load';
    }
  }

  /// An empty field is not a zero: it is a value the engineer has not given, and
  /// the engine is told so.
  double? _optional(String k) {
    final text = _c[k]!.text.trim();
    if (text.isEmpty) return null;
    return parseFieldNumber(text);
  }

  FlatSlabInput? get _input =>
      widget.initial ??
      (_missingRequired.isNotEmpty
          ? null
          : FlatSlabInput(
        spanXM: _v('spanX'),
        spanYM: _v('spanY'),
        thicknessMm: _v('thickness'),
        coverMm: _v('cover'),
        barDiaMm: _v('barDia'),
        columnXmm: _v('columnX'),
        columnYmm: _v('columnY'),
        columnReactionKn: 0,
        fcu: _v('fcu'),
        fy: _v('fy'),
        adjacentSpanDiff: _optional('adjacentDiff'),
        nonAdjacentSpanDiff: _optional('nonAdjacentDiff'),
        edgeBayM: _optional('edgeBay'),
        interiorBayM: _optional('interiorBay'),
        edge: _edge,
        panelsX: _v('panelsX').round(),
        panelsY: _v('panelsY').round(),
        liveLoadKnm2: _v('live'),
        deadLoadKnm2: _v('dead'),
        dropPanelWidthMm: _optional('dropWidth'),
        dropPanelDepthMm: _optional('dropDepth'),
        hasDropPanel: _optional('dropWidth') != null,
        midspanTopLengthMm: _optional('midspanLength'),
      ));

  FlatSlabResult? get _result {
    final FlatSlabInput? i = _input;
    return i == null ? null : flatSlabDesign(i);
  }

  @override
  Widget build(BuildContext context) {
    final FlatSlabResult? r = _result;
    final List<String> missing = _missingRequired;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Flat slab'))),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    tr('THE EMPIRICAL METHOD, 6-2-5-5'),
                    style: TextStyle(
                      fontSize: 10,
                      letterSpacing: 0.8,
                      color: context.tokens.muted,
                    ),
                  ),
                ),
                // The chip is the engine's worst state, not the screen's
                // opinion of it.
                Flexible(
                  child: Text(
                    _stateLine(r, missing),
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: r == null || _defaultCount() > 0
                          ? context.tokens.muted
                          : _colour(context, _worst(r.checks)),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                for (final (i, name) in const [
                  (0, 'SECTION'),
                  (1, 'MATERIALS'),
                  (2, 'LOADS'),
                  (3, 'RESULTS'),
                  (4, 'CHECKS'),
                ])
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: TextButton(
                      key: ValueKey('tab-$i'),
                      onPressed: () => setState(() => _tab = i),
                      child: Text(
                        tr(name),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: _tab == i
                              ? FontWeight.w700
                              : FontWeight.w400,
                          color: _tab == i
                              ? context.tokens.text
                              : context.tokens.muted,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: switch (_tab) {
                0 => _section(),
                1 => _materials(),
                2 => _loads(),
                // Nothing to show and a reason, instead of the numbers of a
                // panel whose own fields are empty.
                // A design printed over the app's own numbers is a verdict on
                // a building nobody described. The drawing stays - a picture of
                // the defaults is a picture, and the engineer needs it to see
                // what he is entering - but the results and the checks are the
                // verdict, and they wait for his numbers.
                3 => r == null
                    ? <Widget>[_missing(missing)]
                    : (_defaultCount() > 0
                        ? <Widget>[_onDefaults(_defaultFields)]
                        : _results(r)),
                _ => r == null
                    ? <Widget>[_missing(missing)]
                    : (_defaultCount() > 0
                        ? <Widget>[_onDefaults(_defaultFields)]
                        : _checks(r)),
              },
            ),
          ),
        ],
      ),
    );
  }

  /// The worst state among the rows, in the order a reader reads a page: a
  /// failure outranks a question, a question outranks something not computed,
  /// and anything computed-and-passing comes last.
  CheckVerdict _worst(List<Check> checks) {
    // A row that prints a number is not a verdict on the element, so it cannot
    // set the page's word: a missing bar length would otherwise head a page
    // whose design passed, and a reader would stop at the header.
    final compared = checks.where((c) => !c.qualitative).toList();
    for (final v in [
      CheckVerdict.fail,
      CheckVerdict.review,
      CheckVerdict.notComputed,
    ]) {
      if (compared.any((c) => c.verdict == v)) return v;
    }
    // "Not applicable" is not a worse state than a pass: it says this check has
    // nothing to say about this element, and a page whose rows all passed must
    // not head with it.
    return compared.isEmpty ? CheckVerdict.notComputed : CheckVerdict.pass;
  }

  /// The design's verdict, and then what is missing from the detailing.
  ///
  /// They are two different questions and a single word answers one of them: a
  /// panel whose design passed and whose bar length was never entered is not
  /// "PASS", and it is not "NOT COMPUTED" either. The header says both.
  String _stateLine(FlatSlabResult? r, List<String> missingFields) {
    if (r == null) {
      return '${tr('Not computed')} — ${tr('missing')}: '
          '${missingFields.join(' · ')}';
    }
    // A field still holding the app's suggestion is not the engineer's number,
    // so the page has not been designed - and "FAIL" would say it was designed
    // and came out over a limit. The same arithmetic, two different answers,
    // separated only by who wrote the numbers.
    final defaults = _defaultCount();
    if (defaults > 0) {
      return '${tr('not computed')}: '
          '${trf('{0} fields still hold the app\'s default values', ['$defaults'])}';
    }
    final design = _worst(r.checks).label();
    final missing = r.checks
        .where((c) => c.qualitative && c.verdict == CheckVerdict.notComputed)
        .map((c) => tr(c.nameKey))
        .toList();
    if (missing.isEmpty) return design;
    return '$design · ${tr('detailing not computed')}: ${missing.join(', ')}';
  }

  /// How many fields still hold a number the app wrote rather than the engineer.
  /// A field the engineer has touched is his; an empty field is not a default, it
  /// is a question he has not answered yet.
  int _defaultCount() {
    if (widget.initial != null) return 0;
    var n = 0;
    for (final e in _c.entries) {
      if (e.value.text.trim().isEmpty) continue;
      if (_touched.contains(e.key)) continue;
      n++;
    }
    return n;
  }

  Color _colour(BuildContext context, CheckVerdict v) {
    final t = context.tokens;
    if (v == CheckVerdict.pass) return t.ok;
    if (v == CheckVerdict.fail) return t.fail;
    if (v == CheckVerdict.review) return t.warn;
    return t.muted;
  }

  Widget _field(String label, String key, {String unit = '', String? hint}) {
    final prefilled = _c[key]!.text.trim().isNotEmpty;
    return SheetField(
      // The label is translated before the "default" tag is added to it: the
      // tag used to be glued to the raw English key, so every field he had not
      // touched yet read English on the Arabic page.
      label: prefilled && !_touched.contains(key)
          ? '${tr(label)}  ·  ${tr('default')}'
          : tr(label),
      unit: unit,
      hint: hint ?? tr('not stated'),
      controller: _c[key]!,
      onChanged: (String raw) {
        _persist(key, raw);
        setState(() => _touched.add(key));
      },
    );
  }

  /// The fields whose number the engineer has not written: the app's own
  /// suggestions, still standing in the controllers.
  List<String> get _defaultFields => <String>[
        for (final String k in _c.keys)
          if (_c[k]!.text.trim().isNotEmpty && !_touched.contains(k)) tr(_label(k)),
      ];

  /// The card the results tabs show while a field still holds the app's
  /// number. A suggestion on the input is not enough: the tab under it printed
  /// a design the engineer did not ask for, and a mark beside a field cannot
  /// un-print a result.
  Widget _onDefaults(List<String> fields) => SectionCard(
        title: tr('Not computed'),
        subtitle: tr('A field still holds the app\'s default value'),
        child: Text(
          '${tr('missing')}: ${fields.join(' · ')}',
          style: TextStyle(fontSize: 12.5, color: context.tokens.amber),
        ),
      );

  /// The card the results tabs show while a required field is empty.
  Widget _missing(List<String> fields) => SectionCard(
        title: tr('Not computed'),
        subtitle: tr('A field the design needs is empty'),
        child: Text(
          '${tr('missing')}: ${fields.join(' · ')}',
          style: TextStyle(fontSize: 12.5, color: context.tokens.amber),
        ),
      );

  List<Widget> _section() => [
    // One strip, not a mark on every number: the drawing is a picture of the
    // app's suggestions, and the reader has to know that before he reads it as
    // his own section.
    if (_defaultCount() > 0)
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(
          tr('drawn on the app\'s default values: this is not a design'),
          style: TextStyle(fontSize: 12, color: context.tokens.amber),
        ),
      ),
    SectionCard(
      title: tr('SECTION'),
      subtitle: tr('the two groups of top steel are drawn apart on purpose'),
      child: _input == null || _result == null
          ? Text(
              '${tr('Not drawn')}: ${_missingRequired.join(' · ')}',
              style: TextStyle(fontSize: 12, color: context.tokens.amber),
            )
          : FlatSlabSectionDrawing(
              input: _input!,
              result: _result!,
              arabic: context.app.isAr,
            ),
    ),
    const SizedBox(height: 12),
    SectionCard(
      title: tr('SECTION'),
      subtitle: tr('the panel, its columns and its drop panel'),
      trailing: Text(
        _edgeChosen ? tr(_edge.label) : tr('interior (default)'),
        style: TextStyle(fontSize: 11, color: context.tokens.muted),
      ),
      child: Column(
        children: [
          _field('Span L1', 'spanX', unit: 'm'),
          _field('Span L2', 'spanY', unit: 'm'),
          _field('Column across L1', 'columnX', unit: 'mm'),
          _field('Column across L2', 'columnY', unit: 'mm'),
          _field('Thickness t', 'thickness', unit: 'mm'),
          _field('Clear cover', 'cover', unit: 'mm'),
          _field('Main bar db', 'barDia', unit: 'mm'),
          const SizedBox(height: 10),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              tr('the panel\'s edge'),
              style: TextStyle(fontSize: 11, color: context.tokens.muted),
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final (e, key) in const [
                (FlatSlabEdge.interior, 'interior'),
                (FlatSlabEdge.exteriorWithBeam, 'exterior, with an edge beam'),
                (FlatSlabEdge.exteriorWithoutBeam, 'exterior, no edge beam'),
                (FlatSlabEdge.corner, 'corner'),
              ])
                ChoiceChip(
                  key: ValueKey('edge-${e.name}'),
                  label: Text(
                    tr(key),
                    style: const TextStyle(fontSize: 11),
                  ),
                  selected: _edge == e,
                  onSelected: (_) => setState(() {
                    _edge = e;
                    _edgeChosen = true;
                  }),
                ),
            ],
          ),
        ],
      ),
    ),
    const SizedBox(height: 12),
    SectionCard(
      title: tr('THE METHOD\'S CONDITIONS'),
      subtitle: tr('six rows of panels each way, and their spans'),
      child: Column(
        children: [
          _field('Rows of panels each way, L1', 'panelsX'),
          _field('Rows of panels each way, L2', 'panelsY'),
          _field('Bays next to each other, largest difference', 'adjacentDiff'),
          _field('Bays that are not adjacent, largest difference',
              'nonAdjacentDiff'),
          _field('Edge bay span', 'edgeBay', unit: 'm'),
          _field('Interior bay span', 'interiorBay', unit: 'm'),
        ],
      ),
    ),
    const SizedBox(height: 12),
    SectionCard(
      title: tr('DROP PANEL'),
      subtitle: tr('leave both empty when there is none'),
      child: Column(
        children: [
          _field('Drop panel width', 'dropWidth', unit: 'mm'),
          _field('Drop panel depth', 'dropDepth', unit: 'mm'),
        ],
      ),
    ),
  ];

  List<Widget> _materials() => [
    SectionCard(
      title: tr('MATERIALS'),
      child: Column(
        children: [
          _field('Concrete  fcu', 'fcu', unit: 'MPa'),
          _field('Steel  fy', 'fy', unit: 'MPa'),
        ],
      ),
    ),
  ];

  List<Widget> _loads() => [
    SectionCard(
      title: tr('LOADS'),
      subtitle: tr('per square metre, before the app\'s own factors'),
      child: Column(
        children: [
          _field('Dead load', 'dead', unit: 'kN/m2'),
          _field('Live load', 'live', unit: 'kN/m2'),
        ],
      ),
    ),
    const SizedBox(height: 12),
    SectionCard(
      title: tr('SPAN-MIDDLE TOP BARS'),
      subtitle: tr(
        '6-19 gives the moment and not the length: the length is yours',
      ),
      child: _field('Length of the span-middle top bars', 'midspanLength',
          unit: 'mm', hint: tr('not stated')),
    ),
  ];

  /// The numbers, each with the state the engine gave it.
  List<Widget> _results(FlatSlabResult r) {
    final numbers = r.checks.where((c) => c.qualitative).toList();
    return [
      SectionCard(
        title: tr('RESULTS'),
        subtitle: tr('each with its own clause'),
        child: Column(
          children: [
            for (final c in numbers)
              SheetValue(
                key: ValueKey('result-${c.id}'),
                label: tr(c.nameKey),
                value: c.value == null
                    ? SheetValue.missingValue
                    : _num(c.value!),
                unit: c.value == null ? '' : c.unit,
                source: c.note(),
                // The one row whose number is not the app's: the length of the
                // span-middle top bars is the engineer's, and a reader who takes
                // it for a computed value will not check it.
                state: c.id == 'span-middle-top-bar-length'
                    ? tr('entered by the engineer')
                    : c.verdict.label(),
                stateColor: c.id == 'span-middle-top-bar-length'
                    ? context.tokens.info
                    : _colour(context, c.verdict),
              ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      SectionCard(
        title: tr('PUNCHING'),
        subtitle: tr('the check that governs a flat slab, at the top of the page'),
        child: Builder(
          builder: (context) {
            // One lookup, by the key the engine gave the row: the number is not
            // recomputed here and cannot disagree with the checks tab.
            final rows = r.checks.where((c) => c.id == 'punching').toList();
            if (rows.isEmpty) {
              return Text(
                tr('the engine made no punching row for this panel'),
                style: TextStyle(fontSize: 11, color: context.tokens.muted),
              );
            }
            final c = rows.first;
            return SheetValue(
              key: const ValueKey('punching-summary'),
              label: tr(c.nameKey),
              value: c.value == null ? SheetValue.missingValue : _num(c.value!),
              unit: c.value == null ? '' : 'kN',
              source: c.note(),
              state: c.verdict.label(),
              stateColor: _colour(context, c.verdict),
            );
          },
        ),
      ),
      const SizedBox(height: 12),
      SectionCard(
        title: tr('STEEL IN EACH STRIP'),
        subtitle: tr('the four kinds, each on its own line'),
        child: Column(
          children: [
            for (final s in r.steel)
              SheetValue(
                key: ValueKey(
                  'steel-${s.moment.direction}-${s.moment.strip}-'
                  '${s.moment.kind}',
                ),
                label: '${s.moment.direction} · ${s.moment.strip} · '
                    '${s.moment.kind}',
                value: s.ok ? _num(s.asProvidedMm2) : _num(s.asProvidedMm2),
                unit: 'mm2',
                source: '${_num(s.barDiaMm)} mm at ${_num(s.spacingMm)} mm, '
                    'for ${_num(s.asRequiredMm2)} mm2 required',
                state: s.ok ? tr('provides') : tr('short'),
                stateColor: s.ok ? context.tokens.muted : context.tokens.fail,
              ),
          ],
        ),
      ),
    ];
  }

  /// Every row the engine made, with its key and the clause it rests on.
  ///
  /// This tab is not a selection: the test beside it walks the engine's own list
  /// and fails if a row is missing here, so a check added to the engine cannot
  /// exist without a reader being able to see it.
  List<Widget> _checks(FlatSlabResult r) => [
    SectionCard(
      title: tr('CHECKS AND TESTS'),
      subtitle: tr('every row the engine makes, with its key and its source'),
      child: Column(
        children: [
          for (final c in r.checks)
            SheetValue(
              key: ValueKey('check-${c.id}'),
              label: tr(c.nameKey),
              // The number and the one it was compared with: what the section
              // has, then what it is measured against. The limit was computed
              // and never printed, so the minimum thickness row read
              // "140 mm - FAIL" with no required value beside it: a verdict the
              // reader cannot check, on the row that decides whether his
              // thickness is enough.
              value: c.value == null
                  ? SheetValue.missingValue
                  : (c.limit == null
                      ? _num(c.value!)
                      : '${_num(c.value!)} / ${_num(c.limit!)}'),
              unit: c.value == null ? '' : c.unit,
              // The key first, then the row's own sentence, which names the
              // clause and the page where the row rests on one. Printing the
              // source label as well said the clause twice, in two spellings.
              source: '#${c.id} · ${c.note()}',
              state: c.verdict.label(),
              stateColor: _colour(context, c.verdict),
            ),
        ],
      ),
    ),
  ];

  static String _num(double v) {
    final rounded = v.abs() >= 100 ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
    return rounded;
  }
}
