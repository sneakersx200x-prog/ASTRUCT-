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
import '../../engine/design/model/building_model.dart';
import '../../engine/input/tools/slab_ribbed_two_way_tables.dart';
import '../../engine/design/slab/slab_panel_continuity.dart';
import '../../engine/design/slab/ribbed_slab.dart';
import '../../engine/design/slab/slab_schedule.dart';
import '../../engine/design/slab/slab_self_weight.dart';
import '../../engine/design/slab/slab_two_way.dart';
import '../../engine/design/slab/slab_top_mesh.dart';
import '../../l10n/l10n.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/engine_card.dart';
import '../../widgets/section_card.dart';
import '../../state/app_state.dart';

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
              '${r.deltaIncrementalMm?.toStringAsFixed(1) ?? tr('not computed')} mm',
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

/// A solid two-way panel designed on its own: the thickness path of 6-2-1, the
/// moments of 4-3-1-3-2 and the steel in both directions.
///
/// `designTwoWaySolid` is the design; the card only carries the inputs to it and
/// prints what came back. The thickness is a route with conditions and not one
/// formula, so the card prints which route was taken - a panel sized on the
/// fallback ratio and one sized on Eq 4-82 are two different designs with the
/// same number on them.
class SlabTwoWayCard extends StatefulWidget {
  const SlabTwoWayCard({super.key, this.fcu, this.fy, this.model});

  final double? fcu, fy;

  /// The open project's building, when the page has one: the panel's continuity
  /// is read from the panels beside it, not typed. A panel in the middle of a
  /// floor and one on the edge of the building are two designs, and the sheet's
  /// own 1 and 1 was one project's panel applied to all of them.
  final BuildingModel? model;

  @override
  State<SlabTwoWayCard> createState() => _SlabTwoWayCardState();
}

