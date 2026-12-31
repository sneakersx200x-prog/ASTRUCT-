// One storey's seismic weight, from the building the app already holds.
//
// The seismic page asks for the dead and the live weight of every storey as a
// typed number, and nothing in the app turned the model into those numbers. On
// the reference building the slab and its finishes alone are 6026 kN of dead
// load over five storeys, and the beams, the columns and the stair are another
// 2542 kN - 29.7% of the whole. A weight typed by hand from the slab was a
// weight 30% short, and the footings under it were sized on that weight.
//
// Every number here says where it came from: the concrete is the bill's own
// volume for the parts that stand above the ground, the finishes are the loads
// page, and the live load is the loads page. The parts below the ground - the
// footings, the lean concrete under them and the tie beams - are not in a
// seismic weight: the ground shakes the building, not its foundation.
library;

import '../../input/project/project.dart';
import '../../results/project_reading.dart';
import '../model/building_model.dart';

/// The parts of the bill that stand above the ground.
const Set<String> kSuperstructurePartIds = <String>{
  'slabs',
  'beams',
  'columns',
  'stair',
};

/// One storey's weight, and what is not in it.
class StoreyWeight {
  const StoreyWeight({
    required this.index,
    required this.deadKN,
    required this.liveKN,
    required this.linesEn,
    required this.notCountedEn,
    this.wallsNotCounted = false,
    this.notCountedBillParts = const <String>[],
  });

  /// 1 is the ground storey; [storeys] is the roof.
  final int index;
  final double deadKN, liveKN;

  /// Where each part of the number came from, one line each.
  final List<String> linesEn;

  /// What this weight does not include. Never empty in silence: a weight with
  /// something missing says so on the storey it belongs to.
  final List<String> notCountedEn;

  /// The walls are not in this number because the material takeoff has no
  /// inputs for this building. Carried as a fact rather than only as the
  /// English sentence, so a screen can say it in the reader's language.
  final bool wallsNotCounted;

  /// The members the bill did not count, by name.
  final List<String> notCountedBillParts;
}

/// The storeys of a building, heaviest first is not the order: the list is the
/// building's own, 1 to the roof.
class StoreyWeights {
  const StoreyWeights({required this.storeys, this.missingEn});

  final List<StoreyWeight> storeys;

  /// Why there are no storeys, when there are none.
  final String? missingEn;

  double get totalDeadKN =>
      storeys.fold<double>(0, (double a, StoreyWeight s) => a + s.deadKN);
  double get totalLiveKN =>
      storeys.fold<double>(0, (double a, StoreyWeight s) => a + s.liveKN);
}

