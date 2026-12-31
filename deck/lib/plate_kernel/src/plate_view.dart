/// The plate view: what one drawing on a sheet is, as data.
///
/// This is the contract between the generators (which know the element) and the
/// composer (which decides where it goes). A view carries its own extent, its
/// own text sizes and its marks, all measured from the entities it holds, so a
/// number in this object can never disagree with the drawing it describes.
library;

import 'entity.dart';
import 'geom.dart';
import 'layer.dart';

/// One entity of a view, flattened for a reader that does not share the class
/// hierarchy: points in model millimetres, the layer and the pen it plots with.
class PlateEntity {
  const PlateEntity({
    required this.kind,
    required this.layer,
    required this.weightMm,
    this.points = const <Pt>[],
    this.center,
    this.radiusMm,
    this.text,
    this.heightMm,
    this.rotationDeg = 0,
    this.ref,
  });

  final EntityKind kind;
  final String layer;
  final double weightMm;
  final List<Pt> points;
  final Pt? center;
  final double? radiusMm;
  final String? text;
  final double? heightMm;
  final double rotationDeg;

  /// What the entity says, when it says something: a dimension's number, a bar
  /// mark's call.
  final String? ref;
}

/// A named drawing of one element, ready to be placed.
class PlateView {
  PlateView({
    required this.label,
    required this.view,
    this.elementRef,
    this.notes = const <String>[],
    this.detailOf,
    this.layerSet,
    this.minScaleDenominator = 5,
    this.maxScaleDenominator,
    this.notToScale = false,
    this.groupKey,
  });

  /// What the plate prints under the view, e.g. `STAIR ST1 - PLAN`.
  final String label;

  /// True for a view that is not drawn to a scale: a schedule, a notes page, a
  /// key plan. Its geometry is printed millimetres, and the block says so
  /// instead of printing a scale the drawing does not have.
  ///
  /// A sheet either carries scaled drawings or does not: a not-to-scale sheet
  /// holding one drawing to scale would print a scale for the whole sheet and
  /// be wrong about the drawing. The composer refuses that mix by name.
  final bool notToScale;

  /// What this view belongs with, when it is one drawing of a set that reads
  /// together: a footing's plan and the section cut through it are one thing to
  /// a reader, and the composer keeps a group in one column, the plan over its
  /// own section, so the pair is never split across a sheet.
  final String? groupKey;

  final View view;

  /// The element this view is of, e.g. `ST1`. Two views of the same element
  /// must be of the same element, and the self-check compares them.
  final String? elementRef;

  /// Lines that belong to this view alone, printed under its title.
  final List<String> notes;

  /// The cut a section is taken on, e.g. `A-A`, when this view is a section.
  final String? detailOf;

  final LayerSet? layerSet;

  /// The smallest drawing this view is worth: a beam section at 1:50 is a
  /// rectangle with marks that cannot fit round it. The layout will not draw
  /// the plate at a scale smaller than this, whatever room the sheet has.
  final double minScaleDenominator;

  /// The largest denominator this view may be drawn at: the smallest the
  /// drawing may print. A schedule's typical section at 1:5 fills a sheet with
  /// one column, so a schedule stops there.
  ///
  /// The default is the whole standard range, not one scale. Both limits used
  /// to default to 5, which meant a view that never stated its limits could be
  /// placed at 1:5 and nowhere else - and the composer, asked for a sheet,
  /// answered that the plate fitted no standard scale at all. A default that
  /// silently narrows a choice to one value is a decision nobody made.
  ///
  /// Null means the view never said. It is not a default of 200: a plate that
  /// may print at 1:200 is a plate nobody defended, and a beam detail at 1:200
  /// prints its bars a fifth of a millimetre apart. A scaled view that declares
  /// nothing is refused by name; a not-to-scale view has no denominator to
  /// declare and is not asked for one.
  final double? maxScaleDenominator;

