// The crossed beams: the grid a two-way panel sits on, designed beam by beam.
//
// The engine has worked this since `panelledBeamFor` was written and no page
// asked it: `grep panelled lib/screens lib/report lib/state` returned nothing,
// so a module the code carries was invisible in the app. This page is the
// reader. It computes nothing itself - the shares come from `panelledShares`,
// the beam from `panelledBeamFor`, the checks from the design - so a number on
// the screen and the number in the engine cannot disagree.
//
// The share is the engineer's to accept: the engine states where its alpha and
// beta come from (practice, with clause 6-2-4 sending a crossing grid to an
// elastic analysis), and the page prints that sentence rather than presenting a
// lecture's coefficient as a clause.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../engine/design/beam/panelled_beams.dart';
import '../../engine/results/check.dart';
import '../../engine/input/project/project.dart';
import '../../engine/input/text/language.dart';
import '../../engine/input/tools/number_input.dart';
import '../../l10n/l10n.dart';
import '../../painters/panelled_sketch_painter.dart';
import '../../state/app_state.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/beam_section_drawing.dart';
import '../../widgets/section_card.dart';

class PanelledScreen extends StatefulWidget {
  const PanelledScreen({super.key, this.project});

  final Project? project;

  @override
  State<PanelledScreen> createState() => _PanelledScreenState();
}

class _PanelledScreenState extends State<PanelledScreen> {
  static const String _module = 'panelled';

  final Map<String, TextEditingController> _c = <String, TextEditingController>{
    'longSpan': TextEditingController(text: '6.0'),
    'shortSpan': TextEditingController(text: '5.0'),
    // The design load is the panel's average, computed below from the slab,
    // the beams and the build-up; typing here overrides it and the page says
    // which of the two it designed with.
    'w': TextEditingController(),
    'covering': TextEditingController(text: '1.5'),
    'live': TextEditingController(text: '2.0'),
    'beamLength': TextEditingController(text: '45'),
    'thickness': TextEditingController(text: '140'),
    'width': TextEditingController(text: '250'),
    'depth': TextEditingController(text: '600'),
    'cover': TextEditingController(text: '25'),
    'bar': TextEditingController(text: '16'),
    // No default: cl. 7-3-3-1 sets the clear spacing from the nominal maximum
    // aggregate, and a number typed by the app is a number nobody entered.
    'aggregate': TextEditingController(),
    'stirrup': TextEditingController(text: '8'),
    'fcu': TextEditingController(text: '30'),
    'fy': TextEditingController(text: '420'),
  };

