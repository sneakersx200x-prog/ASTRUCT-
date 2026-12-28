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
    _notes(doc, width: width, height: height);
    return doc;
  }

  void _axes(
    DxfDocument doc,
    List<double> xs,
    List<double> ys,
    double width,
    double height,
  ) {
    for (final x in xs) {
      doc.line(x, -1200, x, height + 1200, layer: _layerDims);
      doc.circle(x, -1500, 220, layer: _layerDims);
    }
    for (final y in ys) {
      doc.line(-1200, y, width + 1200, y, layer: _layerDims);
      doc.circle(-1500, y, 220, layer: _layerDims);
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
      doc.text(
        '${pad.id}  ${language.say('not stated')}',
        x: x0,
        y: y0 - 300,
        heightMm: 160,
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
    doc.text(
      '${pad.id}  ${language.say('PILES: {0} Ø{1}', [
        '${i.pileCount}',
        i.pileDiameterMm.toStringAsFixed(0),
      ])}',
      x: x0,
      y: y0 - 300,
      heightMm: 160,
      layer: _layerText,
    );
  }

  void _notes(DxfDocument doc, {required double width, required double height}) {
    var y = -2600.0;
    doc.line(0, y + 400, width, y + 400, layer: _layerTitle);
    doc.text(
      language.say('PILE LAYOUT'),
      x: 0,
      y: y,
      heightMm: 260,
      layer: _layerTitle,
    );
    y -= 420;
    doc.text(
      language.say('Project: {0}', [projectName]),
      x: 0,
      y: y,
      heightMm: 150,
      layer: _layerTitle,
    );
    final d = date;
    if (d != null) {
      y -= 240;
      doc.text(
        '${d.year}-${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}',
        x: 0,
        y: y,
        heightMm: 130,
        layer: _layerTitle,
      );
    }
    if (unverified.isNotEmpty) {
      y -= 300;
      // The plate names what it could not state, on its own face: a layout with
      // three pads and no pile count is a layout a man has to be told about
      // before he sets out, not after.
      doc.text(
        '${language.say('not stated')}: ${unverified.join(', ')}',
        x: 0,
        y: y,
        heightMm: 130,
        layer: _layerText,
      );
    }
  }
}
