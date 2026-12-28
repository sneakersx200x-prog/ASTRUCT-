/// Placing views on paper: the composer's arithmetic, and its refusals.
///
/// Two rules are enforced here rather than documented:
///
///  * a view is drawn at one of [SheetScale]'s standards, chosen as the largest
///    drawing that fits;
///  * a scale that prints any word smaller than [minTextMm] is not a candidate.
///    The engine does not shrink a drawing to make it fit: it goes to the next
///    standard scale, and when no scale can hold the words it splits the plate
///    into another sheet, and when that fails too it refuses by name.
library;

import 'geom.dart';
import 'paper.dart';
import 'plate_view.dart';
import 'scale.dart';

/// One view, placed: where its model origin lands, at what scale.
class PlacedView {
  const PlacedView({
    required this.view,
    required this.scaleDenominator,
    required this.box,
    required this.map,
    required this.titleBox,
  });

  final PlateView view;
  final double scaleDenominator;

  /// The drawing's own box on the paper, in paper millimetres.
  final BBox box;

  /// The box the view's title and notes occupy under it.
  final BBox titleBox;

  final PaperMap map;

  /// The printed height of the smallest word in this view.
  double get smallestPrintedTextMm => view.smallestTextMm / scaleDenominator;

  /// Everything the view occupies, drawing and title together.
  BBox get totalBox => box.union(titleBox);
}

/// One sheet of a set: the paper, the block, the views on it.
class SheetLayout {
  const SheetLayout({
    required this.paper,
    required this.block,
    required this.views,
    required this.sheetNumber,
    required this.sheetCount,
    this.notes = const <String>[],
    this.refusals = const <String>[],
  });

  final Paper paper;
  final TitleBlock block;
  final List<PlacedView> views;

  /// This sheet's place in the set: 1 of 3.
  final int sheetNumber;
  final int sheetCount;

  final List<String> notes;

  /// Why this layout is not publishable. Empty means it is.
  final List<String> refusals;

  bool get ok => refusals.isEmpty;

  /// The share of the drawing area the views cover.
  double get fillRatio {
    final area = paper.drawingBox.w * paper.drawingBox.h;
    if (area <= 0) return 0;
    var used = 0.0;
    for (final v in views) {
      used += v.box.w * v.box.h;
    }
    return used / area;
  }

  double get smallestPrintedTextMm {
    var m = double.infinity;
    for (final v in views) {
      if (v.smallestPrintedTextMm < m) m = v.smallestPrintedTextMm;
    }
    return m.isFinite ? m : 0;
  }

  /// The scale printed in the block: one number when every view shares it.
  String get scaleLabel {
    final set = <double>{for (final v in views) v.scaleDenominator};
    if (set.length == 1) return SheetScale.label(set.first);
    return 'AS SHOWN';
  }
}

/// The outcome of composing a set: sheets, or the reasons there are none.
class LayoutResult {
  const LayoutResult({
    required this.sheets,
    required this.refusals,
    required this.minTextMm,
  });

  final List<SheetLayout> sheets;
  final List<String> refusals;
  final double minTextMm;

  bool get ok => sheets.isNotEmpty && refusals.isEmpty;
}

/// Packs views onto paper at standard scales.
class LayoutEngine {
  const LayoutEngine({
    this.minTextMm = 2.0,
    this.gutterMm = 8,
    this.titleHeightMm = 10,
    this.titleGapMm = 2,
    this.allowSplit = true,
  });

  /// The smallest printed word a plate may carry, in millimetres.
  final double minTextMm;

  /// The space between two views on the paper.
  final double gutterMm;

  /// The band under a view for its title and notes.
  final double titleHeightMm;

  final double titleGapMm;

  /// Whether a set that does not fit one sheet may run to several.
  final bool allowSplit;

