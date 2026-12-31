// One wall as a drawing: the elevation, the plan and the numbers the design
// carries.
//
// What the design has and what it does not, stated on the sheet:
//   * It has the wall's thickness, length and height, the slenderness check, the
//     moment path and the steel each face needs, as an area per metre.
//   * It has no bar size and no spacing per face: the engine states the area, and
//     a drawing that chose phi 10 @ 200 would be choosing a bar the design never
//     made. The elevation therefore shows the wall, its dimensions and its steel
//     requirement, and the note says the bar call is not the app's to make.
//
// The elevation's hatch lines are the steel requirement drawn as a grid at the
// spacing that requirement implies for a 10 mm bar, labelled as such: a picture
// of the steel, not a bar call.

import 'dart:math' as math;

import '../engine/design/schedule/bar_schedules.dart' show columnSpliceMm;
import '../engine/design/walls/wall_bars.dart';
import '../engine/design/walls/wall_engine.dart';
import '../report/identity.dart';
import 'dxf_document.dart';
import 'plate_paper.dart';
import 'sheet_frame.dart' show SheetLanguage;

// The layers this drawing uses, named as the other writers in this folder name
// them: the drawer owns the vocabulary and will unify it. The weights keep the
// printed order - the member heaviest, the dimensions thinnest.
const String _layerOutline = 'outline';
const String _layerSteel = 'mainSteel';
const String _layerMesh = 'mesh';
const String _layerDims = 'dims';
const String _layerText = 'text';
const String _layerTitle = 'title';

/// A number as the sheet prints it: whole millimetres, no trailing zeros.
String _whole(double v) => v.toStringAsFixed(0);

void _addLayers(DxfDocument doc) {
  doc.layer(_layerOutline, kDxfBlack, lineWeightMm: 0.35);
  doc.layer(_layerDims, kDxfBlack, lineWeightMm: 0.13);
  doc.layer(_layerText, kDxfBlack, lineWeightMm: 0.13);
  doc.layer(_layerTitle, kDxfBlack, lineWeightMm: 0.25);
}

class WallDxf {
  const WallDxf({
    required this.wall,
    required this.projectName,
    required this.coverMm,
    // The project's two grades. The wall's vertical bars lap at the casting
    // joints, and that lap is 1.3 L_d read from both of them: a sheet that drew
    // it at the app's 30/400 drew a lap the clause does not ask for on a
    // project at 25/400. Null when the project has not entered them, and the
    // sheet then says what it is waiting for instead of drawing it.
    this.fcu,
    this.fy,
    this.revision = 'A',
    this.date,
    this.isDemo = true,
    this.language = SheetLanguage.english,
  });

  /// The language the plate prints in. A parameter and never a test inside the
  /// drawing: the PDF hands the app's language and the DXF of record hands
  /// English, and this file has no opinion of its own about which.
  final SheetLanguage language;

  final WallDesign wall;

  /// The cover the wall's own config states, mm. The drawing does not carry a
  /// default: a bar drawn at a cover nobody chose is a bar placed by the
  /// drawing, and the cover is the design's.
  final double coverMm;

  /// The project's concrete and steel grades, or null when it has not entered
  /// them.
  final double? fcu, fy;
  final String projectName;
  final String revision;
  final DateTime? date;
  final bool isDemo;

