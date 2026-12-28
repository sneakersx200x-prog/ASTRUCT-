
// plate_set.dart
// Kernel types (BBox, Paper, PaperSize, TitleBlock, SheetScale) are supplied by
// the host compilation unit.
import 'dart:math' as math;

import '../src/geom.dart';
import '../src/paper.dart';
import '../src/scale.dart';

/// A drawing waiting to be placed, measured in real millimetres.
class SheetView {
  const SheetView({
    required this.name,
    required this.title,
    required this.extentW,
    required this.extentH,
    required this.scaleDenominator,
    required this.smallestTextMm,
  });


  /// Identifies the view in refusals.
  final String name;

  /// Words for the title band.
  final String title;

  /// Real width.
  final double extentW;

  /// Real height.
  final double extentH;

  /// The scale the view was built at; placement chooses its own.
  final double scaleDenominator;

  /// Height of the view's smallest word at 1:1.

  final double smallestTextMm;
}

/// A view positioned on a sheet, in paper millimetres with y up.
class PlacedSheetView {
  const PlacedSheetView({
    required this.view,
    required this.scaleDenominator,
    required this.box,
    required this.titleBand,
  });

  /// The source view.
  final SheetView view;

  /// Always one of [SheetScale.denominators].

  final double scaleDenominator;

  /// The drawing itself.
  final BBox box;

  /// Directly under [box]; wider than it only when the title needs the room.
  final BBox titleBand;
}

/// One composed plate.
class PlacedSheet {
  const PlacedSheet({
    required this.paper,
    required this.block,
    required this.views,
    required this.number,

    required this.of,
    required this.notes,
  });

  /// Size and orientation of this plate.
  final Paper paper;

  /// Read [TitleBlock.fields]: the caller's entries plus this sheet's `SHEET`
  /// and `SCALE`.
  final TitleBlock block;

  /// Views in shelf order.
  final List<PlacedSheetView> views;

  /// Position in the set, from 1.
  final int number;


  /// Sheets in the set.
  final int of;

  /// General notes, repeated on every sheet.
  final List<String> notes;

  /// Share of the drawing area covered by views and their title bands.
  double get fillRatio {
    final used = views.fold(
      0.0,
      (sum, v) => sum + v.box.w * v.box.h + v.titleBand.w * v.titleBand.h,
    );
    return used / (paper.drawingBox.w * paper.drawingBox.h);
  }


  /// The smallest word on the sheet at the size it prints.
  double get smallestPrintedTextMm => views.fold(
        double.infinity,
        (least, v) =>
            math.min(least, v.view.smallestTextMm / v.scaleDenominator),
      );

  /// The views' common scale, or `AS SHOWN` when they differ.
  String get scaleLabel {
    final used = {for (final v in views) v.scaleDenominator};
    return used.length == 1 ? SheetScale.label(used.single) : 'AS SHOWN';
  }
}

/// The plates composed and the views turned away.
class PlateSetResult {

  const PlateSetResult({required this.sheets, required this.refusals});

  /// Composed plates, in order.
  final List<PlacedSheet> sheets;

  /// One line per view left out, starting with its name.
  final List<String> refusals;

  /// True only when every view was placed.
  bool get ok => refusals.isEmpty;
}

/// Packs views onto standard sheets at standard scales.
class PlateSet {
  const PlateSet({
    this.minTextMm = 2.0,

    this.gutterMm = 8,
    this.titleBandMm = 10,
    this.maxSheets = 6,
  });

  /// Smallest printed word allowed.
  final double minTextMm;

  /// Clear space between neighbouring views and between shelves.
  final double gutterMm;

  /// Height of the band under each view.
  final double titleBandMm;

  /// Views that would need a further sheet are refused.
  final int maxSheets;


  static const double _eps = 1e-6;

  /// Assumed title glyph width per unit of text height.
  static const double _glyphAspect = 0.7;

  /// Composes [views], in order, onto sheets no larger than [paper].
  ///
  /// Each sheet has one scale, the largest drawing that holds its views. A view
  /// joins the first sheet that can still take it legibly, so the set splits
  /// only when it must. All sheets then share the smallest paper size that holds
  /// every one of them at its scale.
  PlateSetResult compose({
    required List<SheetView> views,
    required Paper paper,
    required TitleBlock block,

    required List<String> notes,
  }) {
    final scales = <double>[...SheetScale.denominators]..sort();
    final sizes = _sizesUpTo(paper);
    final asked = sizes.last;
    final groups = <List<SheetView>>[];
    final refusals = <String>[];

    for (final view in views) {
      if (_settle([view], scales, asked) == null) {
        refusals.add(
          '${view.name}: no standard scale places it alone with text of at '
          'least $minTextMm mm',
        );
        continue;
      }

      final home = groups.indexWhere(
        (group) => _settle([...group, view], scales, asked) != null,
      );
      if (home >= 0) {
        groups[home].add(view);
      } else if (groups.length < maxSheets) {
        groups.add([view]);
      } else {
        refusals.add('${view.name}: does not fit within $maxSheets sheets');
      }
    }

    final settled = [for (final g in groups) _settle(g, scales, asked)!];
    final common = sizes.firstWhere((candidate) {
      for (var i = 0; i < groups.length; i++) {
        if (_fit(groups[i], settled[i], candidate) == null) return false;

      }
      return true;
    });

    final sheets = <PlacedSheet>[];
    for (var i = 0; i < groups.length; i++) {
      final (sheetPaper, placed) = _fit(groups[i], settled[i], common)!;
      sheets.add(
        PlacedSheet(
          paper: sheetPaper,
          block: _SheetBlock(
            block,
            'SHEET ${i + 1} OF ${groups.length}',
            SheetScale.label(settled[i]),
          ),
          views: List.unmodifiable(placed),

          number: i + 1,
          of: groups.length,
          notes: List.unmodifiable(notes),
        ),
      );
    }
    return PlateSetResult(
      sheets: List.unmodifiable(sheets),
      refusals: List.unmodifiable(refusals),
    );
  }

