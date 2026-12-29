// The concrete, member by member: every number in the bill's concrete section
// can be walked back to the beam, the column, the panel or the footing it came
// from, and the rows of a part add up to the part.
//
// This is the answer to the question a bill invites - "where does 45.962 m3 of
// beams come from?" - without a second measure of anything. The rows ARE the
// measure: `beamPart` and `slabPart` in concrete_quantities.dart sum these rows,
// so a row cannot disagree with the line above it. The columns, the footings and
// the cap are read off their own designs, one row per member, because there the
// design already holds the per-member number.
import 'dart:math' as math;

import 'package:astruct/l10n/l10n.dart';
import '../column/column_engine.dart';
import '../foundation/footing_engine.dart';
import '../foundation/pile_cap_engine.dart';
import '../foundation/tie_beam_engine.dart';
import '../layout/layout_engine.dart' show polygonArea;
import '../model/building_model.dart';
import 'stair_quantities.dart';

/// One member's concrete: what it is, its section, its length or area, and the
/// volume the part above it is the sum of.
class ConcreteRow {
  const ConcreteRow({
    required this.id,
    required this.partId,
    required this.member,
    required this.section,
    this.volumeM3,
    this.missing,
    this.missingId,
    this.lengthM,
    this.areaM2,
    this.count = 1,
    this.note,
    this.measuredWidthM,
    this.measuredDepthM,
  }) : assert(volumeM3 != null || missingId != null,
            'a row with no volume must name its state: a member that prints '
            'nothing is a member the reader never asks about');

  /// Stable, so a screen or a test can name the member it means.
  final String id;

  /// The `ConcretePart` this row belongs to.
  final String partId;

  /// The member, in words: the beam line and span, the column group, the panel,
  /// the footing. This is the section of the design the row came from.
  final String member;

  /// The section as it reads on the drawing: `250 × 450 mm`, `140 mm`,
  /// `2100 × 2100 × 400 mm`.
  final String section;

  /// The volume, or null when nothing was counted for this member.
  ///
  /// Null is not zero: a member that was not counted prints a dash and the
  /// sentence in [missing], and a member that was counted prints its number.
  /// The two used to be one: a part with no design was dropped from the list,
  /// and a page that does not name a part reads as a building without one.
  final double? volumeM3;

  /// Why this member has no number, when it has none.
  final String? missing;

  /// True when the row is here to say what is missing rather than to carry a
  /// quantity.
  bool get notComputed => volumeM3 == null;

  /// The length the volume is measured over, where the member has one: a beam's
  /// clear length, a column's height. Null for a panel.
  final double? lengthM;

  /// The area, for a panel.
  final double? areaM2;

  /// How many times the row occurs: the floors, for a beam or a panel, whose
  /// measure is per floor. A column group and a footing already count
  /// themselves once.
  final int count;

  /// Anything the row has to say about itself, such as an opening taken out.
  final String? note;

  /// The section the volume was actually measured on, where it differs from the
  /// section on the drawing: a beam is counted at its depth below the slab,
  /// because the slab's own thickness is counted with the slab. Null when the
  /// row's volume is its section times its length.
  final double? measuredWidthM;
  final double? measuredDepthM;

  /// The state's id, from `quantity_reasons.dart`. Required when [volumeM3] is
  /// null, so a reader prints the dictionary's sentence for it instead of
  /// choosing words of its own.
  final String? missingId;
}

/// The concrete of one part, member by member.
List<ConcreteRow> slabRows(BuildingModel model) {
  final t = model.slabThicknessM;
  if (t <= 0 || model.floors < 1) return const [];
  final out = <ConcreteRow>[];
  var panelArea = 0.0;
  for (final p in model.panels) {
    panelArea += p.areaM2;
    out.add(
      ConcreteRow(
        id: 'slab_${p.id}',
        partId: 'slabs',
        member:
            '${tr('Panel')} ${p.id} '
            '(${_m(p.x1 - p.x0)} × ${_m(p.y1 - p.y0)} m)',
        section: '${(t * 1000).toStringAsFixed(0)} mm',
        areaM2: p.areaM2,
        count: model.floors,
        volumeM3: p.areaM2 * t * model.floors,
      ),
    );
  }
  if (panelArea <= 0) return const [];
  var openingArea = 0.0;
  // The hole as geometry, not as its raw points: openingPolygons is the model's
  // own answer to what shape the hole is, and polygonArea reads that.
  for (final o in model.openingPolygons) {
    openingArea += polygonArea(o);
  }
  if (openingArea > 0) {
    // Taken out of every floor: the model keeps an opening as its polygon,
    // without the floor range the drawing gave it.
    final taken = math.min(openingArea, panelArea);
    out.add(
      ConcreteRow(
        id: 'slab_openings',
        partId: 'slabs',
        member: tr('Openings'),
        section: '${(t * 1000).toStringAsFixed(0)} mm',
        areaM2: -taken,
        count: model.floors,
        note: tr('taken out of every floor'),
        volumeM3: -taken * t * model.floors,
      ),
    );
  }
  return out;
}

