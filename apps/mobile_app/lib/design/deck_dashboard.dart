// The deck's dashboard: his page, on the app's own engine.
//
// The layout is the deck's - six tiles, the structural plan, the quantities
// ring, the elevation, the design checks and the quantity indicators - and not
// one number on it is typed here. Every card reads a value the app computed:
// the takeoff's board, the building model, the footing design, the bar schedule
// and the project's own inputs. A card whose engine did not answer prints the
// dash and says which input it is waiting for; there is no sample on this page.
//
// The page is not the app's home screen yet. It reads the open project, and a
// project is what makes its numbers real; until it has been looked at on his
// own building it stays a screen that can be opened, not the one the app starts
// on.
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../building_model.dart';
import '../cover_inputs.dart';
import '../footing_engine.dart';
import '../l10n.dart';
import '../materials/building_concrete.dart';
import '../materials/material_inputs.dart';
import '../materials/project_cost.dart';
import '../materials/quantity_board.dart';
import '../materials/steel_schedule.dart';
import '../bar_schedule.dart';
import 'dashboard_palette.dart';
import '../project_store.dart';
import 'deck_checks.dart';
import 'deck_donut.dart';
import 'deck_format.dart';
import 'deck_elevation.dart';
import 'deck_kpis.dart';
import 'deck_kpi_card.dart';
import 'deck_indicators.dart';
import 'deck_plan.dart';
import 'deck_shell.dart';
import 'results_board.dart';
import 'results_quantities.dart';
import 'system/tokens.dart';

/// Everything the page prints, read once from the engines.
///
/// Every field is nullable or empty when the app has nothing to answer with,
/// and the cards are built to carry that: [board] null means the six tiles
/// print the dash, [model] null means the plan and the elevation are not drawn,
/// and an empty check list carries the engine's own reason.
class DeckDashboardData {
  const DeckDashboardData({
    required this.projectName,
    this.board,
    this.model,
    this.plan = DeckPlan.none,
    this.donut = DeckDonut.none,
    this.elevation = DeckElevation.none,
    this.checks = DeckChecks.none,
    this.indicators = const <QuantityIndicator>[],
  });

  final String projectName;
  final QuantityBoard? board;
  final BuildingModel? model;
  final DeckPlan plan;
  final DeckDonut donut;
  final DeckElevation elevation;
  final DeckChecks checks;
  final List<QuantityIndicator> indicators;

  bool get hasProject => model != null;

  /// Read the open project.
  ///
  /// Nothing here runs on the app's default building: with no project open the
  /// model is null, and a null model is what every card reads as "not
  /// computed". The default model exists so the app can open a screen without
  /// crashing, not so a dashboard can show a building nobody entered.
  static DeckDashboardData read() {
    final AppState a = AppState.instance;
    final Project? project = a.project;
    if (project == null) {
      // The page keeps its shape with no project: the tiles print the dash, the
      // ring says which engine did not answer, and the indicators arrive with
      // their three rows uncomputed rather than with no rows at all. A card
      // that disappears reads as a card with nothing to say; the dash says
      // which number is missing.
      return DeckDashboardData(
        projectName: tr('Untitled project'),
        donut: DeckDonut.of(),
        checks: DeckChecks(
          rows: const <BoardCheck>[],
          whyEn: 'no project is open, so no check has run',
          whyAr: 'مفيش مشروع مفتوح، فمفيش فحص اشتغل',
        ),
        indicators: DeckIndicators.rows(),
      );
    }

    final BuildingModel model = a.model;
    final ProjectCost cost = projectCost();
    final QuantityBoard? board = cost.board;

    final FootingsDesign design = footingsForModel(
      model,
      config: footingsConfigFromAppState(),
      lateralCases: a.lateralCasesForFrame,
    );
    final List<FootingResult> footings = design.results;
    final double footingsConcrete = footings.fold<double>(
      0,
      (double sum, FootingResult r) => sum + r.concreteM3,
    );

    final BuildingConcreteParts parts = buildingConcreteParts(
      model,
      footingsConcreteM3: footingsConcrete,
    );

    // The bar schedule's own split by diameter: the rows the schedule prints,
    // summed by the bar they call. A refused set counts nothing, so the ring
    // says the schedule is not built rather than drawing an empty ring.
    Map<double, double>? steelByDiameter;
    final SteelScheduleInputs scheduleInputs =
        SteelScheduleInputs.fromAppState(model: model);
    if (scheduleInputs.materials.complete && scheduleInputs.loads != null) {
      final ScheduleSet set = buildScheduleSet(scheduleInputs);
      if (!set.refused) {
        final Map<double, double> byDiameter = <double, double>{};
        for (final ElementSchedule e in set.building) {
          for (final BarScheduleRow r in e.rows) {
            if (!r.counted || r.diameterMm <= 0) continue;
            byDiameter[r.diameterMm] =
                (byDiameter[r.diameterMm] ?? 0) + r.weightKg;
          }
        }
        steelByDiameter = byDiameter;
      }
    }

    final CoverInputs covers = coverInputsFromAppState();
    final MaterialInputs materials = MaterialInputs.of(project);

    final double builtAreaM2 = model.planAreaM2 * model.floors;

    return DeckDashboardData(
      projectName: project.name,
      board: board,
      model: model,
      plan: DeckPlan.of(model),
      donut: DeckDonut.of(
        board: board,
        parts: parts,
        steelByDiameter: steelByDiameter,
      ),
      elevation: DeckElevation.of(
        model: model,
        footings: design.refusal == null ? footings : null,
      ),
      checks: DeckChecks.of(
        slabMm: model.slabThicknessM * 1000,
        slabMinMm: covers.slabMinimumThicknessMm,
        fireHours: covers.fireHours,
        cementKgM3: board?.mix?.cementKgM3,
        minCementKgM3: materials.mix.minCementKgM3,
        footings: design.refusal == null ? footings : null,
        footingsRefusal: design.refusal,
      ),
      indicators: DeckIndicators.rows(
        concreteM3: board?.concreteM3,
        steelKg: board?.steelKg,
        builtAreaM2: board?.builtAreaM2,
        builtVolumeM3: builtAreaM2 * model.storeyHeightM,
      ),
    );
  }
}

