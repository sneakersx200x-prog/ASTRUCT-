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
import 'dxf_document.dart';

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
  });

  final CombinedFootingDesign design;
  final String mark;
  final String projectName;
  final String revision;
  final DateTime? date;
  final bool isDemo;

  CombinedFootingInput get i => design.i;

  DxfDocument build() {
    final doc = DxfDocument(title: 'Combined footing $mark');
    _addLayers(doc);

    final l = design.lengthMm;
    final w = i.widthMm;

    _plan(doc, l: l, w: w);
    _section(doc, l: l, at: -w - 1600);
    final labelsEnd = _labels(doc, y: -w - 1600 - i.thicknessMm - 1200);
    _title(doc, width: l + 1600, at: labelsEnd - 900);
    _frameContent(doc);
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
        default:
          break;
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
    doc.text('PLAN', x: 0, y: w + 900, heightMm: 120, layer: _layerText);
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
    var at = i.coverMm + i.bottomBarMm / 2;
    while (at <= w - i.coverMm) {
      doc.line(i.coverMm, at, l - i.coverMm, at, layer: _layerMainSteel);
      at += longitudinal.spacingMm;
    }
    final transverse = _transverseCall();
    at = i.coverMm + i.bottomBarMm / 2;
    while (at <= l - i.coverMm) {
      doc.line(at, i.coverMm, at, w - i.coverMm, layer: _layerMesh);
      at += transverse.spacingMm;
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
      'SECTION A-A',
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
      'BOTTOM ${longitudinal.call}   COVER ${i.coverMm.toStringAsFixed(0)}',
      x: 0,
      y: at - 320,
      heightMm: 80,
      layer: _layerText,
    );
  }

  /// The longitudinal call: the engine's own count, bar and spacing.
  _Call _longitudinalCall() => _Call(
    dia: i.bottomBarMm,
    spacingMm: design.barSpacingMm,
    count: design.barsLongitudinal,
    provided: design.barsLongitudinal * barAreaMm2(i.bottomBarMm),
    required: design.asAdoptedMm2,
  );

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
    return _Call(
      dia: i.bottomBarMm,
      spacingMm: spacing,
      count: 0,
      provided: providedMm2PerM(i.bottomBarMm, spacing),
      required: design.asTransverseAdoptedPerM,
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
    void row(String s, {double size = 90}) {
      doc.text(s, x: 0, y: at, heightMm: size, layer: _layerText);
      at -= size * 1.8;
    }

    final longitudinal = _longitudinalCall();
    final transverse = _transverseCall();
    final top = _topCall();

    row(
      '$mark   COMBINED FOOTING   ${_whole(design.lengthMm)} x '
      '${_whole(i.widthMm)} x ${_whole(i.thicknessMm)}',
      size: 150,
    );
    row(
      'a1 = ${_whole(design.a1Mm)}   a2 = ${_whole(design.a2Mm)}   '
      'centres = ${_whole(i.spacingMm)}   '
      'e = ${_whole(design.eccentricityMm)}',
    );
    row(
      'q avg = ${design.qAvgKnm2.toStringAsFixed(1)}   '
      'q max = ${design.qMaxKnm2.toStringAsFixed(1)}   '
      'q min = ${design.qMinKnm2.toStringAsFixed(1)} kN/m2   '
      'utilisation = ${design.utilisation.toStringAsFixed(3)}',
    );
    row(
      'LONGITUDINAL: ${longitudinal.count} Ø${_whole(longitudinal.dia)} '
      '@ ${_whole(longitudinal.spacingMm)} c/c   '
      '(${_whole(longitudinal.provided)} provided, '
      '${_whole(longitudinal.required)} required)',
    );
    row(
      'TRANSVERSE: Ø${_whole(transverse.dia)} '
      '@ ${_whole(transverse.spacingMm)} c/c   '
      '(${_whole(transverse.provided)} provided, '
      '${_whole(transverse.required)} required)',
    );
    row(
      top == null
          ? 'TOP: none'
          : 'TOP: ${top.count} Ø${_whole(top.dia)} '
                '@ ${_whole(top.spacingMm)} c/c   '
                '(${_whole(top.provided)} provided, '
                '${_whole(top.required)} required)',
    );
    row(
      'Punching ratio ${design.punchingRatio.toStringAsFixed(3)}   '
      'shear ${design.shearRatioLongitudinal.toStringAsFixed(3)}   '
      'rigid: ${design.rigid ? 'yes' : 'no'}',
    );
    row(
      'Strap: ${design.strapRequired ? 'required' : 'not required'}'
      '${design.strapRequired ? ', M = ${design.strapMomentKnm.toStringAsFixed(1)} kN.m, '
                'As = ${_whole(design.asStrapMm2)} mm2' : ''}',
    );
    row(
      'Strap section adequate: ${design.strapSectionAdequate ? 'yes' : 'no'}',
      size: 80,
    );
    // The same sentence the screen and the sheet carry, at the same anchor the
    // footing and the pile cap use: a reader who has learned where the caveat
    // sits on those two must not have to hunt for it on this one.
    at -= 40;
    for (final line in seismicNoteLines()) {
      row(line, size: 55);
    }
    return at;
  }

  void _title(DxfDocument doc, {required double width, required double at}) {
    doc.line(0, at, width, at, layer: _layerTitle);
    doc.text(
      'COMBINED FOOTING $mark   PLAN AND SECTION   (mm)',
      x: 0,
      y: at - 300,
      heightMm: 150,
      layer: _layerTitle,
    );
    doc.text(
      'Project: $projectName',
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
      'Rev $revision   $stamp',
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

/// One bar call, with the area it provides and the area it was made for.
class _Call {
  const _Call({
    required this.dia,
    required this.spacingMm,
    required this.count,
    required this.provided,
    required this.required,
  });

  final double dia, spacingMm, provided, required;
  final int count;

  String get call =>
      'Ø${dia.toStringAsFixed(0)} @ '
      '${spacingMm.toStringAsFixed(0)} c/c';

  bool get satisfies => provided + 1e-6 >= required;
}

String _whole(double v) => v.toStringAsFixed(0);
