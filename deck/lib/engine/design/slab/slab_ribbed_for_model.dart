// The ribbed panel as the rest of the app reads it: one set of inputs, one
// design, and the same design on the screen and in the schedule.
//
// The slab screen used to build this call itself, from its own controllers, and
// nothing else in the app could reach it: the bar schedule walks the model, and
// a panel that lives only in a screen has no bars to count. The inputs and the
// call are here now, so the screen and the schedule read one calculation
// instead of two that agree until one of them changes.
import 'dart:math' as math;

import '../../input/project/project.dart';
import '../../input/tools/bar_spacing.dart';
import '../../input/project/project_inputs.dart';
import 'slab_panels_for_model.dart' show slabCoverMm;
import '../model/building_model.dart';
import 'ribbed_slab.dart';
import 'slab_waiver_declarations.dart';
import 'slab_two_way.dart';
import '../../../engine/input/project/storage_keys.dart';

/// Everything one ribbed panel is designed from, in one place.
class RibbedInputs {
  const RibbedInputs({
    this.ordinaryUse,
    this.finishesTolerate,
    required this.kind,
    required this.spacingMm,
    required this.ribWidthMm,
    required this.toppingMm,
    required this.depthMm,
    required this.shortSpanM,
    required this.longSpanM,
    required this.wuKnm2,
    required this.liveKnm2,
    required this.coverMm,
    required this.barMm,
    required this.fcu,
    required this.fy,
    this.toppingBarMm,
    this.support = RibbedSupportState.continuous,
    this.ccSpanShortM,
    this.ccSpanLongM,
    this.columnWidthsShortMm = const <double>[],
    this.columnWidthsLongMm = const <double>[],
    this.bearingMm,
  });

  /// The panel's type: the ribbed slab measures the clear space e between ribs,
  /// a waffle measures the spacing S between centres. One number, two meanings,
  /// and the field's own name changes with the kind.
  /// cl 4-3-2's two declarations, as the project answers them. Null is
  /// "nobody said", and the table is not applied until both are answered: the
  /// exemption from the deflection calculation is the engineer's statement, not
  /// this engine's default.
  final bool? ordinaryUse;
  final bool? finishesTolerate;

  final RibbedKind kind;
  final double spacingMm;
  final double ribWidthMm;
  final double toppingMm;
  final double depthMm;
  /// The CLEAR span of the panel in each direction: between the faces of the
  /// two supports, which is the span 6-2-1-1-1 starts from.
  final double shortSpanM;
  final double longSpanM;

  /// The bay the panel sits in, centre to centre, when the caller knows it.
  ///
  /// 6-2-1-1-1 caps the effective span at the centre-to-centre distance, so a
  /// design that never receives it takes the moment on the clear span alone -
  /// and the clear span is the smaller number, so the moment is the smaller
  /// moment. Null only when the caller has no bay to give.
  final double? ccSpanShortM;
  final double? ccSpanLongM;

  /// The widths of the two supports each direction lands on, in mm. 6-2-1-1-1
  /// checks the bay against the clear span plus half of each of them.
  final List<double> columnWidthsShortMm;
  final List<double> columnWidthsLongMm;

  /// The bearing the panel sits on, in mm, when it is known. 6-2-2-4 asks for
  /// 200 mm; the check is a refusal, not a design.
  final double? bearingMm;
  final double wuKnm2;
  final double liveKnm2;
  final double coverMm;
  final double barMm;
  final double fcu;
  final double fy;

  /// How the panel's ends are held. Continuous by default: a slab in a building
  /// is continuous over its beams, and "simply supported" is not the
  /// conservative case - it hides the support moment, which is where the top
  /// steel lives.
  final RibbedSupportState support;

  /// The topping's own bar, when it is entered. The mesh in the topping is a
  /// different bar from the rib's: the rib's diameter is chosen for the rib's
  /// moment, and a mesh at that diameter lands at a spacing nobody builds.
  final double? toppingBarMm;

