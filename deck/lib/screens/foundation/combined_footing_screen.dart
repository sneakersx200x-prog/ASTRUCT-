// The combined footing screen: one pad under two columns, and the strap beam
// when the resultant sits off the centroid far enough to need one.
//
// The engine was complete and unreachable: `CombinedFootingDesign.tryFrom` had
// no caller in `lib`, `CombinedFootingProject` was read by no screen, and the
// input had no project module at all - so a man could not design a combined
// footing in this app however many numbers the engine could take.
//
// Two rules this screen keeps, both of them the ties screen's:
//   the numbers are the project's, written on every edit, so the page closing
//   does not lose them;
//   a number the project does not hold is named, and the design refuses. Six
//   of them - the two dead loads, the bearing pressure, the soil modulus and
//   the two grades - are never filled in here. E_soil decides whether the
//   footing is analysed as rigid or flexible, so a default of it is an
//   assumption a man builds from.
import 'package:flutter/material.dart';

import '../../engine/design/foundation/combined_footing_engine.dart';
import '../../engine/input/project/combined_footing_input.dart';
import '../../engine/input/project/combined_footing_project.dart';
import '../../engine/input/project/project.dart';
import '../../engine/input/tools/number_input.dart';
import '../../l10n/l10n.dart';
import '../../painters/combined_footing_sketch_painter.dart';
import '../../state/app_state.dart';
import '../../theme/field_text.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/section_card.dart';

/// One field the engineer sets on this screen.
class CombinedFootingField {
  const CombinedFootingField(
    this.key,
    this.labelEn,
    this.unit, {
    this.required = false,
    this.decimals = 0,
  });

  final String key;
  final String labelEn;
  final String unit;

  /// True for the six the project must hold before anything is designed. The
  /// screen refuses by name while one of them is empty.
  final bool required;
  final int decimals;
}

/// The fields, in the order a man reads them: the two columns, then the soil,
/// then the section.
const List<CombinedFootingField> kCombinedFootingFields = <CombinedFootingField>[
  CombinedFootingField('dead1', 'Dead load on the first column', 'kN', required: true),
  CombinedFootingField('dead2', 'Dead load on the second column', 'kN', required: true),
  CombinedFootingField('p1', 'Service load on the first column', 'kN'),
  CombinedFootingField('p2', 'Service load on the second column', 'kN'),
  CombinedFootingField('spacing', 'Centre-to-centre spacing', 'mm'),
  CombinedFootingField('c1x', 'First column, b', 'mm'),
  CombinedFootingField('c1y', 'First column, h', 'mm'),
  CombinedFootingField('c2x', 'Second column, b', 'mm'),
  CombinedFootingField('c2y', 'Second column, h', 'mm'),
  CombinedFootingField('qAll', 'Allowable bearing pressure', 'kN/m2', required: true),
  CombinedFootingField('eSoil', 'Soil modulus E_soil', 'kN/m2', required: true),
  CombinedFootingField('fcu', 'Concrete fcu', 'MPa', required: true),
  CombinedFootingField('fy', 'Steel fy', 'MPa', required: true),
  CombinedFootingField('thickness', 'Footing thickness', 'mm'),
  CombinedFootingField('width', 'Footing width', 'mm'),
  CombinedFootingField('cover', 'Cover', 'mm'),
];

class CombinedFootingScreen extends StatefulWidget {
  const CombinedFootingScreen({super.key});

  @override
  State<CombinedFootingScreen> createState() => _CombinedFootingScreenState();
}

class _CombinedFootingScreenState extends State<CombinedFootingScreen> {
  late final List<TextEditingController> _c = <TextEditingController>[
    for (final CombinedFootingField f in kCombinedFootingFields)
      TextEditingController(),
  ];

