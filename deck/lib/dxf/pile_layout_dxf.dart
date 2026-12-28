import '../engine/design/foundation/pile_cap_engine.dart';
import '../engine/design/model/building_model.dart';
import '../engine/design/model/model_footings.dart' show UnplacedFooting, gridLines;
import 'dxf_document.dart';
import 'sheet_frame.dart' show SheetLanguage;

// The pile layout: where every pile of every cap stands on the building's own
// grid, and how many there are under each pad.
//
// The plate executes a decision, it does not make one. The number of piles
// under a cap and their diameter are the engineer's - they arrive in the cap's
// design - so a pad whose cap design is not in the project prints "not stated"
// and is named in [unverified]. It is not given a number nobody entered, and
// the plate is not held back for it: a layout that says what it does not have
// is a layout a man can work from, and one that invents a pile count is a
// foundation poured in the wrong place.
class PileLayoutDxf {
  PileLayoutDxf({
    required this.model,
    required this.pads,
    this.caps = const {},
    this.projectName = '',
    this.date,
    this.language = SheetLanguage.english,
    this.unplaced = const [],
  });

  final BuildingModel model;

  /// The pads the resolver placed, one per footing. The same source the
  /// foundation plan draws, so a pad on S-02 and a pad here are one pad.
  final List<FootingNode> pads;

  /// The cap design of each pad, by the pad's id. A pad with no entry here has
  /// no pile count in the project.
  final Map<String, PileCapDesign> caps;

  final List<UnplacedFooting> unplaced;
  final String projectName;
  final DateTime? date;
  final SheetLanguage language;

  /// The pads this plate could not state a pile count for. Read by the sheet,
  /// so a plate that is short says so on its face instead of in a commit.
  final List<String> unverified = [];

  static const String _layerOutline = 'outline';
  static const String _layerPile = 'pile';
  static const String _layerKey = 'key';
  static const String _layerDims = 'dims';
  static const String _layerText = 'text';
  static const String _layerTitle = 'title';

  List<double> get axisXmm =>
      gridLines(model.xSpans).map((m) => m * 1000).toList();
  List<double> get axisYmm =>
      gridLines(model.ySpans).map((m) => m * 1000).toList();

  /// [sheet] false is the drawing as a view: the plate draws the frame and the
  /// title block once.
  DxfDocument build({bool sheet = false}) {
    unverified.clear();
    final doc = DxfDocument(title: 'Pile layout');
    doc
      ..layer(_layerOutline, 7, lineWeightMm: 0.35)
      ..layer(_layerPile, 8, lineWeightMm: 0.25, lineType: 'DASHED')
      ..layer(_layerKey, 7, lineWeightMm: 0.25)
      ..layer(_layerDims, 7, lineWeightMm: 0.18)
      ..layer(_layerText, 30, lineWeightMm: 0.18)
      ..layer(_layerTitle, 7, lineWeightMm: 0.25);

    final xs = axisXmm, ys = axisYmm;
    final width = xs.isEmpty ? 0.0 : xs.last;
    final height = ys.isEmpty ? 0.0 : ys.last;

    _axes(doc, xs, ys, width, height);
    for (final pad in pads) {
      _pad(doc, pad);
    }
    _legend(doc, width: width, height: height);
    // The plate's own frame carries the title, the project and the date; a
    // second title under the drawing doubled the view's height and pushed the
    // plan off an A1 at the scale the piles need. Only what the frame cannot
    // know is written here.
    if (unverified.isNotEmpty) {
      // The word and the list are two runs, for the same reason.
      doc.text(
        language.say('not stated'),
        x: 0,
        y: -2400,
        heightMm: 200,
        layer: _layerText,
      );
      doc.text(
        unverified.join(', '),
        x: 1500,
        y: -2400,
        heightMm: 200,
        layer: _layerText,
      );
    }
    return doc;
  }