  /// The four numbers that describe the section, as the engine takes them.
  RibbedDimensions get dimensions => RibbedDimensions(
        kind: kind,
        ribSpacingMm: spacingMm,
        ribWidthMm: ribWidthMm,
        toppingMm: toppingMm,
        depthMm: depthMm,
      );

  /// The type a project's `slab.type` names: 0 solid, 1 ribbed, 2 waffle.
  ///
  /// A solid panel has no ribbed design at all, so this returns null for 0 and
  /// the caller designs it the way it always did.
  /// A type that is not a finite number is not a slab type: `.round()` throws on
  /// infinity and on NaN, and the value is written from a text field through
  /// `double.tryParse`, which answers NaN and infinity for those words instead
  /// of null. Null here means "no ribbed panel", and the solid path refuses a
  /// type it cannot read rather than designing one.
  static RibbedKind? kindFor(num? type) => switch (_round(type)) {
        1 => RibbedKind.ribbed,
        2 => RibbedKind.waffle,
        _ => null,
      };

  /// [num.round] without the throw: null for a value that is not finite.
  static int? _round(num? v) => v != null && v.isFinite ? v.round() : null;

  /// What the project holds, for a caller that is not a screen with controllers.
  ///
  /// Every number is read from the project under the key the screen writes it
  /// under. A missing one makes this null: a ribbed panel designed on a
  /// stand-in dimension is a panel nobody entered.
  static RibbedInputs? fromProject(
    ProjectInputs inputs, {
    required double shortSpanM,
    required double longSpanM,
    required double wuKnm2,
    required double liveKnm2,
    double? ccSpanShortM,
    double? ccSpanLongM,
    List<double> columnWidthsShortMm = const <double>[],
    List<double> columnWidthsLongMm = const <double>[],
    double? bearingMm,
  }) {
    final Project? p = inputs.project;
    if (p == null) return null;
    final RibbedKind? kind = kindFor(p.numberAt(StorageKey.slabType));
    if (kind == null) return null;
    double? at(StorageKey key) => p.numberAt(key);
    final double? spacing = at(StorageKey.slabRibSpacingMm);
    final double? width = at(StorageKey.slabRibWidthMm);
    final double? topping = at(StorageKey.slabToppingMm);
    final double? depth = at(StorageKey.slabRibDepthMm);
    // The ribs took the typed number alone: no جدول (٤-١٣) for the project's
    // section and no fire case, so a section-3 building drew its ribs at the
    // cover typed for the plain slab - 5 mm shallow - while the solid slab
    // beside it was raised. Same reader as the solid slab, so the two cannot
    // disagree. A project with no typed cover still refuses below: the table
    // fills a section in, not a number nobody entered.
    final double? cover = slabCoverMm(ProjectInputs(project: p));
    final double? bar = at(StorageKey.slabBarDia);
    final double? fcu = at(StorageKey.slabFcu);
    final double? fy = at(StorageKey.slabFy);
    // `!(v > 0)` rejects NaN, which `v <= 0` let through; and a value that is
    // not finite is not a dimension either.
    if (<double?>[spacing, width, topping, depth, cover, bar, fcu, fy]
        .any((double? v) => v == null || !(v > 0) || !v.isFinite)) {
      return null;
    }
    if (!(shortSpanM > 0) ||
        !(longSpanM > 0) ||
        !(wuKnm2 > 0) ||
        !(liveKnm2 > 0) ||
        !shortSpanM.isFinite ||
        !longSpanM.isFinite ||
        !wuKnm2.isFinite ||
        !liveKnm2.isFinite) {
      return null;
    }
    final ({bool? ordinaryUse, bool? finishesTolerate}) waiver =
        slabWaiverDeclarationsOf(p);
    return RibbedInputs(
      ordinaryUse: waiver.ordinaryUse,
      finishesTolerate: waiver.finishesTolerate,
      kind: kind,
      spacingMm: spacing!,
      ribWidthMm: width!,
      toppingMm: topping!,
      depthMm: depth!,
      shortSpanM: shortSpanM,
      longSpanM: longSpanM,
      wuKnm2: wuKnm2,
      liveKnm2: liveKnm2,
      coverMm: cover!,
      barMm: bar!,
      fcu: fcu!,
      fy: fy!,
      toppingBarMm: at(StorageKey.slabToppingBarMm),
      support: switch (_round(at(StorageKey.slabSupport))) {
        0 => RibbedSupportState.simplySupported,
        2 => RibbedSupportState.endSpan,
        _ => RibbedSupportState.continuous,
      },
      ccSpanShortM: ccSpanShortM,
      ccSpanLongM: ccSpanLongM,
      columnWidthsShortMm: columnWidthsShortMm,
      columnWidthsLongMm: columnWidthsLongMm,
      bearingMm: bearingMm,
    );
  }
}