/// The beams, span by span: width × the depth below the slab × the clear length
/// between column faces, over every floor.
///
/// A line the design did not size has no row: the part above it is not measured
/// at all, and says which lines those are.
/// With [fullSection], the beam is measured at its whole depth instead of the
/// depth below the slab: the sheet's way, where the strip over the beam is
/// counted in the slab and again in the beam. It is here so the two measures
/// can be printed beside each other and the difference named, not so anything
/// can be added to the bill twice.
List<ConcreteRow> beamRows(
  BuildingModel model,
  Map<String, double> depthMmPerLine, {
  bool fullSection = false,
  // The width each line was designed to, when the design that chose it lives
  // outside the model. The model holds no width per line of its own: the beam
  // engine picks one per line at design time, and nothing carried it back. A
  // caller that has run that design passes its answer here, and a line still
  // without a width gets no row - the fallback stays absent, because one width
  // for every line is a number for a building that was not designed.
  Map<String, double>? designedWidthMmPerLine,
}) {
  final t = model.slabThicknessM;
  if (t <= 0 || model.floors < 1) return const [];
  final out = <ConcreteRow>[];
  for (final line in model.beamLines) {
    final depthMm = depthMmPerLine[line.name];
    if (depthMm == null) continue;
    // The width the bill's beam part measures with, from the one place the
    // model keeps it. The per-line map this side used to require is gone: it
    // was never written by anything, and requiring it dropped every beam from
    // the bill while the part above went on measuring them.
    final widthMm = model.beamWidthMm;
    if (widthMm <= 0) continue;
    final belowSlab = fullSection ? depthMm / 1000 : depthMm / 1000 - t;
    if (belowSlab <= 0 || widthMm <= 0) continue;
    var k = 0;
    for (final b in line.beams) {
      k++;
      // The same deduction the totals make (concrete_quantities.dart): a span
      // with a free end has a column at one end only, so half a column comes
      // off, not a whole one. The two files measure the same beam, and they
      // answered 1.25 and 1.00 for a 1.5 m cantilever - two numbers on one
      // screen for one member.
      final endDeduction =
          b.endIsFree ? model.columnSideM / 2 : model.columnSideM;
      final clear = math.max(0.0, b.spanM - endDeduction);
      out.add(
        ConcreteRow(
          id: 'beam_${line.name}_$k',
          partId: 'beams',
          member:
              '${tr('Beam line')} ${line.name} · ${tr('span')} $k/'
              '${line.beams.length}',
          section:
              '${widthMm.toStringAsFixed(0)} × ${depthMm.toStringAsFixed(0)} mm',
          lengthM: clear,
          count: model.floors,
          note: '${_m(belowSlab)} m ${tr('below the slab')}',
          volumeM3: (widthMm / 1000) * belowSlab * clear * model.floors,
        ),
      );
    }
  }
  return out;
}

/// The columns, group by group, at the number their own design holds.
List<ConcreteRow> columnRows(ColumnsDesign columns) => [
  for (final g in columns.groups)
    ConcreteRow(
      id: 'column_${g.code}',
      partId: 'columns',
      member: '${tr('Column group')} ${g.code}',
      section:
          '${g.bMm.toStringAsFixed(0)} × ${g.hMm.toStringAsFixed(0)} mm',
      lengthM: g.groupHeightM,
      volumeM3: g.concreteM3,
    ),
];

/// The footings, one row of reinforced concrete and one of blinding each, at the
/// numbers their own design holds.
List<ConcreteRow> footingRows(FootingsDesign footings) => [
  for (final r in footings.results) ...[
    ConcreteRow(
      id: 'footing_${r.code}',
      partId: 'footings_rc',
      member: '${tr('Footing')} ${r.code}',
      section:
          '${r.sizeBM.toStringAsFixed(0)} × ${r.sizeLM.toStringAsFixed(0)} × '
          '${r.thicknessMm.toStringAsFixed(0)} mm',
      volumeM3: r.concreteM3,
    ),
    ConcreteRow(
      id: 'footing_${r.code}_lean',
      partId: 'footings_lean',
      member: '${tr('Blinding under')} ${r.code}',
      section: tr('lean concrete'),
      volumeM3: r.leanM3,
    ),
  ],
];

