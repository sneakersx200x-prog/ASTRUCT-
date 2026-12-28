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

import '../../engine/design/beam/beam_deflection.dart';
import '../../engine/design/model/building_model.dart';
import '../../engine/design/beam/beam_interaction.dart';
import '../../engine/design/beam/corbel_engine.dart';
import '../../engine/design/beam/deep_beam_engine.dart';
import '../../engine/design/beam/doubly_reinforced.dart';
import '../../engine/design/beam/panelled_beams.dart';
import '../../engine/design/beam/section_properties.dart';
import '../../engine/design/strut_and_tie/strut_and_tie_engine.dart';
import '../../engine/design/torsion/torsion_engine.dart';
import '../../engine/design/torsion/torsion_input.dart';
import '../../engine/design/loads/beam_loads.dart';
import '../../engine/input/project/project.dart';
import '../../state/app_state.dart';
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
      subtitle: tr('a calculation of its own, cl 4-2-2-5'),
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

/// The deflection of one span: Eq 4-70 for the effective inertia, Eq 4-74 for
/// the total limit and Eq 4-78 for the part added after the finishes.
///
/// The section, the steel and the span come from the beam the page designed.
/// Nine numbers do not: the compression steel at the section, E_c, the modular
/// ratio, the sustained share of the live load, the two duration factors of Eq
/// 4-73 and the support factor. None of them is held by the project, and a
/// deflection computed on an invented E_c is a number about another building -
/// so the card prints what it has and stops until they are typed.
class BeamDeflectionCard extends StatefulWidget {
  const BeamDeflectionCard({
    super.key,
    this.widthMm,
    this.depthMm,
    this.effectiveDepthMm,
    this.asMm2,
    this.spanMm,
    this.fcu,
    this.fy,
  });

  /// From the design on this page, when there is one: the section, the bottom
  /// steel and the span are the engine's, not the card's.
  final double? widthMm, depthMm, effectiveDepthMm, asMm2, spanMm, fcu, fy;

  @override
  State<BeamDeflectionCard> createState() => _BeamDeflectionCardState();
}