/// The page.
class DeckDashboardScreen extends StatefulWidget {
  const DeckDashboardScreen({super.key, this.data});

  /// Null reads the open project on the first build; a test hands its own.
  final DeckDashboardData? data;

  @override
  State<DeckDashboardScreen> createState() => _DeckDashboardScreenState();
}

class _DeckDashboardScreenState extends State<DeckDashboardScreen> {
  DeckDashboardData? _data;
  int _key = 0;

  /// The page's numbers, read once per set of values.
  ///
  /// The footings design and the bar schedule are the two expensive calls on
  /// this page, and a rebuild - a theme, a language, a scroll - must not pay
  /// them again. A value written into the project bumps `valueRevision`, which
  /// is the key: the page follows an input the moment it changes, and pays
  /// nothing when nothing changed.
  DeckDashboardData _dataFor() {
    final DeckDashboardData? fixed = widget.data;
    if (fixed != null) return fixed;
    final int key = Object.hash(
      AppState.instance.valueRevision.value,
      AppState.instance.revision.value,
    );
    if (_data == null || _key != key) {
      _data = DeckDashboardData.read();
      _key = key;
    }
    return _data!;
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: AppState.instance.valueRevision,
      builder: (BuildContext context, int value, Widget? child) => _page(_dataFor()),
    );
  }

  Widget _page(DeckDashboardData data) {
    final Palette p = Palette.of(Theme.of(context).brightness);
    final bool ar = isArabic;

    return DeckShell(
      title: ar ? 'الداشبورد' : 'Dashboard',
      subtitle: data.projectName,
      current: DeckPlace.dashboard,
      arabic: ar,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints box) {
          final bool wide = box.maxWidth >= 720;
          final List<DeckKpi> kpis = deckKpis(data.board, isAr: ar);
          final Widget tiles = _KpiGrid(kpis: kpis, isAr: ar, columns: wide ? 3 : 2);

          final Widget plan = DeckPlanCard(plan: data.plan, isAr: ar);
          final Widget donut = DeckDonutCard(donut: data.donut, isAr: ar);
          final Widget elevation = DeckElevationCard(
            elevation: data.elevation,
            isAr: ar,
          );
          final Widget checks = DeckChecksCard(checks: data.checks, isAr: ar);
          final Widget indicators = DeckIndicatorsCard(
            indicators: data.indicators,
            isAr: ar,
          );

          return ListView(
            padding: const EdgeInsets.all(Space.lg),
            children: <Widget>[
              _Headline(data: data, isAr: ar),
              const SizedBox(height: Space.md),
              tiles,
              const SizedBox(height: Space.md),
              if (wide) ...<Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(flex: 10, child: plan),
                    const SizedBox(width: Space.md),
                    Expanded(flex: 6, child: donut),
                  ],
                ),
                const SizedBox(height: Space.md),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(flex: 6, child: elevation),
                    const SizedBox(width: Space.md),
                    Expanded(flex: 10, child: checks),
                  ],
                ),
              ] else ...<Widget>[
                plan,
                const SizedBox(height: Space.md),
                donut,
                const SizedBox(height: Space.md),
                elevation,
                const SizedBox(height: Space.md),
                checks,
              ],
              const SizedBox(height: Space.md),
              indicators,
              const SizedBox(height: Space.md),
              Center(
                child: Text(
                  ar
                      ? 'أداة تصميم أولي، وليست موافقة تنفيذ.  ©  م. عبدالرحمن ممدوح خلف'
                      : 'Preliminary-design tool. Not an execution approval.  ©  Eng. Abdelrahman Mamdouh Khalaf',
                  textAlign: TextAlign.center,
                  style: Type.caption(p).copyWith(fontSize: 10.5, height: 1.5),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// The line under the top bar: what the building is, and the two counts the
/// checks themselves produced.
class _Headline extends StatelessWidget {
  const _Headline({required this.data, required this.isAr});

  final DeckDashboardData data;
  final bool isAr;

  @override
  Widget build(BuildContext context) {
    final Palette p = Palette.of(Theme.of(context).brightness);
    final BuildingModel? m = data.model;
    final int rows = data.checks.rows.length;
    int review = 0, fail = 0;
    for (final BoardCheck c in data.checks.rows) {
      if (c.utilisation != null && c.utilisation! > 1.0) {
        fail++;
      } else if (c.resolved != BoardState.ok) {
        review++;
      }
    }

    final String facts = m == null
        ? (isAr ? 'مفيش مشروع مفتوح' : 'no project is open')
        : <String>[
            '${m.floors} ${isAr ? 'أدوار' : 'floors'}',
            ltr('${deckNum(m.widthM, 1)} × ${deckNum(m.depthM, 1)} ${isAr ? 'م' : 'm'}'),
            'ECP 203/2025',
          ].join(' · ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          data.projectName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Type.display(p).copyWith(fontSize: 22),
        ),
        const SizedBox(height: 3),
        Text(facts, style: Type.caption(p)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: <Widget>[
            _Chip(
              text: '${isAr ? 'مراجعة مطلوبة' : 'review required'} · $review',
              colour: p.warning,
              p: p,
            ),
            _Chip(
              text: '$fail ${isAr ? 'إخفاق عددي' : 'numeric failures'}',
              colour: fail == 0 ? p.success : p.error,
              p: p,
            ),
            _Chip(
              text: '$rows ${isAr ? 'فحص محسوب' : 'checks computed'}',
              colour: p.textSecondary,
              p: p,
            ),
          ],
        ),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.text, required this.colour, required this.p});

  final String text;
  final Color colour;
  final Palette p;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(
        color: colour.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(Radii.pill),
        border: Border.all(color: colour.withValues(alpha: 0.30)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: colour, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            text,
            maxLines: 1,
            style: Type.caption(p).copyWith(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: colour,
            ),
          ),
        ],
      ),
    );
  }
}