/// The weight of every storey, from the bill, the loads page and the geometry.
StoreyWeights storeyWeightsOf({
  required Project project,
  required BuildingModel model,
  required ProjectReading reading,
}) {
  final int floors = model.floors < 1 ? 1 : model.floors;
  final double? density = project.maybeNumber('loads', 'gConc');
  final double? finishes = project.maybeNumber('loads', 'finishes');
  final double? plaster = project.maybeNumber('loads', 'plaster');
  final double? partitions = project.maybeNumber('loads', 'partitions');
  final double? roofFinishes = project.maybeNumber('loads', 'roofFinishes');
  final double? live = project.maybeNumber('loads', 'live');
  final double? roofLive = project.maybeNumber('loads', 'roofLive');

  final List<String> missing = <String>[
    if (density == null) 'the concrete density (loads/gConc)',
    if (finishes == null) 'the finishes load',
    if (plaster == null) 'the plaster load',
    if (partitions == null) 'the partitions load',
    if (roofFinishes == null) 'the roof finishes load',
    if (live == null) 'the live load',
    if (roofLive == null) 'the roof live load',
  ];
  if (missing.isNotEmpty) {
    return StoreyWeights(
      storeys: const <StoreyWeight>[],
      missingEn: 'the storey weights are not computed: ${missing.join(', ')} '
          'is not held, and a weight built on a stand-in number would be a '
          'weight about another building',
    );
  }

  final double areaM2 = model.xSpans.fold<double>(0, (double a, double b) => a + b) *
      model.ySpans.fold<double>(0, (double a, double b) => a + b);
  if (areaM2 <= 0) {
    return const StoreyWeights(
      storeys: <StoreyWeight>[],
      missingEn: 'the storey weights are not computed: the grid gives no floor '
          'area to weigh',
    );
  }

  // The concrete the bill counts for the parts above the ground. A member with
  // no volume is a member the bill did not count, and it is named below rather
  // than counted as zero.
  double superVolumeM3 = 0;
  final List<String> uncounted = <String>[];
  for (final row in reading.rows) {
    if (!kSuperstructurePartIds.contains(row.partId)) continue;
    if (row.volumeM3 == null) {
      final String what = '${row.partId}: ${row.member}';
      if (!uncounted.contains(what)) uncounted.add(what);
      continue;
    }
    superVolumeM3 += row.volumeM3!;
  }
  // The bill counts the whole building; every floor of it is the same floor, so
  // the volume a storey carries is the total over the storeys. That is an
  // assumption about this building and it is on the storey's own lines.
  final double concretePerStoreyM3 = superVolumeM3 / floors;

  final double? wallVolumeM3 = reading.materials?.walls == null
      ? null
      : (reading.materials!.walls!.externalVolumeM3 +
          reading.materials!.walls!.internalVolumeM3);

  final List<StoreyWeight> out = <StoreyWeight>[];
  for (int i = 1; i <= floors; i++) {
    final bool roof = i == floors;
    final double concrete = concretePerStoreyM3 * density!;
    final double walls = wallVolumeM3 == null ? 0 : wallVolumeM3 / floors * density;
    final double structural = concrete + walls;
    final double nonStructural = areaM2 *
        (roof
            ? roofFinishes! + plaster!
            : finishes! + plaster! + partitions!);
    final double liveKN = areaM2 * (roof ? roofLive! : live!);
    out.add(
      StoreyWeight(
        index: i,
        deadKN: structural + nonStructural,
        liveKN: liveKN,
        linesEn: <String>[
          'the concrete: ${concretePerStoreyM3.toStringAsFixed(2)} m3 at '
              '${density.toStringAsFixed(0)} kN/m3, the bill for the slabs, the '
              'beams, the columns and the stair over $floors storeys',
          if (wallVolumeM3 != null)
            'the walls: ${(wallVolumeM3 / floors).toStringAsFixed(2)} m3 at '
                '${density.toStringAsFixed(0)} kN/m3, the bill',
          roof
              ? 'the roof finishes and the plaster: the loads page'
              : 'the finishes, the plaster and the partitions: the loads page',
          'the floor area: ${areaM2.toStringAsFixed(0)} m2, from the grid',
        ],
        notCountedEn: <String>[
          if (wallVolumeM3 == null)
            'the walls: the material takeoff has no inputs for this building, '
                'so their weight is not in this number',
          for (final String u in uncounted) 'the bill did not count $u',
        ],
        wallsNotCounted: wallVolumeM3 == null,
        notCountedBillParts: uncounted,
      ),
    );
  }
  return StoreyWeights(storeys: out);
}

/// One row a page opens with: the model's weight for a storey, and the height
/// the model holds for it when it holds one.
class StoreySeed {
  const StoreySeed({
    required this.index,
    required this.deadKN,
    required this.liveKN,
    this.heightM,
  });

  final int index;
  final double deadKN, liveKN;
  final double? heightM;
}

/// The rows a page opens with, and nothing else.
///
/// A page asks the engineer to overrule the model's weight, not to invent one:
/// so a project with no weight typed into it opens on these, and a project with
/// one keeps what its engineer wrote. That decision is here rather than in the
/// page so it can be read and tested without a screen.
List<StoreySeed> storeySeedsFrom(
  StoreyWeights weights, {
  List<double>? storeyHeights,
  required bool alreadyTyped,
}) {
  if (alreadyTyped) return const <StoreySeed>[];
  final List<StoreySeed> out = <StoreySeed>[];
  for (final StoreyWeight s in weights.storeys) {
    final bool hasHeight =
        storeyHeights != null && storeyHeights.length >= s.index;
    out.add(StoreySeed(
      index: s.index,
      deadKN: s.deadKN,
      liveKN: s.liveKN,
      heightM: hasHeight ? storeyHeights[s.index - 1] : null,
    ));
  }
  return out;
}