class _BeamDeflectionCardState extends State<BeamDeflectionCard> {
  late final List<EngineField> _fields = <EngineField>[
    EngineField(
      'df_b',
      'Width of the section',
      'mm',
      (widget.widthMm ?? 250).toStringAsFixed(0),
    ),
    EngineField(
      'df_h',
      'Overall depth',
      'mm',
      (widget.depthMm ?? 0).toStringAsFixed(0),
    ),
    EngineField(
      'df_d',
      'Effective depth',
      'mm',
      (widget.effectiveDepthMm ?? 0).toStringAsFixed(0),
    ),
    EngineField(
      'df_as',
      'Tension steel at the section',
      'mm2',
      (widget.asMm2 ?? 0).toStringAsFixed(0),
    ),
    EngineField('df_asd', 'Compression steel at the section', 'mm2'),
    EngineField(
      'df_l',
      'Span',
      'mm',
      (widget.spanMm ?? 0).toStringAsFixed(0),
    ),
    EngineField(
      'df_fcu',
      'Concrete grade f_cu',
      'N/mm2',
      widget.fcu == null ? '' : widget.fcu!.toStringAsFixed(0),
    ),
    EngineField(
      'df_fy',
      'Steel grade f_y',
      'N/mm2',
      widget.fy == null ? '' : widget.fy!.toStringAsFixed(0),
    ),
    EngineField('df_ec', 'Modulus of the concrete E_c', 'N/mm2'),
    EngineField('df_n', 'Modular ratio n', ''),
    EngineField('df_wd', 'Dead load on the span, unfactored', 'kN/m'),
    EngineField('df_wl', 'Live load on the span, unfactored', 'kN/m'),
    EngineField('df_sus', 'Share of the live load that is sustained', ''),
    EngineField('df_z1', 'Duration factor at the later time', ''),
    EngineField('df_z2', 'Duration factor at the earlier time', ''),
    EngineField('df_sf', 'Support factor of w L^4/E I', ''),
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
    final double? b = _at('df_b');
    final double? h = _at('df_h');
    final double? d = _at('df_d');
    final double? as = _at('df_as');
    final double? asd = _at('df_asd');
    final double? l = _at('df_l');
    final double? fcu = _at('df_fcu');
    final double? fy = _at('df_fy');
    final double? ec = _at('df_ec');
    final double? n = _at('df_n');
    final double? wd = _at('df_wd');
    final double? wl = _at('df_wl');
    final double? sus = _at('df_sus');
    final double? z1 = _at('df_z1');
    final double? z2 = _at('df_z2');
    final double? sf = _at('df_sf');

    final List<String> missing = <String>[
      if (asd == null) 'Compression steel at the section',
      if (ec == null) 'Modulus of the concrete E_c',
      if (n == null) 'Modular ratio n',
      if (wd == null) 'Dead load on the span, unfactored',
      if (wl == null) 'Live load on the span, unfactored',
      if (sus == null) 'Share of the live load that is sustained',
      if (z1 == null) 'Duration factor at the later time',
      if (z2 == null) 'Duration factor at the earlier time',
      if (sf == null) 'Support factor of w L^4/E I',
    ];
    final bool ready =
        missing.isEmpty &&
        b != null &&
        h != null &&
        d != null &&
        as != null &&
        l != null &&
        fcu != null &&
        fy != null &&
        b > 0 &&
        d > 0 &&
        l > 0;

    final BeamDeflection? r = ready
        ? beamDeflection(
            BeamDeflectionInputs(
              widthMm: b!,
              depthMm: h!,
              effectiveDepthMm: d!,
              spanMm: l!,
              asMm2: as!,
              asDashMm2: asd!,
              fcu: fcu!,
              fy: fy!,
              eNmm2: ec!,
              modularRatio: n!,
              wDeadKnm: wd!,
              wLiveKnm: wl!,
              sustainedLiveFraction: sus!,
              zeta1: z1!,
              zeta2: z2!,
              supportFactor: sf!,
            ),
          )
        : null;

    return SectionCard(
      title: tr('Deflection of one span'),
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
              'Cracking moment',
              '${r.mCrKNm.toStringAsFixed(1)} kNm',
            ),
            engineLine(
              context,
              t,
              'Cracked second moment',
              '${r.icrMm4.toStringAsExponential(3)} mm4',
            ),
            engineLine(
              context,
              t,
              'Effective second moment, dead only',
              '${r.ieDeadMm4.toStringAsExponential(3)} mm4',
            ),
            engineLine(
              context,
              t,
              'Dead load deflection',
              '${r.deltaDeadMm.toStringAsFixed(1)} mm',
            ),
            engineLine(
              context,
              t,
              'Live load deflection',
              '${r.deltaLiveMm.toStringAsFixed(1)} mm',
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
              'Total deflection against its limit',
              '${r.totalCheck.deltaMm.toStringAsFixed(1)} / '
                  '${r.totalCheck.allowedMm.toStringAsFixed(1)} mm',
            ),
            engineLine(
              context,
              t,
              'Incremental deflection against its limit',
              '${r.incrementalCheck.deltaMm.toStringAsFixed(1)} / '
                  '${r.incrementalCheck.allowedMm.toStringAsFixed(1)} mm',
            ),
          ],
        ],
      ),
    );
  }
}

/// The section read back from its own steel: the moment the bars provided
/// carry against the moment the line is asked for, and the shear the stirrups
/// carry against the shear on the line.
///
/// `beam_interaction` builds both curves from the design the page already has,
/// so the point on the chart and the row in the table are the same section. A
/// curve drawn from one model and a point from another is the failure this card
/// is here to make visible.
class BeamInteractionCard extends StatelessWidget {
  const BeamInteractionCard({super.key, this.line});

  /// The first line the page designed. Null when the project designed none.
  final BeamLineDesign? line;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final BeamLineDesign? l = line;
    if (l == null) {
      return SectionCard(
        title: tr('The section read back from its steel'),
        subtitle: tr('a calculation of its own, cl 4-2-1-2 and 4-2-3'),
        child: Text(
          tr('the design did not run, so there is no section to read back'),
          style: ts(context, size: 12, color: t.amber),
        ),
      );
    }

    final BeamFlexureCurve flexure = BeamFlexureCurve.of(l.design, l.inputs);
    final BeamFlexureCurve hogging = BeamFlexureCurve.of(
      l.design,
      l.inputs,
      top: true,
    );
    final BeamShearCurve shear = BeamShearCurve.of(l.design, l.inputs);
    final BeamPoint sagging = flexure.pointFor(l.design);
    final BeamPoint hog = hogging.pointFor(l.design, top: true);
    final double shearCapacity = shear.capacityKN(l.design.stirrupSpacingMm);
    final double? spacingForDemand = shear.spacingFor(l.design.shearKN);