  void _axes(
    DxfDocument doc,
    List<double> xs,
    List<double> ys,
    double width,
    double height,
  ) {
    // A grid line with an empty bubble is a line: a man setting out reads the
    // number in the bubble against the one on the setting-out drawing. The two
    // directions are numbered and lettered, as every plan in the set is.
    for (var k = 0; k < xs.length; k++) {
      final x = xs[k];
      doc.line(x, -1200, x, height + 1200, layer: _layerDims);
      for (final at in [-1500.0, height + 1500]) {
        doc.circle(x, at, 220, layer: _layerDims);
        doc.text(
          '${k + 1}',
          x: x - 80,
          y: at - 80,
          heightMm: 180,
          layer: _layerText,
        );
      }
    }
    for (var k = 0; k < ys.length; k++) {
      final y = ys[k];
      doc.line(-1200, y, width + 1200, y, layer: _layerDims);
      for (final at in [-1500.0, width + 1500]) {
        doc.circle(at, y, 220, layer: _layerDims);
        doc.text(
          String.fromCharCode(65 + k),
          x: at - 80,
          y: y - 80,
          heightMm: 180,
          layer: _layerText,
        );
      }
    }
  }

  void _pad(DxfDocument doc, FootingNode pad) {
    final w = pad.widthM * 1000;
    final l = pad.lengthM * 1000;
    final x0 = pad.x0 * 1000;
    final y0 = pad.y0 * 1000;
    doc.rect(x0, y0, w, l, layer: _layerOutline);

    final cap = caps[pad.id];
    if (cap == null) {
      // No pile count in the project: the pad is drawn and the line says what
      // is missing. A number here would be one nobody entered.
      unverified.add(pad.id);
      // The mark and the line are two runs: a Latin tag and an Arabic word in
      // one string are glued by the bidi pass and print in the wrong order.
      doc.text(pad.id, x: x0, y: y0 - 260, heightMm: 200, layer: _layerText);
      doc.text(
        language.say('not stated'),
        x: x0,
        y: y0 - 520,
        heightMm: 200,
        layer: _layerText,
      );
      return;
    }

    final i = cap.i;
    // The piles stand where the engine puts them: the fractions are the cap's
    // own layout, and a second layout worked out here would be a second answer
    // to the same question.
    final px = cap.pileX;
    final py = cap.pileY;
    for (var k = 0; k < px.length && k < py.length; k++) {
      doc.circle(
        x0 + px[k],
        y0 + py[k],
        i.pileDiameterMm / 2,
        layer: _layerPile,
        lineType: 'DASHED',
      );
    }
    // The tag: the pad's mark, the count and the diameter. It sits under the
    // pad, where a man setting out reads it against the grid line beside it.
    // Three runs, each in its own direction: the mark, the Arabic word, and
    // the count with its diameter. One run holding an Arabic label and a Latin
    // value is glued by the bidi pass - 'الخوازيق: 9 Ø600' printed as
    // '600Ø 9 :الخوازيق', with the colon at the wrong end.
    doc.text(pad.id, x: x0, y: y0 - 260, heightMm: 200, layer: _layerText);
    doc.text(
      language.say('PILES'),
      x: x0,
      y: y0 - 520,
      heightMm: 200,
      layer: _layerText,
    );
    doc.text(
      '${i.pileCount} Ø${i.pileDiameterMm.toStringAsFixed(0)}',
      x: x0,
      y: y0 - 780,
      heightMm: 200,
      layer: _layerText,
    );
  }


  /// The key: what the two shapes on this plan are. A dashed circle is a pile
  /// under the cap, and a solid rectangle is the cap itself - a plan that draws
  /// both without saying which is which is read by whoever drew it.
  void _legend(DxfDocument doc, {required double width, required double height}) {
    final x = width + 2200;
    var y = height;
    doc.circle(x + 400, y, 300, layer: _layerKey, lineType: 'DASHED');
    doc.text(
      language.say('PILE'),
      x: x + 900,
      y: y - 120,
      heightMm: 220,
      layer: _layerText,
    );
    y -= 900;
    doc.rect(x, y - 300, 800, 600, layer: _layerOutline);
    doc.text(
      language.say('PILE CAP'),
      x: x + 900,
      y: y - 120,
      heightMm: 220,
      layer: _layerText,
    );
  }
}
