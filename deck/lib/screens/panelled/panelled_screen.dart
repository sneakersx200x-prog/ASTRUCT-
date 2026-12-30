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
import 'package:flutter/material.dart';

import '../../engine/design/beam/panelled_beams.dart';
import '../../engine/input/project/project.dart';
import '../../engine/input/tools/number_input.dart';
import '../../l10n/l10n.dart';
import '../../state/app_state.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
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
    'w': TextEditingController(text: '12.0'),
    'thickness': TextEditingController(text: '140'),
    'width': TextEditingController(text: '250'),
    'depth': TextEditingController(text: '600'),
    'cover': TextEditingController(text: '25'),
    'bar': TextEditingController(text: '16'),
    'stirrup': TextEditingController(text: '8'),
    'fcu': TextEditingController(text: '30'),
    'fy': TextEditingController(text: '420'),
  };

  /// Which of the two beams is being read: the one along the short span takes
  /// the larger share and the other takes the smaller, and the page says which
  /// it is showing rather than hiding the choice behind a default.
  bool _shortSpanBeam = true;
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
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

    final double? w = _n('w');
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
                _field(context, 'w', tr('The load'), 'kN/m2'),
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
                  ltrIsolate(shares.basis),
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
                const SizedBox(width: 10),
                const Spacer(),
              ]),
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
            subtitle: tr('the demand against the capacity, in the code\'s own terms'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _row(
                  context,
                  tr('the shear against the concrete'),
                  'N/mm2',
                  '${design.qU.toStringAsFixed(2)} / ${design.qCu.toStringAsFixed(2)}',
                ),
                _row(
                  context,
                  tr('the bars in a layer against the legs'),
                  '',
                  '${design.legsCheck.value?.toStringAsFixed(0) ?? '—'} / '
                      '${design.legsCheck.limit?.toStringAsFixed(0) ?? '—'}',
                ),
                const SizedBox(height: 4),
                Text(
                  tr('a layer that holds more bars than legs is a detailing decision, named and not passed silently'),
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