/// The one call both the screen and the schedule make.
///
/// One-way, and the ratio is stated rather than assumed: 6-2-1-2 p.6-4 makes a
/// rectangular panel one way when its long side is more than twice its short
/// side, and a two-way panel below that. This module designs the rib in one
/// direction - the long direction's moment is computed and no steel is designed
/// from it - so a bay that the code calls two-way is designed one way and the
/// panel carries the sentence that says so. The workbook designs every ribbed
/// panel one way whatever the ratio and says nothing about it; the silence is
/// what this does not copy.
RibbedPanelDesign ribbedDesignFrom(RibbedInputs i) => ribbedPanelDesign(
      dimensions: i.dimensions,
      shortSpanM: i.shortSpanM,
      longSpanM: i.longSpanM,
      wuKnm2: i.wuKnm2,
      liveLoadKnm2: i.liveKnm2,
      flangeComplete: true,
      toppingMm: i.toppingMm,
      coverMm: i.coverMm,
      barMm: i.barMm,
      fcu: i.fcu,
      fy: i.fy,
      // 6-2-1-2 p.6-4: one way when the long side is more than twice the short
      // one. The workbook designs every ribbed panel one way whatever the
      // ratio; the app takes the ratio, because a one-way design on a two-way
      // bay is half a panel.
      oneWay: i.longSpanM > 2 * i.shortSpanM,
      support: i.support,
      // The two declarations the table's application rests on. They were not
      // passed here at all, so `deflectionWaiver` returned applies: false with
      // requiredMm: 0 on every ribbed panel - the row never reached the table.
      ordinaryUse: i.ordinaryUse,
      finishesTolerate: i.finishesTolerate,
      // 6-2-1-1-1: without these two the design span is the clear span, and the
      // clear span is the smaller of the two numbers the clause names.
      ccSpanShortM: i.ccSpanShortM,
      ccSpanLongM: i.ccSpanLongM,
      columnWidthsShortMm: i.columnWidthsShortMm,
      columnWidthsLongMm: i.columnWidthsLongMm,
      bearingMm: i.bearingMm,
    );

/// The clause's ceiling on a slab bar's spacing in the moment regions:
/// 6-2-1-3-4-أ, printed p.6-9, «لا تزيد أكبر مسافة بين أسياخ التسليح الرئيسى فى
/// مناطق العزوم على ٢٠٠ مم». Read from the print, not assumed.
///
/// The clause's own heading is «تسليح البلاطات ذات الاتجاهين» - two-way
/// slabs - and this cap is applied here to the topping mesh of a one-way
/// ribbed panel. 6-2-2 carries no spacing cap for the ribbed slab, so the
/// number is the nearest one the code prints; every row that uses it says
/// whose clause it is, in the row.
const double kSlabMeshMaxSpacingMm = 200;

