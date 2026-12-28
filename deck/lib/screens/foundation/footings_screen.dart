// The footings screen: the columns the app designed, the soil the report gives,
// and the pads the engine makes of them.
//
// It is not a calculator. Every load on it is the column design's own base load
// (`footingsFromColumns`), and a column the frame never reached is printed by
// name with its reason instead of appearing as a row on a moment of zero.
//
// Three states, and the screen never mixes them:
//   the design did not run - the sentence that says which input stopped it;
//   some columns have no footing - the list of them and why;
//   rows - one per column, each carrying its own sentence when its moments were
//   never entered, because a size on zero moment is not a design.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../engine/design/column/column_engine.dart';
import '../../engine/design/foundation/footing_engine.dart';
import '../../engine/design/foundation/footing_from_columns.dart';
import '../../engine/design/model/footings_for_3d.dart';
import '../../engine/input/project/project.dart';
import '../../l10n/l10n.dart';
import '../../state/app_state.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/section_card.dart';

/// One field the engineer sets on this screen.
class FootingField {
  const FootingField(this.key, this.labelEn, this.unit, this.start);

  final String key;
  final String labelEn;
  final String unit;

  /// The number the field opens on, or null when it must be entered. A field
  /// that opens on a value the app chose says `default` beside it; a field that
  /// opens empty is the engineer's, and nothing is designed until it is filled.
  final double? start;

  bool get hasDefault => start != null;
}

const List<FootingField> kFootingFields = <FootingField>[
  FootingField('qAllow', 'Allowable bearing', 'kN/m2', null),
  FootingField('foundingDepth', 'Founding depth', 'm', null),
  FootingField('cover', 'Cover', 'mm', null),
  FootingField('fcu', 'Concrete fcu', 'MPa', 30),
  FootingField('fy', 'Steel fy', 'MPa', 400),
  FootingField('serviceRatio', 'Service / factored', '', null),
];

class FootingsScreen extends StatefulWidget {
  const FootingsScreen({super.key, this.design});

  /// The column design the footings stand under. Null is a design that did not
  /// run: the screen says so rather than showing an empty table.
  final ColumnsDesign? design;

  @override
  State<FootingsScreen> createState() => _FootingsScreenState();
}

class _FootingsScreenState extends State<FootingsScreen> {
  late final List<TextEditingController> _c = <TextEditingController>[
    for (final FootingField f in kFootingFields)
      TextEditingController(text: f.start == null ? '' : _text(f.start!)),
  ];

  static String _text(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v';

  @override
  void dispose() {
    for (final TextEditingController c in _c) {
      c.dispose();
    }
    super.dispose();
  }

  /// Whether the footings are designed to resist moment, as the project holds
  /// it. False is the default: an ordinary footing carries the column's axial
  /// load, and p.6-45, ب then gives the column's base end the stiffness 10.
  bool _momentResisting = false;

  /// True once the fields have been read back from the project.
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The numbers are the project's, not this screen's: the 3D and the sheets
    // size the pads on the same six values, and a screen that held them in a
    // controller alone handed nothing on. A field the project has not got is
    // left on the field's own start, which is either null (his to enter) or the
    // table value the app states.
    if (_loaded) return;
    _loaded = true;
    final AppState app = context.app;
    final Project? p = app.project;
    if (p == null) return;
    _momentResisting =
        (p.maybeNumber(kFootingsModule, kMomentResistingKey) ?? 0) == 1;
    for (int i = 0; i < kFootingFields.length; i++) {
      final FootingField f = kFootingFields[i];
      final double? v = p.maybeNumber(kFootingsModule, f.key);
      if (v != null) {
        _c[i].text = _text(v);
      } else if (f.start != null) {
        // A field that opens on a number the app chose has to put that number
        // in the project, or the page shows 30 MPa while the design that reads
        // the project is told the grade was never entered. What the screen
        // shows is what the project holds.
        Future<void>.microtask(
          () => app.writeValue(kFootingsModule, f.key, f.start),
        );
      }
    }
  }

  double? _value(int i) =>
      double.tryParse(_c[i].text.trim().replaceAll(',', '.'));

  List<FootingField> get _missing => <FootingField>[
        for (int i = 0; i < kFootingFields.length; i++)
          if (_value(i) == null) kFootingFields[i],
      ];

