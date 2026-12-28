// Two slab calculations that the panel's own design does not print: what a
// square metre of the floor weighs, and the top mesh بند ٩ asks for.
//
// The weight is `slab_self_weight`: a solid slab from its thickness and the
// concrete's density, and it carries the arithmetic so a reader can check the
// number instead of trusting it. The mesh is `slab_top_mesh`: 20 per cent of the
// main steel or 5 bars of 8 mm per metre, whichever is greater, and nothing at
// or under 160 mm of thickness.
import 'package:flutter/material.dart';

import '../../engine/design/slab/slab_deflection.dart';
import '../../engine/design/slab/slab_self_weight.dart';
import '../../engine/design/slab/slab_top_mesh.dart';
import '../../l10n/l10n.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/engine_card.dart';
import '../../widgets/section_card.dart';

class SlabWeightAndMeshCard extends StatefulWidget {
  const SlabWeightAndMeshCard({super.key, this.thicknessMm, this.concreteKnm3});

  /// The open project's slab thickness, when the page has one.
  final double? thicknessMm;
  final double? concreteKnm3;

  @override
  State<SlabWeightAndMeshCard> createState() => _SlabWeightAndMeshCardState();
}

class _SlabWeightAndMeshCardState extends State<SlabWeightAndMeshCard> {
  late final List<EngineField> _fields = <EngineField>[
    EngineField(
      'sw_t',
      'Slab thickness',
      'mm',
      widget.thicknessMm == null ? '' : widget.thicknessMm!.toStringAsFixed(0),
    ),
    EngineField(
      'sw_g',
      'Density of the concrete',
      'kN/m3',
      widget.concreteKnm3 == null
          ? ''
          : widget.concreteKnm3!.toStringAsFixed(0),
    ),
    EngineField('sw_as', 'Main steel in the direction', 'mm2/m'),
  ];

  @override
  void dispose() {
    for (final EngineField f in _fields) {
      f.c.dispose();
    }
    super.dispose();
  }

  double? _at(String key) =>
      _fields.firstWhere((EngineField f) => f.key == key).value;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final double? tm = _at('sw_t');
    final double? g = _at('sw_g');
    final double? as = _at('sw_as');

    final SlabSelfWeight? weight = (tm == null || g == null)
        ? null
        : slabSelfWeight(
            SlabSelfInputs(
              kind: SlabKind.solid,
              thicknessM: tm / 1000,
              concreteKnm3: g,
            ),
          );
    final SlabTopMeshRequirement? mesh = (tm == null || as == null)
        ? null
        : slabTopMeshRequirement(thicknessMm: tm, mainMm2PerM: as);

    return SectionCard(
      title: tr('The slab\'s own weight and its top mesh'),
      subtitle: tr('two calculations of their own, cl 6-2 and item 9 of the appendix'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (final EngineField f in _fields)
            engineFieldRow(context, t, f, onChanged: () => setState(() {})),
          const SizedBox(height: 8),
          if (weight == null || !weight.known)
            Text(
              '${tr('not computed')}: ${tr('a field the calculation needs is empty')}',
              style: ts(context, size: 12, color: t.amber),
            )
          else ...<Widget>[
            engineLine(
              context,
              t,
              'One square metre of the floor weighs',
              '${weight.knm2!.toStringAsFixed(3)} kN/m2',
            ),
            Padding(
              padding: const EdgeInsets.only(left: 2, bottom: 4),
              child: Text(
                weight.working,
                style: ts(context, size: 10.5, color: t.faint),
              ),
            ),
          ],
          if (mesh != null) ...<Widget>[
            engineLine(
              context,
              t,
              'The top mesh reaches this slab',
              mesh.applies ? tr('yes') : tr('no'),
            ),
            engineLine(
              context,
              t,
              'The top mesh it asks for',
              '${mesh.requiredMm2PerM.toStringAsFixed(1)} mm2/m',
            ),
            engineLine(
              context,
              t,
              'The 20 per cent share governs',
              mesh.fractionGoverns ? tr('yes') : tr('no'),
            ),
          ],
        ],
      ),
    );
  }
}

/// One panel's deflection: Eq 4-70 for the effective inertia, Eq 4-74 for the
/// total limit and Eq 4-76 for the live part.
///
/// Everything it needs is an argument, and six of them are not the app's to
/// invent: the compression-steel ratio at the section, the duration factor of
/// Eq 4-73, the part of the live load that stays, the two duration factors of
/// Eq 4-80 and the elastic coefficient of w L^4/(E I). They are typed, and until
/// they are the card prints what it waits on and no number.
class SlabDeflectionCard extends StatefulWidget {
  const SlabDeflectionCard({super.key, this.thicknessMm, this.shortSpanMm});

  final double? thicknessMm, shortSpanMm;

  @override
  State<SlabDeflectionCard> createState() => _SlabDeflectionCardState();
}