class _SlabTwoWayCardState extends State<SlabTwoWayCard> {
  late final List<EngineField> _fields = <EngineField>[
    EngineField('tw_short', 'Short span of the panel', 'm', '4'),
    EngineField('tw_long', 'Long span of the panel', 'm', '5'),
    EngineField('tw_wu', 'Factored load on the panel', 'kN/m2'),
    EngineField('tw_wd', 'Dead load, unfactored', 'kN/m2', '6'),
    EngineField('tw_wl', 'Live load, unfactored', 'kN/m2', '3'),
    EngineField(
      'tw_fcu',
      'Concrete grade f_cu',
      'N/mm2',
      widget.fcu == null ? '' : widget.fcu!.toStringAsFixed(0),
    ),
    EngineField(
      'tw_fy',
      'Steel grade f_y',
      'N/mm2',
      widget.fy == null ? '' : widget.fy!.toStringAsFixed(0),
    ),
    EngineField('tw_cover', 'Cover', 'mm', '25'),
    EngineField('tw_bar', 'Bar diameter', 'mm', '12'),
    EngineField('tw_cs', 'Continuous edges on the short side', 'no.', '0'),
    EngineField('tw_cl', 'Continuous edges on the long side', 'no.', '0'),
    EngineField('tw_h', 'Adopted thickness, when he fixes it', 'mm'),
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
    final double? s = _at('tw_short');
    final double? l = _at('tw_long');
    final double? wu = _at('tw_wu');
    final double? wd = _at('tw_wd');
    final double? wl = _at('tw_wl');
    final double? fcu = _at('tw_fcu');
    final double? fy = _at('tw_fy');
    final double? cover = _at('tw_cover');
    final double? bar = _at('tw_bar');
    final double? cs = _at('tw_cs');
    final double? cl = _at('tw_cl');
    final double? h = _at('tw_h');

    final List<PanelNode> panels = widget.model?.panels ?? const <PanelNode>[];
    final PanelNode? firstPanel = panels.isEmpty ? null : panels.first;
    final ({int shortSide, int longSide})? continuity = firstPanel == null
        ? null
        : panelContinuity(firstPanel, panels);

    final bool ready =
        s != null &&
        l != null &&
        wu != null &&
        wd != null &&
        wl != null &&
        fcu != null &&
        fy != null &&
        cover != null &&
        bar != null &&
        cs != null &&
        cl != null &&
        s > 0 &&
        l > 0;

    final TwoWayDesign? d = ready
        ? designTwoWaySolid(
            shortSpan: s,
            longSpan: l,
            wuKnm2: wu,
            wDeadKnm2: wd,
            wLiveKnm2: wl,
            fcu: fcu,
            fy: fy,
            coverMm: cover,
            barMm: bar,
            shortContinuity: continuity?.shortSide ?? cs.round(),
            longContinuity: continuity?.longSide ?? cl.round(),
            thicknessOverrideMm: h,
          )
        : null;

    // The schedule is worked out once, and the rows and the total come out of
    // that one answer. Calling it twice in a build is not a performance note:
    // it lets the total be the sum of a schedule the page is not showing, and a
    // total that is not the sum of the rows above it is a wrong number, not a
    // rounding difference.
    final List<SlabScheduleRow> schedule =
        (d == null || fcu == null)
        ? const <SlabScheduleRow>[]
        : slabBarSchedule(d, fcu: fcu);
    final double scheduleKg = schedule.fold<double>(
      0,
      (double a, SlabScheduleRow r) => a + r.weightKg,
    );

    return SectionCard(
      title: tr('A solid two-way panel'),
      subtitle: tr('a calculation of its own, cl 4-3-1 and 6-2-1'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (final EngineField f in _fields)
            engineFieldRow(context, t, f, onChanged: () => setState(() {})),
          const SizedBox(height: 8),
          if (d == null)
            Text(
              tr('a field the calculation needs is empty'),
              style: ts(context, size: 12, color: t.amber),
            )
          else ...<Widget>[
            engineLine(
              context,
              t,
              'The panel is two-way',
              d.twoWay ? tr('yes') : tr('no'),
            ),
            engineLine(
              context,
              t,
              'Long over short',
              d.ratio.toStringAsFixed(3),
            ),
            engineLine(
              context,
              t,
              'The continuous edge ratio beta_p',
              d.betaP.toStringAsFixed(4),
            ),
            engineLine(
              context,
              t,
              'The thickness the route requires',
              '${d.thicknessPath.requiredMm.toStringAsFixed(0)} mm',
            ),
            engineLine(
              context,
              t,
              'The adopted thickness',
              '${d.thickness.toStringAsFixed(0)} mm',
            ),
            engineLine(
              context,
              t,
              'The route the thickness took',
              d.thicknessPath.route.name,
            ),
            engineLine(
              context,
              t,
              'Sagging moment, short direction',
              '${d.mPosShort.toStringAsFixed(2)} kNm/m',
            ),
            engineLine(
              context,
              t,
              'Hogging moment, short direction',
              '${d.mNegShort.toStringAsFixed(2)} kNm/m',
            ),
            engineLine(
              context,
              t,
              'Sagging moment, long direction',
              '${d.mPosLong.toStringAsFixed(2)} kNm/m',
            ),
            engineLine(
              context,
              t,
              'Hogging moment, long direction',
              '${d.mNegLong.toStringAsFixed(2)} kNm/m',
            ),
            engineLine(
              context,
              t,
              'Steel, short direction',
              '${d.asPosShort.toStringAsFixed(0)} / '
                  '${d.asNegShort.toStringAsFixed(0)} mm2/m',
            ),
            engineLine(
              context,
              t,
              'Steel, long direction',
              '${d.asPosLong.toStringAsFixed(0)} / '
                  '${d.asNegLong.toStringAsFixed(0)} mm2/m',
            ),
            if (continuity != null) ...<Widget>[
              engineLine(
                context,
                t,
                'Continuous edges read from the panels beside it, short',
                '${continuity.shortSide}',
              ),
              engineLine(
                context,
                t,
                'Continuous edges read from the panels beside it, long',
                '${continuity.longSide}',
              ),
            ],
            engineLine(
              context,
              t,
              'The minimum steel',
              '${d.asMinPerMetreMm2.toStringAsFixed(0)} mm2/m',
            ),
            // The schedule is the drawing counted mark by mark, from the same
            // design: the bars of this panel, their cut lengths and their
            // weight, and the total is the sum of these rows and nothing else.
            for (final SlabScheduleRow row in schedule)
              engineLine(
                context,
                t,
                'Bar ${row.mark}',
                row is SlabBarRow
                    ? '${row.number} × ${row.cutMm.toStringAsFixed(0)} mm · '
                          '${row.weightKg.toStringAsFixed(1)} kg'
                    : '${tr('not designed')} · '
                          '${(row as SlabNotDesignedRow).requiredMm2.toStringAsFixed(0)} mm2',
              ),
            engineLine(
              context,
              t,
              'The steel of the panel',
              '${scheduleKg.toStringAsFixed(1)} kg',
            ),
          ],
        ],
      ),
    );
  }
}

