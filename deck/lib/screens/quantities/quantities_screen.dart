// The concrete of the open building, part by part, from its own geometry.
//
// The measure is `concrete_quantities`: the slab and the beam parts come from
// the model's spans and the designed sections, and a part the project has not
// designed is named rather than counted as zero. A zero is a computed zero, and
// a total that hides an undsigned member is a total somebody prices.
//
// This page is not the results screen: it measures concrete and nothing else.
import 'package:flutter/material.dart';

import '../../engine/design/model/building_model.dart';
import '../../engine/design/quantities/concrete_quantities.dart';
import '../../engine/design/quantities/material_takeoff.dart';
import '../../engine/design/quantities/mix_design.dart';
import '../../engine/input/materials/material_tables.dart';
import '../../engine/input/materials/mix_inputs.dart';
import '../../engine/input/project/project.dart';
import '../../l10n/l10n.dart';
import '../../state/app_state.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/engine_card.dart';
import '../../widgets/section_card.dart';
import 'project_bill_cards.dart';

class QuantitiesScreen extends StatelessWidget {
  const QuantitiesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final AppState app = context.app;
    final Project? project = app.project;
    final BuildingModel? model = app.model;

    if (project == null) {
      return _card(context, t, tr('No project open'),
          tr('Open a project to measure it'));
    }
    if (model == null) {
      return _card(
        context,
        t,
        tr('Not computed'),
        '${tr('the project has no grid yet')}: '
            '${app.modelGaps.map(tr).join(' · ')}',
      );
    }

    final ConcreteQuantities q = ConcreteQuantities(<ConcretePart>[
      slabPart(model),
      beamPart(model, model.beamDepthPerLine),
    ]);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        SectionCard(
          title: tr('The concrete of the building'),
          subtitle: tr('measured from the model and the designed sections'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (final ConcretePart p in q.parts)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              tr(p.label),
                              style: ts(context, size: 13, weight: FontWeight.w600),
                            ),
                            Text(
                              p.designed ? p.source : tr(p.missing ?? ''),
                              style: ts(
                                context,
                                size: 10.5,
                                color: p.designed ? t.faint : t.amber,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        p.designed
                            ? '${p.volumeM3!.toStringAsFixed(2)} ${p.unit}'
                            : tr('not computed'),
                        style: ts(
                          context,
                          size: 13,
                          weight: FontWeight.w700,
                          color: p.designed ? null : t.amber,
                        ),
                      ),
                    ],
                  ),
                ),
              const Divider(height: 20),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      tr('The total of the parts that were designed'),
                      style: ts(context, size: 13, weight: FontWeight.w700),
                    ),
                  ),
                  Text(
                    '${q.totalM3.toStringAsFixed(2)} m3',
                    style: ts(context, size: 14, weight: FontWeight.w700),
                  ),
                ],
              ),
              if (q.notDesigned.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    '${tr('not designed')}: '
                    '${q.notDesigned.map((ConcretePart p) => tr(p.label)).join(' · ')}',
                    style: ts(context, size: 11.5, color: t.amber),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const MixDesignCard(),
        const SizedBox(height: 18),
        WallsOnModelCard(walls: context.app.walls),
        const SizedBox(height: 18),
        WallQuantitiesCard(inputs: context.app.wallInputs),
        const SizedBox(height: 18),
        MaterialsOnBoardCard(
          model: context.app.model,
          board: context.app.quantities,
          project: context.app.project,
        ),
        const SizedBox(height: 18),
        CostOnBoardCard(
          board: context.app.quantities,
          project: context.app.project,
        ),
      ],
    );
  }

  Widget _card(BuildContext context, AppTokens t, String title, String body) =>
      ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          SectionCard(
            title: title,
            child: Text(body, style: ts(context, size: 13, color: t.amber)),
          ),
        ],
      );
}

/// The concrete mix behind the volume: cement, sand, gravel and water per cubic
/// metre, from `mix_design`.
///
/// The fifteen numbers are the Mix sheet's own inputs and none of them is the
/// app's to assume: a mix computed on a default sand percentage is a mix for
/// another aggregate. Until they are typed the card prints what it waits on.
class MixDesignCard extends StatefulWidget {
  const MixDesignCard({super.key, this.fcuMpa});

  final double? fcuMpa;

  @override
  State<MixDesignCard> createState() => _MixDesignCardState();
}