  /// [sheet] false is the drawing as a view: no border and no title block of
  /// its own, for a plate that draws those once.
  DxfDocument build({bool sheet = true, bool numbers = true}) {
    final doc = DxfDocument(
      title: 'Wall ${wall.input.id}',
      // The paper is the register's, not the writer's default.
      paperWidthMm: paperForSheet('S-11').widthMm,
      paperHeightMm: paperForSheet('S-11').heightMm,
    );
    _addLayers(doc);

    // The wall's own numbers, in millimetres: t, length and height are already
    // the drawing's unit, and multiplying them again drew a three-kilometre wall.
    //
    // They are the wall's and nobody else's. They used to fall back to 200, 4000
    // and 3000, which meant a sheet printed a wall nobody entered - and a man
    // reads 4000 x 3000 x 200 and builds it. A missing one is now named on the
    // sheet, and nothing is drawn from it.
    final t = wall.input.t;
    final l = wall.input.length;
    final h = wall.input.height;
    final missing = <String>[
      if (t == null) language.say('the wall thickness t'),
      if (l == null) language.say('the wall length'),
      if (h == null) language.say('the wall height'),
      if (fcu == null) language.say('the concrete grade f_cu'),
      if (fy == null) language.say('the steel grade f_y'),
    ];
    if (missing.isNotEmpty) {
      _missing(doc, missing);
      if (sheet) _frameContent(doc);
      return doc;
    }

    final tMm = t!, lMm = l!, hMm = h!;
    _elevation(doc, l: lMm, h: hMm, fcu: fcu!, fy: fy!);
    // The plan under the elevation, then the numbers under the plan, then the
    // strip: one column, read downwards, the way a wall sheet is read.
    // The plan sits a clear gap under the elevation's dimension line, and the
    // numbers sit directly under the plan: a block left floating in the middle
    // of the paper with the plan far above it is a plate a man reads in two
    // pieces. 600 mm below the elevation's face is 30 mm on paper at 1:20, and
    // 350 mm under the plan is 17.5 mm - a line of air, not a hole.
    const planY = -1100.0;
    _plan(doc, t: tMm, l: lMm, y: planY);
    if (numbers) {
      _labels(doc, x: 0, y: planY - tMm - 380, t: tMm, l: lMm, h: hMm);
    }
    if (sheet) {
      _title(doc, width: lMm + 1200, footY: planY - tMm - 2400);
      _frameContent(doc);
    }
    return doc;
  }

  /// The element's numbers as a block of their own, in the drawing's own
  /// millimetres: the plate puts it in the side column under the schedule, so
  /// the column is not a third full and the drawing keeps the width.
  DxfDocument numbersBlock() {
    final doc = DxfDocument(title: 'Wall ${wall.input.id} numbers');
    _addLayers(doc);
    final t = wall.input.t, l = wall.input.length, h = wall.input.height;
    if (t == null || l == null || h == null) return doc;
    _labels(doc, x: 0, y: 0, t: t, l: l, h: h);
    return doc;
  }

  /// The wall seen from its face: outline, the steel requirement as a grid, and
  /// the two dimensions.
  void _elevation(
    DxfDocument doc, {
    required double l,
    required double h,
    required double fcu,
    required double fy,
  }) {
    doc.text(
      language.say('ELEVATION'),
      x: 0,
      y: h + 320,
      heightMm: 120,
      layer: _layerText,
    );
    doc.rect(0, 0, l, h, layer: _layerOutline);

    // The steel, at the engine's own bar and spacing. The cover is to the face,
    // so a bar's centre stands half a diameter inside it: a mat laid on the
    // cover line puts the bar's own surface outside the concrete it is meant to
    // be protected by.
    final cover = coverMm;
    final vDia = wall.barDiaMm;
    final vSpacing = wall.barSpacingMm;
    final hDia = wall.horizontalBarDiaMm;
    final hSpacing = wall.horizontalBarSpacingMm;

    // The count and the offset are wall_bars' own functions, not a loop this
    // file writes for itself: the schedule counts the bars with the same two
    // functions, so the lines beside the table and the table cannot disagree.
    if (vDia != null && vSpacing != null && vSpacing > 0) {
      final edge = wallBarEdgeMm(coverMm: cover, diaMm: vDia);
      final n = wallBarCount(
          lengthMm: l, coverMm: cover, diaMm: vDia, spacingMm: vSpacing);
      // A wall on a typical floor is cast in lifts, so the vertical bars lap at
      // the casting joint: the lower bar runs up to the joint, the upper one
      // starts a lap below it, and the two sets are staggered half a spacing so
      // no two laps sit on the same level. The joint's own level is the site's;
      // the drawing puts it at mid-height and says so.
      final lap = columnSpliceMm(vDia, fcu: fcu, fy: fy)!;
      final jointY = h / 2;
      final upperFrom = math.max(edge, jointY - lap);
      for (var i = 0; i < n; i++) {
        final x = edge + i * vSpacing;
        doc.line(x, edge, x, jointY, layer: _layerSteel);
      }
      for (var i = 0; i < n; i++) {
        final x = edge + i * vSpacing + vSpacing / 2;
        if (x > l - edge + 0.01) continue;
        doc.line(x, upperFrom, x, h - edge, layer: _layerSteel);
      }
      // The joint itself, named on the sheet with the lap it carries.
      doc.line(0, jointY, l, jointY, layer: _layerDims);
      // The words run up the margin beside the elevation, turned a quarter,
      // between the outline and the height dimension: written across the bars
      // they are words nobody reads, and written past the outline they widen
      // the view until the plate drops a scale.
      doc.line(-60, jointY, 0, jointY, layer: _layerDims);
      doc.text(
        language.say('LAP {0} - {1} item c - joint level set on site',
            [_whole(lap), '4-2-5-4-1']),
        x: -170,
        y: jointY - 700,
        heightMm: 100,
        rotationDeg: 90,
        layer: _layerText,
      );
    }
    if (hDia != null && hSpacing != null && hSpacing > 0) {
      // A horizontal bar runs along the length; its spacing is measured up the
      // height, so the bars are counted over the height, not over the run.
      final edge = wallBarEdgeMm(coverMm: cover, diaMm: hDia);
      final n = wallBarCount(
          lengthMm: h, coverMm: cover, diaMm: hDia, spacingMm: hSpacing);
      for (var i = 0; i < n; i++) {
        final y = edge + i * hSpacing;
        doc.line(edge, y, l - edge, y, layer: _layerMesh);
      }
    }

    doc.dimension(
      a: DxfPoint(0, 0),
      b: DxfPoint(l, 0),
      axis: DxfDimAxis.x,
      lineAtMm: -420,
      layer: _layerDims,
    );
    doc.dimension(
      a: DxfPoint(0, 0),
      b: DxfPoint(0, h),
      axis: DxfDimAxis.y,
      lineAtMm: -320,
      layer: _layerDims,
    );
  }

