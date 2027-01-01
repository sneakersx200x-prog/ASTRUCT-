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

import 'dart:math' as math;

import 'entity.dart';
import 'geom.dart';
import 'layer.dart';
import 'paper.dart';
import 'emit.dart';
import 'verify.dart';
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

  /// The length of every drawn line in this view, times the width it prints at.
  ///
  /// The box measure counts a slab plan's whole footprint as ink, so a plan
  /// that is mostly white paper reads as a full sheet; this counts the lines.
  double get lineInkMm2 {
    var ink = 0.0;
    const double weightMm = 0.25; // the thinnest printed line the plates use
    for (final e in view.view.entities) {
      if (e.layer == LayerCatalog.text) continue;
      if (e.layer == LayerCatalog.dims) continue;
      final double mm = switch (e) {
        Seg s => s.length,
        Poly p => _polyLength(p),
        CircleE c => 2 * math.pi * c.radiusMm,
        ArcE a => (a.endDeg - a.startDeg).abs() / 360 * 2 * math.pi * a.radiusMm,
        _ => 0.0,
      };
      ink += (mm / scaleDenominator) * weightMm;
    }
    return ink;
  }

  double _polyLength(Poly p) {
    var mm = 0.0;
    for (var i = 1; i < p.points.length; i++) {
      mm += p.points[i - 1].dist(p.points[i]);
    }
    if (p.closed && p.points.length > 2) {
      mm += p.points.last.dist(p.points.first);
    }
    return mm;
  }

  /// The printed height of the smallest word in this view.
  double get smallestPrintedTextMm => view.smallestTextMm / scaleDenominator;

  /// Everything the view occupies, drawing and title together.
  BBox get totalBox => box.union(titleBox);

  /// The area the drawing's own ink covers on the paper, in square millimetres.
  ///
  /// The annotation layers are left out: a dimension chain runs the whole width
  /// of a plan and a north arrow sits at a corner, and neither is the drawing.
  /// What is left is the outline, the steel, the hatches and the centre lines.
  double get inkAreaMm2 {
    // The building's own outline: the walls of the beam, the edges of the slab,
    // the plan's footprint. The grid lines run metres past the plan and the
    // bubbles sit outside it, so a box drawn round everything is a box round
    // the sheet's furniture, not round the drawing.
    BBox? ink;
    for (final e in view.view.entities) {
      if (e.layer != LayerCatalog.outline) continue;
      ink = ink == null ? e.bounds : ink.union(e.bounds);
    }
    // A view drawn without an outline layer - a section whose concrete edge is
    // on the dimension layer, a sketch of lines - has a drawing on it and no
    // outline to measure. Reporting zero says the sheet is empty while a reader
    // is looking at a drawing, so the lines it does have are measured instead.
    if (ink == null) {
      for (final e in view.view.entities) {
        if (e.layer == LayerCatalog.text) continue;
        ink = ink == null ? e.bounds : ink.union(e.bounds);
      }
    }
    if (ink == null) return 0;
    return (ink.w / scaleDenominator) * (ink.h / scaleDenominator);
  }

}

/// One sheet of a set: the paper, the block, the views on it.
class SheetLayout {
  const SheetLayout({
    required this.paper,
    required this.block,
    required this.views,
    required this.sheetNumber,
    required this.sheetCount,
    this.sheetLabel = '',
    this.notes = const <String>[],
    this.refusals = const <String>[],
    this.reason = '',
    this.notToScale = false,
    this.scaleText,
  });

  final Paper paper;
  final TitleBlock block;
  final List<PlacedView> views;

  /// This sheet's place in the set: 1 of 3.
  final int sheetNumber;
  final int sheetCount;

  /// The number printed on the sheet: S-03A, S-10. It comes from the register,
  /// through the plate's own title block, and never from this sheet's position
  /// in the list - a plate regenerated in a different order keeps its number.
  final String sheetLabel;

  final List<String> notes;

  /// Why this layout is not publishable. Empty means it is.
  final List<String> refusals;

  /// True when the sheet carries no scaled drawing, and prints no scale.
  final bool notToScale;

  /// The scale the block prints, when it is not one the views decide.
  ///
  /// A refused plate has no geometry, so there is no scale to measure: the
  /// block prints a dash, which says "no number here" rather than naming a
  /// paper and a ratio nobody chose.
  final String? scaleText;

  /// Why this paper and this scale: printed on the sheet, so the reader can
  /// see the plate was chosen and not merely produced.
  final String reason;

  bool get ok => refusals.isEmpty;

  /// The share of the drawing area the drawings themselves cover.
  ///
  /// Not the view's box: the box carries the north arrow, the dimension chains
  /// and the notes, and one arrow at the corner stretched a plan's box until
  /// the sheet read 60% full while the drawing took a tenth of the paper. This
  /// measures the outline, the steel and the hatches - the ink a reader sees.
  double get fillRatio {
    final area = paper.drawingBox.w * paper.drawingBox.h;
    if (area <= 0) return 0;
    var used = 0.0;
    for (final v in views) {
      used += v.inkAreaMm2;
    }
    return used / area;
  }

  /// The share of the drawing area the placed views take, box and all.
  ///
  /// This is the number that answers "how much of the sheet do the drawings
  /// use", and the only one of the three that moves when a view is added: the
  /// slab plate's four views take 59 per cent of an A1 and 49 per cent of an
  /// A2. A paper chosen on a measure that ignores added views is chosen blind.
  double get viewCoverage {
    final area = paper.drawingBox.w * paper.drawingBox.h;
    if (area <= 0) return 0;
    BBox? used;
    for (final v in views) {
      used = used == null ? v.box : used.union(v.box);
    }
    if (used == null) return 0;
    return (used.w * used.h) / area;
  }

  /// The share of the drawing area the printed lines actually cover.
  ///
  /// Length of every drawn line times the width it prints at. A different
  /// question from [viewCoverage] and a much smaller number - 1.3 per cent for
  /// the same slab plate - because a drawing is thin lines on white paper. It
  /// is the honest answer to "how full is this sheet" in a report, and the
  /// wrong number to choose a paper on.
  double get inkFill {
    final area = paper.drawingBox.w * paper.drawingBox.h;
    if (area <= 0) return 0;
    var ink = 0.0;
    for (final v in views) {
      ink += v.lineInkMm2;
    }
    return ink / area;
  }

  double get smallestPrintedTextMm {
    var m = double.infinity;
    for (final v in views) {
      if (v.smallestPrintedTextMm < m) m = v.smallestPrintedTextMm;
    }
    // A sheet with no views has no word that could be too small: the refusal
    // sheet is the whole point of that case, and its reasons print at the size
    // the notes are set in. Returning zero made every readability check read
    // "the smallest word prints at 0.00 mm" about a sheet that holds no words
    // at all, and turned a named refusal back into an unnamed one.
    return m;
  }