  /// Which of the two beams is being read: the one along the short span takes
  /// the larger share and the other takes the smaller, and the page says which
  /// it is showing rather than hiding the choice behind a default.
  bool _shortSpanBeam = true;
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
    final Project? p = widget.project ?? context.app.project;
    if (p == null) return;
    for (final String k in _c.keys) {
      final double? v = p.maybeNumber(_module, k);
      if (v != null) _c[k]!.text = v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v';
    }
  }

  @override
  void dispose() {
    for (final TextEditingController c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  double? _n(String key) {
    final String raw = _c[key]!.text.trim();
    if (raw.isEmpty) return null;
    return parseNumber(raw);
  }

  void _persist(String key) {
    context.app.writeValue(_module, key, _n(key));
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final double? longSpan = _n('longSpan');
    final double? shortSpan = _n('shortSpan');
    final PanelledShares? shares = (longSpan == null || shortSpan == null)
        ? null
        : panelledShares(longSpanM: longSpan, shortSpanM: shortSpan);

    final ({
      double slabKnm2,
      double beamKN,
      double areaM2,
      double averageKnm2,
      String basis,
      String basisAr,
    })?
    average = (longSpan == null ||
            shortSpan == null ||
            _n('thickness') == null ||
            _n('covering') == null ||
            _n('live') == null ||
            _n('width') == null ||
            _n('depth') == null ||
            _n('beamLength') == null)
        ? null
        : panelledAverageLoad(
            shortSpanM: shortSpan,
            longSpanM: longSpan,
            slabThicknessMm: _n('thickness')!,
            coveringKnm2: _n('covering')!,
            liveKnm2: _n('live')!,
            beamWidthMm: _n('width')!,
            beamDepthMm: _n('depth')!,
            totalBeamLengthM: _n('beamLength')!,
          );

    final ({
      double tsLowMm,
      double tsHighMm,
      double wsKnm2,
      double dShortMm,
      double dLongMm,
      String basis,
      String basisAr,
    })?
    slab = (shortSpan == null ||
            _n('thickness') == null ||
            _n('covering') == null ||
            _n('live') == null)
        ? null
        : panelledSlabFor(
            shortSpanM: shortSpan,
            slabThicknessMm: _n('thickness')!,
            coveringKnm2: _n('covering')!,
            liveKnm2: _n('live')!,
          );

    final double? typedLoad = _n('w');
    final double? w = typedLoad ?? average?.averageKnm2;
    final double? share = shares == null
        ? null
        : (_shortSpanBeam ? shares.alpha : shares.beta);
    final double? spacing = _shortSpanBeam ? longSpan : shortSpan;
    final double? span = _shortSpanBeam ? shortSpan : longSpan;
    final double? otherSpacing = _shortSpanBeam ? longSpan : shortSpan;

    final PanelledBeamDesign? design =
        (w == null ||
            share == null ||
            spacing == null ||
            span == null ||
            otherSpacing == null ||
            _n('thickness') == null ||
            _n('width') == null ||
            _n('depth') == null ||
            _n('cover') == null ||
            _n('bar') == null ||
            _n('aggregate') == null ||
            _n('fcu') == null ||
            _n('fy') == null)
        ? null
        : panelledBeamFor(
            wAverageKnm2: w,
            share: share,
            spacingM: spacing,
            spanM: span,
            otherSpacingM: otherSpacing,
            slabThicknessMm: _n('thickness')!,
            beamWidthMm: _n('width')!,
            beamDepthMm: _n('depth')!,
            coverMm: _n('cover')!,
            barMm: _n('bar')!,
            nominalMaxAggMm: _n('aggregate')!,
            fcu: _n('fcu')!,
            fy: _n('fy')!,
            stirrupMm: _n('stirrup') ?? 8,
          );

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Text(tr('Crossed beams'), style: ts(context, size: 20, weight: FontWeight.w700)),
        const SizedBox(height: 2),
        Text(
          tr('ECP 203-2025 · the grid of a two-way panel · 6-2-4 p.6-16'),
          style: ts(context, size: 11, color: t.faint),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: tr('DRAWING'),
          subtitle: tr('One panel and the two beams crossing it: the two spans '
              'and the width, and nothing the engine has not computed'),
          child: SizedBox(
            height: 200,
            child: CustomPaint(
              size: Size.infinite,
              painter: PanelledSketchPainter(
                shortSpanM: _n('shortSpan'),
                longSpanM: _n('longSpan'),
                beamWidthMm: _n('width'),
                t: t,
                labelStyle: ts(context, size: 11),
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        SectionCard(
          title: tr('The panel'),
          subtitle: tr('the two spans set the share each beam takes'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(children: <Widget>[
                _field(context, 'longSpan', tr('The long span'), 'm'),
                const SizedBox(width: 10),
                _field(context, 'shortSpan', tr('The short span'), 'm'),
                const SizedBox(width: 10),
                _field(context, 'w', tr('Your own average, if you want one'), 'kN/m2'),
              ]),
              if (shares != null) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  '${tr('the long-span beam takes')} '
                  '${ltrIsolate('beta ${shares.beta.toStringAsFixed(3)}')} · '
                  '${tr('the short-span beam takes')} '
                  '${ltrIsolate('alpha ${shares.alpha.toStringAsFixed(3)}')}',
                  style: ts(context, size: 11, color: t.muted),
                ),
                const SizedBox(height: 4),
                Text(
                  _basis(shares.basis, shares.basisAr),
                  style: ts(context, size: 9.5, color: t.faint),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: tr('The section and the materials'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(children: <Widget>[
                _field(context, 'thickness', tr('The slab thickness'), 'mm'),
                const SizedBox(width: 10),
                _field(context, 'width', tr('The beam width'), 'mm'),
                const SizedBox(width: 10),
                _field(context, 'depth', tr('The beam depth'), 'mm'),
              ]),
              const SizedBox(height: 8),
              Row(children: <Widget>[
                _field(context, 'cover', tr('The cover'), 'mm'),
                const SizedBox(width: 10),
                _field(context, 'bar', tr('The bar'), 'mm'),
                const SizedBox(width: 10),
                _field(context, 'stirrup', tr('The link'), 'mm'),
              ]),
              const SizedBox(height: 8),
              Row(children: <Widget>[
                _field(context, 'fcu', tr('f_cu'), 'N/mm2'),
                const SizedBox(width: 10),
                _field(context, 'fy', tr('f_y'), 'N/mm2'),
              ]),
              // Its own row: the label is long, and a field squeezed to a third
              // of a row prints "The nominal maximum aggre..." and tells the
              // engineer nothing about what to type.
              Row(children: <Widget>[
                _field(
                  context,
                  'aggregate',
                  tr('The nominal maximum aggregate'),
                  'mm',
                ),
                const SizedBox(width: 10),
                const Spacer(),
              ]),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: tr('The load the panel carries'),
          subtitle: tr('the slab, the beams under it, and the average a square metre carries'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(children: <Widget>[
                _field(context, 'covering', tr('The covering'), 'kN/m2'),
                const SizedBox(width: 10),
                _field(context, 'live', tr('The live load'), 'kN/m2'),
                const SizedBox(width: 10),
                _field(context, 'beamLength', tr('The beams\' total length'), 'm'),
              ]),
              if (average == null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    tr('enter the covering, the live load and the beams\' length, and the average is computed'),
                    style: ts(context, size: 11.5, color: t.amber),
                  ),
                )
              else ...<Widget>[
                const SizedBox(height: 8),
                _row(context, tr('The slab alone'), 'kN/m2', average.slabKnm2.toStringAsFixed(2)),
                _row(context, tr('The beams, in total'), 'kN', average.beamKN.toStringAsFixed(1)),
                _row(context, tr('The panel area'), 'm2', average.areaM2.toStringAsFixed(2)),
                _row(context, tr('The average, which the design uses'), 'kN/m2', average.averageKnm2.toStringAsFixed(2)),
                const SizedBox(height: 4),
                Text(_basis(average.basis, average.basisAr), style: ts(context, size: 9.5, color: t.faint)),
                const SizedBox(height: 6),
                Text(
                  typedLoad == null
                      ? tr('the design below uses this average')
                      : '${tr('the design below uses your number')} ${ltrIsolate('${typedLoad.toStringAsFixed(2)} kN/m2')} ${tr('and not the average above')}',
                  style: ts(context, size: 10.5, color: typedLoad == null ? t.muted : t.amber),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: tr('The slab of the panel'),
          subtitle: tr('the thickness the span allows, and the steel the lecture puts in it'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (slab == null)
                Text(
                  tr('enter the short span, the thickness, the covering and the live load, and the slab is read'),
                  style: ts(context, size: 11.5, color: t.amber),
                )
              else ...<Widget>[
                _row(context, tr('The thickness the span allows, from'), 'mm', slab.tsLowMm.toStringAsFixed(0)),
                _row(context, tr('to'), 'mm', slab.tsHighMm.toStringAsFixed(0)),
                _row(context, tr('The slab load'), 'kN/m2', slab.wsKnm2.toStringAsFixed(2)),
                _row(context, tr('The depth, short direction'), 'd, mm', slab.dShortMm.toStringAsFixed(0)),
                _row(context, tr('The depth, long direction'), 'd, mm', slab.dLongMm.toStringAsFixed(0)),
                const SizedBox(height: 6),
                _checkRow(
                  context,
                  tr('the thickness inside the span\'s range'),
                  'mm',
                  '${_n('thickness')?.toStringAsFixed(0) ?? '—'} / '
                      '${slab.tsLowMm.toStringAsFixed(0)}–${slab.tsHighMm.toStringAsFixed(0)}',
                  (_n('thickness') ?? 0) >= slab.tsLowMm &&
                          (_n('thickness') ?? 0) <= slab.tsHighMm
                      ? CheckVerdict.pass
                      : CheckVerdict.review,
                  (_n('thickness') ?? 0) >= slab.tsLowMm &&
                          (_n('thickness') ?? 0) <= slab.tsHighMm
                      ? tr('the thickness sits inside the ratio the span allows')
                      : tr('the thickness is outside the ratio: the ratio is the lecture\'s and the engineer decides'),
                ),
                _checkRow(
                  context,
                  tr('the code\'s floor for a slab'),
                  'mm',
                  '${_n('thickness')?.toStringAsFixed(0) ?? '—'} / '
                      '${panelledSlabFloorMm.toStringAsFixed(0)}',
                  (_n('thickness') ?? 0) >= panelledSlabFloorMm
                      ? CheckVerdict.pass
                      : CheckVerdict.fail,
                  tr('the floor of 4-3-1-3-2 p.4-66'),
                ),
                const SizedBox(height: 8),
                _row(context, tr('The slab steel, each way'), 'mm2/m', panelledSlabSteelMm2PerM.toStringAsFixed(0)),
                const SizedBox(height: 4),
                Text(_basis(panelledSlabSteelBasis, panelledSlabSteelBasisAr), style: ts(context, size: 9.5, color: t.faint)),
                const SizedBox(height: 4),
                Text(_basis(slab.basis, slab.basisAr), style: ts(context, size: 9.5, color: t.faint)),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: tr('Which beam'),
          child: Row(
            children: <Widget>[
              ChoiceChip(
                label: Text(tr('the short-span beam'), style: ts(context, size: 11.5)),
                selected: _shortSpanBeam,
                onSelected: (_) => setState(() => _shortSpanBeam = true),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: Text(tr('the long-span beam'), style: ts(context, size: 11.5)),
                selected: !_shortSpanBeam,
                onSelected: (_) => setState(() => _shortSpanBeam = false),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (design == null)
          SectionCard(
            title: tr('The design'),
            child: Text(
              tr('enter the two spans, the load and the section, and the beam is designed'),
              style: ts(context, size: 12, color: t.amber),
            ),
          )
        else if (design.refused)
          SectionCard(
            title: tr('The design'),
            child: Text(
              ltrIsolate(design.refusal!),
              style: ts(context, size: 12, color: t.amber),
            ),
          )
        else ...<Widget>[
          SectionCard(
            title: tr('The design'),
            subtitle: tr('every number below is the engine\'s, on the clause it cites'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _row(context, tr('The line load'), 'w, kN/m', design.lineLoadKNm.toStringAsFixed(2)),
                _row(context, tr('The moment before the reduction'), 'M, kN.m', design.momentKNm.toStringAsFixed(2)),
                _row(context, tr('The angle the beam is skewed at'), 'theta, deg', design.angleDeg.toStringAsFixed(1)),
                _row(context, tr('The reduction'), 'sin theta', design.reduction.toStringAsFixed(3)),
                _row(context, tr('The design moment'), 'Mu, kN.m', design.designMomentKNm.toStringAsFixed(2)),
                _row(context, tr('The effective flange width'), 'b_f, mm', design.flangeWidthMm.toStringAsFixed(0)),
                _row(context, tr('The effective depth'), 'd, mm', design.effectiveDepthMm.toStringAsFixed(0)),
                Padding(
                  padding: const EdgeInsets.only(left: 12, bottom: 4),
                  child: Text(
                    '${tr('measured to the steel')}: '
                    '${ltrIsolate(design.layers > 1
                        ? 'd = ${_n('depth')?.toStringAsFixed(0)} - ${_n('cover')?.toStringAsFixed(0)} - ${(_n('stirrup') ?? 8).toStringAsFixed(0)} - (${_n('bar')?.toStringAsFixed(0)} + ${tr('the clear between layers')})/2 = ${design.effectiveDepthMm.toStringAsFixed(0)} mm'
                        : 'd = ${_n('depth')?.toStringAsFixed(0)} - ${_n('cover')?.toStringAsFixed(0)} - ${(_n('stirrup') ?? 8).toStringAsFixed(0)} - ${_n('bar')?.toStringAsFixed(0)}/2 = ${design.effectiveDepthMm.toStringAsFixed(0)} mm')}',
                    style: ts(context, size: 10, color: t.faint),
                  ),
                ),
                _row(context, tr('The steel'), 'As, mm2', design.asMm2.toStringAsFixed(0)),
                _row(context, tr('The minimum of 4-2-1-2-4'), 'As min, mm2', design.asMinMm2.toStringAsFixed(0)),
                _row(context, tr('The bars'), '', design.bars),
                _row(context, tr('The layers'), '', '${design.layers}'),
                _row(context, tr('The shear'), 'Q, kN', design.shearKN.toStringAsFixed(1)),
                _row(context, tr('The concrete shear stress'), 'q_cu, N/mm2', design.qCu.toStringAsFixed(2)),
                _row(context, tr('The stirrup spacing'), 's, mm', design.stirrupSpacingMm.isFinite ? design.stirrupSpacingMm.toStringAsFixed(0) : '—'),
                const SizedBox(height: 6),
                Text(ltrIsolate(design.minNote), style: ts(context, size: 10, color: t.faint)),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: tr('The checks'),
            subtitle: tr('the demand against the capacity, and a word for the state, so a printed sheet still says it'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _checkRow(
                  context,
                  tr('the shear against the section'),
                  'N/mm2',
                  '${design.qU.toStringAsFixed(2)} / ${design.qUmax.toStringAsFixed(2)}',
                  design.qU > design.qUmax ? CheckVerdict.fail : CheckVerdict.pass,
                  design.qU > design.qUmax
                      ? tr('the shear is over what the section takes, and no stirrup helps')
                      : tr('the section takes the shear'),
                ),
                _checkRow(
                  context,
                  tr('who carries the shear'),
                  '',
                  design.qSu <= 0
                      ? tr('the concrete alone')
                      : '${tr('the stirrups, at')} ${design.stirrupSpacingMm.toStringAsFixed(0)} mm',
                  CheckVerdict.pass,
                  design.qSu <= 0
                      ? tr('the concrete alone carries the shear, so the spacing above is the minimum')
                      : tr('the stirrups carry the shear, at the spacing above'),
                ),
                _checkRow(
                  context,
                  tr('the bars in a layer against the legs'),
                  tr('legs'),
                  '${design.legsCheck.value?.toStringAsFixed(0) ?? '—'} / '
                      '${design.legsCheck.limit?.toStringAsFixed(0) ?? '—'}',
                  design.legsCheck.verdict,
                  design.legsCheck.verdict == CheckVerdict.review
                      ? tr('more bars than legs is a detailing decision: raise the legs, or accept the bars between them')
                      : tr('the legs take the bars of one layer'),
                ),
              ],
            ),
          ),

          SectionCard(
            title: tr('The drawing'),
            subtitle: tr('the section the numbers above belong to, with its dimensions on it'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Center(
                  child: BeamSectionDrawing(
                    widthMm: _num('width'),
                    depthMm: _num('depth'),
                    coverMm: _num('cover'),
                    barDiaMm: _num('bar'),
                    barCount: _barCount(design.asMm2, _num('bar')),
                    topBarCount: 2,
                    stirrupDiaMm: _num('stirrup'),
                    stirrupLegs: design.stirrupLegs.toInt(),
                    stirrupSpacingMm: design.stirrupSpacingMm.isFinite
                        ? design.stirrupSpacingMm
                        : null,
                    // 320/340 is a cap, not the size: the drawing picks its
                    // own scale from these, and at 1:5 a 250x600 section is
                    // 50x120 points, which prints numbers nobody can read.
                    // These caps land it on 1:2, where the bars are 8 points
                    // across and the dimensions are legible.
                    maxHeightDp: 320,
                    maxWidthDp: 340,
                    sourceNote: tr('the section and the steel are the engine\'s, on the clauses above'),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  tr('the drawing is not to scale on a screen; the dimensions printed on it are the design\'s'),
                  style: ts(context, size: 10, color: t.faint),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _field(BuildContext context, String key, String label, String unit) =>
      Expanded(
        child: TextField(
          controller: _c[key],
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          style: ts(context, size: 13),
          decoration: InputDecoration(
            isDense: true,
            labelText: '$label',
            suffixText: ltrIsolate(unit),
            border: const OutlineInputBorder(),
          ),
          onChanged: (_) {
            setState(() {});
            _persist(key);
          },
        ),
      );

  /// A row that carries the engine's verdict as a word and a mark, not as a
  /// colour: the sheet prints black and white, and "مراجعة" and "فشل" are two
  /// different facts that a red dot makes look like one.
  Widget _checkRow(
    BuildContext context,
    String label,
    String unit,
    String value,
    CheckVerdict verdict,
    String word,
  ) {
    final AppTokens t = context.tokens;
    final Color tone = verdict.isFailure
        ? t.rose
        : verdict == CheckVerdict.pass
        ? t.green
        : t.amber;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(ltrIsolate(verdict.mark), style: ts(context, size: 12, weight: FontWeight.w700, color: tone)),
              const SizedBox(width: 6),
              Expanded(child: Text(label, style: ts(context, size: 11.5, color: t.muted))),
              Text(ltrIsolate(unit), style: ts(context, size: 10, color: t.faint)),
              const SizedBox(width: 8),
              Text(ltrIsolate(value), style: ts(context, size: 12, weight: FontWeight.w600)),
              const SizedBox(width: 8),
              Text(verdict.label(), style: ts(context, size: 11, weight: FontWeight.w700, color: tone)),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 18, top: 2),
            child: Text(word, style: ts(context, size: 10, color: t.faint)),
          ),
        ],
      ),
    );
  }

  /// The number the page is designing with for one field. The drawing takes
  /// the same values the engine was handed, read back from the same fields, so
  /// a picture can never show a section the numbers above do not.
  /// A field's number, or zero when the field is not one.
  ///
  /// `double.tryParse('NaN')` is NaN and `double.tryParse('Infinity')` is
  /// Infinity, and neither is null: a word typed into a box would have reached
  /// the beam as a number, printed NaN rows, or thrown at the first `.round()`
  /// on the way to the drawing. The reading is the app's one gate, so a word is
  /// "no number here" and the page keeps the zero it already used.
  double _num(String key) => parseFinite(_c[key]?.text ?? '') ?? 0;

  int _barCount(double asMm2, double diaMm) {
    final double area = math.pi * diaMm * diaMm / 4;
    return area <= 0 ? 0 : (asMm2 / area).ceil();
  }

  /// A basis sentence in the page's language.
  ///
  /// The basis is built in the engine beside the numbers it explains, and it
  /// used to be printed as it stood: an Arabic page carried a paragraph of
  /// English under the numbers, and the language guard never saw it because a
  /// sentence built in a builder is neither a `tr()` literal nor a `noteAr`
  /// field. The English side is isolated as a whole, the Arabic side keeps its
  /// own direction with the Latin references inside it isolated one by one.
  String _basis(String en, String ar) =>
      currentLanguage == 'ar' ? ltrRefs(ar) : ltrIsolate(en);

  Widget _row(BuildContext context, String label, String unit, String value) {
    final AppTokens t = context.tokens;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: <Widget>[
          Expanded(child: Text(label, style: ts(context, size: 11.5, color: t.muted))),
          Text(ltrIsolate(unit), style: ts(context, size: 10, color: t.faint)),
          const SizedBox(width: 8),
          Text(ltrIsolate(value), style: ts(context, size: 12, weight: FontWeight.w600)),
        ],
      ),
    );
  }
}