class _MixDesignCardState extends State<MixDesignCard> {
  late final List<EngineField> _fields = <EngineField>[
    EngineField(
      'mx_fcu',
      'Characteristic cube strength f_cu',
      'MPa',
      widget.fcuMpa == null ? '' : widget.fcuMpa!.toStringAsFixed(0),
    ),
    EngineField('mx_slump', 'Slump class, 1 to 4', '', '2'),
    EngineField('mx_agg', 'Maximum aggregate size', 'mm', '20'),
    EngineField('mx_s', 'Standard deviation s', 'MPa'),
    EngineField('mx_sand', 'Sand as a percentage of the aggregate', '%'),
    EngineField('mx_cmin', 'Minimum cement content', 'kg/m3'),
    EngineField('mx_sgc', 'Specific gravity of the cement', ''),
    EngineField('mx_sgs', 'Specific gravity of the sand', ''),
    EngineField('mx_sgg', 'Specific gravity of the gravel', ''),
    EngineField('mx_bs', 'Bulk density of the sand', 'kg/m3'),
    EngineField('mx_bg', 'Bulk density of the gravel', 'kg/m3'),
    EngineField('mx_air', 'Entrapped air', '%'),
    EngineField('mx_k', 'The k of f_cm = f_cu + k s', ''),
    EngineField('mx_wc', 'Durability ceiling on w/c', ''),
    EngineField('mx_adm', 'Admixture as a percentage of the cement', '%'),
  ];

  /// The volumes the material bill multiplies. They are typed because their
  /// own sources - the walls' rows - have no reader yet, and a volume taken from
  /// a screen nobody opens is a volume nobody checked.
  final List<EngineField> _takeoff = <EngineField>[
    EngineField('tk_conc', 'Concrete volume, including its waste', 'm3'),
    EngineField('tk_mort', 'Mortar inside the brickwork', 'm3'),
    EngineField('tk_plast', 'Plaster, wet', 'm3'),
    EngineField('tk_floor', 'Bedding mortar under the floor tiles', 'm3'),
    EngineField('tk_sfill', 'Sand under the floor slabs', 'm3'),
    EngineField('tk_wext', 'External walls', 'm3'),
    EngineField('tk_wint', 'Internal walls', 'm3'),
    EngineField('tk_mm', 'Masonry mortar, 1:3 = 1, 1:4 = 2, 1:6 = 3', '', '2'),
    EngineField('tk_pm', 'Plaster mortar, 1:3 = 1, 1:4 = 2, 1:6 = 3', '', '2'),
    EngineField('tk_eb', 'External brick, 1 to 3', '', '1'),
    EngineField('tk_ib', 'Internal brick, 1 to 3', '', '1'),
  ];

  @override
  void dispose() {
    for (final EngineField f in <EngineField>[..._fields, ..._takeoff]) {
      f.c.dispose();
    }
    super.dispose();
  }

  double? _at(String key) =>
      <EngineField>[..._fields, ..._takeoff]
          .firstWhere((EngineField f) => f.key == key)
          .value;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final double? fcu = _at('mx_fcu');
    final double? slump = _at('mx_slump');
    final double? agg = _at('mx_agg');
    final double? s = _at('mx_s');
    final double? sand = _at('mx_sand');
    final double? cmin = _at('mx_cmin');
    final double? sgc = _at('mx_sgc');
    final double? sgs = _at('mx_sgs');
    final double? sgg = _at('mx_sgg');
    final double? bs = _at('mx_bs');
    final double? bg = _at('mx_bg');
    final double? air = _at('mx_air');
    final double? k = _at('mx_k');
    final double? wc = _at('mx_wc');
    final double? adm = _at('mx_adm');

    final List<String> missing = <String>[
      if (fcu == null) 'Characteristic cube strength f_cu',
      if (slump == null) 'Slump class, 1 to 4',
      if (agg == null) 'Maximum aggregate size',
      if (s == null) 'Standard deviation s',
      if (sand == null) 'Sand as a percentage of the aggregate',
      if (cmin == null) 'Minimum cement content',
      if (sgc == null) 'Specific gravity of the cement',
      if (sgs == null) 'Specific gravity of the sand',
      if (sgg == null) 'Specific gravity of the gravel',
      if (bs == null) 'Bulk density of the sand',
      if (bg == null) 'Bulk density of the gravel',
      if (air == null) 'Entrapped air',
      if (k == null) 'The k of f_cm = f_cu + k s',
      if (wc == null) 'Durability ceiling on w/c',
      if (adm == null) 'Admixture as a percentage of the cement',
    ];

    final int? slumpIndex = slump == null ? null : slump.round().clamp(1, 4) - 1;
    final MixDesign? mix = missing.isEmpty
        ? MixDesign.compute(
            MixInputs(
              fcuMpa: fcu!,
              slump: SlumpClass.values[slumpIndex!],
              maxAggregateMm: agg!,
              stdDeviationMpa: s!,
              sandPercent: sand!,
              minCementKgM3: cmin!,
              sgCement: sgc!,
              sgSand: sgs!,
              sgGravel: sgg!,
              sandBulkKgM3: bs!,
              gravelBulkKgM3: bg!,
              airPercent: air!,
              k: k!,
              maxWaterCement: wc!,
              admixturePercent: adm!,
            ),
          )
        : null;

