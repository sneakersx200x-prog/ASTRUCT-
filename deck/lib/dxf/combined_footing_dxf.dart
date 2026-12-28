// One combined footing as a shop drawing: the plan with both columns on it, a
// section along the length, and the numbers the engine answers.
//
// Every number is the engine's own. The bar calls are the engine's own where it
// makes one (the longitudinal bars: it counts them and sets their spacing) and
// the spacing helper's where it states an area per metre (the transverse steel),
// with the area the call provides printed beside it so a reader can check it.

import '../engine/design/foundation/combined_footing_engine.dart';
import '../engine/design/seismic/seismic_note_text.dart';
import '../engine/input/tools/bar_spacing.dart';
import '../report/identity.dart';
import 'dart:math' as math;

import 'dxf_document.dart';
import 'sheet_frame.dart' show SheetLanguage;

// The layers this drawing uses, named as the slab and stair sheets name them:
// the drawer owns the vocabulary in this folder, and a writer takes a name
// already on the shelf. The weights keep the order the printed palette sets -
// the concrete heaviest, the steel one class under it, the dimensions thinnest.
const String _layerOutline = 'outline';
const String _layerMainSteel = 'mainSteel';
const String _layerMesh = 'mesh';
const String _layerColumn = 'column';
const String _layerDims = 'dims';
const String _layerText = 'text';
const String _layerTitle = 'title';

void _addLayers(DxfDocument doc) {
  doc.layer(_layerOutline, kDxfBlack, lineWeightMm: 0.35);
  doc.layer(_layerMainSteel, kDxfMainBarColor, lineWeightMm: 0.30);
  doc.layer(_layerMesh, kDxfMeshColor, lineWeightMm: 0.18);
  doc.layer(_layerColumn, kDxfBlack, lineWeightMm: 0.50);
  doc.layer(_layerDims, kDxfBlack, lineWeightMm: 0.13);
  doc.layer(_layerText, kDxfBlack, lineWeightMm: 0.13);
  doc.layer(_layerTitle, kDxfBlack, lineWeightMm: 0.25);
}

class CombinedFootingDxf {
  const CombinedFootingDxf({
    required this.design,
    this.mark = 'CF1',
    required this.projectName,
    this.revision = 'A',
    this.date,
    this.isDemo = true,
    this.plotDenominator = 50,
    this.language = SheetLanguage.english,
  });

  /// The language the sheet prints in: a parameter, as on every other writer.
  final SheetLanguage language;

  /// The scale the sheet is plotted at, as the denominator: 50 for 1:50. It
  /// decides one thing only - whether the bars are drawn one by one or every
  /// k-th, because a mat whose pitch prints under 3 mm is a filled area and not
  /// a drawing.
  final double plotDenominator;

  final CombinedFootingDesign design;
  final String mark;
  final String projectName;
  final String revision;
  final DateTime? date;
  final bool isDemo;

  CombinedFootingInput get i => design.i;

  /// [sheet] false is the drawing as a view: no border and no title block of
  /// its own, for a plate that draws those once.
  DxfDocument build({bool sheet = true}) {
    final doc = DxfDocument(title: 'Combined footing $mark');
    _addLayers(doc);

    final l = design.lengthMm;
    final w = i.widthMm;

    _plan(doc, l: l, w: w);
    _section(doc, l: l, at: -w - 1600);
    final labelsEnd = _labels(doc, y: -w - 1600 - i.thicknessMm - 1200);
    if (sheet) {
      _title(doc, width: l + 1600, at: labelsEnd - 900);
      _frameContent(doc);
    }
    return doc;
  }