/// The closest spacing this app will state for a fabric, mm. Below it the bars
/// are touching at the aggregate, and the answer is a bigger bar or a different
/// section, not a number in a table.
const double kSlabMeshMinSpacingMm = 75;

/// The bars the standard ladder offers at or above a diameter, smallest first.
List<double> _ladderFrom(double barMm) => <double>[
      for (final double b in kSlabBars)
        if (b >= barMm) b,
    ];

/// A fabric's bar and its spacing, or the reason there is no number.
class ToppingMesh {
  const ToppingMesh({this.barMm, this.spacingMm, this.refusal});

  final double? barMm;
  final double? spacingMm;
  final String? refusal;

  bool get counted => barMm != null && spacingMm != null;
}

/// The bar and spacing for an area per metre, from the topping's own bar.
///
/// The screen and the schedule both read this: one calculation, so the number
/// on the page and the number in the table cannot be two numbers.
ToppingMesh toppingMeshFor({
  required double areaPerM,
  required double? toppingBarMm,
}) {
  if (toppingBarMm == null || toppingBarMm <= 0) {
    return const ToppingMesh(
      refusal: 'the topping bar is not entered on the slab page',
    );
  }
  if (areaPerM <= 0) {
    return const ToppingMesh(refusal: 'the design gave no area for it');
  }
  double bar = toppingBarMm;
  double required = 1000 * (math.pi * bar * bar / 4) / areaPerM;
  // A larger bar opens the spacing; a smaller one only closes it. The ladder
  // starts at the entered bar, so a bar that already fits is kept.
  for (final double candidate in _ladderFrom(toppingBarMm)) {
    final double r = 1000 * (math.pi * candidate * candidate / 4) / areaPerM;
    if (r >= kSlabMeshMinSpacingMm) {
      bar = candidate;
      required = r;
      break;
    }
  }
  if (required < kSlabMeshMinSpacingMm) {
    return ToppingMesh(
      refusal: '${areaPerM.toStringAsFixed(0)} mm2/m needs closer than '
          '${kSlabMeshMinSpacingMm.toStringAsFixed(0)} mm centres at every bar '
          'in the ladder, and a spacing that tight is a section question, not a '
          'bar choice',
    );
  }
  final double capped = math.min(required, kSlabMeshMaxSpacingMm);
  return ToppingMesh(
    barMm: bar,
    spacingMm: roundDownToGrid(capped, BarGrid.setout25),
  );
}

/// One ribbed panel of a building, with the place it came from.
class RibbedPanel {
  const RibbedPanel({
    required this.id,
    required this.i,
    required this.j,
    required this.inputs,
    required this.design,
  });

  final String id;
  final int i, j;
  final RibbedInputs inputs;
  final RibbedPanelDesign design;
}

/// The ribbed panels of a building, and what stopped the ones that are absent.
class RibbedPanels {
  const RibbedPanels({
    required this.panels,
    required this.missing,
    required this.refused,
  });

  final List<RibbedPanel> panels;
  final List<String> missing;
  final List<String> refused;

  bool get any => panels.isNotEmpty;
}