  /// The project this page last read its fields from. The identity, not a
  /// flag: a page opened before the project exists has to load when it arrives,
  /// and a page whose project is replaced has to load the new one.
  Project? _loadedFor;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final Project? p0 = context.app.project;
    if (p0 == null || identical(_loadedFor, p0)) return;
    _loadedFor = p0;
    final Project? p = context.app.project;
    final CombinedFootingInput i = CombinedFootingProject.read(p).input;
    final Map<String, double?> values = <String, double?>{
      'dead1': i.dead1Kn,
      'dead2': i.dead2Kn,
      'p1': i.p1Kn,
      'p2': i.p2Kn,
      'spacing': i.spacingMm,
      'c1x': i.c1xMm,
      'c1y': i.c1yMm,
      'c2x': i.c2xMm,
      'c2y': i.c2yMm,
      'qAll': i.qAllKnm2,
      'eSoil': i.eSoilKnm2,
      'fcu': i.fcu,
      'fy': i.fy,
      'thickness': i.thicknessMm,
      'width': i.widthMm,
      'cover': i.coverMm,
    };
    for (int k = 0; k < kCombinedFootingFields.length; k++) {
      final double? v = values[kCombinedFootingFields[k].key];
      _c[k].text = v == null ? '' : fieldText(v);
    }
  }

  @override
  void dispose() {
    for (final TextEditingController c in _c) {
      c.dispose();
    }
    super.dispose();
  }

  double? _value(String key) {
    final int i = kCombinedFootingFields.indexWhere(
      (CombinedFootingField f) => f.key == key,
    );
    if (i < 0) return null;
    return parseFieldNumber(_c[i].text.trim().replaceAll(',', '.'));
  }

  /// The input the screen is showing: the project's own footing with the
  /// typed numbers on it, and null for a field nobody typed.
  CombinedFootingInput get _input {
    final CombinedFootingProject base = CombinedFootingProject.read(
      context.app.project,
    );
    return base.input.copyWith(
      dead1Kn: _value('dead1'),
      dead2Kn: _value('dead2'),
      p1Kn: _value('p1'),
      p2Kn: _value('p2'),
      spacingMm: _value('spacing'),
      c1xMm: _value('c1x'),
      c1yMm: _value('c1y'),
      c2xMm: _value('c2x'),
      c2yMm: _value('c2y'),
      qAllKnm2: _value('qAll'),
      eSoilKnm2: _value('eSoil'),
      fcu: _value('fcu'),
      fy: _value('fy'),
      thicknessMm: _value('thickness'),
      widthMm: _value('width'),
      coverMm: _value('cover'),
    );
  }

  void _write(String key) {
    final AppState app = context.app;
    final Project? p = app.project;
    if (p == null) return;
    final double? v = _value(key);
    if (v == null) {
      p.clear(CombinedFootingProject.module, key);
    } else {
      p.setValue(CombinedFootingProject.module, key, v);
    }
    app.saveProject(p);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final CombinedFootingInput input = _input;
    final List<String> missing = input.missing;
    final CombinedFootingDesign? design =
        missing.isEmpty ? CombinedFootingDesign.tryFrom(input) : null;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        // The footing first, as the page holds it: the two columns, the
        // distance between their centres, and the outline the design adopted
        // with the pressure at each end. A page that opens on a column of
        // empty fields tells him nothing he cannot already see; a plan with
        // his own numbers on it tells him which one is missing.
        SectionCard(
          title: tr('DRAWING'),
          subtitle: design == null
              ? tr('The two columns and the distance between them. The footing '
                  'is drawn when the soil report and the grades are entered')
              : tr('The footing is designed in both directions, and the '
                  'pressure is the same at its two ends'),
          child: SizedBox(
            height: 190,
            child: CustomPaint(
              size: Size.infinite,
              painter: CombinedFootingSketchPainter(
                lengthMm: design?.lengthMm,
                widthMm: design?.i.widthMm,
                a1Mm: design?.a1Mm,
                spacingMm: design?.i.spacingMm ?? _value('spacing'),
                c1xMm: design?.i.c1xMm ?? _value('c1x'),
                c1yMm: design?.i.c1yMm ?? _value('c1y'),
                c2xMm: design?.i.c2xMm ?? _value('c2x'),
                c2yMm: design?.i.c2yMm ?? _value('c2y'),
                qMaxKnm2: design?.qMaxKnm2,
                qMinKnm2: design?.qMinKnm2,
                barCall: design == null
                    ? null
                    : _barCall(design.barsLongitudinal, design.i.bottomBarMm,
                        design.barSpacingMm),
                t: t,
                labelStyle: ts(context, size: 11),
                widthNote: (double r) =>
                    trf('the width is enlarged ×{0}', <String>[r.toStringAsFixed(1)]),
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        SectionCard(
          title: tr('The two columns and the soil'),
          subtitle: tr('From the soil report and the project'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (int i = 0; i < kCombinedFootingFields.length; i++)
                _field(context, t, i),
            ],
          ),
        ),
        const SizedBox(height: 18),
        if (missing.isNotEmpty)
          SectionCard(
            title: tr('Not computed'),
            subtitle: tr('The design is refused'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (final String m in missing)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      trf('missing: {0}', <String>[tr(m)]),
                      style: ts(context, size: 12.5, color: t.amber),
                    ),
                  ),
                const SizedBox(height: 6),
                Text(
                  tr(
                    'the combined footing is designed from the soil report and '
                    'the grades: until they are entered there is no footing, and '
                    'none is drawn',
                  ),
                  style: ts(context, size: 12, color: t.muted),
                ),
              ],
            ),
          )
        else if (design == null)
          SectionCard(
            title: tr('Not computed'),
            subtitle: tr('The design returned nothing'),
            child: Text(
              tr('the input is complete and the engine returned no design'),
              style: ts(context, size: 12.5, color: t.amber),
            ),
          )
        else
          _results(context, t, design),
      ],
    );
  }

  Widget _field(BuildContext context, AppTokens t, int i) {
    final CombinedFootingField f = kCombinedFootingFields[i];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: <Widget>[
          Expanded(
            flex: 5,
            child: Text(
              tr(f.labelEn),
              style: ts(
                context,
                size: 12.5,
                color: f.required && _value(f.key) == null ? t.amber : null,
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: TextField(
              key: ValueKey<String>('combined-footing-${f.key}'),
              controller: _c[i],
              textAlign: TextAlign.left,
              style: ts(context, size: 12.5),
              decoration: InputDecoration(
                isDense: true,
                suffixText: unitOf(f.unit),
              ),
              // Written as it is typed. The three hooks below were the only
              // ones here, and not one of them fires while a man is typing: a
              // number reached the project when he pressed the keyboard's done
              // key, or tapped outside the field, and never before. So typing
              // `820` and leaving the page by the back arrow kept nothing, and
              // the design printed on this page did not move while he typed -
              // measured on 1 January: sixteen fields, none of them moving a
              // printed number, because none of them reached the project at
              // all. Every other page in the app writes in `onChanged` for
              // this reason.
              onChanged: (_) => _write(f.key),
              onSubmitted: (_) => _write(f.key),
              onEditingComplete: () => _write(f.key),
              onTapOutside: (_) => _write(f.key),
            ),
          ),
        ],
      ),
    );
  }

  /// The bar call, written once. The table and the plan both print this
  /// string: the plan said `@55` and the table said `@56` for the same bar,
  /// because the spacing was rounded in two places. One string, one number.
  static String _barCall(int bars, double barMm, double spacingMm) =>
      '${bars}T${barMm.toStringAsFixed(0)} @${spacingMm.toStringAsFixed(0)}';

  Widget _results(
    BuildContext context,
    AppTokens t,
    CombinedFootingDesign d,
  ) {
    final List<(String, String)> rows = <(String, String)>[
      (tr('The length'), '${d.lengthMm.toStringAsFixed(0)} ${unitOf('mm')}'),
      (tr('The width'), '${d.i.widthMm.toStringAsFixed(0)} ${unitOf('mm')}'),
      (tr('The thickness'), '${d.i.thicknessMm.toStringAsFixed(0)} ${unitOf('mm')}'),
      (tr('The bearing pressure, maximum'), '${d.qMaxKnm2.toStringAsFixed(1)} ${unitOf('kN/m2')}'),
      (tr('The bearing pressure, minimum'), '${d.qMinKnm2.toStringAsFixed(1)} ${unitOf('kN/m2')}'),
      (tr('The utilisation'), d.utilisation.toStringAsFixed(3)),
      (tr('Rigid or flexible'), d.rigid ? tr('rigid') : tr('flexible')),
      (tr('Punching ratio'), d.punchingRatio.toStringAsFixed(3)),
      (tr('Shear ratio, longitudinal'), d.shearRatioLongitudinal.toStringAsFixed(3)),
      (tr('Shear ratio, transverse'), d.shearRatioTransverse.toStringAsFixed(3)),
      (tr('Bottom steel, longitudinal'),
          '${_barCall(d.barsLongitudinal, d.i.bottomBarMm, d.barSpacingMm)} '
              '${unitOf('mm')}'),
      (tr('Top steel'),
          '${_barCall(d.barsTop, d.i.topBarMm, d.barSpacingTopMm)} '
              '${unitOf('mm')}'),
      (tr('Transverse steel per metre'),
          '${d.asTransverseAdoptedPerM.toStringAsFixed(0)} ${unitOf('mm2/m')}'),
    ];
    return SectionCard(
      title: tr('The design'),
      subtitle: tr('Every number is the engine\'s, on the clause it cites'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (final (String label, String value) in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: <Widget>[
                  Expanded(
                    flex: 5,
                    child: Text(label, style: ts(context, size: 12, color: t.muted)),
                  ),
                  Expanded(
                    flex: 3,
                    child: Text(value, style: ts(context, size: 12)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