  LayoutResult compose({
    required List<PlateView> views,
    required Paper paper,
    required TitleBlock block,
    List<String> notes = const <String>[],
  }) {
    if (views.isEmpty) {
      return const LayoutResult(
        sheets: <SheetLayout>[],
        refusals: <String>['The plate has no views'],
        minTextMm: 2.0,
      );
    }

    // Both ways up, and the fuller sheet wins: a drawing that fills a third of
    // its paper is a big sheet for a small drawing, and the orientation is free.
    final candidates = <SheetLayout>[];
    for (final landscape in <bool>[true, false]) {
      final p = Paper(
        size: paper.size,
        landscape: landscape,
        titleBlockWidthMm: paper.titleBlockWidthMm,
        titleBlockHeightMm: paper.titleBlockHeightMm,
      );
      final area = p.drawingBox;
      for (final d in SheetScale.denominators) {
        final sheet = _tryPlace(views, area, d, p, block, notes);
        if (sheet != null) {
          candidates.add(sheet);
          break;
        }
      }
    }
    if (candidates.isNotEmpty) {
      candidates.sort((a, b) => b.fillRatio.compareTo(a.fillRatio));
      final best = candidates.first;
      // The drawing is at its scale now; the paper it sits on is not settled.
      // A sheet that holds a 1:20 drawing with two thirds of its field empty is
      // a big sheet for a small drawing, so the smallest standard sheet that
      // still holds every view at this scale is the one to use. It never grows
      // past what the caller asked for.
      final trimmed = _smallestSheetFor(
        views: views,
        scale: best.views.first.scaleDenominator,
        largest: paper.size,
        block: block,
        notes: notes,
      );
      return LayoutResult(
        sheets: <SheetLayout>[trimmed ?? best],
        refusals: const <String>[],
        minTextMm: minTextMm,
      );
    }
    final area = paper.drawingBox;

    final reasons = <String>[];
    for (final v in views) {
      if (!v.smallestTextMm.isFinite) continue;
      final printed = v.smallestTextMm / SheetScale.denominators.last;
      if (printed < minTextMm - 1e-9) {
        reasons.add(
          '${v.label}: its smallest word prints '
          '${printed.toStringAsFixed(2)} mm even at 1:200, under the '
          '${minTextMm.toStringAsFixed(1)} mm minimum',
        );
      }
    }

    if (!allowSplit) {
      return LayoutResult(
        sheets: const <SheetLayout>[],
        refusals: <String>[
          'The set does not fit ${paper.size.code} at any standard scale with '
          'words at ${minTextMm.toStringAsFixed(1)} mm or more',
          ...reasons,
        ],
        minTextMm: minTextMm,
      );
    }

    // Split: the largest scale that carries the most of what is left, sheet by
    // sheet, until every view is placed.
    final sheets = <SheetLayout>[];
    final pending = List<PlateView>.of(views);
    var guard = 0;
    while (pending.isNotEmpty && guard++ < 30) {
      double? chosen;
      var bestGroup = <PlateView>[];
      for (final d in SheetScale.denominators) {
        final group = <PlateView>[];
        for (final v in pending) {
          if (v.smallestTextMm.isFinite &&
              v.smallestTextMm / d < minTextMm - 1e-9) {
            continue;
          }
          if (_tryPlace(<PlateView>[...group, v], area, d, paper, block, notes) !=
              null) {
            group.add(v);
          }
        }
        if (group.length > bestGroup.length) {
          bestGroup = group;
          chosen = d;
        }
        if (group.length == pending.length) {
          chosen = d;
          bestGroup = group;
          break;
        }
      }
      if (chosen == null || bestGroup.isEmpty) {
        return LayoutResult(
          sheets: sheets,
          refusals: <String>[
            '${pending.first.label} cannot be placed on ${paper.size.code} at '
            'any standard scale with words at '
            '${minTextMm.toStringAsFixed(1)} mm or more',
            ...reasons,
          ],
          minTextMm: minTextMm,
        );
      }
      final sheet =
          _tryPlace(bestGroup, area, chosen, paper, block, notes)!;
      sheets.add(sheet);
      pending.removeWhere(bestGroup.contains);
    }

    return LayoutResult(
      sheets: <SheetLayout>[
        for (var i = 0; i < sheets.length; i++)
          SheetLayout(
            paper: sheets[i].paper,
            block: sheets[i].block,
            views: sheets[i].views,
            sheetNumber: i + 1,
            sheetCount: sheets.length,
            notes: sheets[i].notes,
          ),
      ],
      refusals: const <String>[],
      minTextMm: minTextMm,
    );
  }