    return SectionCard(
      title: tr('The section read back from its steel'),
      subtitle: tr('a calculation of its own, cl 4-2-1-2 and 4-2-3'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          engineLine(
            context,
            t,
            'Sagging: the steel provided carries',
            '${sagging.momentKNm.toStringAsFixed(1)} kNm',
          ),
          engineLine(
            context,
            t,
            'Sagging: the line is asked for',
            '${sagging.demandKNm.toStringAsFixed(1)} kNm',
          ),
          engineLine(
            context,
            t,
            'Sagging: the steel it takes',
            '${sagging.asMm2.toStringAsFixed(0)} mm2',
          ),
          engineLine(
            context,
            t,
            'Sagging: carries the demand',
            sagging.carries ? tr('yes') : tr('no'),
          ),
          engineLine(
            context,
            t,
            'Hogging: the steel provided carries',
            '${hog.momentKNm.toStringAsFixed(1)} kNm',
          ),
          engineLine(
            context,
            t,
            'Hogging: the line is asked for',
            '${hog.demandKNm.toStringAsFixed(1)} kNm',
          ),
          engineLine(
            context,
            t,
            'Shear: the section carries at the design spacing',
            '${shearCapacity.toStringAsFixed(1)} kN',
          ),
          engineLine(
            context,
            t,
            'Shear: the line is asked for',
            '${l.design.shearKN.toStringAsFixed(1)} kN',
          ),
          engineLine(
            context,
            t,
            'Shear: the spacing the demand needs',
            spacingForDemand == null
                ? tr('over the ceiling of Eq 4-27')
                : '${spacingForDemand.toStringAsFixed(0)} mm',
          ),
          engineLine(
            context,
            t,
            'The section ceiling of Eq 4-27',
            '${shear.ceilingKN.toStringAsFixed(1)} kN',
          ),
        ],
      ),
    );
  }
}

/// A beam designed on the share of the panel it takes, in both directions.
///
/// `panelled_beams` is the lecture's method: the panel's load is split by
/// Grashoff's alpha and beta, each beam carries its share over its spacing, and
/// the moment is reduced by sin theta where theta comes from the spacing over
/// half the span. It is a method of its own and says so - 6-2-4 p.6-16 prints no
/// distribution coefficients and sends the panel to a yield-line analysis.
///
/// The two directions are designed together because the shares are a pair: a
/// beam designed on alpha alone is a beam whose panel was never balanced.
class PanelledBeamsCard extends StatefulWidget {
  const PanelledBeamsCard({super.key, this.fcu, this.fy});

  final double? fcu, fy;

  @override
  State<PanelledBeamsCard> createState() => _PanelledBeamsCardState();
}

