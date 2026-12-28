// The beams screen: the building's beam lines, and the design of the one chosen.
//
// It reads the model the way the slab screen reads its panels - the lines come
// from the grid, not from fields on this screen - so the two screens behave the
// same way. A line the engine refuses stays in the table and shows the engine's
// own reason: a line missing from the table is worse than a refused one, because
// the reader cannot tell it was ever there.
import 'package:flutter/material.dart';

import '../../engine/design/beam/beam_deflection.dart';
import '../../engine/design/beam/corbel_engine.dart';
import '../../engine/design/beam/deep_beam_engine.dart';
import '../../engine/design/beam/panelled_beams.dart';
import '../../engine/results/check.dart';
import '../../widgets/check_row.dart';
import '../../engine/design/beam/beam_design.dart';
import '../../engine/design/beam/beam_interaction.dart';
import '../../engine/design/slab/slab_deflection.dart';
import '../../engine/design/loads/beam_loads.dart';
import '../../engine/design/loads/loads_engine.dart';
import '../../engine/design/model/building_model.dart';
import '../../engine/input/project/project.dart';
import '../../engine/input/loads/loads_inputs.dart';
import '../../engine/input/project/project_inputs.dart';
import '../../l10n/l10n.dart';
import '../../state/app_state.dart';
import '../../state/project_store.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/beam_interaction_chart.dart';
import '../../widgets/beam_section_drawing.dart';
import '../../widgets/design_screen.dart';
import '../../widgets/model_size_field.dart';
import '../../widgets/section_card.dart';

class BeamsScreen extends StatefulWidget {
  const BeamsScreen({super.key, this.model, this.gaps = const <String>[]});

  /// The open project's model, or null. Given in a test.
  final BuildingModel? model;

  /// What the project is missing when [model] is null.
  final List<String> gaps;

  @override
  State<BeamsScreen> createState() => _BeamsScreenState();
}

class _BeamsScreenState extends State<BeamsScreen> {
  int _selected = 0;

  /// The three values the deflection needs that the code leaves to the
  /// engineer. They are the engineer's and the page says so: ECP names the
  /// support condition and the permanent part of the live load but sets no
  /// number for either, and the age the finishes went on is the project's.
  static const String _deflectionModule = 'beams';
  static const String _supportKey = 'deflectionSupportFactor';
  static const String _sustainedKey = 'deflectionSustainedFraction';
  static const String _ageKey = 'deflectionFinishesAge';

  /// The corbel's own inputs. A corbel is not in the building model: it is an
  /// element the engineer describes, so every one of these is his, and the
  /// grades come from the project like every other design on this page.
  static const String _panelledModule = 'panelled';
  static const String _gridLengthKey = 'gridBeamLength';
  final Map<String, TextEditingController> _panelledDepths =
      <String, TextEditingController>{};
  final TextEditingController _gridLength = TextEditingController();

  static const String _corbelModule = 'corbel';
  static const List<(String, String)> _corbelFields = <(String, String)>[
    ('quKN', 'Vertical load Q_u'),
    ('nuKN', 'Horizontal load N_u'),
    ('aMm', 'Load distance from the face a'),
    ('dMm', 'Effective depth at the face d'),
    ('faceHeightMm', 'Height at the face'),
    ('midHeightMm', 'Height at mid-length'),
    ('widthMm', 'Corbel width'),
  ];
  late final Map<String, TextEditingController> _corbel = <String, TextEditingController>{
    for (final (String key, String _) in _corbelFields)
      key: TextEditingController(),
  };
  FrictionSurface _surface = FrictionSurface.castInPlace;

  final TextEditingController _support = TextEditingController();
  final TextEditingController _sustained = TextEditingController();
  LoadDuration? _age;
  bool _loaded = false;

  @override
  void dispose() {
    _support.dispose();
    _sustained.dispose();
    for (final TextEditingController c in _corbel.values) {
      c.dispose();
    }
    for (final TextEditingController c in _panelledDepths.values) {
      c.dispose();
    }
    _gridLength.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    final Project? p = context.app.project;
    if (p == null) return;
    _gridLength.text =
        p.maybeNumber(_panelledModule, _gridLengthKey)?.toString() ?? '';
    final double? f = p.maybeNumber(_deflectionModule, _supportKey);
    if (f != null) _support.text = _text(f);
    final double? s = p.maybeNumber(_deflectionModule, _sustainedKey);
    if (s != null) _sustained.text = _text(s);
    for (final (String key, String _) in _corbelFields) {
      final double? v = p.maybeNumber(_corbelModule, key);
      if (v != null) _corbel[key]?.text = _text(v);
    }
    final String? surface = p.value<String>(_corbelModule, 'frictionSurface');
    if (surface != null) {
      for (final FrictionSurface f in FrictionSurface.values) {
        if (f.name == surface) _surface = f;
      }
    }
    final String? age = p.value<String>(_deflectionModule, _ageKey);
    if (age != null) {
      for (final LoadDuration d in LoadDuration.values) {
        if (d.name == age) _age = d;
      }
    }
  }

