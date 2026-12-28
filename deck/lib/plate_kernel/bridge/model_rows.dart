/// The open project's model, turned into the rows a plate set is drawn from.
///
/// This is the step the plates were missing: the generators took rows, and the
/// rows came from a fixture. Here they come from [BuildingModel] - one row per
/// span, its length from the span itself - and a line the design could not size
/// is named in [refusals] rather than left off the sheet.
///
/// Nothing here invents a section. The design's own numbers arrive as a
/// [BeamSection], which the screen builds from the design it already shows; a
/// line with no section is refused by name.
library;

import '../../engine/design/model/building_model.dart';
import '../plate_kernel.dart';

/// What a plate needs to know about one beam line's design, and nothing else.
class BeamSection {
  const BeamSection({
    required this.widthMm,
    required this.depthMm,
    required this.coverMm,
    required this.bottomBarMm,
    required this.bottomCount,
    required this.topBarMm,
    required this.topCount,
    required this.stirrupMm,
    required this.stirrupSpacingMm,
    required this.stirrupLegs,
    this.curtailFraction = 0.30,
  });

  final double widthMm, depthMm, coverMm;
  final double bottomBarMm, topBarMm;
  final int bottomCount, topCount;
  final double stirrupMm, stirrupSpacingMm;
  final int stirrupLegs;

  /// How far a top bar over a support runs past it, as a fraction of the span.
  /// 0.30 is the app's own curtailment, not a code value chosen here.
  final double curtailFraction;
}

/// The rows of every span of every line, and the lines that could not be drawn.
///
/// One row per span, not per line: a three-span line is three lengths, and a
/// schedule that prints the line once prints a length that belongs to no beam.
List<BeamRow> beamRowsFromModel(
  BuildingModel model, {
  required BeamSection? Function(BeamLine line) section,
  List<String>? refusals,

  /// Why a line had no section, in the words the screen already shows. The
  /// engine's own reason is better than a generic one, so the caller that has
  /// it passes it; without one the row says the design gave no section.
  String Function(BeamLine line)? reason,
}) {
  final rows = <BeamRow>[];
  for (final BeamLine line in model.beamLines) {
    final BeamSection? s = section(line);
    if (s == null) {
      refusals?.add('${line.name}: ${reason?.call(line) ?? 'the design gave no section'}');
      continue;
    }
    final missing = <String>[
      if (s.widthMm <= 0) 'width',
      if (s.depthMm <= 0) 'depth',
      if (s.coverMm <= 0) 'cover',
      if (s.bottomCount <= 0) 'bottom bars',
      if (s.stirrupSpacingMm <= 0) 'stirrup spacing',
    ];
    if (missing.isNotEmpty) {
      refusals?.add('${line.name}: no ${missing.join(', no ')} in the design');
      continue;
    }
    if (line.beams.isEmpty) {
      refusals?.add('${line.name}: the line carries no span');
      continue;
    }
    for (int i = 0; i < line.beams.length; i++) {
      final BeamNode span = line.beams[i];
      final double spanMm = span.spanM * 1000;
      if (spanMm <= 0) {
        refusals?.add('${line.name} span ${i + 1}: no length');
        continue;
      }
      rows.add(BeamRow(
        mark: line.beams.length == 1 ? line.name : '${line.name}-${i + 1}',
        spanMm: spanMm,
        widthMm: s.widthMm,
        depthMm: s.depthMm,
        coverMm: s.coverMm,
        stirrupDiameterMm: s.stirrupMm,
        stirrupSpacingMm: s.stirrupSpacingMm,
        stirrupLegs: s.stirrupLegs,
        bottomBars: <BeamBarSet>[
          BeamBarSet(
            mark: '1',
            diameterMm: s.bottomBarMm,
            count: s.bottomCount,
            role: 'bottom',
          ),
        ],
        topBarsSupport: <BeamBarSet>[
          if (s.topCount > 0)
            BeamBarSet(
              mark: '2',
              diameterMm: s.topBarMm,
              count: s.topCount,
              role: 'top',
              lengthMm: spanMm * s.curtailFraction,
            ),
        ],
        topBarLengthMm: spanMm * s.curtailFraction,
      ));
    }
  }
  return rows;
}