  /// A border around everything this drawing emitted, measured from the
  /// entities and not from the geometry.
  ///
  /// The lines are not the drawing: the plan's bars run to the edge, the notes
  /// sit under it and the section title sits left of it, so a reader that
  /// measures the geometry alone cuts the words off. The walk takes every
  /// entity, text by its own width the way the guard measures it, and the
  /// dimensions too - a dimension's number is written into its own block when
  /// the file is serialised, so it is not an entity and a walk over the entity
  /// list alone leaves it outside.
  void _frameContent(DxfDocument doc) {
    var l = double.infinity, b = double.infinity;
    var r = -double.infinity, t = -double.infinity;
    void add(double x0, double y0, double x1, double y1) {
      if (x0 < l) l = x0;
      if (y0 < b) b = y0;
      if (x1 > r) r = x1;
      if (y1 > t) t = y1;
    }

    for (final e in doc.entities) {
      switch (e) {
        case DxfText(:final text, :final at, :final heightMm, :final align):
          final w = text.length * heightMm * 0.7;
          final x0 = switch (align) {
            DxfAlign.centre => at.x - w / 2,
            DxfAlign.right => at.x - w,
            _ => at.x,
          };
          add(x0, at.y, x0 + w, at.y + heightMm);
        case DxfLine(:final a, :final b):
          add(a.x, a.y, b.x, b.y);
        case DxfPolyline(:final points):
          for (final p in points) {
            add(p.x, p.y, p.x, p.y);
          }
        case DxfCircle(:final centre, :final radiusMm):
          add(centre.x - radiusMm, centre.y - radiusMm,
              centre.x + radiusMm, centre.y + radiusMm);
        case DxfArc(:final centre, :final radiusMm):
          add(centre.x - radiusMm, centre.y - radiusMm,
              centre.x + radiusMm, centre.y + radiusMm);
        case DxfDimension(
          :final a,
          :final b,
          :final axis,
          :final lineAtMm,
          :final textHeightMm,
          :final textOverride,
        ):
          final measured =
              axis == DxfDimAxis.x ? (b.x - a.x).abs() : (b.y - a.y).abs();
          final label = textOverride ?? measured.toStringAsFixed(0);
          final tw = label.length * textHeightMm * 0.7;
          final midX = (a.x + b.x) / 2;
          final midY = (a.y + b.y) / 2;
          if (axis == DxfDimAxis.y) {
            add(lineAtMm - 200 - textHeightMm, midY - tw / 2 - textHeightMm,
                lineAtMm + 200, midY + tw / 2 + textHeightMm);
          } else {
            add(midX - tw / 2 - textHeightMm, lineAtMm - 200 - textHeightMm,
                midX + tw / 2 + textHeightMm, lineAtMm + 200 + textHeightMm);
          }
        case DxfSolid(:final a, :final b, :final c, :final d):
          add(a.x, a.y, a.x, a.y);
          add(b.x, b.y, b.x, b.y);
          add(c.x, c.y, c.x, c.y);
          if (d != null) add(d.x, d.y, d.x, d.y);
      }
    }
    if (!l.isFinite || !b.isFinite || !r.isFinite || !t.isFinite) return;
    const margin = 150.0;
    doc.polyline(
      [
        DxfPoint(l - margin, b - margin),
        DxfPoint(r + margin, b - margin),
        DxfPoint(r + margin, t + margin),
        DxfPoint(l - margin, t + margin),
      ],
      layer: _layerDims,
    );
  }