  /// The same view with the scales it may be drawn at.
  PlateView withScaleLimits({double? min, double? max}) => PlateView(
        label: label,
        view: view,
        elementRef: elementRef,
        notes: notes,
        detailOf: detailOf,
        layerSet: layerSet,
        minScaleDenominator: min ?? minScaleDenominator,
        maxScaleDenominator: max ?? maxScaleDenominator,
        notToScale: notToScale,
        groupKey: groupKey,
      );

  /// The same view with different notes, and nothing else changed.
  ///
  /// A wrap that rebuilds the view field by field loses whichever field it
  /// forgets: the stair's notes wrapper dropped `notToScale`, so a bar schedule
  /// came out as a scaled drawing and printed a scale, and dropped `groupKey`,
  /// so a plan lost the section it is read with. Copying the whole view and
  /// replacing one field is the only version that cannot lose one.
  PlateView withNotes(List<String> newNotes) => PlateView(
        label: label,
        view: view,
        elementRef: elementRef,
        notes: newNotes,
        detailOf: detailOf,
        layerSet: layerSet,
        minScaleDenominator: minScaleDenominator,
        maxScaleDenominator: maxScaleDenominator,
        notToScale: notToScale,
        groupKey: groupKey,
      );

  /// The notes this view prints, wrapped to a band [widthMm] wide.
  ///
  /// The band under a view has to be as tall as the text that lands in it, and
  /// a line of text is not a line on the paper: a note that runs past the band
  /// wraps, and a band measured on the number of notes is short by every wrap.
  /// The wrapping is one function so the composer and the emitter agree on it.
  List<String> notesWrapped(double widthMm, {double textMm = 2.5}) {
    final List<String> out = <String>[];
    for (final String note in notes) {
      final List<String> words = note.split(' ');
      var line = '';
      for (final String word in words) {
        final String trial = line.isEmpty ? word : '$line $word';
        if (TextMetrics.widthMm(trial, textMm) > widthMm && line.isNotEmpty) {
          out.add(line);
          line = word;
        } else {
          line = trial;
        }
      }
      if (line.isNotEmpty) out.add(line);
    }
    return out;
  }

  String get name => view.name;
  double get scaleDenominator => view.scaleDenominator;

  /// The margin a view needs around its geometry: arrows, the number on a
  /// dimension, and the ticks on a cut line all sit outside the box the entities
  /// report, and a view placed on its bare bounds loses them off the edge.
  double get padMm => 8 * scaleDenominator;

  /// The size of the drawing, in real millimetres, measured from its entities
  /// and the margin they need.
  double get extentW => view.bounds.w + 2 * padMm;
  double get extentH => view.bounds.h + 2 * padMm;

  /// The smallest word in the view, in model millimetres.
  double get smallestTextMm => view.smallestTextMm;

  /// The height most of the words are set at, in model millimetres.
  double get modalTextMm {
    final tally = <double, int>{};
    for (final e in view.entities) {
      if (e is Txt) {
        final k = double.parse(e.heightMm.toStringAsFixed(3));
        tally[k] = (tally[k] ?? 0) + 1;
      }
    }
    if (tally.isEmpty) return 0;
    var best = tally.keys.first;
    var bestCount = 0;
    for (final entry in tally.entries) {
      if (entry.value > bestCount) {
        best = entry.key;
        bestCount = entry.value;
      }
    }
    return best;
  }

  /// The bar marks that appear in this view.
  List<String> get marks {
    final out = <String>[];
    for (final e in view.entities) {
      if (e is BarMarkE && !out.contains(e.barTag)) out.add(e.barTag);
    }
    return out;
  }

  /// Every word, for a checker that measures the text.
  Iterable<Txt> get texts => view.entities.whereType<Txt>();