/// The six tiles, [columns] to a row, each the deck's own height.
class _KpiGrid extends StatelessWidget {
  const _KpiGrid({required this.kpis, required this.isAr, required this.columns});

  final List<DeckKpi> kpis;
  final bool isAr;
  final int columns;

  @override
  Widget build(BuildContext context) {
    final Palette p = Palette.of(Theme.of(context).brightness);
    final List<Widget> rows = <Widget>[];
    for (int i = 0; i < kpis.length; i += columns) {
      final List<Widget> cells = <Widget>[];
      for (int j = 0; j < columns; j++) {
        if (j > 0) cells.add(const SizedBox(width: Space.md));
        final int index = i + j;
        cells.add(
          Expanded(
            child: index < kpis.length
                ? DeckKpiCard(
                    kpi: kpis[index],
                    isAr: isAr,
                    accent: _kpiAccent(kpis[index].key, p),
                  )
                : const SizedBox.shrink(),
          ),
        );
      }
      if (rows.isNotEmpty) rows.add(const SizedBox(height: Space.md));
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: cells,
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: rows,
    );
  }
}

/// The element's own colour, so a material reads the same on every card.
///
/// Concrete is the ink colour - it is the structure itself, and the deck draws
/// it in the interface's own ink - and the other five carry the spectrum. The
/// colours come from the palette's brightness: a white mark on a white card is
/// not a mark.
Color _kpiAccent(String key, Palette p) {
  final bool dark = p.brightness == Brightness.dark;
  return switch (key) {
    'concrete' => p.textPrimary,
    'steel' => dark ? DeckDark.blue : DeckLight.blue,
    'cement' => dark ? DeckDark.violet : DeckLight.violet,
    'sand' => dark ? DeckDark.amber : DeckLight.amber,
    'gravel' => dark ? DeckDark.teal : DeckLight.teal,
    'bricks' => dark ? DeckDark.rose : DeckLight.rose,
    _ => dark ? DeckDark.blue : DeckLight.blue,
  };
}