  static String _text(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  double? _num(TextEditingController c) {
    final String raw = c.text.trim();
    if (raw.isEmpty) return null;
    return double.tryParse(raw.replaceAll(',', '.'));
  }

  void _persist() {
    final Project? p = context.app.project;
    if (p == null) return;
    final double? f = _num(_support);
    if (f == null) {
      p.modules[_deflectionModule]?.remove(_supportKey);
    } else {
      p.setValue(_deflectionModule, _supportKey, f);
    }
    final double? sus = _num(_sustained);
    if (sus == null) {
      p.modules[_deflectionModule]?.remove(_sustainedKey);
    } else {
      p.setValue(_deflectionModule, _sustainedKey, sus);
    }
    final LoadDuration? age = _age;
    if (age == null) {
      p.modules[_deflectionModule]?.remove(_ageKey);
    } else {
      p.setValue(_deflectionModule, _ageKey, age.name);
    }
    ProjectStore().save(p);
  }

  /// The bars a steel area needs, from the same area the design prints: the
  /// screen reads the number, it does not keep one of its own.
  int _barCount(double areaMm2, double barMm) {
    final double one = 3.141592653589793 * barMm * barMm / 4;
    if (one <= 0) return 1;
    final int n = (areaMm2 / one).round();
    return n < 1 ? 1 : n;
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final AppState app = context.app;
    final BuildingModel? model = widget.model ?? app.model;
    final List<String> gaps = widget.gaps.isNotEmpty ? widget.gaps : app.modelGaps;

    if (model == null) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          SectionCard(
            title: tr('Beams'),
            subtitle: tr('Not computed'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  '${tr('missing')}: ${gaps.map(tr).join(' · ')}',
                  style: ts(context, size: 12.5, color: t.amber),
                ),
                const SizedBox(height: 10),
                ModelSizeField(
                  label: tr('Beam width'),
                  module: 'model',
                  keyName: 'beamWidthM',
                  project: app.project,
                  onSaved: () => setState(() {}),
                ),
              ],
            ),
          ),
        ],
      );
    }

    final List<BeamLine> lines = model.beamLines;
    if (_selected >= lines.length) _selected = 0;
    final BeamLine line = lines[_selected];
    final BeamLineDesign? design = designBeamLineWithLoads(model, line);
    final String? refusalKey = design == null ? beamLineRefusalKey(model, line) : null;
    final String? refusal = refusalKey == null
        ? null
        : tr(refusalKey).replaceAll('{0}', _missingGrades(model)).replaceAll('{1}', '—');

    return DesignScreen(
      titleEn: 'Beams',
      subtitle: '${arCount(lines.length, en: "beam line", enPlural: "beam lines", one: tr('beam line one'), two: tr('two beam lines'), few: tr('beam line few'), many: tr('beam line many'))} · ${tr('from the grid')}',
      statusWord: design == null ? tr('Not computed') : null,
      statusColor: design == null ? t.amber : null,
      // A refused line shows the engine's reason where the drawing would be,
      // and the card shrinks to it: a 190-point empty box with a dash in it
      // reads as a hang, not as a refusal.
      drawingHeight: design == null ? 54 : 190,
      drawing: design == null
          ? Text(
              refusal ?? tr('Not computed'),
              textAlign: TextAlign.center,
              style: ts(context, size: 12.5, color: t.amber),
            )
          : BeamSectionDrawing(
              widthMm: design.design.widthMm,
              depthMm: design.design.depthMm,
              coverMm: design.inputs.coverMm,
              barDiaMm: design.inputs.bottomBarMm,
              barCount: _barCount(design.design.asPosMm2, design.inputs.bottomBarMm),
              topBarCount: _barCount(design.design.asNegMm2, design.inputs.topBarMm),
              stirrupDiaMm: design.design.stirrupBarMm,
              stirrupLegs: design.design.stirrupLegs.toInt(),
              stirrupSpacingMm: design.design.stirrupSpacingMm,
            ),
      drawingCaption: design == null
          ? null
          : beamSectionCaption(
              widthMm: design.design.widthMm,
              depthMm: design.design.depthMm,
              coverMm: design.inputs.coverMm,
              barDiaMm: design.inputs.bottomBarMm,
              barCount: _barCount(design.design.asPosMm2, design.inputs.bottomBarMm),
              topBarCount: _barCount(design.design.asNegMm2, design.inputs.topBarMm),
              stirrupDiaMm: design.design.stirrupBarMm,
              stirrupLegs: design.design.stirrupLegs.toInt(),
              stirrupSpacingMm: design.design.stirrupSpacingMm,
              scaleDenominator: 10,
            ),
      sections: <Widget>[
        SectionCard(
          title: tr('Beam width'),
          subtitle: tr('the width the design starts from'),
          child: ModelSizeField(
            label: tr('Beam width'),
            module: 'model',
            keyName: 'beamWidthM',
            project: app.project,
            onSaved: () => setState(() {}),
          ),
        ),
        SectionCard(
          title: tr('Beam lines'),
          subtitle: '${lines.length}',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (int i = 0; i < lines.length; i++)
                InkWell(
                  onTap: () => setState(() => _selected = i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Row(
                      children: <Widget>[
                        SizedBox(
                          width: 44,
                          child: Text(lines[i].name,
                              style: ts(context,
                                  size: 13,
                                  weight: i == _selected ? FontWeight.w700 : FontWeight.w500)),
                        ),
                        Expanded(
                          child: Text(
                            '${arCount(lines[i].beams.length, en: "bay", enPlural: "bays", one: tr('bay'), two: tr('two bays'), few: tr('spans'), many: tr('bay many'))} · '
                            '${ltrIsolate('${lines[i].totalSpanM.toStringAsFixed(2)} m')}',
                            style: ts(context, size: 11.5, color: t.muted),
                          ),
                        ),
                        if (designBeamLineWithLoads(model, lines[i]) == null)
                          Text(tr('refused'), style: ts(context, size: 10.5, color: t.amber)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        SectionCard(
          title: tr('Design'),
          subtitle: line.name,
          child: design == null
              ? Text(
                  // The engine's own reason, not a FAIL: a beam with no grade is
                  // not a beam that failed, it is a beam that was not computed.
                  refusal ?? tr('Not computed'),
                  style: ts(context, size: 12.5, color: t.amber),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _row(context, t, tr('Design load'), design.designLoadKNm, 'kN/m'),
                    // A cantilever's load is wu x this width and not a panel
                    // share, so the width is on the row in both cases: a load
                    // built on a width is a different statement from a load read
                    // off a panel edge, and the reader is entitled to the width
                    // whether the panel over it spans one way or two.
                    if (design.cantileverWidthM > 0)
                      _row(
                        context,
                        t,
                        tr('beams.cantilever_width'),
                        design.cantileverWidthM,
                        'm',
                      ),
                    _row(context, t, tr('Depth'), design.design.depthMm, 'mm'),
                    _row(context, t, tr('Bottom steel'), design.design.asPosMm2, 'mm²'),
                    _row(context, t, tr('Top steel'), design.design.asNegMm2, 'mm²'),
                    _row(context, t, tr('Minimum steel'), design.design.asMinMm2, 'mm²'),
                    _row(context, t, tr('Stirrup spacing'), design.design.stirrupSpacingMm, 'mm'),
                  ],
                ),
        ),
        const SizedBox(height: 18),
        SectionCard(
          title: tr('Deflection'),
          subtitle: design == null
              ? tr('Not computed')
              : tr('the longest span of this line, Eq 4-74 and Eq 4-78'),
          child: design == null
              ? Text(tr('Not computed'), style: ts(context, size: 12.5, color: t.amber))
              : _deflection(context, t, design),
        ),
        const SizedBox(height: 18),
        SectionCard(
          title: tr('Deep beam'),
          subtitle: tr('clause 4-2-2-7-1, checked at the section it names'),
          child: _deepBeam(context, t, design),
        ),
        const SizedBox(height: 18),
        SectionCard(
          title: tr('Beam interaction'),
          subtitle: tr('the moment the steel in it carries, and the shear at the spacing it is detailed with'),
          child: _interaction(context, t, design),
        ),
        const SizedBox(height: 18),
        SectionCard(
          title: tr('Panelled beams'),
          subtitle: tr('the share each direction takes, and the method the live load picks'),
          child: _panelled(context, t, model),
        ),
        const SizedBox(height: 18),
        SectionCard(
          title: tr('Corbel'),
          subtitle: tr('clause 4-2-2-4, printed p.4-33'),
          child: _corbelCard(context, t, design),
        ),
      ],
    );
  }


  /// The longest span's deflection, from the engine and nothing else. The three
  /// values the code leaves to the engineer are rows here, each with the reason
  /// it is his: the page asks for what the code does not set and for nothing
  /// else.
  Widget _deflection(BuildContext context, AppTokens t, BeamLineDesign design) {
    final double? factor = _num(_support);
    final double? sustained = _num(_sustained);
    final LoadDuration? age = _age;
    final double? fcu = design.inputs.fcu;
    final double? fy = design.inputs.fy;

    final List<String> waiting = <String>[
      if (fcu == null) 'f_cu',
      if (fy == null) 'f_y',
      if (factor == null) tr('the share of w L4 / (E I) the supports give'),
      if (sustained == null) tr('the sustained share of the live load'),
      if (age == null) tr('the age the finishes went on'),
    ];
    if (waiting.isNotEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(tr('the deflection is not computed until these are entered'),
              style: ts(context, size: 12, color: t.muted)),
          const SizedBox(height: 6),
          for (final String w in waiting)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text('· $w', style: ts(context, size: 12, color: t.amber)),
            ),
          const SizedBox(height: 10),
          _deflectionFields(context, t),
        ],
      );
    }
    if (fcu == null || fy == null || factor == null || sustained == null || age == null) {
      return const SizedBox.shrink();
    }

    final BeamDeflection d = beamDeflection(
      BeamDeflectionInputs(
        widthMm: design.design.widthMm,
        depthMm: design.design.depthMm,
        effectiveDepthMm: design.design.dBottomMm,
        spanMm: design.serviceSpanM * 1000,
        asMm2: design.design.asPosMm2,
        // A_s' at the sagging face, from the section that designed it: the
        // compression steel the design asks for there, and zero when that face
        // is singly reinforced. The minimum steel is not this number.
        asDashMm2: design.design.asPrimePosMm2,
        fcu: fcu,
        fy: fy,
        wDeadKnm: design.serviceDeadKNm,
        wLiveKnm: design.serviceLiveKNm,
        sustainedLiveFraction: sustained,
        zeta1: LoadDuration.fiveYearsOrMore.zeta,
        zeta2: age.zeta,
        supportFactor: factor,
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _deflectionRow(context, t, tr('Total, dead plus live'), d.totalCheck),
        _deflectionRow(context, t, tr('Added after the finishes'), d.incrementalCheck),
        const SizedBox(height: 6),
        Text(
          d.passes ? tr('both limits hold') : tr('one of the two limits does not hold'),
          style: ts(context, size: 12, color: d.passes ? t.muted : t.amber),
        ),
        if (design.design.asPrimePosMm2 <= 0)
          Text(
            tr('no compression steel at mid-span: the sagging face is singly reinforced, so A_s-prime is zero'),
            style: ts(context, size: 11, color: t.faint),
          ),
        const SizedBox(height: 10),
        _deflectionFields(context, t),
      ],
    );
  }

  Widget _deflectionRow(BuildContext context, AppTokens t, String label, DeflectionCheck c) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: <Widget>[
          Expanded(child: Text(label, style: ts(context, size: 13))),
          Text(
            '\u2066${c.deltaMm.toStringAsFixed(2)} / ${c.allowedMm.toStringAsFixed(2)} mm\u2069',
            style: ts(
              context,
              size: 13.5,
              weight: FontWeight.w600,
              color: c.ok ? t.text : t.amber,
            ),
          ),
        ],
      ),
    );
  }

  /// The engineer's three rows, each labelled with why it is his.
  Widget _deflectionFields(BuildContext context, AppTokens t) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(tr('From the engineer: the code names these and sets no number for them'),
            style: ts(context, size: 11, color: t.faint)),
        const SizedBox(height: 6),
        _engineerField(context, t, tr('the share of w L4 / (E I) the supports give'), _support),
        _engineerField(context, t, tr('the sustained share of the live load'), _sustained),
        Row(
          children: <Widget>[
            Expanded(
              child: Text(tr('the age the finishes went on'),
                  style: ts(context, size: 12.5)),
            ),
            DropdownButton<LoadDuration>(
              value: _age,
              hint: Text(tr('not stated'), style: ts(context, size: 12, color: t.muted)),
              items: <DropdownMenuItem<LoadDuration>>[
                for (final LoadDuration d in LoadDuration.values)
                  DropdownMenuItem<LoadDuration>(
                    value: d,
                    child: Text('${d.name} · ${d.zeta.toStringAsFixed(2)}',
                        style: ts(context, size: 12.5)),
                  ),
              ],
              onChanged: (LoadDuration? d) {
                setState(() => _age = d);
                _persist();
              },
            ),
          ],
        ),
      ],
    );
  }

  Widget _engineerField(BuildContext context, AppTokens t, String label, TextEditingController c) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: <Widget>[
          Expanded(child: Text(label, style: ts(context, size: 12.5))),
          SizedBox(
            width: 110,
            child: TextField(
              controller: c,
              textAlign: TextAlign.center,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: ts(context, size: 14, weight: FontWeight.w600),
              decoration: const InputDecoration(isDense: true),
              onChanged: (_) {
                _persist();
                setState(() {});
              },
            ),
          ),
        ],
      ),
    );
  }


  /// The corbel, from the engine that designs it. Every number here is the
  /// engineer's except the two grades, which are the project's: a corbel is not
  /// in the building model, so there is nothing for the page to read it from.
  Widget _corbelCard(BuildContext context, AppTokens t, BeamLineDesign? line) {
    final double? fcu = line?.inputs.fcu;
    final double? fy = line?.inputs.fy;
    final double? quKn = _corbelNum('quKN');
    final double? nuKn = _corbelNum('nuKN');
    final double? aMm = _corbelNum('aMm');
    final double? dMm = _corbelNum('dMm');
    final double? faceMm = _corbelNum('faceHeightMm');
    final double? midMm = _corbelNum('midHeightMm');
    final double? widthMm = _corbelNum('widthMm');

    final List<String> waiting = <String>[
      if (fcu == null) 'f_cu',
      if (fy == null) 'f_y',
      for (final (String key, String label) in _corbelFields)
        if (_corbelNum(key) == null) tr(label),
    ];

    final Widget fields = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final (String key, String label) in _corbelFields)
          _corbelField(context, t, tr(label), _corbel[key]),
        const SizedBox(height: 6),
        Row(
          children: <Widget>[
            Expanded(
              child: Text(tr('How the joint was cast'), style: ts(context, size: 12.5)),
            ),
            DropdownButton<FrictionSurface>(
              value: _surface,
              items: <DropdownMenuItem<FrictionSurface>>[
                for (final FrictionSurface f in FrictionSurface.values)
                  DropdownMenuItem<FrictionSurface>(
                    value: f,
                    child: Text('${tr(f.labelEn)} · ${f.mu.toStringAsFixed(2)}',
                        style: ts(context, size: 12.5)),
                  ),
              ],
              onChanged: (FrictionSurface? f) {
                if (f == null) return;
                setState(() => _surface = f);
                _persistCorbel();
              },
            ),
          ],
        ),
      ],
    );

    if (waiting.isNotEmpty || fcu == null || fy == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(tr('the corbel is not designed until these are entered'),
              style: ts(context, size: 12, color: t.muted)),
          const SizedBox(height: 6),
          for (final String w in waiting)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text('· $w', style: ts(context, size: 12, color: t.amber)),
            ),
          const SizedBox(height: 10),
          fields,
        ],
      );
    }
    if (quKn == null || nuKn == null || aMm == null || dMm == null ||
        faceMm == null || midMm == null || widthMm == null) {
      return fields;
    }

    final CorbelDesign d = designCorbel(
      CorbelInput(
        // The engine works in newtons and millimetres; the engineer types kN.
        quN: quKn * 1000,
        nuN: nuKn * 1000,
        geometry: CorbelGeometry(
          aMm: aMm,
          dMm: dMm,
          heightAtFaceMm: faceMm,
          heightAtMidMm: midMm,
        ),
        widthMm: widthMm,
        // The grades are the project's, in N/mm2.
        fcuNPerMm2: fcu,
        fyNPerMm2: fy,
        // alpha_f is 90 degrees for the vertical friction steel the clause
        // describes; the surface is the engineer's, and its mu is the code's.
        frictionSurface: _surface,
        frictionAngleDeg: 90,
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final Check c in d.checks)
          CheckRow(
            name: tr(c.nameKey),
            value: _checkValue(c),
            verdict: c.verdict.label(),
            verdictColor: c.verdict == CheckVerdict.fail ? t.amber : null,
            note: c.note(),
          ),
        const SizedBox(height: 8),
        _row(context, t, tr('A_n'), d.anMm2, 'mm²'),
        _row(context, t, tr('A_f'), d.afMm2, 'mm²'),
        _row(context, t, tr('A_s'), d.asMm2, 'mm²'),
        _row(context, t, tr('A_h'), d.ahMm2, 'mm²'),
        const SizedBox(height: 10),
        fields,
      ],
    );
  }

  /// The demand over the capacity, in the engine's own text where it gave one.
  String _checkValue(Check c) {
    // A getter does not promote: `c.value == null` does not make `c.value` a
    // double on the next line, so the number is read once into a local.
    final double? valueNum = c.value;
    final double? limitNum = c.limit;
    final String value = c.valueText.isNotEmpty
        ? c.valueText
        : (valueNum == null ? '—' : valueNum.toStringAsFixed(1));
    final String limit = c.limitText.isNotEmpty
        ? c.limitText
        : (limitNum == null ? '—' : limitNum.toStringAsFixed(1));
    final String unit = c.unit.isEmpty ? '' : ' ${c.unit}';
    return '\u2066$value / $limit$unit\u2069';
  }

  /// The load chain's inputs, or null while a number it needs is not the
  /// engineer's yet. The rule is the loads screen's own: the chain is not run
  /// on a number the project does not hold, and the row says so instead of
  /// designing on a default.
  LoadsInputs? _loadsInputs(BuildContext context) {
    final Project? p = context.app.project;
    if (p == null) return null;
    final double? gConc = p.maybeNumber('loads', 'gConc');
    final double? tSlabM = p.maybeNumber('model', 'slabThicknessM');
    final double? finishes = p.maybeNumber('loads', 'finishes');
    final double? plaster = p.maybeNumber('loads', 'plaster');
    final double? partitions = p.maybeNumber('loads', 'partitions');
    final double? extra = p.maybeNumber('loads', 'extra');
    final double? roofFinishes = p.maybeNumber('loads', 'roofFinishes');
    final double? live = p.maybeNumber('loads', 'live');
    final double? roofLive = p.maybeNumber('loads', 'roofLive');
    if (gConc == null ||
        tSlabM == null ||
        finishes == null ||
        plaster == null ||
        partitions == null ||
        extra == null ||
        roofFinishes == null ||
        live == null ||
        roofLive == null) {
      return null;
    }
    return LoadsInputs(
      gConc: gConc,
      tSlab: tSlabM * 1000,
      finishes: finishes,
      plaster: plaster,
      partitions: partitions,
      extra: extra,
      roofFinishes: roofFinishes,
      live: live,
      roofLive: roofLive,
    );
  }

  double? _corbelNum(String key) {
    for (final MapEntry<String, TextEditingController> e in _corbel.entries) {
      if (e.key != key) continue;
      final String raw = e.value.text.trim();
      if (raw.isEmpty) return null;
      return double.tryParse(raw.replaceAll(',', '.'));
    }
    return null;
  }

  void _persistCorbel() {
    final Project? p = context.app.project;
    if (p == null) return;
    for (final (String key, String _) in _corbelFields) {
      final double? v = _corbelNum(key);
      if (v == null) {
        p.modules[_corbelModule]?.remove(key);
      } else {
        p.setValue(_corbelModule, key, v);
      }
    }
    p.setValue(_corbelModule, 'frictionSurface', _surface.name);
    ProjectStore().save(p);
  }

  Widget _corbelField(BuildContext context, AppTokens t, String label,
      TextEditingController? c) {
    if (c == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: <Widget>[
          Expanded(child: Text(label, style: ts(context, size: 12.5))),
          SizedBox(
            width: 110,
            child: TextField(
              controller: c,
              textAlign: TextAlign.center,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: ts(context, size: 14, weight: FontWeight.w600),
              decoration: const InputDecoration(isDense: true),
              onChanged: (_) {
                _persistCorbel();
                setState(() {});
              },
            ),
          ),
        ],
      ),
    );
  }


  /// The longest span as a deep beam, by 4-2-2-7-1. Whether the clause applies
  /// is the engine's answer and the page prints it; nothing here decides it.
  Widget _deepBeam(BuildContext context, AppTokens t, BeamLineDesign? line) {
    final DeepBeamDesign? d = line?.deepBeam;
    if (d == null) {
      return Text(tr('Not computed'), style: ts(context, size: 12.5, color: t.amber));
    }
    if (!d.isDeep) {
      return Text(
        tr('this span is not deep: its span to depth is over the clause\'s limit, '
            'so the ordinary beam rules apply'),
        style: ts(context, size: 12, color: t.muted),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _row(context, t, tr('The section the clause names'), d.criticalSectionMm, 'mm'),
        _row(context, t, tr('q_u at that section'), d.quNPerMm2, 'N/mm²'),
        _row(context, t, tr('The shear the concrete carries'), d.qcuCappedNPerMm2, 'N/mm²'),
        _row(context, t, tr('The shear the steel carries'), d.qsuNPerMm2, 'N/mm²'),
        const SizedBox(height: 8),
        for (final Check c in d.checks)
          CheckRow(
            name: tr(c.nameKey),
            value: _checkValue(c),
            verdict: c.verdict.label(),
            verdictColor: c.verdict == CheckVerdict.fail ? t.amber : null,
            note: c.note(),
          ),
      ],
    );
  }



  /// The beam against its own section's two curves.
  ///
  /// Every number is a method on the engine's curve: the moment the steel
  /// carries is [BeamFlexureCurve.momentKNm] of the steel the design put there,
  /// and the shear at the design's own spacing is [BeamShearCurve.capacityKN].
  /// The page decides nothing, and it prints the ceiling beside the number so a
  /// section that is at its limit reads as one.
  Widget _interaction(BuildContext context, AppTokens t, BeamLineDesign? line) {
    if (line == null) {
      return Text(tr('Not computed'), style: ts(context, size: 12.5, color: t.amber));
    }
    final BeamFlexureCurve bottom = BeamFlexureCurve.of(line.design, line.inputs);
    final BeamFlexureCurve top =
        BeamFlexureCurve.of(line.design, line.inputs, top: true);
    final BeamShearCurve shear = BeamShearCurve.of(line.design, line.inputs);
    final BeamPoint pb = bottom.pointFor(line.design);
    final double atSpacing = shear.capacityKN(line.design.stirrupSpacingMm);
    final bool shearCarried = atSpacing + 1e-9 >= line.design.shearKN;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _row(context, t, tr('the most moment this section can take'),
            bottom.maxMomentKNm, 'kN·m'),
        _row(context, t, tr('the moment at the minimum steel'),
            bottom.momentAtMinSteelKNm, 'kN·m'),
        _flexureFace(context, t, tr('the bottom steel'),
            bottom.pointFor(line.design)),
        _flexureFace(context, t, tr('the top steel'),
            top.pointFor(line.design, top: true)),
        const SizedBox(height: 8),
        _row(context, t, tr('the shear the concrete carries on its own'),
            shear.concreteKN, 'kN'),
        _row(context, t, tr('the ceiling Eq 4-27 puts on the section'),
            shear.ceilingKN, 'kN'),
        _row(context, t, tr('the shear the section carries at the spacing the design details'),
            atSpacing, 'kN'),
        _row(context, t, tr('the shear the beam is asked to carry'),
            line.design.shearKN, 'kN'),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            shearCarried
                ? tr('the section carries the shear')
                : tr('the section does not carry the shear'),
            style: ts(context, size: 12.5,
                weight: FontWeight.w600, color: shearCarried ? t.green : t.fail),
          ),
        ),
        const SizedBox(height: 12),
        // The two charts, from the same two curves the table above prints: the
        // samples are the engine's functions, and the painter only maps them.
        BeamFlexureChart(curve: bottom, point: pb),
        const SizedBox(height: 10),
        BeamShearChart(
          curve: shear,
          spacingMm: line.design.stirrupSpacingMm,
          demandKN: line.design.shearKN,
        ),
      ],
    );
  }

  /// One face of the section: the steel there, what it carries, what it is
  /// asked to carry, and the ratio between the two.
  Widget _flexureFace(
      BuildContext context, AppTokens t, String face, BeamPoint p) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.only(top: 8),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: t.border, width: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(face, style: ts(context, size: 12.5, weight: FontWeight.w700)),
          _row(context, t, tr('the steel in it'), p.asMm2, 'mm²'),
          _row(context, t, tr('the moment that steel carries'), p.momentKNm, 'kN·m'),
          _row(context, t, tr('the moment it is asked to carry'), p.demandKNm, 'kN·m'),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(
              trf('utilisation {0}', <String>[
                p.utilisation.isNaN
                    ? tr('not computed')
                    : p.utilisation.toStringAsFixed(3),
              ]),
              style: ts(context, size: 12, color: t.muted),
            ),
          ),
          Text(
            p.carries
                ? tr('the steel carries the moment')
                : tr('the steel does not carry the moment'),
            style: ts(context, size: 12.5,
                weight: FontWeight.w600, color: p.carries ? t.green : t.fail),
          ),
        ],
      ),
    );
  }

  /// The panelled method: the share of a bay each direction carries, and the
  /// beam of each direction on that share.
  ///
  /// Every number here is the engine's: the shares from [panelledShares], the
  /// average load from [panelledAverageLoad], the beam from
  /// [panelledBeamFromModel]. The two things the code does not print - the
  /// beam's depth and the grid's total length - are the engineer's, and the page
  /// says so beside each field.
  Widget _panelled(BuildContext context, AppTokens t, BuildingModel model) {
    final List<PanelNode> panels = model.panels;
    if (panels.isEmpty) {
      return Text(tr('the model has no panels to share'),
          style: ts(context, size: 12, color: t.amber));
    }
    final double? live = context.app.project?.maybeNumber('loads', 'live');
    final ({String method, double liveKnm2, double thresholdKnm2, String reason})?
        method = live == null ? null : panelledMethodFor(liveKnm2: live);
    final LoadsInputs? loadInputs = _loadsInputs(context);
    final LoadsResult? loads =
        loadInputs == null ? null : computeLoads(loadInputs);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (method == null)
          Text(tr('no live load is entered, so no method is chosen'),
              style: ts(context, size: 12, color: t.amber))
        else
          Text(
            trf('{0}: the live load is {1} kN/m2 against the lecture threshold {2}',
                <String>[
                  method.method,
                  method.liveKnm2.toStringAsFixed(1),
                  method.thresholdKnm2.toStringAsFixed(1),
                ]),
            style: ts(context, size: 12, color: t.muted),
          ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                tr('the grid total beam length in metres, from the drawing and not from the spacings'),
                style: ts(context, size: 12.5),
              ),
            ),
            SizedBox(
              width: 110,
              child: TextField(
                controller: _gridLength,
                textAlign: TextAlign.center,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                style: ts(context, size: 14, weight: FontWeight.w600),
                decoration: const InputDecoration(isDense: true),
                onChanged: (_) {
                  _persistPanelled();
                  setState(() {});
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        for (final PanelNode p in panels)
          _panelBlock(context, t, model, p, loads, _gridLengthValue()),
      ],
    );
  }

  double? _gridLengthValue() {
    final String raw = _gridLength.text.trim();
    if (raw.isEmpty) return null;
    return double.tryParse(raw.replaceAll(',', '.'));
  }

  /// One bay: its two spans, the share each direction takes, and the beam of
  /// each direction once the engineer's depth is there.
  Widget _panelBlock(BuildContext context, AppTokens t, BuildingModel model,
      PanelNode p, LoadsResult? loads, double? gridLength) {
    final double spanX = p.x1 - p.x0;
    final double spanY = p.y1 - p.y0;
    final double shortM = spanX < spanY ? spanX : spanY;
    final double longM = spanX < spanY ? spanY : spanX;
    final PanelledShares? shares =
        panelledShares(longSpanM: longM, shortSpanM: shortM);

    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.only(top: 10),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: t.border, width: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            '${p.id} · ${shortM.toStringAsFixed(2)} × ${longM.toStringAsFixed(2)} m',
            style: ts(context, size: 13, weight: FontWeight.w700),
          ),
          if (shares == null)
            Text(tr('not computed'),
                style: ts(context, size: 12, color: t.amber))
          else ...<Widget>[
            const SizedBox(height: 4),
            Text(
              '\u2066alpha ${shares.alpha.toStringAsFixed(3)} · '
              'beta ${shares.beta.toStringAsFixed(3)} · '
              'g ${shares.spanRatio.toStringAsFixed(2)}\u2069',
              style: ts(context, size: 12, color: t.muted),
            ),
            _panelledDir(context, t, model, p, shares,
                short: true, spanM: shortM, spacingM: longM,
                share: shares.alpha, loads: loads, gridLength: gridLength),
            _panelledDir(context, t, model, p, shares,
                short: false, spanM: longM, spacingM: shortM,
                share: shares.beta, loads: loads, gridLength: gridLength),
          ],
        ],
      ),
    );
  }

  /// One direction of one bay: the depth the engineer enters, the depth the
  /// lecture suggests beside it, and the beam the engine designs on it.
  Widget _panelledDir(
    BuildContext context,
    AppTokens t,
    BuildingModel model,
    PanelNode p,
    PanelledShares shares, {
    required bool short,
    required double spanM,
    required double spacingM,
    required double share,
    required LoadsResult? loads,
    required double? gridLength,
  }) {
    final String key = 'depth_${p.id}_${short ? 'short' : 'long'}';
    final TextEditingController c = _depthController(key);
    final double? entered = _controllerValue(c);
    final double? suggested = panelledBeamDepthSuggestionMm(spanM: spanM);
    final double? depthMm = entered ?? suggested;

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  short
                      ? trf('the short direction, span {0} m', <String>[spanM.toStringAsFixed(2)])
                      : trf('the long direction, span {0} m', <String>[spanM.toStringAsFixed(2)]),
                  style: ts(context, size: 12.5, weight: FontWeight.w600),
                ),
              ),
              SizedBox(
                width: 110,
                child: TextField(
                  key: ValueKey<String>('panelled-$key'),
                  controller: c,
                  textAlign: TextAlign.center,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  style: ts(context, size: 14, weight: FontWeight.w600),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: suggested == null
                        ? null
                        : suggested.toStringAsFixed(0),
                  ),
                  onChanged: (_) {
                    _persistPanelled();
                    setState(() {});
                  },
                ),
              ),
            ],
          ),
          if (suggested != null)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(
                entered == null
                    ? trf('the depth is the suggestion, not an entry: {0} mm, the span over 16 rounded up to 50, and the value is the engineer\'s',
                        <String>[suggested.toStringAsFixed(0)])
                    : trf('the suggested depth is {0} mm, the span over 16 rounded up to 50, and the value is the engineer\'s',
                        <String>[suggested.toStringAsFixed(0)]),
                style: ts(context, size: 11.5, color: t.muted),
              ),
            ),
          ..._panelledResult(context, t, model, spanM, spacingM, share,
              depthMm, loads, gridLength),
        ],
      ),
    );
  }

  List<Widget> _panelledResult(
    BuildContext context,
    AppTokens t,
    BuildingModel model,
    double spanM,
    double spacingM,
    double share,
    double? depthMm,
    LoadsResult? loads,
    double? gridLength,
  ) {
    if (depthMm == null) {
      return <Widget>[
        Text(tr('the depth is not entered and the span gives no suggestion'),
            style: ts(context, size: 12, color: t.amber)),
      ];
    }
    if (loads == null) {
      return <Widget>[
        Text(tr('the loads are not complete, so the beam of this direction is not designed'),
            style: ts(context, size: 12, color: t.amber)),
      ];
    }
    if (gridLength == null) {
      return <Widget>[
        Text(tr('the grid total beam length is not entered, so the grid own weight is not computed'),
            style: ts(context, size: 12, color: t.amber)),
      ];
    }
    final ({double slabKnm2, double beamKN, double areaM2, double averageKnm2, String basis})?
        average = panelledAverageLoadFromModel(
      shortSpanM: spanM < spacingM ? spanM : spacingM,
      longSpanM: spanM < spacingM ? spacingM : spanM,
      slabThicknessM: model.slabThicknessM,
      coveringKnm2: loads.superDead,
      liveKnm2: loads.liveFloor,
      beamWidthM: model.beamWidthM,
      beamDepthMm: depthMm,
      totalBeamLengthM: gridLength,
    );
    if (average == null) {
      return <Widget>[
        Text(tr('the average load of the bay is not computed: a dimension it needs is missing or out of range'),
            style: ts(context, size: 12, color: t.amber)),
      ];
    }
    // The grades and the bar cage the project holds, from the same place the
    // line design reads them: a beam designed on a grade the project does not
    // carry is a beam for another building.
    final MaterialsReadiness m = materialsReadiness(model.inputs);
    final double? fcu = m.fcu;
    final double? fy = m.fy;
    if (fcu == null || fy == null) {
      return <Widget>[
        Text(tr('the grades are not entered, so the beam of this direction is not designed'),
            style: ts(context, size: 12, color: t.amber)),
      ];
    }
    final PanelledBeamDesign? d = panelledBeamFromModel(
      spanM: spanM,
      spacingM: spacingM,
      otherSpacingM: spanM,
      share: share,
      wAverageKnm2: average.averageKnm2,
      slabThicknessM: model.slabThicknessM,
      beamWidthM: model.beamWidthM,
      beamDepthMm: depthMm,
      coverMm: coverInputs(model.inputs).beamMm,
      barMm: beamBottomBarMm(model.inputs),
      fcu: fcu,
      fy: fy,
      // The boundary beam_loads.dart draws for the same two cases, from the
      // grade alone: the percentage floor is 0.25 per cent for mild steel and
      // 0.15 to 0.18 for deformed.
      mildSteel: fy <= 240,
    );
    if (d == null) {
      return <Widget>[
        Text(tr('the engine did not design this beam: a dimension or a material is missing'),
            style: ts(context, size: 12, color: t.amber)),
      ];
    }
    if (d.refused) {
      return <Widget>[_panelledRefusal(context, t, d)];
    }
    return <Widget>[
      _row(context, t, tr('the average load of the bay'), average.averageKnm2, 'kN/m²'),
      _row(context, t, tr('the load the beam carries'), d.lineLoadKNm, 'kN/m'),
      _row(context, t, tr('the moment before the reduction'), d.momentKNm, 'kN·m'),
      _row(context, t, tr('the angle theta'), d.angleDeg, '°'),
      _row(context, t, tr('the steel the moment asks for'), d.asFlexMm2, 'mm²'),
      _row(context, t, tr('the minimum steel of the clause'), d.asMinMm2, 'mm²'),
      _row(context, t, tr('the steel the section is built with'), d.asMm2, 'mm²'),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Text(trf('the bars: {0} in {1} layers', <String>['${d.bars}', '${d.layers}']),
            style: ts(context, size: 12.5, weight: FontWeight.w600)),
      ),
      if (!d.stirrupSpacingMm.isFinite)
        Text(tr('the concrete alone carries the shear, so Eq 4-34 asks for no stirrup spacing'),
            style: ts(context, size: 12, color: t.muted))
      else
        _row(context, t, tr('the stirrup spacing Eq 4-34 asks for'), d.stirrupSpacingMm, 'mm'),
    ];
  }

  /// Why the engine refused, by name and with its own numbers. The engine's
  /// sentence is not printed: an English sentence on a page that translates is
  /// the same defect the flat-slab card had.
  Widget _panelledRefusal(BuildContext context, AppTokens t, PanelledBeamDesign d) {
    if (d.effectiveDepthMm <= 0) {
      return Text(tr('the cover and the bar leave no effective depth'),
          style: ts(context, size: 12, color: t.fail));
    }
    if (d.qU > d.qUmax) {
      return Text(
        trf('q_u {0} N/mm2 is above the ceiling q_umax {1} of Eq 4-27 p.4-18, so the section has to be larger',
            <String>[
              d.qU.toStringAsFixed(2),
              d.qUmax.toStringAsFixed(2),
            ]),
        style: ts(context, size: 12, color: t.fail),
      );
    }
    return Text(
      tr('the section cannot carry the moment at this depth: the concrete is exhausted before the steel yields'),
      style: ts(context, size: 12, color: t.fail),
    );
  }

  TextEditingController _depthController(String key) {
    final TextEditingController? existing = _panelledDepths[key];
    if (existing != null) return existing;
    final double? v = context.app.project?.maybeNumber(_panelledModule, key);
    final TextEditingController c =
        TextEditingController(text: v == null ? '' : v.toString());
    _panelledDepths[key] = c;
    return c;
  }

  double? _controllerValue(TextEditingController c) {
    final String raw = c.text.trim();
    if (raw.isEmpty) return null;
    return double.tryParse(raw.replaceAll(',', '.'));
  }

  void _persistPanelled() {
    final Project? p = context.app.project;
    if (p == null) return;
    final double? length = _gridLengthValue();
    if (length == null) {
      p.modules[_panelledModule]?.remove(_gridLengthKey);
    } else {
      p.setValue(_panelledModule, _gridLengthKey, length);
    }
    for (final MapEntry<String, TextEditingController> e
        in _panelledDepths.entries) {
      final double? v = _controllerValue(e.value);
      if (v == null) {
        p.modules[_panelledModule]?.remove(e.key);
      } else {
        p.setValue(_panelledModule, e.key, v);
      }
    }
    ProjectStore().save(p);
  }

  String _missingGrades(BuildingModel model) {
    final m = materialsReadiness(model.inputs);
    return <String>[if (m.fcu == null) 'f_cu', if (m.fy == null) 'f_y'].join(' · ');
  }

  Widget _row(BuildContext context, AppTokens t, String label, double value, String unit) {
    // The number and its unit are isolated together: split by the RTL paragraph
    // they read as a unit with no number and a number with no unit.
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: <Widget>[
          Expanded(child: Text(label, style: ts(context, size: 13))),
          Text(
            '\u2066${value.toStringAsFixed(1)} $unit\u2069',
            style: ts(context, size: 13.5, weight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
