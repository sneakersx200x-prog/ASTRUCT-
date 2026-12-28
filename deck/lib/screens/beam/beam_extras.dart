// Four beam calculations that are not a row of the building's own table: the
// doubly reinforced section, a corbel, a deep beam, and the properties of a T
// section.
//
// Each is a calculation of its own and says so on its face. The model holds a
// rectangular beam line, not a corbel and not a deep beam, so a project key for
// one would promise a member the model cannot carry - the same reason the
// circular column and the fence post's pad are cards.
//
// The corbel and the deep beam take a gamma_c the clause prints as a symbol and
// a shear capacity of a page this app has not read: those are typed, and until
// they are the card prints the numbers it has and stops rather than borrowing
// the ordinary beam's.
import 'package:flutter/material.dart';

import '../../engine/design/beam/corbel_engine.dart';
import '../../engine/design/beam/deep_beam_engine.dart';
import '../../engine/design/beam/doubly_reinforced.dart';
import '../../engine/design/beam/section_properties.dart';
import '../../engine/results/check.dart';
import '../../l10n/l10n.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/engine_card.dart';
import '../../widgets/section_card.dart';

/// A section past the singly reinforced limit, and the compression steel the
/// clause asks for.
class DoublyReinforcedCard extends StatefulWidget {
  const DoublyReinforcedCard({super.key});

  @override
  State<DoublyReinforcedCard> createState() => _DoublyReinforcedCardState();
}

