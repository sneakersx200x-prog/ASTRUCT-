// The columns screen: every column of the open project, designed by the column
// engine from the project's own grades, floors and effective-length factor.
//
// It is not a calculator and it holds no numbers of its own. The design is
// `modelColumnDesign(model, config)`, the config is read from the project, and a
// value the project does not hold stops the design with the sentence that names
// it rather than being filled in with a default. The three states are printed
// apart, as on the footings page:
//   the design did not run - the sentence that says which input stopped it;
//   columns the frame never reached - named, not designed on a zero moment;
//   rows - one per column group, each carrying its own section and steel.
import 'package:flutter/material.dart';

import '../../engine/design/column/column_engine.dart';
import '../../engine/design/column/column_seismic_detail.dart';
import 'column_extras.dart';
import '../../engine/design/column/effective_length.dart';
import '../../engine/design/model/building_model.dart';
import '../../engine/input/project/project.dart';
import '../../engine/input/project/project_inputs.dart';
import '../../engine/input/project/seismic_inputs.dart';
import '../../engine/input/project/seismic_project.dart';
import '../../l10n/l10n.dart';
import '../../state/app_state.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/section_card.dart';

class ColumnsScreen extends StatelessWidget {
  const ColumnsScreen({super.key, this.design, this.gaps});

  /// The design, when a test gives it. Null builds it from the open project.
  final ColumnsDesign? design;

  /// The model inputs the project is missing, when a test gives them.
  final List<String>? gaps;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final AppState app = context.app;
    final Project? project = app.project;
    final BuildingModel? model = app.model;
    final List<String> missing = gaps ?? app.modelGaps;

    if (project == null) {
      return _card(context, t, tr('No project open'),
          tr('Open a project to see its columns'));
    }
    if (model == null) {
      return _card(
        context,
        t,
        tr('Not computed'),
        '${tr('the project has no grid yet')}: ${missing.map(tr).join(' · ')}',
      );
    }

    final ProjectInputs inputs = ProjectInputs(
      project: project,
      beamWidthMm: model.beamWidthM * 1000,
      columnLeastDimensionMm: model.columnSideM * 1000,
    );
    final MaterialsReadiness grades = materialsReadiness(inputs);
    final double? ke = columnKeManual(inputs);

    final List<double>? heights = model.storeyHeights;
    final double hGround = heights != null && heights.isNotEmpty
        ? heights.first
        : model.storeyHeightM;
    final double hTypical = heights != null && heights.length > 1
        ? heights[1]
        : model.storeyHeightM;
    final double deepestBeamMm = model.beamDepthPerLine.isEmpty
        ? 0
        : model.beamDepthPerLine.values.reduce((double a, double b) => a > b ? a : b) * 1000;