  void _plan(DxfDocument doc, {required double l, required double w}) {
    // Above the dimension string, not inside it: at w + 420 the title sat in
    // the band the 1675 and 5000 dimensions occupy, and a title where the
    // dimensions are is read as one of them.
    doc.text(language.say('PLAN'),
        x: 0, y: w + 900, heightMm: 120, layer: _layerText);
    doc.rect(0, 0, l, w, layer: _layerOutline);

    // The two columns, at the stations the engine puts them: column 1 at a1
    // from the left edge, column 2 a spacing further on.
    final c1 = (x: design.a1Mm, y: w / 2);
    final c2 = (x: design.a1Mm + i.spacingMm, y: w / 2);
    for (final c in [c1, c2]) {
      doc.rect(
        c.x - i.c1xMm / 2,
        c.y - i.c1yMm / 2,
        i.c1xMm,
        i.c1yMm,
        layer: _layerColumn,
      );
    }

    // The steel: the longitudinal bars run the length and are the engine's own
    // count and spacing; the transverse bars run the width at the spacing their
    // area needs.
    final longitudinal = _longitudinalCall();
    for (final at in _drawn(longitudinal.positionsMm, longitudinal.drawnEvery)) {
      doc.line(i.coverMm, at, l - i.coverMm, at, layer: _layerMainSteel);
    }
    final transverse = _transverseCall();
    for (final at in _drawn(transverse.positionsMm, transverse.drawnEvery)) {
      doc.line(at, i.coverMm, at, w - i.coverMm, layer: _layerMesh);
    }

    doc.dimension(
      a: DxfPoint(0, 0),
      b: DxfPoint(l, 0),
      axis: DxfDimAxis.x,
      lineAtMm: -520,
      layer: _layerDims,
    );
    doc.dimension(
      a: DxfPoint(0, 0),
      b: DxfPoint(0, w),
      axis: DxfDimAxis.y,
      lineAtMm: -420,
      layer: _layerDims,
    );
    // The two stations, dimensioned from the left edge: the numbers a man sets
    // the columns out from.
    doc.dimension(
      a: DxfPoint(0, w),
      b: DxfPoint(c1.x, w),
      axis: DxfDimAxis.x,
      lineAtMm: w + 620,
      layer: _layerDims,
    );
    doc.dimension(
      a: DxfPoint(c1.x, w),
      b: DxfPoint(c2.x, w),
      axis: DxfDimAxis.x,
      lineAtMm: w + 620,
      layer: _layerDims,
    );
  }

  /// The section along the length: the base, its two mats, and the columns
  /// standing on it.
  void _section(DxfDocument doc, {required double l, required double at}) {
    final t = i.thicknessMm;
    doc.text(
      language.say('SECTION A-A'),
      x: 0,
      y: at + t + 520,
      heightMm: 120,
      layer: _layerText,
    );
    doc.rect(0, at, l, t, layer: _layerOutline);

    final longitudinal = _longitudinalCall();
    final bottom = at + i.coverMm + i.bottomBarMm / 2;
    doc.line(0, bottom, l, bottom, layer: _layerMainSteel);
    final topCall = _topCall();
    if (topCall != null) {
      final top = at + t - i.coverMm - i.topBarMm / 2;
      doc.line(0, top, l, top, layer: _layerMainSteel);
    }

    for (final x in [design.a1Mm, design.a1Mm + i.spacingMm]) {
      doc.rect(x - i.c1xMm / 2, at + t, i.c1xMm, 600, layer: _layerColumn);
    }

    doc.dimension(
      a: DxfPoint(0, at),
      b: DxfPoint(0, at + t),
      axis: DxfDimAxis.y,
      lineAtMm: -420,
      layer: _layerDims,
    );
    doc.text(
      language.say('BOTTOM {0}   COVER {1}', [
        longitudinal.callLine,
        i.coverMm.toStringAsFixed(0),
      ]),
      x: 0,
      y: at - 320,
      heightMm: 80,
      layer: _layerText,
    );
  }

  /// The longitudinal call: the engine's count, laid out across the width.
  ///
  /// The count is the design - it is the area over one bar - so the pitch is
  /// what is left over that many gaps between the covers. The engine's own
  /// barSpacingMm divides the width less the covers by the gaps, which puts the
  /// outermost bars' centres on the cover line and their edges half a diameter
  /// outside it; the layout here starts and ends at half a diameter in, which is
  /// where the drawing has always put them.
  _Call _longitudinalCall() {
    final m = _mat(
      extentMm: i.widthMm,
      coverMm: i.coverMm,
      diaMm: i.bottomBarMm,
      count: design.barsLongitudinal,
      plotDenominator: plotDenominator,
    );
    return _Call(
      dia: i.bottomBarMm,
      spacingMm: m.pitchMm,
      count: design.barsLongitudinal,
      provided: design.barsLongitudinal * barAreaMm2(i.bottomBarMm),
      required: design.asAdoptedMm2,
      positionsMm: m.positions,
      drawnEvery: m.drawnEvery,
    );
  }