class _DoublyReinforcedCardState extends State<DoublyReinforcedCard> {
  final List<EngineField> _fields = <EngineField>[
    EngineField('dr_b', 'Width of the section', 'mm', '250'),
    EngineField('dr_d', 'Effective depth to the tension steel', 'mm', '500'),
    EngineField('dr_dp', 'Depth of the compression steel', 'mm', '40'),
    EngineField('dr_fcu', 'Concrete grade f_cu', 'N/mm2'),
    EngineField('dr_fy', 'Steel grade f_y', 'N/mm2'),
    EngineField('dr_mu', 'Moment at the face', 'kNm'),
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
    final double? b = _at('dr_b');
    final double? d = _at('dr_d');
    final double? dp = _at('dr_dp');
    final double? fcu = _at('dr_fcu');
    final double? fy = _at('dr_fy');
    final double? mu = _at('dr_mu');
    final bool ready =
        b != null && d != null && dp != null && fcu != null && fy != null && mu != null;

    final DoublyReinforcedResult? r = ready
        ? designDoublyReinforced(
            width: b!,
            d: d!,
            dPrime: dp!,
            fcu: fcu!,
            fy: fy!,
            muKnm: mu!,
          )
        : null;
    final bool past = ready
        ? pastSinglyLimit(muKnm: mu!, d: d!, b: b!, fcu: fcu!, fy: fy!)
        : false;

    return SectionCard(
      title: tr('Doubly reinforced section'),
      subtitle: tr('a calculation of its own, cl 4-2-1-2-4-d'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (final EngineField f in _fields)
            engineFieldRow(context, t, f, onChanged: () => setState(() {})),
          const SizedBox(height: 8),
          if (r == null)
            Text(
              tr('a field the calculation needs is empty'),
              style: ts(context, size: 12, color: t.amber),
            )
          else ...<Widget>[
            engineLine(
              context,
              t,
              'The moment is past the singly reinforced limit',
              past ? tr('yes') : tr('no'),
            ),
            engineLine(
              context,
              t,
              'The limit moment',
              '${r.muMax.toStringAsFixed(1)} kNm',
            ),
            engineLine(
              context,
              t,
              'Block depth at the limit',
              '${r.aMax.toStringAsFixed(1)} mm',
            ),
            engineLine(
              context,
              t,
              'Tension steel',
              '${r.as.toStringAsFixed(0)} mm2',
            ),
            engineLine(
              context,
              t,
              'Compression steel',
              '${r.asPrime.toStringAsFixed(0)} mm2',
            ),
            engineLine(
              context,
              t,
              'Stress the strain delivers',
              '${r.fsPrime.toStringAsFixed(0)} N/mm2',
            ),
            engineLine(
              context,
              t,
              'Lever arm',
              '${r.leverArm.toStringAsFixed(1)} mm',
            ),
            engineLine(
              context,
              t,
              'Compression steel over the tension steel',
              '${(r.asPrimeOverAs * 100).toStringAsFixed(1)} %',
            ),
            engineLine(context, t, 'The clause holds', r.ok ? tr('yes') : tr('no')),
            for (final String note in r.notes)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  tr(note),
                  style: ts(context, size: 10.5, color: t.faint),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// A corbel: the load at a distance from the face, and the friction steel.
class CorbelCard extends StatefulWidget {
  const CorbelCard({super.key});

  @override
  State<CorbelCard> createState() => _CorbelCardState();
}

class _CorbelCardState extends State<CorbelCard> {
  final List<EngineField> _fields = <EngineField>[
    EngineField('cb_qu', 'Vertical load on the corbel', 'kN'),
    EngineField('cb_nu', 'Horizontal tie force', 'kN', '0'),
    EngineField('cb_a', 'Load distance from the face', 'mm'),
    EngineField('cb_d', 'Effective depth at the face', 'mm'),
    EngineField('cb_hf', 'Height at the face', 'mm'),
    EngineField('cb_hm', 'Height at mid length', 'mm'),
    EngineField('cb_b', 'Width of the corbel', 'mm', '300'),
    EngineField('cb_fcu', 'Concrete grade f_cu', 'N/mm2'),
    EngineField('cb_fy', 'Steel grade f_y', 'N/mm2'),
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
    final double? qu = _at('cb_qu');
    final double? nu = _at('cb_nu');
    final double? a = _at('cb_a');
    final double? d = _at('cb_d');
    final double? hf = _at('cb_hf');
    final double? hm = _at('cb_hm');
    final double? b = _at('cb_b');
    final double? fcu = _at('cb_fcu');
    final double? fy = _at('cb_fy');
    final bool ready =
        qu != null &&
        nu != null &&
        a != null &&
        d != null &&
        hf != null &&
        hm != null &&
        b != null &&
        fcu != null &&
        fy != null;

    final CorbelGeometry? geometry = ready
        ? CorbelGeometry(
            aMm: a!,
            dMm: d!,
            heightAtFaceMm: hf!,
            heightAtMidMm: hm!,
          )
        : null;
    final CorbelDesign? r = ready
        ? designCorbel(
            CorbelInput(
              quN: qu! * 1000,
              nuN: nu! * 1000,
              geometry: geometry!,
              widthMm: b!,
              fcuNPerMm2: fcu!,
              fyNPerMm2: fy!,
            ),
          )
        : null;

    return SectionCard(
      title: tr('Corbel'),
      subtitle: tr('a calculation of its own, cl 4-2-4-3'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (final EngineField f in _fields)
            engineFieldRow(context, t, f, onChanged: () => setState(() {})),
          const SizedBox(height: 8),
          if (r == null || geometry == null)
            Text(
              tr('a field the calculation needs is empty'),
              style: ts(context, size: 12, color: t.amber),
            )
          else ...<Widget>[
            engineLine(
              context,
              t,
              'The geometry is a corbel',
              geometry.isCorbel ? tr('yes') : tr('no'),
            ),
            engineLine(
              context,
              t,
              'Within two effective depths',
              geometry.withinTwoDepths ? tr('yes') : tr('no'),
            ),
            engineLine(
              context,
              t,
              'Tie steel for the horizontal force',
              '${r.anMm2.toStringAsFixed(0)} mm2',
            ),
            engineLine(
              context,
              t,
              'Shear friction steel',
              '${r.afMm2.toStringAsFixed(0)} mm2',
            ),
            engineLine(
              context,
              t,
              'Tension steel',
              '${r.asMm2.toStringAsFixed(0)} mm2',
            ),
            engineLine(
              context,
              t,
              'Horizontal hoop steel',
              '${r.ahMm2.toStringAsFixed(0)} mm2',
            ),
            for (final Check c in r.checks) engineCheckRow(context, t, c),
          ],
        ],
      ),
    );
  }
}

/// A deep beam: the shear of 4-2-3-3 with the span-to-depth factors.
class DeepBeamCard extends StatefulWidget {
  const DeepBeamCard({super.key});

  @override
  State<DeepBeamCard> createState() => _DeepBeamCardState();
}

class _DeepBeamCardState extends State<DeepBeamCard> {
  final List<EngineField> _fields = <EngineField>[
    EngineField('db_qu', 'Shear on the beam', 'kN'),
    EngineField('db_mu', 'Moment on the beam', 'kNm', '0'),
    EngineField('db_b', 'Width of the web', 'mm', '300'),
    EngineField('db_d', 'Effective depth', 'mm', '1200'),
    EngineField('db_ln', 'Clear span', 'mm', '2400'),
    EngineField('db_fcu', 'Concrete grade f_cu', 'N/mm2'),
    EngineField('db_gc', 'Partial factor gamma_c', ''),
    EngineField('db_qcu', 'Concrete shear capacity of the ordinary beam', 'N/mm2'),
    EngineField('db_qumax', 'Shear stress ceiling of the ordinary beam', 'N/mm2'),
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
    final double? qu = _at('db_qu');
    final double? mu = _at('db_mu');
    final double? b = _at('db_b');
    final double? d = _at('db_d');
    final double? ln = _at('db_ln');
    final double? fcu = _at('db_fcu');
    final double? gc = _at('db_gc');
    final double? qcu = _at('db_qcu');
    final double? quMax = _at('db_qumax');
    final bool ready =
        qu != null &&
        mu != null &&
        b != null &&
        d != null &&
        ln != null &&
        fcu != null &&
        gc != null &&
        qcu != null &&
        quMax != null;

    final DeepBeamDesign? r = ready
        ? designDeepBeam(
            DeepBeamInput(
              quN: qu! * 1000,
              muNmm: mu! * 1e6,
              widthMm: b!,
              effectiveDepthMm: d!,
              clearSpanMm: ln!,
              fcuNPerMm2: fcu!,
              gammaC: gc!,
              qcuOrdinaryNPerMm2: qcu!,
              quMaxOrdinaryNPerMm2: quMax!,
            ),
          )
        : null;

    return SectionCard(
      title: tr('Deep beam'),
      subtitle: tr('a calculation of its own, cl 4-2-3-3'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (final EngineField f in _fields)
            engineFieldRow(context, t, f, onChanged: () => setState(() {})),
          const SizedBox(height: 8),
          if (r == null)
            Text(
              tr('a field the calculation needs is empty'),
              style: ts(context, size: 12, color: t.amber),
            )
          else ...<Widget>[
            engineLine(
              context,
              t,
              'The member is deep',
              r.isDeep ? tr('yes') : tr('no'),
            ),
            engineLine(
              context,
              t,
              'The critical section from the support',
              '${r.criticalSectionMm.toStringAsFixed(0)} mm',
            ),
            engineLine(
              context,
              t,
              'Shear stress at the critical section',
              '${r.quNPerMm2.toStringAsFixed(3)} N/mm2',
            ),
            engineLine(
              context,
              t,
              'Shear the steel carries',
              '${r.qsuNPerMm2.toStringAsFixed(3)} N/mm2',
            ),
            engineLine(context, t, 'The depth factor', r.deltaD.toStringAsFixed(3)),
            engineLine(
              context,
              t,
              'The shear factor',
              r.deltaV.toStringAsFixed(3),
            ),
            for (final Check c in r.checks) engineCheckRow(context, t, c),
          ],
        ],
      ),
    );
  }
}

/// A T section's area, centroid and second moment: the I_g a deflection takes.
class SectionPropertiesCard extends StatefulWidget {
  const SectionPropertiesCard({super.key});

  @override
  State<SectionPropertiesCard> createState() => _SectionPropertiesCardState();
}

class _SectionPropertiesCardState extends State<SectionPropertiesCard> {
  final List<EngineField> _fields = <EngineField>[
    EngineField('sp_bf', 'Flange width', 'mm', '1200'),
    EngineField('sp_hf', 'Flange thickness', 'mm', '250'),
    EngineField('sp_h', 'Overall depth', 'mm', '700'),
    EngineField('sp_bw', 'Web width', 'mm', '300'),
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
    final double? bf = _at('sp_bf');
    final double? hf = _at('sp_hf');
    final double? h = _at('sp_h');
    final double? bw = _at('sp_bw');
    final bool ready = bf != null && hf != null && h != null && bw != null;
    final SectionProperties? p = ready
        ? tSectionProperties(
            TSection(
              flangeWidthMm: bf!,
              flangeThicknessMm: hf!,
              overallDepthMm: h!,
              webWidthMm: bw!,
            ),
          )
        : null;

    return SectionCard(
      title: tr('T section properties'),
      subtitle: tr('a calculation of its own, geometry and not a clause'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (final EngineField f in _fields)
            engineFieldRow(context, t, f, onChanged: () => setState(() {})),
          const SizedBox(height: 8),
          if (p == null)
            Text(
              tr('a field the calculation needs is empty'),
              style: ts(context, size: 12, color: t.amber),
            )
          else ...<Widget>[
            engineLine(
              context,
              t,
              'Area of the section',
              '${p.areaMm2.toStringAsFixed(0)} mm2',
            ),
            engineLine(
              context,
              t,
              'Centroid from the top',
              '${p.centroidFromTopMm.toStringAsFixed(1)} mm',
            ),
            engineLine(
              context,
              t,
              'Second moment about the horizontal axis',
              '${p.inertiaAboutXMm4.toStringAsExponential(3)} mm4',
            ),
            engineLine(
              context,
              t,
              'The bounding rectangle about the same axis',
              '${p.rectangleInertiaMm4.toStringAsExponential(3)} mm4',
            ),
            engineLine(
              context,
              t,
              'The flanged section against the rectangle',
              p.ratioToRectangle.toStringAsFixed(2),
            ),
            engineLine(
              context,
              t,
              'Tension fibre below the centroid',
              '${p.tensionFibreFromBottom(h!).toStringAsFixed(1)} mm',
            ),
          ],
        ],
      ),
    );
  }
}