    final ColumnsConfig config = ColumnsConfig(
      fcu: grades.fcu,
      fy: grades.fy,
      keManual: ke,
      coverMm: coverInputs(inputs).columnMm,
      nFloors: model.floors,
      hGroundM: hGround,
      hTypicalM: hTypical,
      beamMaxDepthMm: deepestBeamMm,
    );
    final ColumnsDesign result = design ?? modelColumnDesign(model, config);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        SectionCard(
          title: tr('The columns'),
          subtitle: '${model.floors} ${tr('floors')} · '
              '${result.byLocation.where((List<ColumnGroupResult> l) => l.isNotEmpty).length} '
              '${tr('columns')}',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _line(context, t, tr('Concrete fcu'), grades.fcu == null ? tr('not entered') : '${grades.fcu} MPa'),
              _line(context, t, tr('Steel fy'), grades.fy == null ? tr('not entered') : '${grades.fy} MPa'),
              _line(
                context,
                t,
                tr('Effective length factor ke'),
                ke == null ? tr('from the end-case tables') : ke.toStringAsFixed(2),
              ),
            ],
          ),
        ),
        if (config.keMark != null) ...<Widget>[
          const SizedBox(height: 14),
          _card(context, t, tr('Review'), tr(config.keMark!)),
        ],
        if (result.effectiveLengthRefused) ...<Widget>[
          const SizedBox(height: 14),
          _card(
            context,
            t,
            tr('Not computed'),
            tr(config.effectiveLength.refusalKey ??
                kEffectiveLengthUnstated),
          ),
        ],
        if (result.unanalysed.isNotEmpty) ...<Widget>[
          const SizedBox(height: 14),
          _card(
            context,
            t,
            tr('No design for these columns'),
            '${tr('the frame analysis did not reach them')}: '
                '${result.unanalysed.join(' · ')}',
          ),
        ],
        if (result.groups.isNotEmpty) ...<Widget>[
          const SizedBox(height: 14),
          SectionCard(
            title: tr('The design'),
            subtitle: '${result.groups.length}',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _header(context, t),
                for (final ColumnGroupResult g in result.groups) _row(context, t, g),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SectionCard(
            title: tr('Totals'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _line(context, t, tr('Concrete'), '${result.concreteM3.toStringAsFixed(2)} m³'),
                _line(context, t, tr('Steel'), '${result.steelT.toStringAsFixed(3)} t'),
              ],
            ),
          ),
        ],
        if (result.groups.isNotEmpty) ...<Widget>[
          const SizedBox(height: 14),
          _seismic(context, t, project, grades, result.groups.first),
        ],
        if (result.groups.isNotEmpty) ...<Widget>[
          const SizedBox(height: 14),
          BiaxialCard(
            groups: result.groups,
            fcu: grades.fcu,
            fy: grades.fy,
            coverMm: config.coverMm,
          ),
          const SizedBox(height: 14),
          CircularColumnCard(
            fcu: grades.fcu,
            fy: grades.fy,
            coverMm: config.coverMm,
            clearHeightMm: result.groups.first.clearHeightM * 1000,
            puKn: result.groups.first.puKN,
            mxKnm: result.groups.first.mdXKNm,
            myKnm: result.groups.first.mdYKNm,
          ),
        ],
      ],
    );
  }

  /// The seismic detailing of the first group, from the project's own seismic
  /// input. A project that has not stated a frame gets the engine's own
  /// sentence saying so, not a silent block of ordinary stirrups.
  Widget _seismic(
    BuildContext context,
    AppTokens t,
    Project project,
    MaterialsReadiness grades,
    ColumnGroupResult g,
  ) {
    final SeismicInput? seis = decodeSeismicInput(
      project.value<String>(kSeismicModule, kSeismicInputKey),
    );
    final ColumnSeismicDetail detail = columnSeismicDetail(
      seismic: seis == null
          ? null
          : seis.system == StructuralSystem.momentFrames,
      grade: seis?.ductility,
      bMm: g.bMm,
      hMm: g.hMm,
      clearHeightMm: g.clearHeightM * 1000,
      barDiaMm: g.barDiaMm,
      stirrupDiaMm: g.stirrupDiaMm,
      fyMpa: grades.fy ?? 0,
      fcuMpa: grades.fcu ?? 0,
      puKN: g.puKN,
      barsOnFaceB: g.barsPerFaceB,
      barsOnFaceH: g.barsPerFaceH,
      tieEndMm: g.stirrupEndMm,
      tieMidMm: g.stirrupMidMm,
      confineLengthMm: g.confineLengthMm,
    );
    return SectionCard(
      title: tr('Seismic detailing'),
      subtitle: detail.standsAs ?? detail.heading,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(detail.heading, style: ts(context, size: 12.5, weight: FontWeight.w600)),
          if (detail.note.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(detail.note, style: ts(context, size: 11.5, color: t.muted)),
            ),
          for (final ColumnSeismicRow r in detail.rows)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    flex: 4,
                    child: Text(r.requirement, style: ts(context, size: 12)),
                  ),
                  Expanded(
                    flex: 3,
                    child: Text(r.measured, style: ts(context, size: 12, weight: FontWeight.w600)),
                  ),
                  Expanded(
                    flex: 3,
                    child: Text(r.source, style: ts(context, size: 10, color: t.faint)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _card(BuildContext context, AppTokens t, String title, String body) => SectionCard(
        title: title,
        child: Text(body, style: ts(context, size: 13, color: t.amber)),
      );

  Widget _line(BuildContext context, AppTokens t, String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: <Widget>[
            Expanded(child: Text(label, style: ts(context, size: 13))),
            Flexible(
              child: Text(
                value,
                style: ts(context, size: 13, weight: FontWeight.w600),
              ),
            ),
          ],
        ),
      );

  Widget _header(BuildContext context, AppTokens t) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          children: <Widget>[
            for (final (String label, int flex) in <(String, int)>[
              ('Code', 3),
              ('Section', 4),
              ('As', 3),
              ('Pu', 3),
              ('Md', 3),
              ('Uti', 2),
            ])
              Expanded(
                flex: flex,
                child: Text(
                  tr(label),
                  style: ts(context, size: 10, color: t.faint, weight: FontWeight.w700),
                ),
              ),
          ],
        ),
      );

  Widget _row(BuildContext context, AppTokens t, ColumnGroupResult g) {
    final double util = g.axialUtil > g.bendingUtil ? g.axialUtil : g.bendingUtil;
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
                (g.code, 3),
                ('${g.bMm.toStringAsFixed(0)}×${g.hMm.toStringAsFixed(0)}', 4),
                (g.asProvidedMm2.toStringAsFixed(0), 3),
                (g.puKN.toStringAsFixed(0), 3),
                ('${g.mdXKNm.toStringAsFixed(0)}/${g.mdYKNm.toStringAsFixed(0)}', 3),
                (util.toStringAsFixed(2), 2),
              ])
                Expanded(
                  flex: flex,
                  child: Text(text, style: ts(context, size: 12)),
                ),
            ],
          ),
          if (g.keMark != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                tr(g.keMark!),
                style: ts(context, size: 10.5, color: t.amber),
              ),
            ),
        ],
      ),
    );
  }
}