  /// The transverse call: the engine states an area per metre, so the spacing
  /// comes from the shared helper, which rounds down and never short.
  _Call _transverseCall() {
    // The 25 mm set-out grid: this tree's spacingFor takes its grid where the
    // old one carried 25 mm inside it, and 25 is the grid the combined footing
    // was always set out on. A 5 mm grid here would print a spacing the old
    // sheets never had.
    final spacing = spacingFor(
      design.asTransverseAdoptedPerM,
      i.bottomBarMm,
      capMm: 300,
      grid: BarGrid.setout25,
    );
    final m = _mat(
      extentMm: design.lengthMm,
      coverMm: i.coverMm,
      diaMm: i.bottomBarMm,
      pitchMm: spacing,
      plotDenominator: plotDenominator,
    );
    return _Call(
      dia: i.bottomBarMm,
      spacingMm: m.pitchMm,
      count: m.positions.length,
      provided: providedMm2PerM(i.bottomBarMm, m.pitchMm),
      required: design.asTransverseAdoptedPerM,
      positionsMm: m.positions,
      drawnEvery: m.drawnEvery,
    );
  }

  /// The top steel, when the engine asks for any.
  _Call? _topCall() {
    if (design.barsTop <= 0) return null;
    final required = design.asTopRequiredMm2.isFinite
        ? (design.asTopRequiredMm2 > design.asMinMm2
              ? design.asTopRequiredMm2
              : design.asMinMm2)
        : design.asMinMm2;
    return _Call(
      dia: i.topBarMm,
      spacingMm: design.barSpacingTopMm,
      count: design.barsTop,
      provided: design.barsTop * barAreaMm2(i.topBarMm),
      required: required,
    );
  }