/// The stair, run by run. A part with a volume and no rows under it is the
/// exception a reader cannot check: the total carries a number he cannot walk
/// back to a member. The stair is measured per run - the flight that leads up
/// from each floor - so it lists the same way every other part does.
List<ConcreteRow> stairRows(BuildingModel model) {
  final StairQuantity stair = stairQuantityFor(model);
  if (stair.volumeM3 == null || stair.perRunM3 <= 0) {
    // No stair, and the row says which state: a member the page never mentions
    // is a member the reader thinks the building does not have.
    return <ConcreteRow>[
      ConcreteRow(
        id: 'stair',
        partId: 'stair',
        member: tr('Stair'),
        section: '',
        missing: stair.missing ?? tr('the stair is not laid out'),
        missingId: stair.risersPerFlight.isEmpty
            ? 'stair.no_cell_marked'
            : 'stair.does_not_fit',
      ),
    ];
  }
  return <ConcreteRow>[
    for (var i = 0; i < stair.runs; i++)
      ConcreteRow(
        id: 'stair_${i + 1}',
        partId: 'stair',
        member: '${tr('Stair')} ${i + 1}',
        section: '${stair.waistMm.toStringAsFixed(0)} mm',
        volumeM3: stair.perRunM3,
      ),
  ];
}

/// The ties, run by run: the bill carried their total with no line under it.
List<ConcreteRow> tieBeamRows(TieBeamDesign? tieBeams) {
  if (tieBeams == null || !tieBeams.designed) {
    return <ConcreteRow>[
      ConcreteRow(
        id: 'tie_beams',
        partId: 'tie_beams',
        member: tr('Tie beams'),
        section: '',
        missing: tieBeams == null
            ? 'no tie-beam design has run for this project'
            : 'the tie-beam design is refused, so there is no tie to list',
        missingId: tieBeams == null
            ? 'tie_beams.not_designed'
            : (tieBeams.runs.isEmpty ? 'tie_beams.no_run' : 'tie_beams.not_designed'),
      ),
    ];
  }
  return <ConcreteRow>[
    for (final r in tieBeams.runs)
      ConcreteRow(
        id: 'tie_${r.id}',
        partId: 'tie_beams',
        member: '${tr('Tie beam')} ${r.fromColumn}-${r.toColumn}',
        section:
            '${r.widthMm.toStringAsFixed(0)} × ${r.depthMm.toStringAsFixed(0)} mm',
        lengthM: r.clearLengthM,
        volumeM3: r.concreteM3,
      ),
  ];
}

/// The cap, when the project has set one; and when it has not, the row that
/// says which kind of absence this is.
///
/// [inProject] is the caller's answer to "does this building have a cap at
/// all". Null when the caller does not know, and then a missing cap is a
/// missing design - the safe reading.
List<ConcreteRow> pileCapRows(PileCapDesign? cap, {bool? inProject}) =>
    cap == null
    ? <ConcreteRow>[
        ConcreteRow(
          id: 'pile_cap',
          partId: 'pile_cap',
          member: tr('Pile cap'),
          section: '',
          missing: tr((inProject ?? true)
              ? 'the project has set no cap, so no concrete is counted for one'
              : 'the foundation here is the footings on the Footings page: this '
                    'building has no pile cap'),
          missingId: (inProject ?? true)
              ? 'pile_cap.not_set'
              : 'pile_cap.not_in_building',
        ),
      ]
    : [
        ConcreteRow(
          id: 'pile_cap',
          partId: 'pile_cap',
          member: tr('Pile cap'),
          section:
              '${cap.i.lengthMm.toStringAsFixed(0)} × '
              '${cap.i.widthMm.toStringAsFixed(0)} × '
              '${cap.i.thicknessMm.toStringAsFixed(0)} mm',
          volumeM3: cap.concreteM3,
        ),
      ];

/// The rows of one part, and their sum: the number the part prints.
double rowsSum(Iterable<ConcreteRow> rows) =>
    rows.fold(0.0, (a, r) => a + (r.volumeM3 ?? 0));

String _m(double v) => v.toStringAsFixed(2);