class _PanelledBeamsCardState extends State<PanelledBeamsCard> {
  late final List<EngineField> _fields = <EngineField>[
    EngineField('pb_w', 'Design load on the panel', 'kN/m2'),
    EngineField('pb_long', 'Long span of the panel', 'm', '5'),
    EngineField('pb_short', 'Short span of the panel', 'm', '4'),
    EngineField('pb_ts', 'Slab thickness', 'mm', '140'),
    EngineField('pb_bw', 'Beam width', 'mm', '250'),
    EngineField('pb_h', 'Beam depth', 'mm', '600'),
    EngineField('pb_cover', 'Cover to the link', 'mm', '25'),
    EngineField('pb_bar', 'Main bar diameter', 'mm', '16'),
    EngineField(
      'pb_fcu',
      'Concrete grade f_cu',
      'N/mm2',
      widget.fcu == null ? '' : widget.fcu!.toStringAsFixed(0),
    ),
    EngineField(
      'pb_fy',
      'Steel grade f_y',
      'N/mm2',
      widget.fy == null ? '' : widget.fy!.toStringAsFixed(0),
    ),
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
    final double? w = _at('pb_w');
    final double? lLong = _at('pb_long');
    final double? lShort = _at('pb_short');
    final double? slabTs = _at('pb_ts');
    final double? bw = _at('pb_bw');
    final double? h = _at('pb_h');
    final double? cover = _at('pb_cover');
    final double? bar = _at('pb_bar');
    final double? fcu = _at('pb_fcu');
    final double? fy = _at('pb_fy');
    final bool ready =
        w != null &&
        lLong != null &&
        lShort != null &&
        slabTs != null &&
        bw != null &&
        h != null &&
        cover != null &&
        bar != null &&
        fcu != null &&
        fy != null &&
        lLong > 0 &&
        lShort > 0;

    final PanelledShares? shares = (lLong == null || lShort == null)
        ? null
        : panelledShares(longSpanM: lLong, shortSpanM: lShort);

    PanelledBeamDesign? design(
      double share,
      double span,
      double spacing,
      double other,
    ) => panelledBeamFor(
      wAverageKnm2: w!,
      share: share,
      spacingM: spacing,
      spanM: span,
      otherSpacingM: other,
      slabThicknessMm: slabTs!,
      beamWidthMm: bw!,
      beamDepthMm: h!,
      coverMm: cover!,
      barMm: bar!,
      fcu: fcu!,
      fy: fy!,
    );

    // The beams spanning the short direction take alpha and are spaced by the
    // long span; the long direction takes beta and is spaced by the short one.
    final PanelledBeamDesign? shortWay = (ready && shares != null)
        ? design(shares.alpha, lShort, lLong, lShort)
        : null;
    final PanelledBeamDesign? longWay = (ready && shares != null)
        ? design(shares.beta, lLong, lShort, lLong)
        : null;

    Widget one(String title, PanelledBeamDesign? d) {
      if (d == null) {
        return Text(
          '$title: ${tr('not computed')}',
          style: ts(context, size: 12, color: t.amber),
        );
      }
      if (d.refused) {
        return Text(
          '$title: ${tr(d.refusal!)}',
          style: ts(context, size: 12, color: t.rose),
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 2),
            child: Text(
              title,
              style: ts(context, size: 12.5, weight: FontWeight.w700),
            ),
          ),
          engineLine(
            context,
            t,
            'The share it takes',
            d.share.toStringAsFixed(4),
          ),
          engineLine(
            context,
            t,
            'The line load on it',
            '${d.lineLoadKNm.toStringAsFixed(2)} kN/m',
          ),
          engineLine(
            context,
            t,
            'The design moment',
            '${d.designMomentKNm.toStringAsFixed(1)} kNm',
          ),
          engineLine(
            context,
            t,
            'The steel it needs',
            '${d.asMm2.toStringAsFixed(0)} mm2',
          ),
          engineLine(
            context,
            t,
            'The bars drawn',
            '${d.bars} × ${d.barMm.toStringAsFixed(0)} in ${d.layers}',
          ),
          engineLine(
            context,
            t,
            'Stirrup spacing',
            '${d.stirrupSpacingMm.toStringAsFixed(0)} mm',
          ),
          engineLine(
            context,
            t,
            'Shear on the line',
            '${d.shearKN.toStringAsFixed(1)} kN',
          ),
        ],
      );
    }

    return SectionCard(
      title: tr('Panelled beams'),
      subtitle: tr('the panel load split by Grashoff, a method of its own'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (final EngineField f in _fields)
            engineFieldRow(context, t, f, onChanged: () => setState(() {})),
          const SizedBox(height: 8),
          if (shares == null)
            Text(
              tr('a field the calculation needs is empty'),
              style: ts(context, size: 12, color: t.amber),
            )
          else ...<Widget>[
            engineLine(
              context,
              t,
              'Span ratio',
              shares.spanRatio.toStringAsFixed(3),
            ),
            engineLine(
              context,
              t,
              'The share of the short direction',
              shares.alpha.toStringAsFixed(4),
            ),
            engineLine(
              context,
              t,
              'The share of the long direction',
              shares.beta.toStringAsFixed(4),
            ),
            Padding(
              padding: const EdgeInsets.only(left: 2, bottom: 4),
              child: Text(
                tr(shares.basis),
                style: ts(context, size: 10.5, color: t.faint),
              ),
            ),
            one(tr('The beams spanning the short direction'), shortWay),
            one(tr('The beams spanning the long direction'), longWay),
          ],
        ],
      ),
    );
  }
}

/// A strut-and-tie design of one discontinuity: the strut, the tie and the node,
/// each against its own capacity from 6-11.
///
/// It is a calculation of its own and says so: the model holds a beam line, not
/// a corbel, a deep beam or a pile cap's node, and the geometry of a D-region is
/// the engineer's to fix. The three demands are typed and may be left empty, and
/// then the rows say not computed rather than passing.
class StrutAndTieCard extends StatefulWidget {
  const StrutAndTieCard({super.key, this.fcu});

  final double? fcu;

  @override
  State<StrutAndTieCard> createState() => _StrutAndTieCardState();
}