class _SlabDeflectionCardState extends State<SlabDeflectionCard> {
  late final List<EngineField> _fields = <EngineField>[
    EngineField(
      'sd_l',
      'Short span of the panel',
      'mm',
      widget.shortSpanMm == null ? '' : widget.shortSpanMm!.toStringAsFixed(0),
    ),
    EngineField(
      'sd_t',
      'Slab thickness',
      'mm',
      widget.thicknessMm == null ? '' : widget.thicknessMm!.toStringAsFixed(0),
    ),
    EngineField('sd_d', 'Effective depth', 'mm'),
    EngineField('sd_fcu', 'Concrete grade f_cu', 'N/mm2'),
    EngineField('sd_fy', 'Steel grade f_y', 'N/mm2'),
    EngineField('sd_as', 'Steel provided in the short direction', 'mm2/m'),
    EngineField('sd_m', 'Service moment in the short direction', 'kNm/m'),
    EngineField('sd_wd', 'Dead load, unfactored', 'kN/m2'),
    EngineField('sd_wl', 'Live load, unfactored', 'kN/m2'),
    EngineField('sd_z', 'Duration factor of Eq 4-73', ''),
    EngineField('sd_mu', 'Compression steel ratio at the section', ''),
    EngineField('sd_sus', 'Share of the live load that is sustained', ''),
    EngineField('sd_z1', 'Duration factor at the later time', ''),
    EngineField('sd_z2', 'Duration factor at the earlier time', ''),
    EngineField('sd_ef', 'Elastic coefficient of w L^4/(E I)', ''),
  ];

  @override
  void dispose() {
    for (final EngineField f in _fields) {
      f.c.dispose();
    }
    super.dispose();
  }

  double? _at(String key) =>
      _fields.firstWhere((EngineField f) => f.key == key).value;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final double? l = _at('sd_l');
    final double? tm = _at('sd_t');
    final double? d = _at('sd_d');
    final double? fcu = _at('sd_fcu');
    final double? fy = _at('sd_fy');
    final double? as = _at('sd_as');
    final double? m = _at('sd_m');
    final double? wd = _at('sd_wd');
    final double? wl = _at('sd_wl');
    final double? z = _at('sd_z');
    final double? mu = _at('sd_mu');
    final double? sus = _at('sd_sus');
    final double? z1 = _at('sd_z1');
    final double? z2 = _at('sd_z2');
    final double? ef = _at('sd_ef');

    final List<String> missing = <String>[
      if (l == null) 'Short span of the panel',
      if (tm == null) 'Slab thickness',
      if (d == null) 'Effective depth',
      if (fcu == null) 'Concrete grade f_cu',
      if (fy == null) 'Steel grade f_y',
      if (as == null) 'Steel provided in the short direction',
      if (m == null) 'Service moment in the short direction',
      if (wd == null) 'Dead load, unfactored',
      if (wl == null) 'Live load, unfactored',
      if (z == null) 'Duration factor of Eq 4-73',
      if (mu == null) 'Compression steel ratio at the section',
      if (sus == null) 'Share of the live load that is sustained',
      if (z1 == null) 'Duration factor at the later time',
      if (z2 == null) 'Duration factor at the earlier time',
      if (ef == null) 'Elastic coefficient of w L^4/(E I)',
    ];

    final SlabPanelDeflection? r = missing.isEmpty
        ? slabPanelDeflection(
            SlabPanelDeflectionInput(
              shortSpanMm: l!,
              thicknessMm: tm!,
              effectiveDepthMm: d!,
              fcu: fcu!,
              fy: fy!,
              asProvidedMm2: as!,
              momentServiceKnm: m!,
              wDeadKnm2: wd!,
              wLiveKnm2: wl!,
              zeta: z!,
              muDash: mu!,
              elasticFactor: ef!,
              elasticFactorBasis:
                  'structural analysis and not a clause: 5/384 simply '
                  'supported at both ends, 1/384 fixed at both',
              sustainedLiveFraction: sus!,
              zeta1: z1!,
              zeta2: z2!,
            ),
          )
        : null;

    return SectionCard(
      title: tr('Deflection of one slab panel'),
      subtitle: tr('a calculation of its own, cl 4-3-2'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (final EngineField f in _fields)
            engineFieldRow(context, t, f, onChanged: () => setState(() {})),
          const SizedBox(height: 8),
          if (r == null)
            Text(
              '${tr('not computed')}: '
              '${missing.isEmpty ? tr('a field the calculation needs is empty') : missing.map(tr).join(' · ')}',
              style: ts(context, size: 12, color: t.amber),
            )
          else ...<Widget>[
            engineLine(
              context,
              t,
              'Total deflection against its limit',
              '${r.deltaTotalMm.toStringAsFixed(1)} / '
                  '${r.limitTotalMm.toStringAsFixed(1)} mm',
            ),
            engineLine(
              context,
              t,
              'Instantaneous live deflection against its limit',
              '${r.deltaLiveInstantMm.toStringAsFixed(1)} / '
                  '${r.limitLiveInstantMm.toStringAsFixed(1)} mm',
            ),
            engineLine(
              context,
              t,
              'The part added after the finishes',
              '${r.deltaIncrementalMm.toStringAsFixed(1)} mm',
            ),
            engineLine(
              context,
              t,
              'The effective second moment',
              '${r.inertiaMm4.toStringAsExponential(3)} mm4',
            ),
            engineLine(
              context,
              t,
              'The cracked second moment',
              '${r.crackedInertiaMm4.toStringAsExponential(3)} mm4',
            ),
            engineLine(
              context,
              t,
              'Cracking moment',
              '${r.crackingMomentKnm.toStringAsFixed(1)} kNm',
            ),
          ],
        ],
      ),
    );
  }
}