    final List<String> takeoffMissing = <String>[
      if (_at('tk_conc') == null) 'Concrete volume, including its waste',
      if (_at('tk_mort') == null) 'Mortar inside the brickwork',
      if (_at('tk_plast') == null) 'Plaster, wet',
      if (_at('tk_floor') == null) 'Bedding mortar under the floor tiles',
      if (_at('tk_sfill') == null) 'Sand under the floor slabs',
      if (_at('tk_wext') == null) 'External walls',
      if (_at('tk_wint') == null) 'Internal walls',
    ];
    final MaterialTakeoff? takeoff = (mix == null || takeoffMissing.isNotEmpty)
        ? null
        : MaterialTakeoff.compute(
            MaterialTakeoffInputs(
              mix: mix,
              concreteVolumeM3: _at('tk_conc')!,
              mortarVolumeM3: _at('tk_mort')!,
              plasterVolumeM3: _at('tk_plast')!,
              floorMortarVolumeM3: _at('tk_floor')!,
              sandFillVolumeM3: _at('tk_sfill')!,
              externalWallVolumeM3: _at('tk_wext')!,
              internalWallVolumeM3: _at('tk_wint')!,
              masonryMortar: MortarMix.all[
                  ((_at('tk_mm') ?? 2).round().clamp(1, MortarMix.all.length)) - 1],
              plasterMortar: MortarMix.all[
                  ((_at('tk_pm') ?? 2).round().clamp(1, MortarMix.all.length)) - 1],
              externalBrick: BrickType.all[
                  ((_at('tk_eb') ?? 1).round().clamp(1, BrickType.all.length)) - 1],
              internalBrick: BrickType.all[
                  ((_at('tk_ib') ?? 1).round().clamp(1, BrickType.all.length)) - 1],
            ),
          );

    return SectionCard(
      title: tr('The concrete mix'),
      subtitle: tr('per cubic metre, from the Mix sheet'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (final EngineField f in _fields)
            engineFieldRow(context, t, f, onChanged: () => setState(() {})),
          const SizedBox(height: 8),
          if (mix == null)
            Text(
              '${tr('not computed')}: ${missing.map(tr).join(' · ')}',
              style: ts(context, size: 12, color: t.amber),
            )
          else ...<Widget>[
            engineLine(
              context,
              t,
              'The mean strength',
              '${mix.meanStrengthMpa.toStringAsFixed(1)} MPa',
            ),
            engineLine(
              context,
              t,
              'The water to cement ratio',
              mix.waterCementRatio.toStringAsFixed(3),
            ),
            engineLine(
              context,
              t,
              'The water',
              '${mix.waterKgM3.toStringAsFixed(0)} kg/m3',
            ),
            engineLine(
              context,
              t,
              'The cement',
              '${mix.cementKgM3.toStringAsFixed(0)} kg/m3',
            ),
            engineLine(
              context,
              t,
              'The sand',
              '${mix.sandKgM3.toStringAsFixed(0)} kg/m3',
            ),
            engineLine(
              context,
              t,
              'The gravel',
              '${mix.gravelKgM3.toStringAsFixed(0)} kg/m3',
            ),
            engineLine(
              context,
              t,
              'The cement bags in a cubic metre',
              mix.bagsPerM3.toStringAsFixed(2),
            ),
            const Divider(height: 20),
            for (final EngineField f in _takeoff)
              engineFieldRow(context, t, f, onChanged: () => setState(() {})),
            const SizedBox(height: 8),
            if (takeoff == null)
              Text(
                '${tr('the material bill is not computed')}: '
                '${takeoffMissing.map(tr).join(' · ')}',
                style: ts(context, size: 12, color: t.amber),
              )
            else ...<Widget>[
              engineLine(
                context,
                t,
                'Cement in the concrete',
                '${takeoff.cementConcreteT.toStringAsFixed(2)} t',
              ),
              engineLine(
                context,
                t,
                'Cement in the masonry and the plaster',
                '${(takeoff.cementMasonryT + takeoff.cementPlasterT).toStringAsFixed(2)} t',
              ),
              engineLine(
                context,
                t,
                'The cement bags',
                takeoff.cementBags.toStringAsFixed(0),
              ),
              engineLine(
                context,
                t,
                'The sand',
                '${takeoff.sandTotalM3.toStringAsFixed(2)} m3',
              ),
              engineLine(
                context,
                t,
                'The gravel',
                '${takeoff.gravelM3.toStringAsFixed(2)} m3',
              ),
              engineLine(
                context,
                t,
                'The water',
                '${takeoff.waterM3.toStringAsFixed(2)} m3',
              ),
              engineLine(
                context,
                t,
                'The bricks',
                takeoff.bricksTotal.toStringAsFixed(0),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