  double _labels(DxfDocument doc, {required double y}) {
    var at = y;
    // Collected, because an Arabic block is anchored on its right edge.
    final rows = <(String, double)>[];
    void row(String s, {double size = 90}) {
      rows.add((s, size));
      at -= size * 1.8;
    }

    final longitudinal = _longitudinalCall();
    final transverse = _transverseCall();
    final top = _topCall();

    row(
      language.say('{0}   COMBINED FOOTING   {1} x {2} x {3}', [
        mark,
        _whole(design.lengthMm),
        _whole(i.widthMm),
        _whole(i.thicknessMm),
      ]),
      size: 150,
    );
    row(
      language.say('a1 = {0}   a2 = {1}   centres = {2}   e = {3}', [
        _whole(design.a1Mm),
        _whole(design.a2Mm),
        _whole(i.spacingMm),
        _whole(design.eccentricityMm),
      ]),
    );
    row(
      language.say(
          'q avg = {0}   q max = {1}   q min = {2} kN/m2   utilisation = {3}', [
        design.qAvgKnm2.toStringAsFixed(1),
        design.qMaxKnm2.toStringAsFixed(1),
        design.qMinKnm2.toStringAsFixed(1),
        design.utilisation.toStringAsFixed(3),
      ]),
    );
    row(
      language.say('LONGITUDINAL: {0} Ø{1} @ {2} c/c   ({3} provided, {4} required)', [
        '${longitudinal.count}',
        _whole(longitudinal.dia),
        _whole(longitudinal.spacingMm),
        _whole(longitudinal.provided),
        _whole(longitudinal.required),
      ]),
    );
    row(
      language.say('TRANSVERSE: Ø{0} @ {1} c/c   ({2} provided, {3} required)', [
        _whole(transverse.dia),
        _whole(transverse.spacingMm),
        _whole(transverse.provided),
        _whole(transverse.required),
      ]),
    );
    row(
      top == null
          ? language.say('TOP: none')
          : language.say('TOP: {0} Ø{1} @ {2} c/c   ({3} provided, {4} required)', [
              '${top.count}',
              _whole(top.dia),
              _whole(top.spacingMm),
              _whole(top.provided),
              _whole(top.required),
            ]),
    );
    // A local, so the two branches of the third argument read a value the
    // compiler knows is not null: a footing whose rigidity was never classified
    // is not a footing that is not rigid, and `!` would say it is.
    final bool? rigid = design.rigid;
    row(
      language.say('Punching ratio {0}   shear {1}   rigid: {2}', [
        // Both ratios are nullable on the design: a footing with no punching
        // check has no ratio, and a dash would read as a value. The sheet says
        // "not computed" in the reader's own words instead.
        design.punchingRatio?.toStringAsFixed(3) ??
            language.say('not computed'),
        design.shearRatioLongitudinal?.toStringAsFixed(3) ??
            language.say('not computed'),
        // `rigid` is nullable: a footing whose rigidity was never classified
        // is not a footing that is not rigid.
        rigid == null
            ? language.say('not computed')
            : language.say(rigid ? 'yes' : 'no'),
      ]),
    );
    row(
      language.say('Strap: {0}{1}', [
        language.say(design.strapRequired ? 'required' : 'not required'),
        design.strapRequired
            ? ', M = ${design.strapMomentKnm.toStringAsFixed(1)} kN.m, '
                  'As = ${_whole(design.asStrapMm2)} mm2'
            : '',
      ]),
    );
    row(
      language.say('Strap section adequate: {0}',
          [language.say(design.strapSectionAdequate ? 'yes' : 'no')]),
      size: 80,
    );
    // The same sentence the screen and the sheet carry, at the same anchor the
    // footing and the pile cap use: a reader who has learned where the caveat
    // sits on those two must not have to hunt for it on this one.
    at -= 40;
    for (final line in seismicNoteLines(
      maxChars: language == SheetLanguage.arabic ? 40 : 46,
      lang: language == SheetLanguage.arabic ? 'ar' : 'en',
    )) {
      row(line, size: 55);
    }
    // The plate reads this: a sheet that says the seismic case is missing is a
    // sheet that must say it cannot be built from.
    doc.carriesSeismicGap = true;

    final arabic = language == SheetLanguage.arabic;
    final width = rows.fold<double>(
      0,
      (w, r) => math.max(w, r.$1.length * r.$2 * 0.7),
    );
    var pen = y;
    for (final (text, size) in rows) {
      doc.text(
        text,
        x: arabic ? width : 0,
        y: pen,
        heightMm: size,
        layer: _layerText,
        align: arabic ? DxfAlign.right : DxfAlign.left,
      );
      pen -= size * 1.8;
    }
    return at;
  }

  void _title(DxfDocument doc, {required double width, required double at}) {
    doc.line(0, at, width, at, layer: _layerTitle);
    doc.text(
      language.say('COMBINED FOOTING {0}   PLAN AND SECTION   (mm)', [mark]),
      x: 0,
      y: at - 300,
      heightMm: 150,
      layer: _layerTitle,
    );
    doc.text(
      language.say('Project: {0}', [projectName]),
      x: 0,
      y: at - 480,
      heightMm: 90,
      layer: _layerTitle,
    );
    final d = date;
    final stamp = d == null
        ? ''
        : '${d.year}-${d.month.toString().padLeft(2, '0')}-'
              '${d.day.toString().padLeft(2, '0')}';
    doc.text(
      language.say('Rev {0}   {1}', [revision, stamp]),
      x: 0,
      y: at - 620,
      heightMm: 75,
      layer: _layerTitle,
    );
    doc.text(
      'ECP 203-2025   $kAppName',
      x: 0,
      y: at - 740,
      heightMm: 75,
      layer: _layerTitle,
    );
  }
}