  /// Standard sizes no larger than [asked], smallest first, each in both
  /// orientations with the asked one leading.
  List<List<Paper>> _sizesUpTo(Paper asked) {
    final long = math.max(asked.widthMm, asked.heightMm);

    final short = math.min(asked.widthMm, asked.heightMm);
    final landscape = asked.widthMm >= asked.heightMm;
    final sizes = PaperSize.values
        .where((s) => s.longMm <= long + _eps && s.shortMm <= short + _eps)
        .toList()
      ..sort((a, b) => a.longMm.compareTo(b.longMm));
    return [
      for (final size in sizes)
        [
          Paper(size: size, landscape: landscape),
          Paper(size: size, landscape: !landscape),
        ],
    ];
  }

  /// The smallest legible denominator at which [views] share one sheet.

  double? _settle(
    List<SheetView> views,
    List<double> scales,
    List<Paper> orientations,
  ) {
    for (final d in scales) {
      final legible =
          views.every((v) => v.smallestTextMm / d >= minTextMm - _eps);
      if (legible && _fit(views, d, orientations) != null) return d;
    }
    return null;
  }

  (Paper, List<PlacedSheetView>)? _fit(
    List<SheetView> views,
    double d,

    List<Paper> orientations,
  ) {
    for (final paper in orientations) {
      final placed = _shelve(views, d, paper);
      if (placed != null) return (paper, placed);
    }
    return null;
  }

  /// Shelf packing from the top-left; null unless every view lands clear.
  List<PlacedSheetView>? _shelve(
    List<SheetView> views,
    double d,
    Paper paper,
  ) {
    final area = paper.drawingBox;

    final frame = paper.frameBox;
    final block = paper.titleBlockBox;
    final left = math.max(area.minX, frame.minX);
    final right = math.min(area.maxX, frame.maxX);
    final bottom = math.max(area.minY, frame.minY);
    var top = math.min(area.maxY, frame.maxY);
    var x = left;
    var shelf = 0.0;
    final placed = <PlacedSheetView>[];

    for (final view in views) {
      final w = view.extentW / d;
      final h = view.extentH / d;
      if (!(w > 0 && h > 0 && w <= right - left + _eps)) return null;
      final titleW = view.title.length * minTextMm * _glyphAspect;
      final cellW = math.max(w, math.min(titleW, right - left));

      final cellH = h + titleBandMm;

      while (true) {
        if (top - cellH < bottom - _eps) return null;
        if (x + cellW <= right + _eps) {
          final cell = BBox(x, top - cellH, x + cellW, top);
          if (!_overlaps(cell, block)) break;
          x = block.maxX + gutterMm;
        } else if (shelf > 0) {
          top -= shelf + gutterMm;
          x = left;
          shelf = 0;
        } else if (x > left) {
          // Only the title block bars this empty shelf: drop below it.
          top = block.minY - gutterMm;
          x = left;

        } else {
          return null;
        }
      }

      placed.add(
        PlacedSheetView(
          view: view,
          scaleDenominator: d,
          box: BBox(x, top - h, x + w, top),
          titleBand: BBox(x, top - cellH, x + cellW, top - h),
        ),
      );
      x += cellW + gutterMm;
      shelf = math.max(shelf, cellH);
    }

    return placed;
  }

  static bool _overlaps(BBox a, BBox b) =>
      a.minX < b.maxX - _eps &&
      a.maxX > b.minX + _eps &&
      a.minY < b.maxY - _eps &&
      a.maxY > b.minY + _eps;
}

/// The caller's block stamped with one sheet's number and scale.
class _SheetBlock extends TitleBlock {
  _SheetBlock(this._source, this._sheet, this._scale)
      : super(project: '', title: '', sheetNo: _sheet, scale: _scale);

  final TitleBlock _source;

  final String _sheet;
  final String _scale;

  @override
  Map<String, String> get fields => <String, String>{
        ..._source.fields,
        'SHEET': _sheet,
        'SCALE': _scale,
      };
}