  /// The wall in plan: its thickness and its length, with the two faces named.
  void _plan(
    DxfDocument doc, {
    required double t,
    required double l,
    required double y,
  }) {
    doc.text(
      language.say('PLAN'),
      x: 0,
      y: y + t + 320,
      heightMm: 120,
      layer: _layerText,
    );
    doc.rect(0, y, l, t, layer: _layerOutline);
    // The two faces' vertical bars, in section: one line a face, a cover and
    // half a bar inside each face.
    final cover = coverMm;
    final d = wall.barDiaMm;
    if (d != null) {
      doc.line(0, y + cover + d / 2, l, y + cover + d / 2, layer: _layerSteel);
      doc.line(0, y + t - cover - d / 2, l, y + t - cover - d / 2,
          layer: _layerSteel);
    }
    doc.dimension(
      a: DxfPoint(0, y),
      b: DxfPoint(0, y + t),
      axis: DxfDimAxis.y,
      lineAtMm: -320,
      layer: _layerDims,
    );
  }

  void _labels(
    DxfDocument doc, {
    required double x,
    required double y,
    required double t,
    required double l,
    required double h,
  }) {
    var at = y;
    void row(String s, {double size = 120}) {
      doc.text(s, x: x, y: at, heightMm: size, layer: _layerText);
      at -= size * 1.8;
    }

    row(
      '${wall.input.id}   ${_whole(l)} x ${_whole(h)} x ${_whole(t)}',
      size: 200,
    );
    // The areas, in the units they are actually in. The engine's As fields are
    // totals over the wall's length, not areas per metre: printing 2500 as
    // "mm2/m" beside a drawn Ø10@150 (which is 524 mm2/m) is a sheet that says
    // five times the steel it draws. The per-metre figure is derived here and
    // printed beside the total, and each line names where its number came from.
    final lengthM = l / 1000;
    String perMetre(double? total) => total == null || lengthM <= 0
        ? language.say('not computed')
        : '${_whole(total / lengthM)} mm2/m';
    if (wall.asPerFace != null) {
      row(language.say(
          'As per face: {0} mm2 total over {1} m = {2}', [
        _whole(wall.asPerFace!),
        lengthM.toStringAsFixed(2),
        perMetre(wall.asPerFace),
      ]));
    } else {
      row(language.say('As per face: not computed'));
    }
    if (wall.asProvided != null) {
      row(language.say(
          'As rho states: {0} mm2 total ({1} % of Ac {2} mm2)', [
        _whole(wall.asProvided!),
        (wall.asProvided! / (wall.ac ?? 1) * 100).toStringAsFixed(2),
        _whole(wall.ac ?? 0),
      ]));
    } else {
      row(language.say('As rho states: none entered'));
    }
    if (wall.asProvidedPerFaceMm2 != null) {
      row(language.say('As the bars give: {0} mm2 a face = {1}', [
        _whole(wall.asProvidedPerFaceMm2!),
        perMetre(wall.asProvidedPerFaceMm2),
      ]));
    }
    if (wall.asMinTotalMm2 != null) {
      row(language.say('As min: {0} mm2 = 0.5 % of A_creq {1} mm2',
          [_whole(wall.asMinTotalMm2!), _whole(wall.areq ?? 0)]));
    } else {
      row(language.say('As min: not computed'));
    }
    row(language.say('Slenderness: {0}',
        [_oneLanguage(wall.slendernessCheck)]));
    final vDia = wall.barDiaMm, vSp = wall.barSpacingMm;
    final hDia = wall.horizontalBarDiaMm, hSp = wall.horizontalBarSpacingMm;
    if (vDia != null && vSp != null) {
      row(
          language.say('VERTICAL: phi {0} @ {1} c/c, both faces',
              [_whole(vDia), _whole(vSp)]),
          size: 130);
    }
    if (hDia != null && hSp != null) {
      row(
          language.say('HORIZONTAL: phi {0} @ {1} c/c, both faces',
              [_whole(hDia), _whole(hSp)]),
          size: 130);
    }
    if (wall.asPerFace == null || wall.asProvided == null) {
      // The drawing is not empty by accident: the engine states an area and
      // chooses no bar, so there is nothing to draw. The sheet says which, in
      // words, instead of leaving a frame that looks unfinished.
      row(language.say('REINFORCEMENT: none selected'), size: 140);
      row(
          language.say(
              'the engine states an area per face and no diameter or spacing,'),
          size: 90);
      row(language.say('so no bar is drawn on this sheet until it does.'),
          size: 90);
    }
    // No third branch: when the engine places its bars, the two call lines
    // above are the whole statement, and a sentence saying no bar is drawn
    // beside a drawn grid is the sheet contradicting itself.
  }