  List<PlateEntity> get entities {
    final out = <PlateEntity>[];
    for (final e in view.entities) {
      final weight = layerSet != null && layerSet!.has(e.layer)
          ? layerSet![e.layer].weightMm
          : LineWeight.w025;
      out.add(_flatten(e, weight));
    }
    return out;
  }

  static PlateEntity _flatten(Ent e, double weight) => switch (e) {
    Seg s => PlateEntity(
      kind: EntityKind.seg,
      layer: s.layer,
      weightMm: weight,
      points: <Pt>[s.a, s.b],
    ),
    Poly p => PlateEntity(
      kind: EntityKind.poly,
      layer: p.layer,
      weightMm: weight,
      points: p.points,
    ),
    SolidE s => PlateEntity(
      kind: EntityKind.solid,
      layer: s.layer,
      weightMm: weight,
      points: s.points,
    ),
    HatchE h => PlateEntity(
      kind: EntityKind.hatch,
      layer: h.layer,
      weightMm: weight,
      points: h.boundary,
    ),
    CircleE c => PlateEntity(
      kind: EntityKind.circle,
      layer: c.layer,
      weightMm: weight,
      center: c.center,
      radiusMm: c.radiusMm,
    ),
    ArcE a => PlateEntity(
      kind: EntityKind.arc,
      layer: a.layer,
      weightMm: weight,
      center: a.center,
      radiusMm: a.radiusMm,
      points: <Pt>[a.startPoint, a.endPoint],
    ),
    Txt t => PlateEntity(
      kind: EntityKind.text,
      layer: t.layer,
      weightMm: weight,
      points: <Pt>[t.at],
      text: t.text,
      heightMm: t.heightMm,
      rotationDeg: t.rotationDeg,
    ),
    DimE d => PlateEntity(
      kind: EntityKind.dim,
      layer: d.layer,
      weightMm: weight,
      points: d.dimensionLine,
      ref: d.label,
    ),
    LeaderE l => PlateEntity(
      kind: EntityKind.leader,
      layer: l.layer,
      weightMm: weight,
      points: l.points,
    ),
    BarMarkE b => PlateEntity(
      kind: EntityKind.barMark,
      layer: b.layer,
      weightMm: weight,
      center: b.center,
      radiusMm: b.radiusMm,
      text: b.call,
      ref: b.barTag,
    ),
    SectionCutE s => PlateEntity(
      kind: EntityKind.sectionCut,
      layer: s.layer,
      weightMm: weight,
      points: <Pt>[s.a, s.b],
      ref: s.letter,
    ),
    _ => PlateEntity(kind: EntityKind.poly, layer: e.layer, weightMm: weight),
  };

  /// The view's own counts, for the report the exporter prints.
  Map<EntityKind, int> get counts => view.counts;
}

/// The mapping from model millimetres to paper millimetres for one placed view.
class PaperMap {
  const PaperMap({
    required this.origin,
    required this.modelMin,
    required this.scale,
  });

  /// Where the view's lower-left model corner lands, in paper millimetres.
  final Pt origin;

  /// The lower-left corner of the view in model millimetres.
  final Pt modelMin;

  /// The scale denominator: model / paper.
  final double scale;

  Pt toPaper(Pt model) => Pt(
    origin.x + (model.x - modelMin.x) / scale,
    origin.y + (model.y - modelMin.y) / scale,
  );

  Pt toModel(Pt paper) => Pt(
    modelMin.x + (paper.x - origin.x) * scale,
    modelMin.y + (paper.y - origin.y) * scale,
  );

  /// A model length in paper millimetres.
  double len(double modelMm) => modelMm / scale;

  /// A paper length in model millimetres.
  double modelLen(double paperMm) => paperMm * scale;

  BBox box(BBox model) => BBox(
    origin.x + (model.minX - modelMin.x) / scale,
    origin.y + (model.minY - modelMin.y) / scale,
    origin.x + (model.maxX - modelMin.x) / scale,
    origin.y + (model.maxY - modelMin.y) / scale,
  );
}