  /// The smallest standard sheet, no larger than [largest], that holds every
  /// view at [scale].
  SheetLayout? _smallestSheetFor({
    required List<PlateView> views,
    required double scale,
    required PaperSize largest,
    required TitleBlock block,
    required List<String> notes,
  }) {
    for (final size in PaperSize.values.reversed.toList()) {
      if (size.index < largest.index) break;
      for (final landscape in <bool>[true, false]) {
        final p = Paper(size: size, landscape: landscape);
        final sheet = _tryPlace(views, p.drawingBox, scale, p, block, notes);
        if (sheet != null) return sheet;
      }
    }
    return null;
  }

  /// One attempt: every view at scale [d], shelved left to right and top to
  /// bottom inside [area]. Null when they do not all fit.
  SheetLayout? _tryPlace(
    List<PlateView> views,
    BBox area,
    double d,
    Paper paper,
    TitleBlock block,
    List<String> notes,
  ) {
    final placed = <PlacedView>[];
    var x = area.minX;
    var y = area.maxY;
    var shelfHeight = 0.0;

    for (final v in views) {
      if (v.smallestTextMm.isFinite &&
          v.smallestTextMm / d < minTextMm - 1e-9) {
        return null;
      }
      final w = v.extentW / d;
      final h = v.extentH / d;
      final totalH = h + titleGapMm + titleHeightMm;
      if (w > area.w + 1e-9 || totalH > area.h + 1e-9) return null;
      if (x + w > area.maxX + 1e-9) {
        x = area.minX;
        y -= shelfHeight + gutterMm;
        shelfHeight = 0;
      }
      if (y - totalH < area.minY - 1e-9) return null;

      final box = BBox(x, y - h, x + w, y);
      final titleBox =
          BBox(x, y - h - titleGapMm - titleHeightMm, x + w, y - h - titleGapMm);
      placed.add(
        PlacedView(
          view: v,
          scaleDenominator: d,
          box: box,
          map: PaperMap(
            origin: box.lowerLeft,
            modelMin: v.view.bounds.lowerLeft - Pt(v.padMm, v.padMm),
            scale: d,
          ),
          titleBox: titleBox,
        ),
      );
      x += w + gutterMm;
      if (totalH > shelfHeight) shelfHeight = totalH;
    }

    // The title block may not be covered by a view.
    final tb = paper.titleBlockBox;
    for (final p in placed) {
      if (p.totalBox.overlaps(tb.expand(1))) return null;
    }

    // Centre what was placed in the field: a set stacked against the top edge
    // with the lower half of the paper empty reads as a plate that ran out of
    // content, not as one that was composed.
    if (placed.isNotEmpty) {
      var used = placed.first.totalBox;
      for (final p in placed.skip(1)) {
        used = used.union(p.totalBox);
      }
      final shift = (area.minY + (area.h - used.h) / 2) - used.minY;
      if (shift.abs() > 0.5) {
        for (var i = 0; i < placed.length; i++) {
          final p = placed[i];
          final box = p.box.translated(Pt(0, shift));
          placed[i] = PlacedView(
            view: p.view,
            scaleDenominator: p.scaleDenominator,
            box: box,
            map: PaperMap(
              origin: box.lowerLeft,
              modelMin: p.map.modelMin,
              scale: p.map.scale,
            ),
            titleBox: p.titleBox.translated(Pt(0, shift)),
          );
        }
      }
    }

    return SheetLayout(
      paper: paper,
      block: block,
      views: placed,
      sheetNumber: 1,
      sheetCount: 1,
      notes: notes,
    );
  }
}