/// Every panel of [model] as a ribbed panel, when the project's slab type says
/// the slabs are ribbed.
///
/// A solid project answers with no panels and nothing missing: it has no ribbed
/// panel, which is not a gap.
RibbedPanels ribbedPanelsForModel(BuildingModel model) {
  final ProjectInputs inputs = model.inputs;
  final RibbedKind? kind = RibbedInputs.kindFor(
    inputs.project?.numberAt(StorageKey.slabType),
  );
  if (kind == null) {
    return const RibbedPanels(
      panels: <RibbedPanel>[],
      missing: <String>[],
      refused: <String>[],
    );
  }
  final missing = <String>[];
  final loads = model.loads;
  final double? wu = loads.factoredKnm2;
  final double? live = loads.liveKnm2;
  if (wu == null) missing.add('the design load');
  if (live == null) missing.add('the live load');
  final List<String> absent = <String>[];
  // Each number is read from the module that holds it. The cover is the one
  // that is not the slab's own: it lives in `cover`, where the cover rule and
  // this design both read it, so the loop names the module beside the key
  // instead of assuming `slab` for all of them.
  const Map<String, (String, String)> required = <String, (String, String)>{
    'ribSpacingMm': ('slab', 'ribSpacingMm'),
    'ribWidthMm': ('slab', 'ribWidthMm'),
    'toppingMm': ('slab', 'toppingMm'),
    'ribDepthMm': ('slab', 'ribDepthMm'),
    'cover': ('cover', 'slab'),
    'barDia': ('slab', 'barDia'),
    'fcu': ('slab', 'fcu'),
    'fy': ('slab', 'fy'),
  };
  for (final MapEntry<String, (String, String)> e in required.entries) {
    final double? v = inputs.project?.maybeNumber(e.value.$1, e.value.$2);
    if (v == null || v <= 0) absent.add(e.key);
  }
  if (missing.isNotEmpty || absent.isNotEmpty) {
    return RibbedPanels(
      panels: const <RibbedPanel>[],
      missing: <String>[...missing, ...absent],
      refused: const <String>[],
    );
  }

  final panels = <RibbedPanel>[];
  final refused = <String>[];
  final int nx = model.xSpans.length, ny = model.ySpans.length;
  // The bay the model carries is the distance between grid lines, centre to
  // centre: it is the same number the beam tributaries and the column areas are
  // taken from. A rib does not span the grid line - it spans the clear distance
  // between the two beams standing on it - so the clear span is the bay less the
  // beam's width. 6-2-1-1-1 then takes the effective span from that clear span,
  // the slab's thickness and the bay as its ceiling, and the moment is taken on
  // the effective span. A design handed only the clear span takes the smaller
  // of the two numbers the clause names, and the moment with it.
  final double beamMm = model.beamWidthM * 1000;
  for (var i = 0; i < nx; i++) {
    for (var j = 0; j < ny; j++) {
      final double bayX = model.xSpans[i];
      final double bayY = model.ySpans[j];
      final double clearX = bayX - beamMm / 1000;
      final double clearY = bayY - beamMm / 1000;
      final bool xIsShort = clearX <= clearY;
      final String id = 'S${panels.length + 1}';
      if (clearX <= 0 || clearY <= 0) {
        refused.add(
          '$id: the bay is ${math.min(bayX, bayY).toStringAsFixed(2)} m and the '
          'beam is ${model.beamWidthM.toStringAsFixed(2)} m, so there is no '
          'clear span between two supports to design',
        );
        continue;
      }
      final RibbedInputs? one = RibbedInputs.fromProject(
        inputs,
        shortSpanM: xIsShort ? clearX : clearY,
        longSpanM: xIsShort ? clearY : clearX,
        ccSpanShortM: xIsShort ? bayX : bayY,
        ccSpanLongM: xIsShort ? bayY : bayX,
        // 6-2-1-1-1 checks the bay against the clear span plus half of each
        // support, and the support under a rib is the beam it lands on.
        columnWidthsShortMm: <double>[beamMm, beamMm],
        columnWidthsLongMm: <double>[beamMm, beamMm],
        // 6-2-2-4 asks for a bearing of 200 mm, and the seat a rib has is the
        // width of the beam it sits on.
        bearingMm: beamMm,
        wuKnm2: wu!,
        liveKnm2: live!,
      );
      if (one == null) {
        refused.add('$id: the ribbed panel has no complete set of dimensions');
        continue;
      }
      panels.add(
        RibbedPanel(
          id: id,
          i: i,
          j: j,
          inputs: one,
          design: ribbedDesignFrom(one),
        ),
      );
    }
  }
  return RibbedPanels(
    panels: List<RibbedPanel>.unmodifiable(panels),
    missing: const <String>[],
    refused: List<String>.unmodifiable(refused),
  );
}