/// One bar call, with the area it provides and the area it was made for, and the
/// layout it stands in.
///
/// The layout is here on purpose. The sheet printed "15 bars at 132" over a plan
/// that drew fourteen: the call was made from the engine's count and the plan
/// was made from a loop that stepped until it ran out of width, so the two were
/// two answers to one question. Now one layout answers it, and both read it.
class _Call {
  _Call({
    required this.dia,
    required this.spacingMm,
    required this.count,
    required this.provided,
    required this.required,
    this.positionsMm = const [],
    this.drawnEvery = 1,
  });

  final double dia, spacingMm, provided, required;
  final int count;

  /// Where every bar stands, in the direction it is spaced along.
  final List<double> positionsMm;

  /// 1 when every bar is drawn; k when the mat is drawn every k-th bar because
  /// at this plot scale the bars would print as one black block.
  final int drawnEvery;

  String get call =>
      'Ø${dia.toStringAsFixed(0)} @ '
      '${spacingMm.toStringAsFixed(0)} c/c';

  /// The call as it is printed: the count, and what the drawing shows of it.
  String get callLine => drawnEvery > 1
      ? '$call   ($count bars, drawn ${_everyWord(drawnEvery)})'
      : '$call   ($count bars)';

  bool get satisfies => provided + 1e-6 >= required;
}

/// One mat, laid out once from what governs it.
///
/// The bars stand between the covers at half a diameter in, so the outermost
/// bar's edge is on the cover and not its centre. When the design states the
/// count, the count governs and the pitch is what is left over that many gaps;
/// when the design states the pitch, the pitch governs and the count is what
/// fits. The last bar always lands on the far cover, so the mat is symmetric -
/// a mat that starts at one cover and stops short of the other is a mat nobody
/// can check.
///
/// [plotDenominator] is the scale the sheet is plotted at. A pitch that prints
/// under 3 mm is not a bar, it is a filled area, so the drawing shows every
/// k-th bar and says so in the call.
({List<double> positions, double pitchMm, int drawnEvery}) _mat({
  required double extentMm,
  required double coverMm,
  required double diaMm,
  int? count,
  double? pitchMm,
  double plotDenominator = 50,
}) {
  final first = coverMm + diaMm / 2;
  final last = extentMm - coverMm - diaMm / 2;
  final span = last - first;
  if (span <= 0) {
    return (positions: <double>[], pitchMm: 0, drawnEvery: 1);
  }
  late final int n;
  late final double pitch;
  if (count != null && count > 1) {
    n = count;
    pitch = span / (n - 1);
  } else {
    pitch = pitchMm ?? 0;
    n = pitch <= 0 ? 1 : (span / pitch).floor() + 1;
  }
  final positions = [for (var k = 0; k < n; k++) first + k * pitch];
  final pitchOnPaper = pitch / plotDenominator;
  final every = pitchOnPaper >= 3 ? 1 : (3 / pitchOnPaper).ceil();
  return (positions: positions, pitchMm: pitch, drawnEvery: every);
}

String _whole(double v) => v.toStringAsFixed(0);

/// "every 2nd", "every 3rd", "every 4th": an ordinal a reader does not stumble
/// over. "every 2th" is what a bare suffix produces, and it was on the sheet.
String _everyWord(int k) {
  final suffix = switch (k % 10) {
    1 when k % 100 != 11 => 'st',
    2 when k % 100 != 12 => 'nd',
    3 when k % 100 != 13 => 'rd',
    _ => 'th',
  };
  return 'every $k$suffix';
}

/// The bars a drawing shows: every k-th one, and always the last, so the mat's
/// extent is on the sheet even when the pitch is too fine to draw bar by bar.
List<double> _drawn(List<double> positions, int every) {
  if (positions.isEmpty || every <= 1) return positions;
  final out = <double>[];
  for (var k = 0; k < positions.length; k += every) {
    out.add(positions[k]);
  }
  if (out.last != positions.last) out.add(positions.last);
  return out;
}