class _StrutAndTieCardState extends State<StrutAndTieCard> {
  late final List<EngineField> _fields = <EngineField>[
    EngineField(
      'st_fcu',
      'Concrete grade f_cu',
      'N/mm2',
      widget.fcu == null ? '' : widget.fcu!.toStringAsFixed(0),
    ),
    EngineField('st_shape', 'Strut shape, 1 to 5', '', '1'),
    EngineField('st_ac', 'Area of the strut at its end', 'mm2'),
    EngineField('st_node', 'Node type, 1 to 4', '', '1'),
    EngineField('st_acn', 'Area of the node perpendicular to the strut', 'mm2'),
    EngineField('st_as', 'Bars parallel to the strut', 'mm2', '0'),
    EngineField('st_ast', 'Tie steel', 'mm2', '0'),
    EngineField('st_angle', 'Strut angle to the member axis', 'deg'),
    EngineField('st_ds', 'Strut demand', 'kN'),
    EngineField('st_dt', 'Tie demand', 'kN'),
    EngineField('st_dn', 'Node demand', 'kN'),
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
    final double? fcu = _at('st_fcu');
    final double? shape = _at('st_shape');
    final double? ac = _at('st_ac');
    final double? node = _at('st_node');
    final double? acn = _at('st_acn');
    final double? as = _at('st_as');
    final double? ast = _at('st_ast');
    final double? angle = _at('st_angle');
    final double? ds = _at('st_ds');
    final double? dt = _at('st_dt');
    final double? dn = _at('st_dn');

    final bool ready =
        fcu != null && shape != null && ac != null && node != null && acn != null;

    final StrutAndTieResult? r = ready
        ? designStrutAndTie(
            StrutAndTieInput(
              fcuNPerMm2: fcu,
              shape: StrutShape.values[
                  (shape.round().clamp(1, StrutShape.values.length)) - 1],
              strutAreaMm2: ac,
              nodeType: NodeType.values[
                  (node.round().clamp(1, NodeType.values.length)) - 1],
              nodeAreaMm2: acn,
              strutLongitudinalSteelMm2: as ?? 0,
              tieSteelMm2: ast ?? 0,
              strutAngleDeg: angle,
              strutDemandN: ds == null ? null : ds * 1000,
              tieDemandN: dt == null ? null : dt * 1000,
              nodeDemandN: dn == null ? null : dn * 1000,
            ),
          )
        : null;

    return SectionCard(
      title: tr('Strut and tie'),
      subtitle: tr('one discontinuity, a calculation of its own, cl 6-11'),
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
              'The strut capacity',
              '${(r.strutCapacityN / 1000).toStringAsFixed(1)} kN',
            ),
            engineLine(
              context,
              t,
              'The tie capacity',
              '${(r.tieCapacityN / 1000).toStringAsFixed(1)} kN',
            ),
            engineLine(
              context,
              t,
              'The node capacity',
              '${(r.nodeCapacityN / 1000).toStringAsFixed(1)} kN',
            ),
            for (final Check c in r.checks) engineCheckRow(context, t, c),
          ],
        ],
      ),
    );
  }
}

/// The torsion of one line, from the torque the project holds for it.
///
/// `torsion_input` is the project's own reader and writer for a line's torque,
/// and it keeps null and zero apart: nobody entered a torque, or the torque is
/// zero. `torsionForLine` then designs it on the section the beam page already
/// has, so the torque the beam is designed for is the torque the schedule hears
/// about.
class TorsionCard extends StatelessWidget {
  const TorsionCard({super.key, this.line, this.beamLine});

  final BeamLineDesign? line;
  final BeamLine? beamLine;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final Project? project = context.app.project;
    final BeamLineDesign? l = line;
    final BeamLine? b = beamLine;
    final BeamTorsionInput? input = (project == null || b == null)
        ? null
        : readBeamTorsion(project, b.plainName);
    final TorsionDesign? design = (l == null || b == null)
        ? null
        : torsionForLine(lineDesign: l, line: b, input: input);

    return SectionCard(
      title: tr('Torsion on the first line'),
      subtitle: tr('the torque the project holds, and what it designs'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          engineLine(
            context,
            t,
            'The project holds a torque for this line',
            input == null ? tr('no') : tr('yes'),
          ),
          if (input != null)
            engineLine(
              context,
              t,
              'The torque',
              '${input.tKNm.toStringAsFixed(2)} kNm',
            ),
          if (input != null)
            engineLine(
              context,
              t,
              'Its type',
              input.type?.name ?? tr('not stated'),
            ),
          if (design == null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                input == null
                    ? tr('no torque is entered for this line, so no torsion is designed')
                    : tr('the torsion is not computed'),
                style: ts(context, size: 12, color: t.amber),
              ),
            )
          else ...<Widget>[
            engineLine(context, t, 'The verdict', design.verdict),
            Padding(
              padding: const EdgeInsets.only(top: 2, bottom: 4),
              child: Text(
                tr(design.reason),
                style: ts(context, size: 10.5, color: t.faint),
              ),
            ),
            for (final TorsionQuantity q in design.quantities)
              engineLine(
                context,
                t,
                q.name,
                '${q.value.toStringAsFixed(q.decimals)} ${q.unit}',
              ),
          ],
        ],
      ),
    );
  }
}
