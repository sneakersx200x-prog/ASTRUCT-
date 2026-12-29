// What moves the concrete total: one lever at a time, in cubic metres.
//
// A bill that prints one number and nothing about it leaves the engineer with
// a figure he can only accept or reject. His own question is the one this file
// answers: if the slab is 10 mm thicker, or the beam 10 mm deeper, or the
// columns a size up, how much concrete is that?
//
// Every number here is measured on his building as the model holds it, never on
// a reference building and never on the sheet's: the sheet's building is not
// this one, and a difference chased against it is a difference against a
// building nobody has.
//
// The steps are the ones an engineer actually changes: 10 mm of slab, 10 mm of
// beam depth, 50 mm on a column section.

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/quantities/concrete_quantities.dart';
import 'package:astruct/engine/design/quantities/concrete_rows.dart';
import 'package:astruct/l10n/l10n.dart';

/// One lever, the step it was moved by, and what that does to the total.
class ConcreteSensitivityLine {
  const ConcreteSensitivityLine({
    required this.id,
    required this.lever,
    required this.step,
    required this.m3,
    required this.source,
  });

  final String id;

  /// What is moved: the slab's thickness, the beam's depth, a column's section.
  final String lever;

  /// By how much, in words: '10 mm'.
  final String step;

  /// The concrete that step adds, m3, on this building. Null when the lever
  /// cannot be measured: a building with no beams has no beam depth to move.
  final double? m3;

  /// Where the number comes from, so it can be walked back.
  final String source;
}

/// The three levers, measured on this model.
List<ConcreteSensitivityLine> concreteSensitivityFor({
  required BuildingModel model,
  required ColumnsDesign columns,
  required ConcreteQuantities concrete,
}) {
  final out = <ConcreteSensitivityLine>[];

  // --- the slab: its area at 10 mm more thickness ---------------------------
  final slabArea = slabRows(model).fold<double>(
    0.0,
    (double a, ConcreteRow r) => a + (r.areaM2 ?? 0) * r.count,
  );
  out.add(
    ConcreteSensitivityLine(
      id: 'sensitivity_slab',
      lever: tr('Slab thickness'),
      step: '10 mm',
      m3: slabArea <= 0 ? null : slabArea * 0.01,
      source: trf(
        'the slab area the bill already measures, {0} m2, at 10 mm',
        <String>[slabArea.toStringAsFixed(1)],
      ),
    ),
  );

  // --- the beams: their own volume, scaled by 10 mm of depth ----------------
  final beamPart = concrete.parts
      .where((ConcretePart p) => p.id == 'beams')
      .fold<ConcretePart?>(null, (ConcretePart? a, ConcretePart p) => p);
  final beamDepth = model.beamDepthM;
  final beamStructural = beamDepth - model.slabThicknessM;
  final beamVolume = beamPart?.volumeM3;
  out.add(
    ConcreteSensitivityLine(
      id: 'sensitivity_beam',
      lever: tr('Beam depth'),
      step: '10 mm',
      m3: beamVolume == null || beamStructural <= 0
          ? null
          : beamVolume * 0.01 / beamStructural,
      source: beamVolume == null || beamStructural <= 0
          ? tr('the bill has no beam volume to scale: no beam line is sized')
          : trf(
              'the beam volume the bill measures, {0} m3, over the {1} mm the '
              'beam has below the slab',
              <String>[
                beamVolume.toStringAsFixed(2),
                (beamStructural * 1000).toStringAsFixed(0),
              ],
            ),
    ),
  );

  // --- the columns: each group at 50 mm more on both sides ------------------
  var columnDelta = 0.0;
  var columnGroups = 0;
  for (final ColumnGroupResult g in columns.groups) {
    final b = g.bMm;
    final h = g.hMm;
    if (b <= 0 || h <= 0) continue;
    columnGroups++;
    columnDelta +=
        (((b + 50) * (h + 50) - b * h) / 1000000.0) * g.groupHeightM;
  }
  out.add(
    ConcreteSensitivityLine(
      id: 'sensitivity_column',
      lever: tr('Column section'),
      step: '50 mm',
      m3: columnGroups == 0 ? null : columnDelta,
      source: columnGroups == 0
          ? tr('no column group has been designed, so no section moves')
          : trf(
              'each of the {0} designed column groups at 50 mm more on both '
              'sides, over its own height',
              <String>['$columnGroups'],
            ),
    ),
  );

  return out;
}