  void _title(
    DxfDocument doc, {
    required double width,
    required double footY,
    String kind = 'ELEVATION AND PLAN',
  }) {
    final y = footY;
    doc.line(0, y, width, y, layer: _layerTitle);
    doc.text(
      language.say('WALL {0}   {1}   (mm)', [wall.input.id, language.say(kind)]),
      x: 0,
      y: y - 300,
      heightMm: 150,
      layer: _layerTitle,
    );
    doc.text(
      language.say('Project: {0}', [projectName]),
      x: 0,
      y: y - 480,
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
      y: y - 620,
      heightMm: 75,
      layer: _layerTitle,
    );
    doc.text(
      'ECP 203-2025   $kAppName',
      x: 0,
      y: y - 740,
      heightMm: 75,
      layer: _layerTitle,
    );
  }

  /// One language on a line, because a DXF text entity is one run and a run
  /// carrying Arabic and Latin renders in neither: the shaper that would order
  /// it is the plate's job, not this file's. The engine states its gap as two
  /// halves joined by a pipe; the Latin half is what prints here.
  String _oneLanguage(String s) {
    final bar = s.indexOf('|');
    if (bar < 0) return s;
    // The engine states its gap in both languages, Arabic first; the plate
    // takes the half it prints in. Taking the Latin half on an Arabic plate
    // printed one English sentence in a block of Arabic ones.
    final arabic = s.substring(0, bar).trim();
    final latin = s.substring(bar + 1).trim();
    final wanted = language == SheetLanguage.arabic ? arabic : latin;
    return wanted.isEmpty ? (language == SheetLanguage.arabic ? latin : arabic) : wanted;
  }

  /// The sheet for a wall the project has not described: the list of what is
  /// missing, and nothing drawn from a number the app chose.
  void _missing(DxfDocument doc, List<String> missing) {
    doc.text(
      language.say('WALL {0}   NOT DRAWN', [wall.input.id]),
      x: 0,
      y: 900,
      heightMm: 200,
      layer: _layerTitle,
    );
    var at = 500.0;
    doc.text(
      language.say('The drawing is waiting for:'),
      x: 0,
      y: at,
      heightMm: 120,
      layer: _layerText,
    );
    at -= 260;
    for (final m in missing) {
      doc.text('- $m', x: 80, y: at, heightMm: 120, layer: _layerText);
      at -= 220;
    }
    doc.text(
      language.say(
          'A wall drawn at a size nobody entered is a wall for another building,'),
      x: 0,
      y: at - 120,
      heightMm: 100,
      layer: _layerText,
    );
    doc.text(
      language.say('so none is drawn.'),
      x: 0,
      y: at - 260,
      heightMm: 100,
      layer: _layerText,
    );
    // The strip does not claim a drawing the sheet does not carry.
    _title(doc, width: 5200, footY: at - 900, kind: 'NOT DRAWN');
  }

  /// A border around everything this drawing emitted, measured from the
  /// entities and not from the geometry: the titles and the notes are not
  /// lines, and a reader that measures the lines alone cuts them off.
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
}