  /// The scale printed in the block: one number when every view shares it.
  String get scaleLabel {
    if (scaleText != null) return scaleText!;
    if (notToScale) return kNotToScale;
    // Views that are not to scale carry no denominator to print. A sheet of a
    // table and one section has one scale on it, not two.
    final set = <double>{
      for (final v in views)
        if (!v.view.notToScale) v.scaleDenominator,
    }.toList()
      ..sort();
    if (set.isEmpty) return kNotToScale;
    if (set.length == 1) return SheetScale.label(set.first);
    // More than one scale on the sheet, and each one printed: "AS SHOWN" told
    // the reader nothing they could measure from, and a sheet whose sections
    // are 1:5 and whose elevation is 1:20 is a normal shop drawing.
    return set.map(SheetScale.label).join(', ');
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

/// One plate of a set: its views, its block and its own notes.
class PlateRequest {
  const PlateRequest({
    required this.views,
    required this.block,
    this.notes = const <String>[],
    this.viewsAt,
  });

  final List<PlateView> views;
  final TitleBlock block;
  final List<String> notes;

  /// The plate built at a scale the composer is trying.
  ///
  /// A generator sizes its words and its dimension band in printed
  /// millimetres, so views built at 1:50 carry annotations twice as wide when
  /// the composer tries 1:25. Without this the set is only ever laid out at the
  /// scale its views were built for, and the sheet it could have filled is
  /// refused.
  final List<PlateView> Function(double denominator)? viewsAt;
}

/// Packs views onto paper at standard scales.
/// A view's real footprint on the paper, in paper millimetres, measured from
/// its declared box corner: [left] and [bottom] are negative when the ink
/// reaches past that corner.
class _InkBox {
  const _InkBox(this.left, this.bottom, this.w, this.h);
  final double left;
  final double bottom;
  final double w;
  final double h;
}

/// Measured ink, kept per view and scale: a composer tries the same views at
/// the same scale in several arrangements and the measurement does not change.
final Map<String, _InkBox> _inkMemo = <String, _InkBox>{};

class LayoutEngine {
  /// Prints the composer's scale decision for every paper and scale it tries,
  /// with the reason on the same line. Off unless a caller turns it on: a
  /// refusal that says nothing is how a plate split into two sheets while every
  /// sheet it built passed its own check.
  static bool traceScale = false;

  const LayoutEngine({
    this.minTextMm = 2.0,
    this.gutterMm = 8,
    this.titleHeightMm = 10,
    this.titleGapMm = 2,
    this.allowSplit = true,
    this.readableTextMm = 2.5,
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

  /// The smallest printed word a plate is allowed to end up with. A sheet that
  /// cannot reach it is not the sheet for this set, however full it looks.
  final double readableTextMm;

  /// A set of plates on one paper size.
  ///
  /// A set of A1, A2 and A3 sheets is a set nobody prints. The size is chosen
  /// for the set: the smallest one every plate can be drawn on with its words
  /// at the readable size. Each plate then takes the scale that fills its own
  /// sheet at that size.
  LayoutResult composeSet({
    required List<PlateRequest> plates,
    required Paper paper,
    PaperSize smallest = PaperSize.a4,
  }) {
    if (plates.isEmpty) {
      return const LayoutResult(
        sheets: <SheetLayout>[],
        refusals: <String>['The set has no plates'],
        minTextMm: 2.0,
      );
    }
    // Every size up to the one asked for is measured, and the set goes on the
    // sheet that gives it the biggest scale: a plan that fits A3 at 1:50 also
    // fits A1 at 1:20, and the 1:20 is the sheet a reader can read. The paper
    // is the tie-break, not the first thing chosen.
    List<SheetLayout>? bestSet;
    List<String> bestWhy = const <String>[];
    // One sentence per paper size that could not take the set, kept so the
    // refusal can name the size that came closest instead of saying that none
    // of them worked. "A2: BEAM SCHEDULE needs 154 mm in a 150 mm box" is a
    // number an engineer can act on.
    final Map<String, String> failedOn = <String, String>{};
    for (final size in PaperSize.values.reversed) {
      if (size.index > smallest.index) continue;
      if (size.index < paper.size.index) break;
      final p = Paper(
        size: size,
        landscape: paper.landscape ?? true,
        titleBlockWidthMm: paper.titleBlockWidthMm,
        titleBlockHeightMm: paper.titleBlockHeightMm,
      );
      if (LayoutEngine.traceScale) {
        // ignore: avoid_print
        print('SET(composeSet) size=${size.code} for ${plates.length} plate(s)');
      }
      final sheets = <SheetLayout>[];
      final List<String> why = <String>[];
      final List<String> noFit = <String>[];
      var allFit = true;
      for (final plate in plates) {
        final List<SheetLayout> made = _onSize(plate, p, noFit: noFit);
        if (made.isEmpty) {
          allFit = false;
          // What this size could not take, named. The walk goes on to a bigger
          // paper; if none of them works, this is the sentence the reader gets
          // instead of "no single sheet size holds it".
          for (final String r in noFit) {
            failedOn[size.code] = r;
          }
          noFit.clear();
          break;
        }
        if (made.length == 1) {
          sheets.add(made.first);
          why.addAll(made.first.refusals);
          continue;
        }
        // A plate that needed more than one sheet is numbered with a letter,
        // the way the register already numbers a multi-sheet plate: S-01a,
        // S-01b. The sheet count the block prints is the set's, set below.
        final String base = made.first.block.sheetNo;
        for (var i = 0; i < made.length; i++) {
          why.addAll(made[i].refusals);
          sheets.add(_labelled(
            made[i],
            sheetLabelFor(base, i, made.length),
            i + 1,
            made.length,
          ));
        }
      }
      if (!allFit) continue;
      final List<SheetLayout> candidate = _asSet(sheets, paper, plates);
      if (bestSet == null || _betterSet(candidate, bestSet)) {
        bestSet = candidate;
        bestWhy = why;
      }
    }
    if (bestSet != null) {
      return LayoutResult(
        sheets: bestSet,
        // A set can be published and still be short: the sheets that came out
        // are kept, and what did not fit travels with them instead of being
        // swallowed here.
        refusals: bestWhy,
        minTextMm: minTextMm,
      );
    }
    // The largest paper is the closest to fitting: the walk goes down from A0,
    // so the last size that failed is the smallest, and its shortfall is the
    // biggest. Name the largest one that has a sentence.
    final String closest = <String>[
      for (final size in PaperSize.values)
        if (failedOn[size.code] != null) failedOn[size.code]!,
    ].firstOrNull ??
        'No single sheet size holds every plate of the set with its words at '
            '${readableTextMm.toStringAsFixed(1)} mm';
    return LayoutResult(
      sheets: const <SheetLayout>[],
      refusals: <String>[closest],
      minTextMm: minTextMm,
    );
  }

  /// The plates numbered as one set: sheet 1 of 2, sheet 2 of 2.
  List<SheetLayout> _asSet(
    List<SheetLayout> sheets,
    Paper paper,
    List<PlateRequest> plates,
  ) =>
      <SheetLayout>[
        for (var i = 0; i < sheets.length; i++)
          SheetLayout(
            paper: sheets[i].paper,
            block: sheets[i].block.withSheetNo(
              sheets[i].block.sheetNo,
              scaleLabel: sheets[i].scaleLabel,
            ),
            views: sheets[i].views,
            sheetNumber: i + 1,
            sheetCount: sheets.length,
            sheetLabel: sheets[i].block.sheetNo,
            notes: sheets[i].notes,
            refusals: sheets[i].refusals,
            reason: sheets[i].reason,
          ),
      ];

  /// The sheet with its register number on it, in the layout and in the block.
  static SheetLayout _labelled(
    SheetLayout sheet,
    String label,
    int number,
    int count,
  ) =>
      SheetLayout(
        paper: sheet.paper,
        block: sheet.block.withSheetNo(label, scaleLabel: sheet.scaleLabel),
        views: sheet.views,
        sheetNumber: number,
        sheetCount: count,
        sheetLabel: label,
        notes: sheet.notes,
        refusals: sheet.refusals,
        reason: sheet.reason,
      );

  /// The number a plate's k-th sheet carries.
  ///
  /// A plate that needs more than one sheet keeps its own number and takes a
  /// letter: S-03A and S-03B are one plate in two parts, not the third and the
  /// fourth plate of the set. A number that already ends in a letter is left
  /// alone - it was split before it reached here.
  static String sheetLabelFor(String number, int index, int count) {
    if (count <= 1 || number.isEmpty) return number;
    // Upper case: S-08A, not S-08a. The register writes its parts in upper
    // case and two cases for one letter means an index that sorts or matches by
    // the number gets two answers for the same plate.
    if (RegExp(r'[A-Z]$').hasMatch(number)) return number;
    return '$number${String.fromCharCode(65 + index)}';
  }

  /// The sheet a plate gets when nothing on it can be drawn.
  ///
  /// Fixed, not searched: there is no geometry to measure a paper against, so
  /// picking one would be a choice dressed as a measurement. A4 portrait and a
  /// dash in the scale cell are the two things that are true of every plate
  /// that has no drawing.
  SheetLayout _refusedSheet(
    TitleBlock block,
    List<String> notes,
    List<String> refusals,
  ) {
    final Paper p = Paper(
      size: PaperSize.a4,
      landscape: false,
      titleBlockWidthMm: 180,
      titleBlockHeightMm: math.max(40, block.requiredHeightMm),
    );
    return SheetLayout(
      paper: p,
      // A dash, not an em dash: the writer prints the standard-14 face and
      // encodes Latin-1, and an em dash is a rune it refuses by name. The dash
      // is the same statement - no number here - in a character it can print.
      block: block.withSheetNo(block.sheetNo, scaleLabel: '-'),
      views: const <PlacedView>[],
      sheetNumber: 1,
      sheetCount: 1,
      sheetLabel: block.sheetNo,
      // The reasons are printed on the face of the sheet: a blank plate that
      // does not say why it is blank is a plate the reader thinks is coming.
      notes: <String>[...notes, ...refusals],
      refusals: refusals,
      reason: refusals.join(' '),
      scaleText: '-',
    );
  }

  /// The plate on exactly this paper, at the scale that fills it best.
  ///
  /// One sheet for a plate whose views fit one, and **several** for a plate that
  /// does not. It used to answer with one sheet or none, so a plate too big for
  /// the paper was refused for the whole set - the stair's five views need an A1
  /// and the rest of the set is A2, and the answer was "no sheet holds it"
  /// rather than S-01a and S-01b at 1:20. The single-plate [compose] path has
  /// always split; this one did not.
  ///
  /// A plate that fits one sheet takes the same path it always took and returns
  /// the same sheet, byte for byte: the split below runs only after the whole
  /// plate has been refused on this paper.
  List<SheetLayout> _onSize(PlateRequest plate, Paper p, {List<String>? noFit}) {
    // The gate that refused the last attempt, kept out of the loop below so
    // the no-fit sentence can print the number that decided rather than the ink.
    String? lastGate;
    SheetLayout? best;
    for (final d in SheetScale.denominators) {
      final List<PlateView> built =
          plate.viewsAt?.call(d) ?? plate.views;
      // A plate that is not to scale is placed at its own size, whatever scale
      // the set is trying. Handing it the set's denominator multiplied an 84 mm
      // schedule by 20 and the whole set came back as "no sheet holds it" - a
      // refusal standing in for a wrong number, which is the worse of the two
      // answers because nobody goes looking for it.
      final bool printedSize =
          built.isNotEmpty && built.every((PlateView v) => v.notToScale);
      // Two kinds of not-to-scale view, and the plate flag cannot tell them
      // apart: one is rebuilt by viewsAt(d) and carries model units of d, the
      // other is built once at printed size and ignores d. Asking the builder
      // is the only honest discriminator - call it at two denominators and see
      // whether the geometry moved. A builder that scales gives a wider extent
      // at the larger d; one that does not gives the same extent twice.
      bool builderScales = false;
      if (printedSize && plate.viewsAt != null) {
        final List<PlateView>? one = plate.viewsAt!.call(1);
        final List<PlateView>? five = plate.viewsAt!.call(5);
        if (one != null && five != null && one.isNotEmpty && five.isNotEmpty) {
          builderScales = (one.first.extentW - five.first.extentW).abs() > 1e-6;
        }
      }
      final double placedD = printedSize ? 1.0 : d;
      final List<String> failed = <String>[];
      // The arrangements [compose] already tries, tried here too. This path is
      // the one a whole plate takes, and it placed the views in one greedy
      // pass: a sheet of one elevation, one table and two sections came out as
      // three rows, the elevation sharing a row with a section, and the plate
      // dropped from 1:10 to 1:20 for room it did not need. The widest view
      // alone on the first row and the small ones filling the row under it
      // needs no extra height and keeps the larger scale.
      SheetLayout? sheet;
      for (var pass = 0; pass < 2 && sheet == null; pass++) {
        for (final int? cols in const <int?>[null, 2, 1]) {
          sheet = _tryPlace(
            built,
            p.drawingBox,
            placedD,
            p,
            plate.block,
            plate.notes,
            maxCols: cols,
            widestFirst: pass == 1,
            checkFailure: failed,
          );
          if (sheet != null) break;
        }
      }
      // Every attempt, including the ones that came back with nothing: a
      // trace that only reports success is silent in exactly the case worth
      // tracing.
      if (LayoutEngine.traceScale) {
        // ignore: avoid_print
        print('ON_SIZE sheet=${plate.block.sheetNo} paper=${p.size.code} d=$d '
            'views=${built.length} printedSize=$printedSize '
            'sheet=${sheet == null ? 'none' : sheet.smallestPrintedTextMm.toStringAsFixed(2)} '
            'readable=${readableTextMm.toStringAsFixed(2)} '
            'gate=${sheet == null ? 'no sheet' : sheet.smallestPrintedTextMm >= readableTextMm - 1e-6 ? 'open' : 'text'}'
            '${failed.isEmpty ? '' : ' check=${failed.join(' | ')}'}');
      }
      if (sheet == null) {
        if (failed.isNotEmpty) lastGate = failed.last;
        continue;
      }
      if (sheet.smallestPrintedTextMm < readableTextMm - 1e-6) continue;
      if (best == null || _better(sheet, best)) best = sheet;
    }
    if (best != null) return <SheetLayout>[best];

    // Nothing fit on one sheet: split the views over as many as they need, in
    // the order the plate gave them, at the coarsest scale each group fits.
    final List<PlateView> pending = <PlateView>[
      ...(plate.viewsAt?.call(SheetScale.denominators.last) ?? plate.views),
    ];
    if (pending.length < 2) {
      // A plate of one view that does not fit is the smallest case there is,
      // and it used to say nothing: the list came back empty, no sentence went
      // into the caller's map, and the set reported "no single sheet size holds
      // every plate of the set with its words at 2.5 mm". The cover is one
      // view - the sheet index - so that was the sentence a reader got when the
      // index was built at a scale it does not print at, and it sent whoever
      // was fixing it to the paper instead of to the scale.
      if (pending.isNotEmpty) {
        final PlateView stuck = pending.first;
        final double stuckD =
            _denominatorOf(stuck, SheetScale.denominators.last);
        final _InkBox ink = _inkOf(stuck, stuckD);
        final double band = _bandMm(stuck, ink.w);
        // The number that decided is the total the gate compared, not the ink.
        // This sentence printed the ink and the box - 783 x 532 against an
        // 811 x 534 area - and it read as a fit, so the reader went looking for
        // a 2 mm shortfall in a sheet that had refused the view on a total
        // 1.4 mm over. It prints the total, then what makes up the difference.
        final double h = placedHeightMm(stuck, SheetScale.denominators.last);
        noFit?.add('${plate.block.sheetNo}: ${stuck.label} does not fit '
            '${p.size.code} (drawing area '
            '${p.drawingBox.w.toStringAsFixed(0)} x '
            '${p.drawingBox.h.toStringAsFixed(0)} mm). It needs '
            '${ink.w.toStringAsFixed(1)} x ${h.toStringAsFixed(1)} mm: '
            '${ink.h.toStringAsFixed(1)} mm of ink, '
            '${titleGapMm.toStringAsFixed(1)} mm to its title and '
            '${band.toStringAsFixed(1)} mm of band under it, '
            '${_over(ink.w, p.drawingBox.w, h, p.drawingBox.h)}'
            '${stuck.notToScale ? '' : ', placed at 1:${stuckD.toStringAsFixed(0)}'}.'
            '${lastGate == null ? '' : ' The gate that refused it: $lastGate'}');
      }
      return const <SheetLayout>[];
    }
    final List<SheetLayout> out = <SheetLayout>[];
    while (pending.isNotEmpty) {
      SheetLayout? placedHere;
      var placedCount = 0;
      // The finest scale wins, not the fullest sheet. Taking the first fit
      // filled each sheet with as many views as it could hold and paid for it
      // with a scale: the elevation and the table shared one A4 sheet at
      // 1:100, where the elevation alone would have been 1:20. A reader can
      // read a 1:20 elevation and turn the page for the table; nothing makes
      // a 1:100 elevation readable. The count of views breaks a tie.
      var placedD = double.infinity;
      var lastD = SheetScale.denominators.last;
      for (var take = pending.length; take >= 1; take--) {
        for (final d in SheetScale.denominators) {
          lastD = d;
          // The next `take` views from where the last sheet stopped, whatever
          // the plate builds at this scale: the builder may ignore the
          // denominator (a schedule does), and taking the head of the list
          // every time was how the split printed the first view on every sheet.
          final built = plate.viewsAt?.call(d) ?? pending;
          // `pending` is what is left; `built` is the whole plate again at this
          // scale. So the group starts where the placed views end: the number
          // already on paper is the plate's own length less what is left. Taking
          // the head of `built` every time was how the split printed the first
          // view on every sheet.
          final int already = built.length - pending.length;
          final group = built.skip(already < 0 ? 0 : already).take(take).toList();
          if (LayoutEngine.traceScale) {
            // ignore: avoid_print
            print('SPLIT paper=${p.size.code} d=$d take=$take already=$already group=${group.map((PlateView v) => v.label).join(",")}');
          }
          if (group.isEmpty) continue;
          final List<String> splitFailed = <String>[];
          final attempt = _tryPlace(
            group,
            p.drawingBox,
            // `d`, not 1. The views in `group` were built by `viewsAt(d)`, so a
            // table among them is drawn in millimetres times `d`; placing it at
            // 1 measured it `d` times its size and no sheet in the world holds
            // a 14412 mm schedule. The single-plate path was fixed for this and
            // the split path was not, so a plate whose views all have to go on
            // sheets of their own came back empty.
            d,
            p,
            plate.block,
            plate.notes,
            checkFailure: splitFailed,
          );
          if (LayoutEngine.traceScale) {
            // ignore: avoid_print
            print('SPLIT_RESULT paper=${p.size.code} d=$d take=$take '
                'attempt=${attempt == null ? 'none' : attempt.smallestPrintedTextMm.toStringAsFixed(2)} '
                'readable=${readableTextMm.toStringAsFixed(2)} '
                'verdict=${attempt == null ? 'no sheet' : attempt.smallestPrintedTextMm >= readableTextMm - 1e-6 ? 'placed' : 'text'}'
                '${splitFailed.isEmpty ? '' : ' check=${splitFailed.join(' | ')}'}');
          }
          if (attempt == null) continue;
          if (attempt.smallestPrintedTextMm < readableTextMm - 1e-6) continue;
          final bool finer = d < placedD - 1e-9;
          final bool sameFiner = (d - placedD).abs() <= 1e-9 && take > placedCount;
          if (placedHere == null || finer || sameFiner) {
            placedHere = attempt;
            placedCount = take;
            placedD = d;
          }
        }
      }
      if (placedHere == null) {
        // What was placed stays placed. The plate was split because it did not
        // fit one sheet, the first sheets came out, and then one group that
        // would not fit anywhere threw the whole plate away - two sheets of
        // work deleted by a return statement, and the caller told "no single
        // sheet size holds every plate of the set". A sheet that is on paper is
        // not made worse by a sheet that is not: the set ships with what it
        // has and says on its face what is missing, by name and by number.
        final PlateView stuck = pending.first;
        // The scale the composer was trying when nothing fitted, not 1: the
        // view was built at that denominator, and measuring it at 1 reported a
        // seven-row schedule as needing 28412 mm of height. The number is the
        // only thing the reader has to judge the refusal by, and a number he
        // can only disbelieve is worse than none.
        final double stuckD = _denominatorOf(stuck, lastD);
        final _InkBox stuckInk = _inkOf(stuck, stuckD);
        final double stuckH = stuckInk.h + titleGapMm + _bandMm(stuck, stuckInk.w);
        final String why = '${plate.block.sheetNo}: '
            '${pending.map((PlateView v) => v.label).join(', ')} did not fit '
            '${p.size.code} (drawing area '
            '${p.drawingBox.w.toStringAsFixed(0)} x '
            '${p.drawingBox.h.toStringAsFixed(0)} mm). ${stuck.label} is drawn '
            'at 1:${stuckD.toStringAsFixed(0)} and needs '
            '${stuckH.toStringAsFixed(0)} mm of height. Print it on a larger '
            'sheet, or on this one portrait, or split the sections off.';
        if (out.isEmpty) {
          // No sheet on this paper, and the sentence that says which view did
          // not fit and by how much travels out with it. The empty list is not
          // a result, it is the signal that sends the caller to a bigger paper;
          // returning a refusal sheet here instead made A4's failure the final
          // answer to a request for A1. What was missing was the sentence, not
          // a sheet.
          noFit?.add(why);
          return const <SheetLayout>[];
        }
        final SheetLayout last = out.removeLast();
        out.add(SheetLayout(
          paper: last.paper,
          block: last.block,
          views: last.views,
          sheetNumber: last.sheetNumber,
          sheetCount: last.sheetCount,
          sheetLabel: last.sheetLabel,
          notes: last.notes,
          refusals: <String>[...last.refusals, why],
          reason: why,
          notToScale: last.notToScale,
          scaleText: last.scaleText,
        ));
        return out;
      }
      out.add(placedHere);
      pending.removeRange(0, placedCount);
    }
    return out;
  }

  LayoutResult compose({
    required List<PlateView> views,
    required Paper paper,
    required TitleBlock block,
    List<String> notes = const <String>[],

    /// Builds the views at a scale the engine is trying, so a generator can
    /// size its text in printed millimetres instead of guessing the scale it
    /// will be drawn at. Without it the views are taken as they came.
    List<PlateView> Function(double scaleDenominator)? viewsAt,
  }) {
    if (views.isEmpty && viewsAt == null) {
      // Every view of the plate was refused, so there is nothing to measure a
      // scale on. It still gets a sheet: a set with a hole in it reads as a
      // set that is finished, and the reader who counts the sheets never
      // learns that one of them was never drawn. The sheet is a fixed A4
      // portrait with a dash where the scale goes and the reasons on its face.
      return LayoutResult(
        sheets: <SheetLayout>[
          _refusedSheet(block, notes, const <String>['The plate has no views']),
        ],
        refusals: const <String>['The plate has no views'],
        minTextMm: 2.0,
      );
    }

    // A sheet that carries no scaled drawing: a schedule, a notes page. It is
    // placed as printed millimetres at 1:1 and the block prints no scale.
    //
    // A sheet that carries a table beside a drawing is a normal shop drawing,
    // and this refused it: "a not-to-scale sheet holds schedules and notes
    // only". The rule is gone, not softened. The table says NOT TO SCALE under
    // itself and the drawings print their own scales, so nothing on the page
    // claims a number that belongs to something else. What is left here is the
    // sheet that holds nothing but not-to-scale views.
    if (views.isNotEmpty && views.every((v) => v.notToScale)) {
      // Pages: a schedule longer than a sheet runs to several, and each one
      // carries its own share of the rows. The sheet takes as many as fit at
      // printed size, in the order the plate gave them.
      final List<SheetLayout> sheets = <SheetLayout>[];
      List<PlateView> pending = views;
      while (pending.isNotEmpty) {
        SheetLayout? placedHere;
        for (var take = pending.length; take >= 1; take--) {
          final SheetLayout? attempt = _tryPlace(
            pending.sublist(0, take),
            paper.drawingBox,
            1,
            paper,
            block,
            notes,
          );
          if (attempt != null) {
            placedHere = attempt;
            pending = pending.sublist(take);
            break;
          }
        }
        if (placedHere != null &&
            placedHere.smallestPrintedTextMm < readableTextMm - 1e-6) {
          // The print rule holds on a not-to-scale sheet too: a schedule whose
          // words print at 2 mm is a schedule nobody reads a mark off, and the
          // sheet that carries it is not the sheet for this plate.
          return LayoutResult(
            sheets: const <SheetLayout>[],
            refusals: <String>[
              '${placedHere.paper.size.code} cannot hold this plate at a '
                  'legible size: its smallest word would print at '
                  '${placedHere.smallestPrintedTextMm.toStringAsFixed(2)} mm '
                  'against ${readableTextMm.toStringAsFixed(1)} mm',
            ],
            minTextMm: minTextMm,
          );
        }
        if (placedHere == null) {
          // The view, the paper and the size it printed, in one sentence. "The
          // sheet index does not fit A4 as printed millimetres" named the
          // drawing and stopped there: no plate number, no millimetres, and no
          // way to tell a table that is 400 mm wide from one that is 300.
          final PlateView stuck = pending.first;
          final double stuckD = _denominatorOf(stuck, 1);
          final _InkBox ink = _inkOf(stuck, stuckD);
          final double h = ink.h + titleGapMm + _bandMm(stuck, ink.w);
          return LayoutResult(
            sheets: const <SheetLayout>[],
            refusals: <String>[
              // The paper asked for, the size it needs and the size it has,
              // and which of the two dimensions is over: a sentence that says
              // "does not fit A2" and stops leaves the reader to work out
              // whether the sheet is too narrow or too short.
              '${block.sheetNo}: ${stuck.label} does not fit '
                  '${paper.size.code} as printed millimetres. It needs '
                  '${ink.w.toStringAsFixed(1)} x ${h.toStringAsFixed(1)} mm in '
                  'a drawing area of '
                  '${paper.drawingBox.w.toStringAsFixed(0)} x '
                  '${paper.drawingBox.h.toStringAsFixed(0)} mm: '
                  '${_over(ink.w, paper.drawingBox.w, h, paper.drawingBox.h)}'
                  '${stuck.notToScale ? ', placed at the size it was built' : ', at 1:${stuckD.toStringAsFixed(0)}'}.',
            ],
            minTextMm: minTextMm,
          );
        }
        sheets.add(placedHere);
      }
      return LayoutResult(
        sheets: <SheetLayout>[
          for (var i = 0; i < sheets.length; i++)
            SheetLayout(
              paper: sheets[i].paper,
              block: sheets[i].block.withSheetNo(
                  sheets[i].block.sheetNo,
                  scaleLabel: kNotToScale),
              views: sheets[i].views,
              sheetNumber: i + 1,
              sheetCount: sheets.length,
              sheetLabel: sheetLabelFor(sheets[i].block.sheetNo, i, sheets.length),
              notes: sheets[i].notes,
              notToScale: true,
            ),
        ],
        refusals: const <String>[],
        minTextMm: minTextMm,
      );
    }

    // The sheet is chosen from the content, not the other way round: for every
    // standard size up to the one asked for, take the largest scale that holds
    // the set, and keep the smallest sheet that is actually filled. A plate on
    // A2 at a readable scale reads as complete; the same drawing on A1 with
    // half its field white reads as a plate that is missing its details.
    SheetLayout? best;
    // The limits are properties of the views, not of the scale they came at,
    // so they are read from the builder's own views when there are none here.
    final measured = views.isNotEmpty
        ? views
        : (viewsAt == null
            ? const <PlateView>[]
            : viewsAt(SheetScale.denominators.first));
    final floor = measured.isEmpty
        ? 5.0
        : measured.map((v) => v.minScaleDenominator).fold<double>(5, math.max);
    // The coarsest scale the plate may be drawn at. A scaled view that never
    // declared one stops the plate here, by name: a default of 1:200 let every
    // drawing print at any scale, and a beam detail at 1:200 puts its bars a
    // fifth of a millimetre apart. A not-to-scale view has no denominator and
    // is not asked for one.
    final List<String> undeclared = <String>[
      for (final PlateView v in measured)
        if (!v.notToScale && v.maxScaleDenominator == null) v.label,
    ];
    if (undeclared.isNotEmpty) {
      return LayoutResult(
        sheets: const <SheetLayout>[],
        refusals: <String>[
          '${block.sheetNo}: no maximum scale registered for '
              '${undeclared.join(', ')}. A drawing that does not say how small '
              'it may print is a drawing that prints at any scale.',
        ],
        minTextMm: readableTextMm,
      );
    }
    final ceiling = measured.isEmpty
        ? 5.0
        : measured
            .map((v) => v.maxScaleDenominator ?? 5.0)
            .fold<double>(5, math.max);
    if (LayoutEngine.traceScale) {
      // ignore: avoid_print
      print('COMPOSE(one plate) sheet=${block.sheetNo} views=${views.length} measured=${measured.length} '
          'builder=${viewsAt != null} floor=$floor ceiling=$ceiling '
          'paper=${paper.size.code} landscape=${paper.landscape}');
    }
    for (final size in PaperSize.values.reversed) {
      if (size.index < paper.size.index) break;
      SheetLayout? sheetHere;
      // The orientation is the caller's to state. Both are tried only when he
      // stated none: a plate asked for on portrait paper and handed back
      // landscape had its own instruction dropped by a search that had no
      // business choosing.
      final List<bool> orientations = paper.landscape == null
          ? <bool>[true, false]
          : <bool>[paper.landscape!];
      for (final landscape in orientations) {
        final p = Paper(
          size: size,
          landscape: landscape,
          titleBlockWidthMm: paper.titleBlockWidthMm,
          titleBlockHeightMm:
              math.max(paper.titleBlockHeightMm, block.requiredHeightMm),
        );
        // The order the parent asked for: the drawing's own scale first, then
        // the scales the plate allows, then a refusal with the reason. A view
        // is drawn in model millimetres at the scale it was built for, and
        // placing it at another denominator does not redraw it: it measures a
        // 1:20 pad as if it were 1:5 - a 28 mm drawing read as 111 mm - and
        // refuses it for room it did not need. So without a builder the own
        // scale is the only scale there is, and it is tried first. With a
        // builder the composer redraws the views at each scale, and the range
        // the plate allows is the range that is open.
        final List<double> attempts = <double>[];
        if (viewsAt == null) {
          for (final PlateView v in measured) {
            if (!attempts.any((double a) => (a - v.scaleDenominator).abs() <= 1e-9)) {
              attempts.add(v.scaleDenominator);
            }
          }
        } else {
          // floor is the largest drawing the plate allows (the smallest
          // denominator) and ceiling the smallest (the largest denominator):
          // every standard scale between them is open to it.
          for (final double d in SheetScale.denominators) {
            if (d < floor - 1e-9) continue;
            if (d > ceiling + 1e-9) break;
            attempts.add(d);
          }
        }
        for (final d in attempts) {
          final List<PlateView> at = viewsAt == null ? views : viewsAt(d);
          // More than one arrangement is tried. The rows fill greedily by
          // default, which puts everything on one line and leaves the sheet
          // half empty; a plate of five views wants two columns or one, and
          // which one it wants is a property of the paper it is on, not of the
          // code. The first arrangement that fits, at the largest scale, wins.
          const List<int?> arrangements = <int?>[
            null,
            2,
            1,
          ];
          // Each arrangement in the order given, then the same set with the
          // widest view first: the widest-first pass is the one that keeps a
          // sheet at the largest scale when one drawing is over half the field.
          for (var pass = 0; pass < 2; pass++) {
          for (final int? cols in arrangements) {
            final sheet = _tryPlace(
              at,
              p.drawingBox,
              d,
              p,
              block,
              notes,
              maxCols: cols,
              widestFirst: pass == 1,
            );
            // The trace prints every attempt, including the ones that came
            // back with nothing: a trace that only reports success is silent in
            // exactly the case worth tracing, and the failure is what the
            // caller needs to see.
            if (LayoutEngine.traceScale) {
              // ignore: avoid_print
              print('SCALE d=$d ${size.code}${landscape ? 'L' : 'P'} cols=$cols '
                  'sheet=${sheet == null ? 'none' : sheet.smallestPrintedTextMm.toStringAsFixed(2)} '
                  'readable=${readableTextMm.toStringAsFixed(2)} '
                  'gate=${sheet == null ? 'no sheet' : sheet.smallestPrintedTextMm >= readableTextMm - 1e-6 ? 'open' : 'text'}');
            }
            if (sheet == null) continue;
            if (sheetHere == null || _better(sheet, sheetHere)) {
              sheetHere = sheet;
            }
            break;
          }
          }
        }
      }
      if (sheetHere != null &&
          sheetHere.smallestPrintedTextMm >= readableTextMm - 1e-6 &&
          (best == null || _better(sheetHere, best))) {
        best = sheetHere;
      }
      // Every size is tried, not just the first that holds the set: a plan
      // that fits A3 at 1:50 also fits A1 at 1:20, and the reader wants the
      // 1:20. The scale comes first, the paper second.
    }
    if (best != null) {
      final String why = best.block.language == PlateLanguage.arabic
          ? '\u2066${best.paper.size.code}\u2069 على \u2066${best.scaleLabel}\u2069: أصغر كلمة '
              '${best.smallestPrintedTextMm.toStringAsFixed(2)} مم، '
              'و${(best.fillRatio * 100).toStringAsFixed(0)}٪ من الورقة مستخدم.'
          : '${best.paper.size.code} at ${best.scaleLabel}: smallest word '
              '${best.smallestPrintedTextMm.toStringAsFixed(2)} mm, '
              '${(best.fillRatio * 100).toStringAsFixed(0)} per cent used.';
      final chosen = SheetLayout(
        paper: best.paper,
        // The block prints the scale that was drawn. A whole-plate sheet never
        // went through the set's numbering, so it kept the block it was given
        // and printed an empty SCALE row under a 1:20 drawing.
        block: best.block.withSheetNo(
          best.block.sheetNo,
          scaleLabel: best.scaleLabel,
        ),
        views: best.views,
        sheetNumber: best.sheetNumber,
        sheetCount: best.sheetCount,
        sheetLabel: best.sheetLabel,
        notes: <String>[...best.notes, why],
        refusals: best.refusals,
        reason: why,
        notToScale: best.notToScale,
      );
      // The note is a line of text on a page that was already tight: if adding
      // it breaks the sheet, the sheet is still the right sheet and the note
      // goes, because a plate is not made better by a sentence it cannot hold.
      //
      // What does not go is the scale. The fallback used to hand back the sheet
      // from before the stamp, so a plate whose note did not fit shipped with an
      // empty SCALE row under a drawing at 1:20 - the one cell a reader trusts
      // was blank, and nothing said so. Now the note is dropped and the stamp
      // stays.
      final SheetLayout stamped = SheetLayout(
        paper: chosen.paper,
        block: chosen.block,
        views: chosen.views,
        sheetNumber: chosen.sheetNumber,
        sheetCount: chosen.sheetCount,
        sheetLabel: chosen.sheetLabel,
        notes: best.notes,
        refusals: chosen.refusals,
        reason: why,
        notToScale: chosen.notToScale,
      );
      return LayoutResult(
        sheets: <SheetLayout>[
          if (_passesCheck(chosen))
            chosen
          else if (_passesCheck(stamped))
            stamped
          else
            // Neither passes: the sheet still leaves with its scale on it, and
            // the note is the thing that goes. A plate with a note it cannot
            // hold is a plate; a plate with no scale is a lie by omission.
            stamped,
        ],
        refusals: const <String>[],
        minTextMm: minTextMm,
      );
    }
    final reasons = <String>[];
    final area = BBox(
      paper.drawingBox.minX,
      paper.drawingBox.minY +
          (notes.isEmpty ? 0.0 : notes.length * 4.0 + 8),
      paper.drawingBox.maxX,
      paper.drawingBox.maxY,
    );
    // The refusal is measured on the views the composer would actually draw.
    // With a builder those are rebuilt at each scale, and their words are sized
    // in printed millimetres: measuring the ones handed in - drawn for another
    // scale - divides a 1:20 word by 200 and refuses a sheet that is fine.
    final List<PlateView> forReason = viewsAt == null
        ? views
        : viewsAt(SheetScale.denominators.last);
    for (final v in forReason) {
      if (!v.smallestTextMm.isFinite) continue;
      final printed = viewsAt == null
          ? v.smallestTextMm / SheetScale.denominators.last
          : v.smallestTextMm;
      if (printed < minTextMm - 1e-9) {
        reasons.add(
          '${v.label}: its smallest word prints '
          '${printed.toStringAsFixed(2)} mm even at 1:200, under the '
          '${minTextMm.toStringAsFixed(1)} mm minimum',
        );
      }
    }

    // A plate with no builder cannot be repacked at another scale, so it is not
    // split: the composer would be dividing drawings it did not redraw, and a
    // sheet of a plate drawn for another scale is a sheet nobody can measure
    // off. It is refused, and the refusal names the paper that would hold it.
    if (!allowSplit) {
      return LayoutResult(
        sheets: const <SheetLayout>[],
        refusals: <String>[
          // A view that allows one scale only is not "no standard scale": the
          // reason has to say which scales were open to it, or the reader goes
          // looking for a bigger sheet that does not exist.
          floor == ceiling
              ? 'The set is drawn at one scale only, '
                  '${SheetScale.label(floor)}, and it does not fit '
                  '${paper.size.code}'
              : 'The set does not fit ${paper.size.code} at any standard scale '
                  'with words at ${minTextMm.toStringAsFixed(1)} mm or more',
          ...reasons,
        ],
        minTextMm: minTextMm,
      );
    }

    // Split: the largest scale that carries the most of what is left, sheet by
    // sheet, until every view is placed.
    final sheets = <SheetLayout>[];
    final pending = List<PlateView>.of(views.isEmpty && viewsAt != null
        ? viewsAt(SheetScale.denominators.first)
        : views);
    var guard = 0;
    final List<String> failedChecks = <String>[];
    while (pending.isNotEmpty && guard++ < 30) {
      double? chosen;
      var bestGroup = <PlateView>[];
      for (final d in SheetScale.denominators) {
        final group = <PlateView>[];
        // With a builder, the group is measured on the views drawn at this
        // scale, not on the ones drawn for another.
        // A view without a builder was drawn at one scale: asking the same
        // geometry for another is the defect this file was fixed for, so the
        // split only ever places a view at the scale it was built at.
        final atScale = viewsAt == null
            ? pending
                .where((v) => (v.scaleDenominator - d).abs() <= 1e-9)
                .toList()
            : viewsAt(d).where((v) => pending.any((p) => p.label == v.label));
        // A group goes on the sheet whole or not at all: half a footing - its
        // section on this sheet and its plan on the next - is the one thing a
        // reader cannot follow.
        final units = <List<PlateView>>[];
        for (final v in atScale) {
          if (units.isNotEmpty &&
              v.groupKey != null &&
              units.last.first.groupKey == v.groupKey) {
            units.last.add(v);
          } else {
            units.add(<PlateView>[v]);
          }
        }
        for (final unit in units) {
          if (unit.any((v) =>
              v.smallestTextMm.isFinite &&
              v.smallestTextMm / d < minTextMm - 1e-6)) {
            continue;
          }
          if (_tryPlace(<PlateView>[...group, ...unit], area, d, paper, block,
                  notes, checkFailure: failedChecks) !=
              null) {
            group.addAll(unit);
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
        // A plate is all of its views or none of them: sheets already placed
        // are not a plate with a piece missing, and returning them would let a
        // composer that could not draw one view report a set that looks drawn.
        // A sheet that was placed and then failed its own check is a
        // different answer from one that never fit: the first says the drawing
        // is wrong and names the word, the second says the paper is too small.
        // Reporting the second when the first is true sends the reader after a
        // bigger sheet that would fail the same way.
        // One line per check, not one per attempt: the same finding comes back
        // at every scale with different coordinates, and a refusal that lists
        // it fourteen times buries the two things that are wrong.
        final Map<String, String> firstByCheck = <String, String>{};
        for (final String f in failedChecks) {
          final int cut = f.indexOf(': ');
          final String name = cut < 0 ? f : f.substring(0, cut);
          firstByCheck.putIfAbsent(name, () => f);
        }
        final List<String> checkReasons = firstByCheck.values.toList();
        return LayoutResult(
          sheets: const <SheetLayout>[],
          refusals: <String>[
            if (checkReasons.isNotEmpty) ...<String>[
              // The floor the sheet could not hold stays in the first line:
              // it is the sentence a reader acts on, and the reasons under it
              // say which view and which gate produced it.
              '${pending.first.label} was placed on ${paper.size.code} and the '
                  'sheet failed its own check at a '
                  '${readableTextMm.toStringAsFixed(1)} mm floor:',
              ...checkReasons,
            ] else
              '${pending.first.label} cannot be placed on ${paper.size.code} at '
                  'any standard scale with words at '
                  '${readableTextMm.toStringAsFixed(1)} mm or more',
            ...reasons,
          ],
          minTextMm: minTextMm,
        );
      }
      final sheet = _tryPlace(
        viewsAt == null
            ? bestGroup
            : viewsAt(chosen)
                .where((v) => bestGroup.any((b) => b.label == v.label))
                .toList(),
        area,
        chosen,
        paper,
        block,
        notes,
      )!;
      // The readability floor applies to a split sheet as much as to a whole
      // one. It did not, and a plate asked for on too small a paper came back
      // as two sheets whose smallest word was 2.0 mm while the composer said
      // 2.5 - the split path was the one place the rule was not read.
      if (sheet.smallestPrintedTextMm < readableTextMm - 1e-6) {
        return LayoutResult(
          sheets: const <SheetLayout>[],
          refusals: <String>[
            '${paper.size.code} cannot hold this plate at a legible size: its '
                'smallest word would print at '
                '${sheet.smallestPrintedTextMm.toStringAsFixed(2)} mm against '
                '${readableTextMm.toStringAsFixed(1)} mm. Ask for a larger '
                'sheet, or fewer views on this one.',
          ],
          minTextMm: minTextMm,
        );
      }
      sheets.add(sheet);
      pending.removeWhere(
        (p) => bestGroup.any((b) => b.label == p.label),
      );
    }

    return LayoutResult(
      sheets: <SheetLayout>[
        for (var i = 0; i < sheets.length; i++)
          _labelled(
            sheets[i],
            sheetLabelFor(sheets[i].block.sheetNo, i, sheets.length),
            i + 1,
            sheets.length,
          ),
      ],
      refusals: const <String>[],
      minTextMm: minTextMm,
    );
  }

  /// One attempt: every view at scale [d], shelved left to right and top to
  /// bottom inside [area]. Null when they do not all fit.
  /// Whether the sheet survives the same check the exporter runs.
  static bool _passesCheck(SheetLayout sheet) {
    final tally = <String, int>{};
    final prims = const Emitter().sheet(sheet, tally: tally);
    for (final f in const SelfCheck().run(sheet, prims, tally: tally)) {
      if (!f.pass) return false;
    }
    return true;
  }

  /// What the sheet fails on, in the checker's own words: the count and the
  /// first case. A refusal that does not carry this sends the reader looking
  /// for a bigger sheet when the drawing is what is wrong.
  static List<String> _checkFailures(SheetLayout sheet) {
    final tally = <String, int>{};
    final prims = const Emitter().sheet(sheet, tally: tally);
    return <String>[
      for (final f in const SelfCheck().run(sheet, prims, tally: tally))
        if (!f.pass) '${f.check}: ${f.detail}',
    ];
  }

  /// The bigger scale wins; at one scale, the smaller sheet.
  ///
  /// A drawing at 1:20 on A1 is read; the same drawing at 1:50 on A3 is a
  /// sheet with a stamp in the corner. Scale first, paper second - and the
  /// paper never grows past the size the caller asked for.
  /// Which of two whole sets goes on the paper.
  ///
  /// Fewest sheets first. A plate that fits one sheet is never split because a
  /// smaller paper would also hold the pieces: the smaller paper only breaks a
  /// tie between sets of the same size, which is the case the tie-break was
  /// written for.
  static bool _betterSet(List<SheetLayout> a, List<SheetLayout> b) {
    if (a.length != b.length) return a.length < b.length;
    return _better(a.first, b.first);
  }

  static bool _better(SheetLayout a, SheetLayout b) {
    final double da = a.views.isEmpty ? 0 : a.views.first.scaleDenominator;
    final double db = b.views.isEmpty ? 0 : b.views.first.scaleDenominator;
    if ((da - db).abs() > 1e-9) return da < db;
    return a.paper.widthMm * a.paper.heightMm <
        b.paper.widthMm * b.paper.heightMm;
  }

  /// The band under a view: its title, its scale, and every line the generator
  /// wrote about it. A view that carries notes needs a taller band, or the notes
  /// print over the drawing above.
  /// The denominator a view is placed at: its own, kept inside the range the
  /// plate declares for it. A view that states no range uses the sheet's.
  static double _denominatorOf(PlateView v, double sheetD) {
    // Every view is measured at the scale its own builder put its numbers in,
    // and notToScale is about the title block, not about units. Measured on
    // three builders at four denominators: the notes table rebuilds itself per
    // scale and declares d; the stair ignores d and declares 20; the schedule
    // ignores d and declares 1. In all three, extent and text scale together,
    // so the declared denominator is the divisor for every one of them.
    final double declared = v.view.scaleDenominator;
    if (v.notToScale) {
      if (declared >= 1) return declared;
      return sheetD;
    }
    final double own = v.view.scaleDenominator;
    if (own < v.minScaleDenominator - 1e-9) return v.minScaleDenominator;
    final double? coarsest = v.maxScaleDenominator;
    if (coarsest != null && own > coarsest + 1e-9) return coarsest;
    return own;
  }

  /// Which dimension is over the box, and by how much, in millimetres.
  static String _over(double w, double boxW, double h, double boxH) {
    final double overW = w - boxW, overH = h - boxH;
    if (overW > 1e-6 && overW >= overH) {
      return '${overW.toStringAsFixed(1)} mm wider than the box';
    }
    if (overH > 1e-6) return '${overH.toStringAsFixed(1)} mm taller than the box';
    return 'inside the box';
  }

  double _bandMm(PlateView v, double widthMm) =>
      titleHeightMm + v.notesWrapped(widthMm).length * 3.6;

  /// The height one placed view takes on the paper at the denominator it
  /// declares: its ink, the gap to its title and the band under it. A caller
  /// that has to divide a sheet into rows - the notes sheet does - divides by
  /// this, so the split and the fit check cannot disagree about the paper.
  double placedHeightMm(PlateView v, double denominator) {
    final double vd = _denominatorOf(v, denominator);
    final _InkBox ink = _inkOf(v, vd);
    return ink.h + titleGapMm + _bandMm(v, ink.w);
  }

  /// The box a view really covers on the paper.
  ///
  /// The composer used to pack by `extentW`/`extentH` - the view's geometry
  /// plus a fixed 8 mm margin - and the drawing's ink is not inside that
  /// margin: a dimension arc, the point of an arrow, a word set wider than its
  /// own height all reach past it. Two views packed by boxes that do not hold
  /// their ink print on each other, and the self-check refuses the sheet, so
  /// the plate goes to pieces onto a second sheet for a collision that the
  /// boxes said could not happen. Here the view is emitted once and measured,
  /// which is the only measure of what lands on the paper.
  _InkBox _inkOf(PlateView v, double d) {
    final String key = '${identityHashCode(v)}@$d';
    final _InkBox? hit = _inkMemo[key];
    if (hit != null) return hit;
    final double declaredW = v.extentW / d;
    final double declaredH = v.extentH / d;
    final BBox b = v.view.bounds;
    final double pad = v.padMm;
    final PlacedView probe = PlacedView(
      view: v,
      scaleDenominator: d,
      box: BBox(0, 0, declaredW, declaredH),
      map: PaperMap(
        origin: Pt(0, 0),
        modelMin: b.lowerLeft - Pt(pad, pad),
        scale: d,
      ),
      titleBox: BBox(0, -1, declaredW, 0),
    );
    var minX = 0.0;
    var maxX = declaredW;
    var minY = 0.0;
    var maxY = declaredH;
    void take(Pt q) {
      if (q.x < minX) minX = q.x;
      if (q.x > maxX) maxX = q.x;
      if (q.y < minY) minY = q.y;
      if (q.y > maxY) maxY = q.y;
    }

    for (final Prim p in const Emitter().view(probe)) {
      for (final Pt q in p.pts) {
        take(q);
      }
      if (p.center != null) {
        final Pt c = p.center!;
        take(Pt(c.x - p.radiusMm, c.y - p.radiusMm));
        take(Pt(c.x + p.radiusMm, c.y + p.radiusMm));
      }
      if (p.at != null && (p.text ?? '').isNotEmpty) {
        final double tw = TextMetrics.widthMm(p.text!, p.heightMm);
        take(p.at!);
        take(Pt(p.at!.x + tw, p.at!.y + p.heightMm));
      }
    }
    final _InkBox ink = _InkBox(minX, minY, maxX - minX, maxY - minY);
    _inkMemo[key] = ink;
    return ink;
  }

  SheetLayout? _tryPlace(
    List<PlateView> views,
    BBox area,
    double d,
    Paper paper,
    TitleBlock block,
    List<String> notes, {
    int? maxCols,
    bool widestFirst = false,
    bool retryForBlock = true,
    List<String>? checkFailure,
  }) {
    // Every exit that refuses a sheet says which condition refused it and with
    // what numbers. A refusal that returns nothing is a sentence the caller has
    // to invent, and an invented sentence sends the next reader to the paper
    // instead of to the number.
    void refused(String why) {
      checkFailure?.add('d=${d.toStringAsFixed(1)} $why');
    }

    final placed = <PlacedView>[];
    // Groups, not a shelf. Views that belong together - a footing's plan and
    // the section cut through it - carry the same group key and are laid out
    // side by side as one unit, and the units are spread across the sheet with
    // equal gaps between them, the whole block centred with a margin at the
    // frame. A row of four small details pushed into the top left corner of an
    // A1 is a sheet that looks like it ran out of work, however right the
    // drawings are.
    final List<List<PlateView>> groups = <List<PlateView>>[];
    for (final PlateView v in views) {
      if (groups.isNotEmpty &&
          v.groupKey != null &&
          groups.last.first.groupKey == v.groupKey) {
        groups.last.add(v);
      } else {
        groups.add(<PlateView>[v]);
      }
    }

    // Each group's printed size, measured once.
    final List<double> groupW = <double>[];
    final List<double> groupH = <double>[];
    for (final List<PlateView> group in groups) {
      var w = 0.0;
      var h = 0.0;
      for (final PlateView v in group) {
        // The scale this view is drawn at, not the sheet's: a section drawn at
        // 1:5 and placed at 1:10 printed its words at 1.25 mm. The views are
        // built at the scale they declare, and the packer places each one at
        // the scale it was built for.
        final double vd = _denominatorOf(v, d);
        if (v.smallestTextMm.isFinite &&
            v.smallestTextMm / vd < minTextMm - 1e-6) {
          if (LayoutEngine.traceScale) {
            // ignore: avoid_print
            print('PLACE d=$d view=${v.label} refused by text: '
                '${(v.smallestTextMm / d).toStringAsFixed(2)} mm against '
                '${minTextMm.toStringAsFixed(2)} mm');
          }
          refused('view=${v.label}: its smallest word prints '
              '${(v.smallestTextMm / vd).toStringAsFixed(2)} mm at '
              'd=${vd.toStringAsFixed(1)}, under $minTextMm mm');
          return null;
        }
        final _InkBox ink = _inkOf(v, vd);
        final vw = ink.w;
        final double band = _bandMm(v, vw);
        final vh = ink.h + titleGapMm + band;
        if (LayoutEngine.traceScale) {
          // ignore: avoid_print
          print('PLACE d=$vd view=${v.label} ink=${vw.toStringAsFixed(1)}x${ink.h.toStringAsFixed(1)} '
              'band=${band.toStringAsFixed(1)} vh=${vh.toStringAsFixed(1)} '
              'area=${area.w.toStringAsFixed(1)}x${area.h.toStringAsFixed(1)} '
              'fits=${vw <= area.w + 1e-9 && vh <= area.h + 1e-9}');
        }
        if (vw > area.w + 1e-9 || vh > area.h + 1e-9) {
          refused('view=${v.label}: ${vw.toStringAsFixed(1)} x '
              '${vh.toStringAsFixed(1)} mm against the box '
              '${area.w.toStringAsFixed(1)} x ${area.h.toStringAsFixed(1)} mm '
              'at d=${vd.toStringAsFixed(1)}');
          return null;
        }
        w += vw + (w == 0 ? 0 : gutterMm);
        if (vh > h) h = vh;
      }
      if (w > area.w + 1e-9) {
        refused('the row is ${w.toStringAsFixed(1)} mm against the box '
            '${area.w.toStringAsFixed(1)} mm');
        return null;
      }
      groupW.add(w);
      groupH.add(h);
    }

    // Widest first. The order the plate hands the views over is the order it
    // wants them read, and for a sheet of one elevation, one table and two
    // sections that order puts the elevation second: the greedy row takes the
    // table, cannot fit the elevation beside it, and the elevation then shares
    // its row with a section - three rows where two would do, and the sheet
    // drops a scale for room it did not need. Sorting by width puts the widest
    // drawing alone on the first row and lets the small ones fill the row
    // under it. Only when one view is over half the field: a plan with many
    // like-sized views reads better in the order it was given.
    if (widestFirst && groups.length > 1 && groupW.any((double w) => w > area.w * 0.5)) {
      final List<int> order = List<int>.generate(groups.length, (int i) => i)
        ..sort((int a, int b) => groupW[b].compareTo(groupW[a]));
      final List<List<PlateView>> g2 = <List<PlateView>>[];
      final List<double> w2 = <double>[];
      final List<double> h2 = <double>[];
      for (final int i in order) {
        g2.add(groups[i]);
        w2.add(groupW[i]);
        h2.add(groupH[i]);
      }
      groups
        ..clear()
        ..addAll(g2);
      groupW
        ..clear()
        ..addAll(w2);
      groupH
        ..clear()
        ..addAll(h2);
    }

    // Rows: as many groups as fit side by side, in the order they were given.
    final List<List<int>> rows = <List<int>>[];
    final List<double> rowW = <double>[];
    final List<double> rowH = <double>[];
    for (var i = 0; i < groups.length; i++) {
      final double withIt = rows.isEmpty
          ? groupW[i]
          : rowW.last + gutterMm + groupW[i];
      final bool rowFull =
          maxCols != null && rows.isNotEmpty && rows.last.length >= maxCols;
      if (rows.isEmpty || withIt > area.w + 1e-9 || rowFull) {
        rows.add(<int>[i]);
        rowW.add(groupW[i]);
        rowH.add(groupH[i]);
      } else {
        rows.last.add(i);
        rowW.last = withIt;
        if (groupH[i] > rowH.last) rowH.last = groupH[i];
      }
    }
    var totalH = 0.0;
    for (final double h in rowH) {
      totalH += h + (totalH == 0 ? 0 : gutterMm);
    }
    if (totalH > area.h + 1e-9) {
      refused('the block is ${totalH.toStringAsFixed(1)} mm tall against the '
          'box ${area.h.toStringAsFixed(1)} mm');
      return null;
    }

    var rowTop = area.maxY - (area.h - totalH) / 2;
    for (var r = 0; r < rows.length; r++) {
      // Equal gaps: between the groups, and between the outermost group and
      // the edge of the field, so the block sits in the sheet rather than
      // against a corner.
      final int n = rows[r].length;
      final double spare = area.w - rowW[r];
      final double gap = n > 0 ? spare / (n + 1) : 0;
      var x = area.minX + gap;
      for (final int i in rows[r]) {
        var innerX = x;
        for (final PlateView v in groups[i]) {
          final double vd = _denominatorOf(v, d);
          final _InkBox ink = _inkOf(v, vd);
          final w = ink.w;
          final h = ink.h;
          // The rows are spaced by the ink, and the view's own box is hung on
          // it: the box still carries the margin the view asks for, but the
          // margin of one drawing may sit beside the margin of the next - it
          // is empty paper, not drawing.
          final double boxW = v.extentW / vd;
          final double boxH = v.extentH / vd;
          final Pt corner = Pt(innerX - ink.left, rowTop - h - ink.bottom);
          final box = BBox(
            corner.x,
            corner.y,
            corner.x + boxW,
            corner.y + boxH,
          );
          final titleBox = BBox(innerX, rowTop - h - titleGapMm - _bandMm(v, w),
              innerX + w, rowTop - h - titleGapMm);
          placed.add(
            PlacedView(
              view: v,
              scaleDenominator: vd,
              box: box,
              map: PaperMap(
                origin: corner,
                modelMin: v.view.bounds.lowerLeft - Pt(v.padMm, v.padMm),
                scale: vd,
              ),
              titleBox: titleBox,
            ),
          );
          innerX += w + gutterMm;
        }
        x += groupW[i] + gap;
      }
      rowTop -= rowH[r] + gutterMm;
    }

    // The title block may not be covered by a view. The field is not a
    // rectangle - the block takes a bite out of one corner - and a block of
    // drawings centred in the full height can be walked a fraction of a
    // millimetre into it. The whole block is lifted clear rather than refused:
    // refusing a sheet for two tenths of a millimetre is the composer being
    // wrong about the paper, not the plate being too big for it.
    final tb = paper.titleBlockBox;
    var lift = 0.0;
    for (final p in placed) {
      if (p.totalBox.overlaps(tb.expand(1))) {
        lift = math.max(lift, tb.maxY + 1.5 - p.totalBox.minY);
      }
    }
    if (lift > 0) {
      for (var i = 0; i < placed.length; i++) {
        final p = placed[i];
        placed[i] = PlacedView(
          view: p.view,
          scaleDenominator: p.scaleDenominator,
          box: p.box.translated(Pt(0, lift)),
          map: PaperMap(
            origin: p.box.translated(Pt(0, lift)).lowerLeft,
            modelMin: p.map.modelMin,
            scale: p.map.scale,
          ),
          titleBox: p.titleBox.translated(Pt(0, lift)),
        );
      }
      if (placed.any((p) => p.totalBox.maxY > area.maxY + 1e-9)) {
        // The block is clear of the title block only by standing on paper it
        // does not have. Refusing here says "too big" about a plate that is not
        // too big: it is the corner of the field that is spoken for. The field
        // is measured again without the strip the block needs, and the plate is
        // composed into what is left. If it still does not fit, the scale is
        // wrong and the caller moves on.
        if (!retryForBlock) {
          refused('the title block overlaps the drawings and the retry is spent');
          return null;
        }
        return _tryPlace(
          views,
          BBox(area.minX, area.minY, area.maxX, area.maxY - lift),
          d,
          paper,
          block,
          notes,
          maxCols: maxCols,
          retryForBlock: false,
        );
      }
    }
    for (final p in placed) {
      if (p.totalBox.overlaps(tb.expand(1))) {
        refused('the drawings overlap the title block');
        return null;
      }
    }

    // Centre what was placed in the field: a set stacked against the top edge
    // with the lower half of the paper empty reads as a plate that ran out of
    // content, not as one that was composed.
    if (placed.isNotEmpty) {
      var used = placed.first.totalBox;
      for (final p in placed.skip(1)) {
        used = used.union(p.totalBox);
      }
      // Both axes: a drawing pinned to the left edge with a third of the paper
      // empty beside it is not composed, it is started.
      final shiftY = (area.minY + (area.h - used.h) / 2) - used.minY;
      final shiftX = (area.minX + (area.w - used.w) / 2) - used.minX;
      if (shiftX.abs() > 0.5 || shiftY.abs() > 0.5) {
        for (var i = 0; i < placed.length; i++) {
          final p = placed[i];
          final box = p.box.translated(Pt(shiftX, shiftY));
          placed[i] = PlacedView(
            view: p.view,
            scaleDenominator: p.scaleDenominator,
            box: box,
            map: PaperMap(
              origin: box.lowerLeft,
              modelMin: p.map.modelMin,
              scale: p.map.scale,
            ),
            titleBox: p.titleBox.translated(Pt(shiftX, shiftY)),
          );
        }
      }
    }

    // A sheet either carries scaled drawings or does not. A not-to-scale
    // drawing beside a scaled one prints one scale in the block and is wrong
    // about one of them, so the mix is refused rather than composed.
    // A sheet may carry a table beside its drawings. It used to be refused -
    // "a sheet either carries scaled drawings or does not" - and that rule made
    // a shop drawing impossible: a beam sheet is a table of bars and the
    // sections those bars go in, on one page, read in one hand. The table says
    // NOT TO SCALE under itself and the drawings print their own scales; the
    // block names every scale on the sheet, so no single number claims to be
    // the scale of a page that has several.
    final bool allNts = views.every((v) => v.notToScale);
    final sheet = SheetLayout(
      paper: paper,
      block: block,
      views: placed,
      sheetNumber: 1,
      sheetCount: 1,
      sheetLabel: block.sheetNo,
      notes: notes,
      notToScale: allNts,
    );
    // The layout is measured before it is offered: a placement that prints a
    // word over a line or over another word is not a sheet the composer can
    // choose, whatever it fills.
    if (!_passesCheck(sheet)) {
      // The sheet was placed and then refused by the same check the exporter
      // runs, and that is not the same failure as "it does not fit". It said
      // "cannot be placed at any standard scale" for a plate whose words sat
      // on top of each other, and the caller spent the night measuring sizes.
      // The findings travel back with the null now.
      final List<String> bad = _checkFailures(sheet);
      checkFailure?.addAll(bad);
      if (LayoutEngine.traceScale) {
        // ignore: avoid_print
        print('CHECK d=$d FAIL ${bad.join(' | ')}');
      }
      return null;
    }
    return sheet;
  }
}