  /// The config the engine is asked to design on, or null while a field it
  /// needs is empty: a footing designed on a bearing pressure nobody entered is
  /// a footing for another site.
  FootingsConfig? get _config {
    if (_missing.isNotEmpty) return null;
    return FootingsConfig(
      qAllow: _value(0),
      foundingDepth: _value(1),
      // The cover he types is the cover: it is taken over the table, and the
      // screen is where he sees it.
      coverOverrideMm: _value(2),
      correctedCover: true,
      fcu: _value(3),
      fy: _value(4),
      serviceRatio: _value(5),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final ColumnsDesign? design = widget.design;
    final FootingsFromColumns out = design == null
        ? const FootingsFromColumns(
            inputs: <FootingInput>[],
            refused: <(String, String)>[],
            notComputed: 'the column design did not run',
          )
        : footingsFromColumns(design);
    final FootingsConfig? config = _config;
    final FootingsDesign? pads = config == null || out.inputs.isEmpty
        ? null
        : FootingsDesign(config, out.inputs);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        SectionCard(
          title: tr('The soil and the materials'),
          subtitle: tr('From the report and the project'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (int i = 0; i < kFootingFields.length; i++)
                _field(context, i, t),
            ],
          ),
        ),
        const SizedBox(height: 18),
        SectionCard(
          title: tr('The foundations and the column base'),
          subtitle: tr('p.6-45, ب: a base not designed for moment takes alpha 10'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      tr('The foundations are designed to resist moment'),
                      style: ts(context, size: 13),
                    ),
                  ),
                  Switch(
                    key: const ValueKey<String>(kMomentResistingKey),
                    value: _momentResisting,
                    onChanged: (bool v) {
                      context.app.writeValue(
                        kFootingsModule,
                        kMomentResistingKey,
                        v ? 1 : 0,
                      );
                      setState(() => _momentResisting = v);
                    },
                  ),
                ],
              ),
              Text(
                _momentResisting
                    ? tr('On: the base end takes the joint\'s own stiffness, '
                        'like any other end.')
                    : tr('Off: every base end takes alpha = 10, the pinned '
                        'limit of p.6-45, ب. That is the safe direction - 10 '
                        'gives the longer buckling length - and it is what the '
                        'report says.'),
                style: ts(context, size: 11.5, color: t.muted),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        if (out.notComputed != null)
          SectionCard(
            title: tr('Not computed'),
            subtitle: tr('The footings are not measured from the columns'),
            child: Text(
              out.missing.isEmpty
                  ? tr('The column design did not run')
                  : '${tr('The column design did not run')}: '
                        '${out.missing.map(tr).join(' · ')}',
              style: ts(context, size: 13, color: t.amber),
            ),
          ),
        if (out.refused.isNotEmpty)
          SectionCard(
            title: tr('No footing for these columns'),
            subtitle: '${out.refused.length}',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (final (String code, String why) in out.refused)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          code,
                          style: ts(context, size: 13, weight: FontWeight.w700),
                        ),
                        Text(
                          tr(why),
                          style: ts(context, size: 11.5, color: t.rose),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        if (pads != null)
          SectionCard(
            title: tr('The footings'),
            subtitle: '${pads.results.length}',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _header(context, t),
                for (int i = 0; i < pads.results.length; i++)
                  _row(context, t, pads.results[i], out.inputs[i]),
              ],
            ),
          )
        else if (config == null && out.inputs.isNotEmpty)
          SectionCard(
            title: tr('Not computed'),
            subtitle: tr('A field the design needs is empty'),
            child: Text(
              '${tr('missing')}: '
              '${_missing.map((FootingField f) => tr(f.labelEn)).join(' · ')}',
              style: ts(context, size: 12.5, color: t.amber),
            ),
          ),
      ],
    );
  }

  Widget _field(BuildContext context, int i, AppTokens t) {
    final FootingField f = kFootingFields[i];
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
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\-]')),
              ],
              style: ts(context, size: 14, weight: FontWeight.w600),
              decoration: const InputDecoration(isDense: true),
              onChanged: (String text) {
                // Written into the project as it is typed, so the pad the 3D
                // draws is the pad this screen designed. An emptied field is
                // cleared, not set to zero.
                final double? v =
                    double.tryParse(text.trim().replaceAll(',', '.'));
                context.app.writeValue(kFootingsModule, f.key, v);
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

  Widget _header(BuildContext context, AppTokens t) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          children: <Widget>[
            for (final (String label, int flex) in <(String, int)>[
              ('Code', 2),
              ('Pu', 3),
              ('Mx', 3),
              ('My', 3),
              ('Size', 4),
              ('q max', 3),
              ('Uti', 2),
            ])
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

  Widget _row(
    BuildContext context,
    AppTokens t,
    FootingResult r,
    FootingInput f,
  ) {
    String n(double v) => v.toStringAsFixed(v.abs() >= 100 ? 0 : 2);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 7),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: t.border, width: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              for (final (String text, int flex) in <(String, int)>[
                (r.code, 2),
                (n(r.puKN), 3),
                (n(f.mxKNm), 3),
                (n(f.myKNm), 3),
                (
                  '${r.sizeBM.toStringAsFixed(2)}×${r.sizeLM.toStringAsFixed(2)}',
                  4,
                ),
                (r.maxGrossPressure == null ? '—' : n(r.maxGrossPressure!), 3),
                (
                  r.momentsNotComputed == null && r.utilisation != null
                      ? r.utilisation!.toStringAsFixed(2)
                      : '—',
                  2,
                ),
              ])
                Expanded(
                  flex: flex,
                  child: Text(text, style: ts(context, size: 12)),
                ),
            ],
          ),
          // A row whose moments were never entered is not a design: the
          // sentence is printed where the utilisation would be.
          if (r.kernRefusal != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(tr(r.kernRefusal!), style: ts(context, size: 11)),
            ),
          if (r.momentsNotComputed != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                tr(r.momentsNotComputed!),
                style: ts(context, size: 10.5, color: t.rose),
              ),
            ),
        ],
      ),
    );
  }
}