/// Which table a two-way ribbed panel's α and β come from, and what they are.
///
/// `ribbed_slab` decides the case first and the numbers second: a complete
/// compression flange with a live load over 5 kN/m2 goes to table (6-3), which
/// is the flat slab's minimum thickness table and carries no α/β at all. The
/// card prints the clause, the case in words, whether a table exists, and the
/// two coefficients when one does - a panel with no table is not a panel with
/// zero coefficients.
class RibbedSlabCard extends StatefulWidget {
  const RibbedSlabCard({super.key});

  @override
  State<RibbedSlabCard> createState() => _RibbedSlabCardState();
}

class _RibbedSlabCardState extends State<RibbedSlabCard> {
  final List<EngineField> _fields = <EngineField>[
    EngineField('rb_wl', 'Live load on the panel', 'kN/m2'),
    EngineField(
      'rb_flange',
      'Compression flange complete, 1 or 0',
      '',
      '1',
    ),
    EngineField('rb_r', 'Long span over short span', ''),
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
    final double? wl = _at('rb_wl');
    final double? flange = _at('rb_flange');
    final double? r = _at('rb_r');

    final RibbedTwoWayBranch? branch = (wl == null || flange == null)
        ? null
        : ribbedTwoWayBranch(
            liveLoadKnm2: wl,
            flangeComplete: flange.round() == 1,
          );
    final TwoWayAlphaBeta? ab = (branch == null || r == null)
        ? null
        : ribbedTwoWayAlphaBeta(
            r: r,
            liveLoadKnm2: wl!,
            flangeComplete: flange!.round() == 1,
          );

    return SectionCard(
      title: tr('A two-way ribbed panel'),
      subtitle: tr('which table, and what it gives, cl 6-2-2-3'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (final EngineField f in _fields)
            engineFieldRow(context, t, f, onChanged: () => setState(() {})),
          const SizedBox(height: 8),
          if (branch == null)
            Text(
              tr('a field the calculation needs is empty'),
              style: ts(context, size: 12, color: t.amber),
            )
          else ...<Widget>[
            engineLine(context, t, 'The clause', branch.clause),
            engineLine(context, t, 'The case', branch.caseInWords),
            engineLine(
              context,
              t,
              'The code prints a table for it',
              branch.hasTable ? tr('yes') : tr('no'),
            ),
            if (branch.refusal != null)
              Padding(
                padding: const EdgeInsets.only(top: 2, bottom: 4),
                child: Text(
                  tr(branch.refusal!),
                  style: ts(context, size: 11, color: t.rose),
                ),
              ),
            if (ab != null) ...<Widget>[
              engineLine(
                context,
                t,
                'alpha',
                ab.alpha.toStringAsFixed(4),
              ),
              engineLine(context, t, 'beta', ab.beta.toStringAsFixed(4)),
              engineLine(
                context,
                t,
                'Read between two printed rows',
                ab.interpolated ? tr('yes') : tr('no'),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
