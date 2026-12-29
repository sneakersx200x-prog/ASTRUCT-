// The canvas: the drawing he puts his finger on.
//
// It is the whole screen while he draws, because a table that takes half the
// phone is half a drawing. The rows are a sheet he opens when he wants numbers;
// the canvas does not shrink to make room for them, it is covered and uncovered.
//
// Two ways to draw a wall, both of them what a draughtsman expects: tap its start
// and tap its end, or press at the start and let go at the end. The finger is
// never the last word - every point goes through [resolveSnap], which returns
// where the drawing wants it and what caught it, and the status line says which.
//
// The canvas owns no wall. It draws what [PlanSource] hands it and reports a run
// it finished; the screen writes that run into the project, and the next frame
// reads it back. A canvas that kept its own copy of the walls would show a
// building the project does not have the first time a row was edited.

import 'dart:math' as math;

import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/material.dart';

import '../engine/design/model/building_model.dart';
import '../l10n/l10n.dart';
import '../painters/draw_utils.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';
import 'plan_geometry.dart';
import 'plan_source.dart';

/// Where the drawing sits on the glass, and how big a metre is.
class PlanView {
  const PlanView({this.pxPerM = 40, this.origin = Offset.zero});

  final double pxPerM;

  /// The screen point that is the drawing's (0, 0). Y is up in the drawing and
  /// down on the screen, so the flip is here and nowhere else.
  final Offset origin;

  Offset toScreen(Offset m) => Offset(origin.dx + m.dx * pxPerM, origin.dy - m.dy * pxPerM);

  Offset toModel(Offset s) =>
      Offset((s.dx - origin.dx) / pxPerM, (origin.dy - s.dy) / pxPerM);

  PlanView panned(Offset d) => PlanView(pxPerM: pxPerM, origin: origin + d);

  /// Zoom about a point on the glass, so the drawing grows under the fingers
  /// that pinched it instead of around the corner of the screen.
  PlanView scaled(double factor, Offset focal) {
    final double next = (pxPerM * factor).clamp(6.0, 400.0);
    final double k = next / pxPerM;
    return PlanView(
      pxPerM: next,
      origin: Offset(focal.dx - (focal.dx - origin.dx) * k, focal.dy - (focal.dy - origin.dy) * k),
    );
  }

  /// The drawing, fitted into [size] with a margin, or a 12 m square when the
  /// project holds nothing yet.
  static PlanView fit(PlanSource src, Size size, {double pad = 34}) {
    var minX = 0.0, minY = 0.0, maxX = 12.0, maxY = 9.0;
    if (src.walls.isNotEmpty) {
      minX = double.infinity;
      minY = double.infinity;
      maxX = -double.infinity;
      maxY = -double.infinity;
      for (final PlanWall w in src.walls) {
        for (final Offset p in <Offset>[w.a, w.b]) {
          minX = math.min(minX, p.dx);
          minY = math.min(minY, p.dy);
          maxX = math.max(maxX, p.dx);
          maxY = math.max(maxY, p.dy);
        }
      }
    }
    final double w = math.max(maxX - minX, 2.0), h = math.max(maxY - minY, 2.0);
    return PlanView.fitBox(size, w, h, left: minX, bottom: minY, pad: pad);
  }

  /// The drawing, fitted into [size] with a margin, for a drawing whose extent
  /// is known without any wall to measure: the structural grid's own width and
  /// depth. [left] and [bottom] are the drawing's own zero, so a grid that does
  /// not start at the origin still lands centred.
  static PlanView fitBox(
    Size size,
    double w,
    double h, {
    double left = 0,
    double bottom = 0,
    double pad = 34,
  }) {
    final double ww = math.max(w, 2.0), hh = math.max(h, 2.0);
    final double availW = math.max(size.width - pad * 2, 40);
    final double availH = math.max(size.height - pad * 2, 40);
    final double s = math.min(availW / ww, availH / hh).clamp(6.0, 200.0);
    return PlanView(
      pxPerM: s,
      origin: Offset(
        pad + (availW - ww * s) / 2 - left * s,
        size.height - pad - (availH - hh * s) / 2 + bottom * s,
      ),
    );
  }
}

/// The canvas widget. Its state is reachable so the page's own DONE button can
/// end a chain: the drawing and the bar above it are one tool, not two.
/// The name a piece of furniture carries on the drawing: the word for what it
/// is, in the language the plan is being read in - never the row's id.
///
/// `B1`, `C1` and `K1` are names a table uses to point at a row. On a plan they
/// read as structural marks: `C1` beside a column is the column's name, and a
/// chair labelled `C1` is a chair pretending to be one.
String itemName(PlanItem it) => tr(kindKey(it.kind));

class PlanCanvas extends StatefulWidget {
  const PlanCanvas({
    super.key,
    required this.source,
    this.onWallDrawn,
    required this.label,
    this.onWallEndMoved,
    this.onWallSelected,
    this.selectedId,
    this.onItemSelected,
    this.onItemMoved,
    this.selectedItemId,
    this.overlappingItems = const <String>{},
    this.measuring = false,
    this.angleMode = false,
    this.showDimensions = true,
    this.settings = const SnapSettings(),
    this.refitToken = 0,
    this.cutMode = false,
    this.onCutTap,
    this.readOnly = false,
    this.structure,
    this.onMemberTap,
  });

  final PlanSource source;

  /// A run he finished, in metres, already snapped. Null on a canvas that takes
  /// no gesture: a picture cannot draw a wall.
  final void Function(Offset a, Offset b)? onWallDrawn;

  /// True when the canvas is a picture and not a tool: it draws what it is
  /// given and takes no gesture at all - no wall, no drag, no measure, no zoom.
  /// The results page shows the structural plan through this same painter, and
  /// a drawing that could be edited from a page of numbers would be a second
  /// way into the project.
  final bool readOnly;

  /// The structural grid, when this canvas draws one: the column lines, the
  /// columns at their crossings and the beams between them, from the model's
  /// own geometry. Null on the drawing page, which draws walls.
  final BuildingModel? structure;

  /// A structural member was named: `col:i,j`, `beam:x:i,j`, `beam:y:i,j`. The
  /// key is built from the model alone, so the 3D can make the same key without
  /// knowing anything about this screen's state.
  final void Function(String memberId)? onMemberTap;

  /// A wall whose end he dragged: its name, which end, and where it went.
  final void Function(String wallId, bool start, Offset to)? onWallEndMoved;

  /// The wall he held his finger on. Selecting is a hold and not a tap: a tap on
  /// a wall is where the next wall starts, and taking that gesture away would
  /// make the drawing harder to draw on.
  final void Function(String wallId)? onWallSelected;

  /// The wall the page is acting on, drawn as such.
  final String? selectedId;

  /// A desk or a chair he held his finger on, and where he dragged it.
  final void Function(String itemId)? onItemSelected;
  final void Function(String itemId, Offset to)? onItemMoved;

  /// True while a tool that works on a wall the page is holding is out - trim or
  /// extend. A tap names the wall it acts on, and it does not draw, move or
  /// measure: the tool takes the tap.
  final bool cutMode;

  /// A tap in cut mode: the wall under the finger, and where on it he tapped,
  /// which is the side of the crossing that goes or the end that grows.
  final void Function(String wallId, Offset at)? onCutTap;
  final String? selectedItemId;

  /// The pieces that stand on a wall. They are drawn in warning, and nothing
  /// else happens to them: the app says it, it does not move or delete.
  final Set<String> overlappingItems;

  /// True when the dimension chains are on: every wall broken where something
  /// actually is, and the wall's own length beside the chain.
  final bool showDimensions;

  /// True while the measuring tool is out: a tap puts a point, a second tap
  /// measures between them, and a third starts again. A measurement is a
  /// reading, not an element, and it never becomes a row.
  final bool measuring;

  /// True while the angle tool is out: a tap names a wall, a second tap names
  /// another, and the angle between their two directions is read out. It is the
  /// reading he wants on a room that is not square, after it is drawn - while he
  /// draws, the square snap already keeps the corners where he wants them.
  final bool angleMode;

  final TextStyle label;
  final SnapSettings settings;

  /// Bumped when the space the canvas has changes shape - the rows sheet opening
  /// or closing. The drawing is fitted to the new space instead of being left
  /// half under the sheet.
  final int refitToken;

  @override
  State<PlanCanvas> createState() => PlanCanvasState();
}

class PlanCanvasState extends State<PlanCanvas> {
  final Map<int, Offset> _pointers = <int, Offset>{};
  PlanView _view = const PlanView();
  bool _fitted = false;
  Size _size = Size.zero;

  /// The point the next wall starts from: the end of the last wall drawn in this
  /// chain, or the first point of a chain that has not drawn anything yet.
  Offset? _anchor;

  /// The first point of the chain, which is what a closed shape closes on. It is
  /// kept apart from [_anchor] because after one wall they are different points,
  /// and closing on the last point drawn would be a wall of no length.
  Offset? _chainFirst;

  Offset? _cursor;
  SnapHit? _hit;
  Offset? _downScreen;
  bool _dragging = false;

  /// The end of a wall under the finger when it went down, if there was one. A
  /// drag that starts on an end moves that wall; a drag that starts anywhere
  /// else draws a new one. Two different jobs, and the finger says which.
  ({String id, bool start})? _moving;
  Offset? _moveTo;

  /// True between a long press being recognised and the finger coming up. The
  /// release of a hold is not a tap: without this, holding a wall to select it
  /// would also finish the wall that was being drawn, and a hold would draw.
  bool _held = false;

  /// The piece of furniture being dragged, and where its centre is going.
  String? _movingItem;
  Offset? _itemTo;

  /// The two ends of the measurement being taken, if the tool is out.
  Offset? _mA;
  Offset? _mB;

  /// The two walls the angle is read between, if the tool is out.
  String? _angA;
  String? _angB;

  /// The angle as the drawing has it: the two walls, and the angle between their
  /// directions in degrees, 0 to 90. Null until both walls are named, and null
  /// when a wall it names has gone from the drawing.
  ({String? a, String? b, double? deg}) get angleBetween {
    final String? a = _angA, b = _angB;
    if (a == null || b == null) return (a: a, b: b, deg: null);
    PlanWall? wa, wb;
    for (final PlanWall w in widget.source.walls) {
      if (w.id == a) wa = w;
      if (w.id == b) wb = w;
    }
    if (wa == null || wb == null) return (a: a, b: b, deg: null);
    final Offset da = wa.b - wa.a, db = wb.b - wb.a;
    if (da.distance < 1e-9 || db.distance < 1e-9) {
      return (a: a, b: b, deg: null);
    }
    // The angle between two lines, not two rays: a right corner reads 90
    // whichever way each wall was drawn, and two walls in line read 0.
    final double cos = (da.dx * db.dx + da.dy * db.dy) / (da.distance * db.distance);
    final double deg = math.acos(cos.clamp(-1.0, 1.0)) * 180 / math.pi;
    return (a: a, b: b, deg: deg > 90 ? 180 - deg : deg);
  }

  /// Clears the angle reading: the tool leaves nothing behind.
  void clearAngle() {
    if (_angA == null && _angB == null) return;
    setState(() {
      _angA = null;
      _angB = null;
    });
  }

  /// Where a model point sits on the glass. The drawing's own transform, so a
  /// test (or a screen that wants to point at something) uses the same mapping
  /// the painter does instead of guessing one.
  Offset screenOf(Offset model) => _view.toScreen(model);

  /// Where the drawing put its labels on the last frame, as the boxes they take.
  /// Two labels on top of each other is the defect this is here to catch.
  final List<Rect> _labels = <Rect>[];

  /// The boxes of the labels the drawing wrote, as of the last frame.
  List<Rect> get labels => List<Rect>.unmodifiable(_labels);

  /// The numbers too short for their span, as balloons with their lengths, as of
  /// the last frame.
  final List<({int n, String text})> _balloons = <({int n, String text})>[];
  List<({int n, String text})> get balloons => List<({int n, String text})>.unmodifiable(_balloons);

  /// Whether the chip under the finger is on the glass, by the same rule the
  /// painter uses: there is a pending wall with a length, and a snap that caught
  /// its point. A test asks this instead of reading a picture.
  bool get showingReadout => _hit != null && pendingIsDrawn(_anchor, _cursor);

  /// The measurement as the drawing has it: the two points and the distance in
  /// metres. The number the chip prints is this one, so a test can ask for the
  /// number instead of reading a picture.
  ({Offset? a, Offset? b, double? lengthM}) get measurement => (
    a: _mA,
    b: _mB,
    lengthM: (_mA == null || _mB == null) ? null : (_mB! - _mA!).distance,
  );

  /// Clears the measurement: the tool leaves nothing behind.
  void clearMeasure() {
    setState(() {
      _mA = null;
      _mB = null;
    });
  }
  double? _pinchStart;
  Offset? _pinchFocal;

  /// The first point of the run being drawn: what closing the shape closes on.
  Offset? get chainStart => _chainFirst;
  bool get isDrawing => _anchor != null;

  /// Ends the chain. The next tap starts a new wall instead of continuing this
  /// one, which is how a draughtsman says "this run is finished".
  @override
  void didUpdateWidget(PlanCanvas old) {
    super.didUpdateWidget(old);
    if (old.refitToken != widget.refitToken && _size.width > 0) {
      _view = PlanView.fit(widget.source, _size);
    }
  }

  void done() {
    setState(() {
      _anchor = null;
      _chainFirst = null;
      _cursor = null;
      _hit = null;
    });
  }

  void _updateCursor(Offset screen) {
    final Offset raw = _view.toModel(screen);
    final Offset? anchor = _anchor;
    _hit = resolveSnap(
      raw: raw,
      anchor: anchor,
      runs: <PlanRunM>[
        for (final PlanWall w in widget.source.walls) PlanRunM(w.id, w.a, w.b),
      ],
      points: <Offset>[
        for (final PlanWall w in widget.source.walls) ...<Offset>[w.a, w.b],
      ],
      settings: widget.settings,
      pxPerM: _view.pxPerM,
      chainStart: _chainFirst,
      // A chain of one point is not a shape yet: closing on the point he just
      // pressed would be a tap that never moved, not a closed loop.
      chainCanClose:
          _chainFirst != null && anchor != null && (_chainFirst! - anchor).distance > 1e-9,
    );
    _cursor = _hit!.point;
  }

  /// The wall under [p]: a point inside its band, widened by half the snap's
  /// tolerance, so a finger on the edge of a wall still means the wall.
  /// The member under [p], in model metres. A finger needs a target bigger than
  /// the ink, so the reach is the drawn width or 8 px, whichever is larger.
  String? _memberAt(Offset p) {
    final BuildingModel? m = widget.structure;
    if (m == null) return null;
    final List<double> xs = m.xLines;
    final List<double> ys = m.yLines;
    if (xs.length < 2 || ys.length < 2) return null;
    final double side = m.columnSideM > 0 ? m.columnSideM : 0.3;
    final double reach = math.max(side / 2, 8 / _view.pxPerM);
    for (int i = 0; i < xs.length; i++) {
      for (int j = 0; j < ys.length; j++) {
        if ((p - Offset(xs[i], ys[j])).distance <= reach) return 'col:$i,$j';
      }
    }
    final double bw = m.beamWidthM > 0 ? m.beamWidthM : 0.25;
    final double reachB = math.max(bw / 2, 8 / _view.pxPerM);
    for (int i = 0; i < xs.length; i++) {
      if ((p.dx - xs[i]).abs() <= reachB &&
          p.dy >= ys.first &&
          p.dy <= ys.last) {
        return 'beam:x:$i,${_spanIndex(ys, p.dy)}';
      }
    }
    for (int j = 0; j < ys.length; j++) {
      if ((p.dy - ys[j]).abs() <= reachB &&
          p.dx >= xs.first &&
          p.dx <= xs.last) {
        return 'beam:y:${_spanIndex(xs, p.dx)},$j';
      }
    }
    return null;
  }

  /// Which bay a point falls in along [lines], so a beam is named by the bay it
  /// spans rather than by a fraction of the line.
  static int _spanIndex(List<double> lines, double v) {
    for (int k = 0; k + 1 < lines.length; k++) {
      if (v >= lines[k] && v <= lines[k + 1]) return k;
    }
    return 0;
  }

  String? _wallAt(Offset p) {
    final double pad = widget.settings.tolerancePx / (_view.pxPerM <= 0 ? 1 : _view.pxPerM) / 2;
    for (final PlanWall w in widget.source.walls) {
      final Offset ab = w.b - w.a;
      final double l2 = ab.distanceSquared;
      if (l2 < 1e-12) continue;
      final Offset ap = p - w.a;
      final double t = ((ap.dx * ab.dx + ap.dy * ab.dy) / l2).clamp(0.0, 1.0);
      final Offset foot = w.a + ab * t;
      if ((foot - p).distance <= w.thicknessM / 2 + pad) return w.id;
    }
    return null;
  }

  /// The model point in the middle of the canvas, where a new desk goes.
  Offset get centre => _view.toModel(Offset(_size.width / 2, _size.height / 2));

  /// The furniture under [p]: the point taken into the piece's own frame, turned
  /// by its angle, and asked whether it is inside its two sides.
  String? _itemAt(Offset p) {
    final double pad = widget.settings.tolerancePx / (_view.pxPerM <= 0 ? 1 : _view.pxPerM) / 2;
    for (final PlanItem it in widget.source.items) {
      final double a = -it.angleDeg * math.pi / 180;
      final Offset d = p - it.at;
      final double x = d.dx * math.cos(a) - d.dy * math.sin(a);
      final double y = d.dx * math.sin(a) + d.dy * math.cos(a);
      if (x.abs() <= it.wM / 2 + pad && y.abs() <= it.dM / 2 + pad) return it.id;
    }
    return null;
  }

  /// Puts [model] in the middle of the canvas: used when the rows sheet opens,
  /// so the wall being edited is not left under it.
  void focusOn(Offset model) {
    final Size s = _size;
    if (s.width <= 0 || s.height <= 0) return;
    setState(() {
      _view = _view.panned(Offset(s.width / 2, s.height / 2) - _view.toScreen(model));
    });
  }

  /// The end of a wall under [p], within the tolerance a snap uses: the same
  /// finger that would catch the point catches the end.
  ({String id, bool start})? _endAt(Offset p) {
    final double tol = widget.settings.tolerancePx / (_view.pxPerM <= 0 ? 1 : _view.pxPerM);
    ({String id, bool start})? best;
    var bestD = tol;
    for (final PlanWall w in widget.source.walls) {
      final double da = (w.a - p).distance, db = (w.b - p).distance;
      if (da <= bestD) {
        bestD = da;
        best = (id: w.id, start: true);
      }
      if (db <= bestD) {
        bestD = db;
        best = (id: w.id, start: false);
      }
    }
    return best;
  }

  /// Where a dragged end lands: the same snaps, with the wall's own other end
  /// taken out of the endpoints, so an end cannot snap onto the end it is joined
  /// to and leave a wall of no length.
  Offset _snapForMove(Offset raw, ({String id, bool start}) moving) {
    return resolveSnap(
      raw: raw,
      runs: <PlanRunM>[
        for (final PlanWall w in widget.source.walls)
          if (w.id != moving.id) PlanRunM(w.id, w.a, w.b),
      ],
      points: <Offset>[
        for (final PlanWall w in widget.source.walls)
          if (w.id != moving.id) ...<Offset>[w.a, w.b],
      ],
      settings: widget.settings.copyWith(ortho: false, equalRun: false, close: false),
      pxPerM: _view.pxPerM,
    ).point;
  }

  void _commit(Offset a, Offset b) {
    if ((b - a).distance < 0.05) return;
    widget.onWallDrawn?.call(a, b);
  }

  void _onDown(PointerDownEvent e) {
    _pointers[e.pointer] = e.localPosition;
    if (_pointers.length == 1) {
      _downScreen = e.localPosition;
      _dragging = false;
      _held = false;
      final Offset at = _view.toModel(e.localPosition);
      final String? item = widget.cutMode ? null : _itemAt(at);
      final ({String id, bool start})? picked = (widget.cutMode || item != null) ? null : _endAt(at);
      setState(() {
        _movingItem = item;
        _itemTo = item == null ? null : at;
        _moving = picked;
        _moveTo = picked == null ? null : _view.toModel(e.localPosition);
        _updateCursor(e.localPosition);
      });
    } else if (_pointers.length == 2) {
      final List<Offset> p = _pointers.values.toList();
      _pinchStart = (p[0] - p[1]).distance;
      _pinchFocal = (p[0] + p[1]) / 2;
      _dragging = false;
      _downScreen = null;
    }
  }

  void _onMove(PointerMoveEvent e) {
    if (!_pointers.containsKey(e.pointer)) return;
    final Offset before = _pointers[e.pointer]!;
    _pointers[e.pointer] = e.localPosition;

    if (_pointers.length >= 2) {
      final List<Offset> p = _pointers.values.toList();
      final double d = (p[0] - p[1]).distance;
      final Offset focal = (p[0] + p[1]) / 2;
      final double? start = _pinchStart;
      final Offset? startFocal = _pinchFocal;
      setState(() {
        if (start != null && start > 1 && d > 1) {
          _view = _view.scaled(d / start, focal);
        }
        if (startFocal != null) _view = _view.panned(focal - startFocal);
        _pinchStart = d;
        _pinchFocal = focal;
      });
      return;
    }

    if (_downScreen != null && (e.localPosition - _downScreen!).distance > 8) {
      _dragging = true;
    }
    if (_movingItem != null) {
      setState(() => _itemTo = _snapForMove(_view.toModel(e.localPosition), (id: _movingItem!, start: false)));
      return;
    }
    if (_moving != null) {
      setState(() => _moveTo = _snapForMove(_view.toModel(e.localPosition), _moving!));
      return;
    }
    setState(() {
      if (_dragging && _anchor == null) {
        // A drag draws from where the finger went down, snapped like any other
        // point: the start of a wall is a point on the drawing, not a pixel.
        _anchor = resolveSnap(
          raw: _view.toModel(_downScreen!),
          runs: <PlanRunM>[
            for (final PlanWall w in widget.source.walls) PlanRunM(w.id, w.a, w.b),
          ],
          points: <Offset>[
            for (final PlanWall w in widget.source.walls) ...<Offset>[w.a, w.b],
          ],
          settings: widget.settings,
          pxPerM: _view.pxPerM,
        ).point;
        _chainFirst = _anchor;
      }
      _updateCursor(e.localPosition);
    });
    if (before == e.localPosition) return;
  }

  void _onUp(PointerUpEvent e) {
    final bool wasSingle = _pointers.length == 1;
    _pointers.remove(e.pointer);
    if (_pointers.isNotEmpty) return;

    if (wasSingle && widget.cutMode) {
      final Offset at = _view.toModel(e.localPosition);
      final String? id = _wallAt(at);
      setState(() {
        // The tool takes the tap. Nothing else may also act on it, or a tap that
        // was meant to cut a wall would start drawing one behind it.
        _moving = null;
        _moveTo = null;
        _movingItem = null;
        _itemTo = null;
        _anchor = null;
        _chainFirst = null;
        _cursor = null;
        _hit = null;
        _dragging = false;
        _downScreen = null;
      });
      if (id != null) widget.onCutTap?.call(id, at);
      return;
    }
    if (wasSingle && widget.angleMode && _hit != null) {
      final String? id = _wallAt(_hit!.point);
      if (id == null) return;
      setState(() {
        // The tool takes the tap, like the measure: nothing else may act on it.
        _moving = null;
        _moveTo = null;
        _movingItem = null;
        _itemTo = null;
        _anchor = null;
        _chainFirst = null;
        _cursor = null;
        if (_angA == null || _angB != null) {
          _angA = id;
          _angB = null;
        } else if (id != _angA) {
          _angB = id;
        }
      });
      return;
    }
    if (wasSingle && widget.measuring && _hit != null) {
      setState(() {
        // The tool takes the tap: nothing else may also act on it. A tap on a
        // wall's end also picks that end up for a drag, and a measurement that
        // left a ghost wall behind it would be two answers to one tap.
        _moving = null;
        _moveTo = null;
        _movingItem = null;
        _itemTo = null;
        _anchor = null;
        _chainFirst = null;
        _cursor = null;
        if (_mA == null || _mB != null) {
          _mA = _hit!.point;
          _mB = null;
        } else {
          _mB = _hit!.point;
        }
      });
      return;
    }
    if (_held) {
      setState(() {
        _held = false;
        _dragging = false;
        _downScreen = null;
        _moving = null;
        _moveTo = null;
      });
      return;
    }
    final String? movingItem = _movingItem;
    final Offset? itemTo = _itemTo;
    if (wasSingle && movingItem != null) {
      setState(() {
        if (_dragging && itemTo != null) widget.onItemMoved?.call(movingItem, itemTo);
        _movingItem = null;
        _itemTo = null;
        _dragging = false;
        _downScreen = null;
      });
      return;
    }
    final ({String id, bool start})? moving = _moving;
    final Offset? to = _moveTo;
    if (wasSingle && moving != null) {
      setState(() {
        if (_dragging && to != null) {
          widget.onWallEndMoved?.call(moving.id, moving.start, to);
        }
        _moving = null;
        _moveTo = null;
        _dragging = false;
        _downScreen = null;
      });
      return;
    }
    if (wasSingle && _hit != null) {
      final Offset? anchor = _anchor;
      if (anchor == null) {
        // A tap with nothing being drawn: this is the start of a wall, and the
        // second tap is its end. Two taps is what a phone can do; press and drag
        // is the other way, and both are here.
        setState(() {
          _anchor = _hit!.point;
          _chainFirst = _hit!.point;
          _cursor = _hit!.point;
        });
        return;
      }
      if (anchor != null) {
        final SnapHit hit = _hit!;
        if (hit.kind == SnapKind.close) {
          setState(() {
            _commit(anchor, hit.point);
            _anchor = null;
            _chainFirst = null;
            _cursor = null;
            _hit = null;
          });
          return;
        }
        setState(() {
          _commit(anchor, hit.point);
          // The chain continues from the point just drawn to: that is how an
          // outline is drawn in one go, and DONE is how it stops.
          _anchor = hit.point;
          _cursor = hit.point;
        });
        return;
      }
    }
    setState(() {
      _dragging = false;
      _downScreen = null;
      _pinchStart = null;
      _pinchFocal = null;
    });
  }

  void _onCancel(PointerCancelEvent e) {
    _pointers.remove(e.pointer);
    setState(() {
      _dragging = false;
      _downScreen = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        final Size size = Size(c.maxWidth, c.maxHeight);
        _size = size;
        if (!_fitted && size.width > 0 && size.height > 0) {
          _fitted = true;
          final BuildingModel? m = widget.structure;
          _view = m == null
              ? PlanView.fit(widget.source, size)
              // The two dimension chains sit outside the grid, so the drawing
              // is fitted with room for them: a chain that leaves the sheet is
              // a number written on the card's own title.
              : PlanView.fitBox(size, m.widthM, m.depthM, pad: 68);
        }
        final Widget painted = RepaintBoundary(
          child: CustomPaint(
            size: size,
            painter: PlanCanvasPainter(
              t: t,
              view: _view,
              source: widget.source,
              label: widget.label,
              anchor: _anchor,
              cursor: _cursor,
              hit: _hit,
              movingId: _moving?.id,
              movingStart: _moving?.start ?? false,
              moveTo: _moveTo,
              selectedId: widget.selectedId,
              selectedItemId: widget.selectedItemId,
              overlappingItems: widget.overlappingItems,
              measureA: _mA,
              measureB: _mB,
              angleA: _angA,
              angleB: _angB,
              showDimensions: widget.showDimensions,
              structure: widget.structure,
              readOnly: widget.readOnly,
              labelSink: _labels,
              balloonSink: _balloons,
            ),
          ),
        );
        // A picture takes no gesture: a finger on the results page's plan must
        // not draw a wall, drag an end or open a tool.
        if (widget.readOnly) return painted;
        return GestureDetector(
          onLongPressStart: (LongPressStartDetails d) {
            final Offset at = _view.toModel(d.localPosition);
            final String? item = _itemAt(at);
            if (item != null) {
              _held = true;
              done();
              widget.onItemSelected?.call(item);
              return;
            }
            final String? id = _wallAt(at);
            if (id == null) {
              // Third in line: the furniture and the wall keep the press they
              // had, and a member is named only when neither of them took it.
              final String? member = _memberAt(at);
              if (member != null) widget.onMemberTap?.call(member);
              return;
            }
            _held = true;
            // Holding a wall ends the run being drawn: the finger is naming a
            // wall, not adding to one.
            done();
            widget.onWallSelected?.call(id);
          },
          child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _onDown,
          onPointerMove: _onMove,
          onPointerUp: _onUp,
          onPointerCancel: _onCancel,
          child: painted,
          ),
        );
      },
    );
  }
}

/// Paints the drawing: the grid, the walls with their thickness, the openings
/// cut into them, the names and the lengths, and the run in progress.
class PlanCanvasPainter extends CustomPainter {
  PlanCanvasPainter({
    required this.t,
    required this.view,
    required this.source,
    required this.label,
    this.anchor,
    this.cursor,
    this.hit,
    this.movingId,
    this.movingStart = false,
    this.moveTo,
    this.selectedId,
    this.selectedItemId,
    this.overlappingItems = const <String>{},
    this.measureA,
    this.measureB,
    this.angleA,
    this.angleB,
    this.showDimensions = true,
    this.structure,
    this.readOnly = false,
    this.labelSink,
    this.balloonSink,
  });

  final AppTokens t;
  final PlanView view;
  final PlanSource source;
  final TextStyle label;
  final Offset? anchor;
  final Offset? cursor;
  final SnapHit? hit;

  /// The wall whose end is being dragged, which end, and where to.
  final String? movingId;
  final bool movingStart;
  final Offset? moveTo;

  /// The wall the page is acting on: drawn with a heavier edge, so the row the
  /// delete button would remove is the wall he can see.
  final String? selectedId;

  /// The piece of furniture the page is acting on.
  final String? selectedItemId;

  final Set<String> overlappingItems;
  final Offset? measureA;
  final Offset? measureB;
  final String? angleA;
  final String? angleB;
  final bool showDimensions;

  /// The structural grid, when this painter is drawing one instead of walls.
  final BuildingModel? structure;

  /// True when the drawing is a picture: no cursor readout, no run in progress.
  final bool readOnly;

  /// Where the labels it wrote went, when someone is watching. The page keeps
  /// the list so a test can ask whether two labels landed on each other instead
  /// of a person having to squint at a picture.
  final List<Rect>? labelSink;

  /// The numbers that did not fit on their span, in the order they were met:
  /// the balloon's number and the length it stands for. A number too long for
  /// its span is not dropped any more - a chain with a number missing cannot be
  /// added up by the man reading it - it is numbered, and the numbers are
  /// listed under the drawing.
  final List<({int n, String text})> _balloons = <({int n, String text})>[];

  /// Where the balloons went, when the page is watching: a test can then ask
  /// whether the chain still adds up with them in it.
  final List<({int n, String text})>? balloonSink;

  /// Every piece of text already on this frame, as the box it takes. A label is
  /// written only where it does not land on another label: a number printed over
  /// a number is a number nobody reads, and the cure is to leave the later one
  /// out, not to shrink it until it is unreadable. Two walls 150 mm apart would
  /// otherwise print their lengths on top of each other.
  final List<Rect> _taken = <Rect>[];

  /// Whether a label fits here without covering one already on the drawing.
  bool _free(Rect r) {
    for (final Rect o in _taken) {
      if (r.overlaps(o.deflate(1))) return false;
    }
    return true;
  }

  @override
  void paint(Canvas canvas, Size size) {
    _taken.clear();
    _balloons.clear();
    labelSink?.clear();
    balloonSink?.clear();
    _grid(canvas, size);
    if (structure != null) _structure(canvas, size);
    // Every band is filled first and the whole set is outlined once. Two walls
    // that meet are one corner, not two rectangles whose end caps cross inside
    // each other - which is what a short line above a corner looks like.
    final List<Path> bands = <Path>[];
    for (final PlanWall w in source.walls) {
      final Path? band = _band(w);
      if (band != null) bands.add(band);
    }
    for (final Path band in bands) {
      canvas.drawPath(band, Paint()..color = t.text.op(0.13));
    }
    if (bands.isNotEmpty) {
      Path outline = bands.first;
      for (var i = 1; i < bands.length; i++) {
        outline = Path.combine(PathOperation.union, outline, bands[i]);
      }
      canvas.drawPath(
        outline,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = t.text.op(0.75),
      );
    }
    final String? selected = selectedId;
    if (selected != null) {
      for (final PlanWall w in source.walls) {
        if (w.id != selected) continue;
        final Path? band = _band(w);
        if (band == null) continue;
        canvas.drawPath(
          band,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.4
            ..color = t.amber,
        );
      }
    }
    for (final PlanWall w in source.walls) {
      _wallLabels(canvas, w, size, withLength: !showDimensions);
    }
    for (final PlanOpening o in source.openings) {
      _opening(canvas, o);
    }
    for (final PlanItem it in source.items) {
      _item(canvas, it);
    }
    if (showDimensions) {
      _dimensions(canvas);
      _angles(canvas);
      _balloonList(canvas, size);
    }
    _measure(canvas, size);
    _angleRead(canvas);
    _pending(canvas);
    _movingEnd(canvas);
    _scaleBar(canvas, size);
    if (!readOnly) _readout(canvas, size);
  }
  /// The structural plan, in this drawing's own language.
  ///
  /// The grid under it is the one already drawn, a metre by a metre. A beam is a
  /// band of the model's own beam width along a column line; a column is a
  /// square of the model's own section at a crossing; the spans are chained
  /// along the top and the left edge with the same ticks, the same blue and the
  /// same numbers a wall's chain uses. Nothing is drawn that the model does not
  /// hold: a grid with no spans is not a building.
  void _structure(Canvas canvas, Size size) {
    final BuildingModel m = structure!;
    final List<double> xs = m.xLines;
    final List<double> ys = m.yLines;
    if (xs.length < 2 || ys.length < 2) return;
    final double x0 = xs.first, x1 = xs.last, y0 = ys.first, y1 = ys.last;
    final double bw = m.beamWidthM > 0 ? m.beamWidthM : 0.25;

    // The beams: one band per column line, between the outermost crossings.
    final Paint beamFill = Paint()..color = t.blue.op(0.10);
    final Paint beamEdge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = t.blue.op(0.75);
    for (final double x in xs) {
      final Rect r = Rect.fromPoints(
        view.toScreen(Offset(x - bw / 2, y1)),
        view.toScreen(Offset(x + bw / 2, y0)),
      );
      canvas.drawRect(r, beamFill);
      canvas.drawRect(r, beamEdge);
    }
    for (final double y in ys) {
      final Rect r = Rect.fromPoints(
        view.toScreen(Offset(x0, y + bw / 2)),
        view.toScreen(Offset(x1, y - bw / 2)),
      );
      canvas.drawRect(r, beamFill);
      canvas.drawRect(r, beamEdge);
    }

    // The columns: the model's own section, solid, at every crossing.
    final double side = m.columnSideM > 0 ? m.columnSideM : 0.3;
    final Paint colFill = Paint()..color = t.text.op(0.85);
    final Paint colEdge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = t.text.op(0.95);
    final double half = math.max(side * view.pxPerM / 2, 2.0);
    for (final double x in xs) {
      for (final double y in ys) {
        final Rect r = Rect.fromCenter(
          center: view.toScreen(Offset(x, y)),
          width: half * 2,
          height: half * 2,
        );
        canvas.drawRect(r, colFill);
        canvas.drawRect(r, colEdge);
      }
    }

    // The spans, chained outside the grid: the x spans along the top, the y
    // spans down the left, each tied back to its line and each read on its own.
    final Paint line = Paint()
      ..color = t.blue.op(0.9)
      ..strokeWidth = 0.9;
    final TextStyle dim = label.copyWith(
      fontSize: 10,
      color: t.blue,
      fontWeight: FontWeight.w600,
    );
    const double out = 26;

    double prev = x0;
    for (int i = 1; i < xs.length; i++) {
      final Offset a = view.toScreen(Offset(prev, y1));
      final Offset b = view.toScreen(Offset(xs[i], y1));
      final Offset p1 = a - const Offset(0, 1) * out;
      final Offset p2 = b - const Offset(0, 1) * out;
      canvas.drawLine(p1, p2, line);
      canvas.drawLine(a - const Offset(0, 1) * (out - 6), p1, line);
      canvas.drawLine(b - const Offset(0, 1) * (out - 6), p2, line);
      _tick(canvas, p1, const Offset(0, 1), line);
      _tick(canvas, p2, const Offset(0, 1), line);
      _chainText(canvas, p1, p2, lengthText(xs[i] - prev), dim, const Offset(0, -8), 0);
      prev = xs[i];
    }

    prev = y0;
    for (int i = 1; i < ys.length; i++) {
      final Offset a = view.toScreen(Offset(x0, prev));
      final Offset b = view.toScreen(Offset(x0, ys[i]));
      final Offset p1 = a - const Offset(1, 0) * out;
      final Offset p2 = b - const Offset(1, 0) * out;
      canvas.drawLine(p1, p2, line);
      canvas.drawLine(a - const Offset(1, 0) * (out - 6), p1, line);
      canvas.drawLine(b - const Offset(1, 0) * (out - 6), p2, line);
      _tick(canvas, p1, const Offset(1, 0), line);
      _tick(canvas, p2, const Offset(1, 0), line);
      _chainText(canvas, p1, p2, lengthText(ys[i] - prev), dim, const Offset(-8, 0), -math.pi / 2);
      prev = ys[i];
    }

    // The two overalls, outside their chains: the number a man checks the chain
    // against.
    _chainText(
      canvas,
      view.toScreen(Offset(x0, y1)) - const Offset(0, 1) * (out + 20),
      view.toScreen(Offset(x1, y1)) - const Offset(0, 1) * (out + 20),
      lengthText(x1 - x0),
      dim.copyWith(fontWeight: FontWeight.w700),
      const Offset(0, -8),
      0,
    );
    _chainText(
      canvas,
      view.toScreen(Offset(x0, y0)) - const Offset(1, 0) * (out + 20),
      view.toScreen(Offset(x0, y1)) - const Offset(1, 0) * (out + 20),
      lengthText(y1 - y0),
      dim.copyWith(fontWeight: FontWeight.w700),
      const Offset(-8, 0),
      -math.pi / 2,
    );
  }

  /// One number on a span: written along it when it fits, and left out when it
  /// does not - the chain's ticks still say where the span starts and ends.
  void _chainText(
    Canvas canvas,
    Offset p1,
    Offset p2,
    String text,
    TextStyle style,
    Offset lift,
    double angle,
  ) {
    final TextPainter tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    if ((p2 - p1).distance < tp.width + 6) return;
    final Offset at = (p1 + p2) / 2 + lift;
    final double a =
        angle == 0 ? math.atan2(p2.dy - p1.dy, p2.dx - p1.dx) : angle;
    _labelAlong(canvas, tp, at, a);
  }


  void _grid(Canvas canvas, Size size) {
    final double step = 1.0;
    final double px = step * view.pxPerM;
    final Paint minor = Paint()
      ..color = t.text.op(t.isDark ? 0.10 : 0.08)
      ..strokeWidth = 0.7;
    final Paint major = Paint()
      ..color = t.text.op(t.isDark ? 0.16 : 0.13)
      ..strokeWidth = 1.0;

    if (px >= 6) {
      final double x0 = view.toModel(Offset.zero).dx.floorToDouble();
      final double x1 = view.toModel(Offset(size.width, 0)).dx.ceilToDouble();
      for (double x = x0; x <= x1; x += step) {
        final double sx = view.toScreen(Offset(x, 0)).dx;
        canvas.drawLine(Offset(sx, 0), Offset(sx, size.height), x % 5 == 0 ? major : minor);
      }
      final double y0 = view.toModel(Offset(0, size.height)).dy.floorToDouble();
      final double y1 = view.toModel(Offset(0, 0)).dy.ceilToDouble();
      for (double y = y0; y <= y1; y += step) {
        final double sy = view.toScreen(Offset(0, y)).dy;
        canvas.drawLine(Offset(0, sy), Offset(size.width, sy), y % 5 == 0 ? major : minor);
      }
    }
    // The drawing's own origin, so a wall's numbers can be read off the picture.
    final Offset o = view.toScreen(Offset.zero);
    final Paint axis = Paint()
      ..color = t.blue.op(0.45)
      ..strokeWidth = 1.1;
    if (o.dx >= 0 && o.dx <= size.width) canvas.drawLine(Offset(o.dx, 0), Offset(o.dx, size.height), axis);
    if (o.dy >= 0 && o.dy <= size.height) canvas.drawLine(Offset(0, o.dy), Offset(size.width, o.dy), axis);
  }

  /// A wall is a rectangle with the thickness the row carries, not a line: a
  /// 250 mm wall and a 120 mm wall are different walls and must not look alike.
  Path? _band(PlanWall w) {
    final (Offset ma, Offset mb) = _mitred(w);
    final Offset a = view.toScreen(ma), b = view.toScreen(mb);
    final double half = math.max(w.thicknessM * view.pxPerM / 2, 1.6);
    final Offset d = b - a;
    final double len = d.distance;
    if (len < 0.5) return null;
    final Offset n = Offset(-d.dy / len, d.dx / len) * half;
    return Path()
      ..moveTo(a.dx + n.dx, a.dy + n.dy)
      ..lineTo(b.dx + n.dx, b.dy + n.dy)
      ..lineTo(b.dx - n.dx, b.dy - n.dy)
      ..lineTo(a.dx - n.dx, a.dy - n.dy)
      ..close();
  }

  /// A wall's two ends, pulled back by half the thickness of a wall it runs into.
  ///
  /// Two bands that meet share their corner, and a band drawn to its own centre
  /// line leaves its end cap inside the other one - which is the short line
  /// above a corner. The pull-back is drawing only: the length a label states is
  /// the row's own length, measured end to end.
  (Offset, Offset) _mitred(PlanWall w) {
    var a = w.a, b = w.b;
    final double len = (b - a).distance;
    if (len < 1e-6) return (a, b);
    for (final PlanWall o in source.walls) {
      if (o.id == w.id || o.horizontal == w.horizontal) continue;
      final double half = o.thicknessM / 2;
      if (len < half * 2.4) continue;
      if (_onAxis(o, a)) a = a + (b - a) / len * half;
      if (_onAxis(o, b)) b = b + (a - b) / len * half;
    }
    return (a, b);
  }

  /// Whether [p] stands on the wall's own axis, to the precision a snapped point
  /// is drawn at.
  bool _onAxis(PlanWall o, Offset p) {
    final Offset ab = o.b - o.a;
    final double l2 = ab.distanceSquared;
    if (l2 < 1e-12) return false;
    final Offset ap = p - o.a;
    final double t = (ap.dx * ab.dx + ap.dy * ab.dy) / l2;
    if (t < -0.05 || t > 1.05) return false;
    final Offset foot = o.a + ab * t;
    return (foot - p).distance <= 0.05;
  }

  /// The name and, when the dimension chains are off, the length.
  ///
  /// With the chains on, the length is already on the chain outside the wall,
  /// and printing it a second time on the wall body put the same 8.00 on the
  /// drawing twice: two numbers that say the same thing about the same wall read
  /// as two measurements, and the man reading has to work out which one he
  /// trusts. The chain owns the length; the wall owns its name.
  ///
  /// The name and the length, a third of the way along and two thirds of the
  /// way along: one point would put them on top of each other, and a label on
  /// top of a label is a drawing nobody can read.
  void _wallLabels(Canvas canvas, PlanWall w, Size size, {bool withLength = true}) {
    final Offset a = view.toScreen(w.a), b = view.toScreen(w.b);
    final double half = math.max(w.thicknessM * view.pxPerM / 2, 1.6);
    final Offset d = b - a;
    final double len = d.distance;
    if (len < 0.5) return;
    final Offset n = Offset(-d.dy / len, d.dx / len) * half;
    final Offset u = d / len;
    final Offset side = n / half * (half + 16);
    final TextStyle small = label.copyWith(fontSize: 11, color: t.text, fontWeight: FontWeight.w600);
    final TextStyle dim = label.copyWith(fontSize: 11, color: t.blue, fontWeight: FontWeight.w600);
    _inside(canvas, w.id, a + u * (len * 0.30) + side, small, size);
    // The length runs along the wall, the way a drawing writes a dimension: a
    // horizontal number beside a vertical wall reads as a horizontal distance,
    // and the man reading it has to work out which it is. The id stays level -
    // a name is not a measurement.
    if (!withLength) return;
    final TextPainter tp = TextPainter(
      text: TextSpan(text: lengthText(w.lengthM), style: dim),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    if (!_labelAlong(canvas, tp, a + u * (len * 0.70) + side, math.atan2(d.dy, d.dx))) {
      _inside(canvas, lengthText(w.lengthM), a + u * (len * 0.70) + side, dim, size);
    }
  }

  /// Text drawn where it was put, unless that puts it off the canvas: then it is
  /// pulled back until it is inside it. A length half off the screen is a length
  /// that is not on the drawing.
  void _inside(Canvas canvas, String text, Offset at, TextStyle style, Size size) {
    final TextPainter tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final double minX = tp.width / 2 + 3, maxX = math.max(minX, size.width - tp.width / 2 - 3);
    final double minY = tp.height / 2 + 3, maxY = math.max(minY, size.height - tp.height / 2 - 3);
    final double x = at.dx.clamp(minX, maxX);
    final double y = at.dy.clamp(minY, maxY);
    final Rect box = Rect.fromCenter(center: Offset(x, y), width: tp.width, height: tp.height);
    if (!_free(box)) return;
    _taken.add(box);
    labelSink?.add(box);
    tp.paint(canvas, Offset(x - tp.width / 2, y - tp.height / 2));
  }

  /// An opening is a hole in the wall, so the wall's own band is cut out of it
  /// and the two jambs are drawn: a rectangle laid over the wall would read as a
  /// window lying on top of a wall.
  void _opening(Canvas canvas, PlanOpening o) {
    PlanWall? wall;
    for (final PlanWall w in source.walls) {
      if (w.id == o.wallId) wall = w;
    }
    if (wall == null) return;
    final double len = wall.lengthM;
    if (len <= 0) return;
    final Offset u = (wall.b - wall.a) / len;
    final Offset from = wall.a + u * o.fromM;
    final Offset to = wall.a + u * (o.fromM + o.widthM);
    final Offset fs = view.toScreen(from), ts = view.toScreen(to);
    final double half = math.max(wall.thicknessM * view.pxPerM / 2, 1.6);
    final Offset d = ts - fs;
    final double l = d.distance;
    if (l < 0.5) return;
    final Offset n = Offset(-d.dy / l, d.dx / l) * (half + 1.4);
    final Path hole = Path()
      ..moveTo(fs.dx + n.dx, fs.dy + n.dy)
      ..lineTo(ts.dx + n.dx, ts.dy + n.dy)
      ..lineTo(ts.dx - n.dx, ts.dy - n.dy)
      ..lineTo(fs.dx - n.dx, fs.dy - n.dy)
      ..close();
    canvas.drawPath(hole, Paint()..color = t.bg);
    final Paint jamb = Paint()
      ..color = t.text.op(0.75)
      ..strokeWidth = 1.2;
    canvas.drawLine(fs + n, fs - n, jamb);
    canvas.drawLine(ts + n, ts - n, jamb);

    // A door opens: the leaf and its swing, on one side of the wall. A window is
    // the hole alone. Without this the two are the same picture, and a plan in
    // which a door and a window cannot be told apart is a plan nobody can read.
    if (o.isDoor) {
      final Offset leaf = fs + n / (half + 1.4) * (o.widthM * view.pxPerM);
      canvas.drawLine(fs, leaf, Paint()
        ..color = t.muted
        ..strokeWidth = 1.1);
      final Rect arc = Rect.fromCircle(center: fs, radius: l);
      canvas.drawArc(
        arc,
        math.atan2(n.dy, n.dx),
        math.atan2((ts - fs).dy, (ts - fs).dx) - math.atan2(n.dy, n.dx),
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = t.muted.op(0.8),
      );
    }
    if (l > 34 && !showDimensions) {
      drawText(
        canvas,
        lengthText(o.widthM),
        (fs + ts) / 2 - n * 1.9,
        label.copyWith(fontSize: 10, color: t.muted, fontWeight: FontWeight.w600),
      );
    }
  }

  /// A desk or a chair: a rectangle turned by its own angle, with its name. It
  /// carries no structural weight and is drawn in a lighter tone than the walls
  /// so it never reads as one.
  void _item(Canvas canvas, PlanItem it) {
    final Offset c = view.toScreen(it.at);
    final double w = it.wM * view.pxPerM, d = it.dM * view.pxPerM;
    if (w < 2 || d < 2) return;
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(-it.angleDeg * math.pi / 180);
    final Rect r = Rect.fromCenter(center: Offset.zero, width: w, height: d);
    final bool clash = overlappingItems.contains(it.id);
    canvas.drawRect(r, Paint()..color = (clash ? t.rose : t.violet).op(0.18));
    canvas.drawRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = it.id == selectedItemId ? 2.4 : (clash ? 1.8 : 1.1)
        ..color = it.id == selectedItemId
            ? t.amber
            : clash
            ? t.rose
            : t.violet.op(0.85),
    );
    canvas.restore();
    // The name on the piece is the word for what it is, in the language the
    // plan is read in - not the row's id. A plan that says `BT1` names nothing:
    // the man reading it has to go to a table to find out that he is looking at
    // a bathtub, and `C1` beside a column reads as a column.
    final String name = itemName(it);
    final TextDirection dir = _arabic(name) ? TextDirection.rtl : TextDirection.ltr;
    // The name stays inside the piece it names. A label wider than the block it
    // belongs to is a label that sits on the wall beside it, and a plan whose
    // names are outside their own furniture cannot be read.
    final double room = math.min(w, d) - 3;
    TextPainter? inside;
    for (final double size in <double>[10, 8]) {
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: name,
          style: label.copyWith(fontSize: size, color: t.violet, fontWeight: FontWeight.w600),
        ),
        textDirection: dir,
        maxLines: 1,
      )..layout();
      if (tp.width <= room) {
        inside = tp;
        break;
      }
    }
    if (inside != null) {
      inside.paint(canvas, c - Offset(inside.width / 2, inside.height / 2));
      return;
    }
    // A piece too small to hold its own name keeps the name just outside it: a
    // bathroom that says nothing is a rectangle nobody can name, and a name
    // shrunk until it fits is the same as no name.
    final TextPainter out = TextPainter(
      text: TextSpan(
        text: name,
        style: label.copyWith(fontSize: 9, color: t.violet, fontWeight: FontWeight.w600),
      ),
      textDirection: dir,
      maxLines: 1,
    )..layout();
    // Below it, then above it, then beside it: the side with the room. A piece
    // pushed up against a wall has no space below it, and a name written on the
    // wall is a name on the one part of the plan that is not empty.
    final List<Offset> tries = <Offset>[
      Offset(0, d / 2 + 2),
      Offset(0, -d / 2 - out.height - 2),
      Offset(w / 2 + 4, -out.height / 2),
      Offset(-w / 2 - out.width - 4, -out.height / 2),
    ];
    bool onAWall(Rect box) {
      final Offset m = view.toModel(box.center);
      for (final PlanWall w in source.walls) {
        final Offset q = nearestOnSegment(m, w.a, w.b);
        if ((q - m).distance <= w.thicknessM / 2 + 0.05) return true;
      }
      return false;
    }

    for (final Offset spot in tries) {
      final Offset at = c + spot;
      final Rect box = Rect.fromLTWH(
        at.dx - out.width / 2 - 3,
        at.dy,
        out.width + 6,
        out.height + 2,
      );
      if (!_free(box) || onAWall(box)) continue;
      _taken.add(box);
      canvas.drawRRect(
        RRect.fromRectAndRadius(box, const Radius.circular(3)),
        Paint()..color = t.bg.op(0.92),
      );
      out.paint(canvas, Offset(at.dx - out.width / 2, at.dy + 1));
      return;
    }
  }

  /// Whether a word is written in Arabic, so the painter lays it out right to
  /// left. The dictionary decides the word; the drawing only decides the run.
  static bool _arabic(String s) => RegExp('[\u0600-\u06FF]').hasMatch(s);

  /// The dimension chains: one per wall, outside the room it bounds, broken at
  /// every jamb in that wall, and the wall's own length on a second line.
  ///
  /// A span too short to hold its own number keeps its ticks and drops the
  /// number: a number printed over the line beside it is a number nobody reads,
  /// and the chain still adds up without it.
  void _dimensions(Canvas canvas) {
    if (source.walls.isEmpty) return;
    // The plan's own middle, so the chain goes on the outside of the room.
    var cx = 0.0, cy = 0.0;
    for (final PlanWall w in source.walls) {
      cx += w.mid.dx;
      cy += w.mid.dy;
    }
    cx /= source.walls.length;
    cy /= source.walls.length;
    final Offset centre = Offset(cx, cy);

    final Paint line = Paint()
      ..color = t.blue.op(0.9)
      ..strokeWidth = 0.9;
    final TextStyle dim = label.copyWith(fontSize: 10, color: t.blue, fontWeight: FontWeight.w600);

    for (final PlanWall w in source.walls) {
      final double len = w.lengthM;
      if (len < 1e-6) continue;
      final Offset dir = (w.b - w.a) / len;
      Offset nrm = Offset(-dir.dy, dir.dx);
      final Offset mid = w.mid;
      if ((mid - centre).dx * nrm.dx + (mid - centre).dy * nrm.dy < 0) nrm = -nrm;

      final double out1 = w.thicknessM / 2 * view.pxPerM + 34;
      final double out2 = out1 + 20;
      final Offset as = view.toScreen(w.a), bs = view.toScreen(w.b);
      final Offset ns = Offset(nrm.dx, -nrm.dy); // screen space: y is down

      final List<DimSpan> spans = dimensionChain(w, source.openings);
      for (final DimSpan sp in spans) {
        final Offset p1 = view.toScreen(w.a + dir * sp.fromM) + ns * out1;
        final Offset p2 = view.toScreen(w.a + dir * sp.toM) + ns * out1;
        canvas.drawLine(p1, p2, line);
        // The extension lines run back to the wall, so a span is tied to what it
        // measures instead of floating beside it.
        canvas.drawLine(view.toScreen(w.a + dir * sp.fromM) + ns * (out1 - 6), p1, line);
        canvas.drawLine(view.toScreen(w.a + dir * sp.toM) + ns * (out1 - 6), p2, line);
        _tick(canvas, p1, ns, line);
        _tick(canvas, p2, ns, line);
        final String text = lengthText(sp.lengthM);
        final TextPainter tp = TextPainter(
          text: TextSpan(text: text, style: dim),
          textDirection: TextDirection.ltr,
          maxLines: 1,
        )..layout();
        if ((p2 - p1).distance >= tp.width + 8) {
          final Offset at = (p1 + p2) / 2 + ns * 8;
          final double angle = math.atan2(p2.dy - p1.dy, p2.dx - p1.dx);
          if (!_labelAlong(canvas, tp, at, angle)) {
            // It would land on another label: it becomes a balloon instead of
            // disappearing, so the chain still adds up on paper.
            _balloon(canvas, (p1 + p2) / 2, ns, text, dim);
          }
        } else {
          _balloon(canvas, (p1 + p2) / 2, ns, text, dim);
        }
      }

      // The wall's own length, on its own line outside the chain - but not when
      // the chain is one span, because that span is the same number for the same
      // extent. Two lines saying 8.00 ask a question with no answer.
      if (spans.length < 2) continue;
      final Offset t1 = as + ns * out2, t2 = bs + ns * out2;
      canvas.drawLine(t1, t2, line);
      _tick(canvas, t1, ns, line);
      _tick(canvas, t2, ns, line);
      final TextPainter total = TextPainter(
        text: TextSpan(text: lengthText(len), style: dim.copyWith(fontWeight: FontWeight.w700)),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      _labelAlong(canvas, total, (t1 + t2) / 2 + ns * 8, math.atan2(t2.dy - t1.dy, t2.dx - t1.dx));
    }
  }

  /// A span too short to hold its number gets a numbered circle and a line in
  /// the list under the drawing. The number is kept, not dropped: a chain with a
  /// number missing is a chain the man reading it cannot add up.
  void _balloon(Canvas canvas, Offset at, Offset normal, String text, TextStyle style) {
    final int n = _balloons.length + 1;
    _balloons.add((n: n, text: text));
    balloonSink?.add((n: n, text: text));
    // The circle goes where it covers nothing: the same rule the labels follow,
    // because a balloon over a number is the same defect with a circle round it.
    Offset c = at + normal * 12;
    for (final double d in <double>[12, -12, 26, -26, 40]) {
      final Offset cand = at + normal * d;
      final Rect box = Rect.fromCenter(center: cand, width: 18, height: 18);
      if (_free(box)) {
        c = cand;
        _taken.add(box);
        break;
      }
    }
    canvas.drawCircle(c, 8, Paint()..color = t.bg.op(0.95));
    canvas.drawCircle(
      c,
      8,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = t.blue,
    );
    final TextPainter num = TextPainter(
      text: TextSpan(text: '$n', style: style.copyWith(fontSize: 9, fontWeight: FontWeight.w700)),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    num.paint(canvas, c - Offset(num.width / 2, num.height / 2));
  }

  /// The numbers that did not fit, listed under the drawing: one line per
  /// balloon, in the corner the chain starts from.
  void _balloonList(Canvas canvas, Size size) {
    if (_balloons.isEmpty) return;
    final TextStyle style = label.copyWith(fontSize: 10, color: t.blue, fontWeight: FontWeight.w600);
    final List<TextPainter> lines = <TextPainter>[
      for (final ({int n, String text}) b in _balloons)
        TextPainter(
          text: TextSpan(text: '${b.n}  ${b.text} m', style: style),
          textDirection: TextDirection.ltr,
          maxLines: 1,
        )..layout(),
    ];
    final double w = lines.fold<double>(0, (double m, TextPainter p) => math.max(m, p.width)) + 14;
    final double h = lines.fold<double>(0, (double m, TextPainter p) => m + p.height + 2) + 8;
    // The other corner from the scale bar, which owns the bottom left.
    final Rect box = Rect.fromLTWH(size.width - w - 8, size.height - h - 8, w, h);
    canvas.drawRRect(
      RRect.fromRectAndRadius(box, const Radius.circular(6)),
      Paint()..color = t.bg.op(0.92),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(box, const Radius.circular(6)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..color = t.blue.op(0.6),
    );
    double y = box.top + 4;
    for (final TextPainter p in lines) {
      p.paint(canvas, Offset(box.left + 7, y));
      y += p.height + 2;
    }
  }

  /// A dimension's end: the short stroke across the line that a drawing uses in
  /// place of an arrowhead.
  void _tick(Canvas canvas, Offset at, Offset normal, Paint p) {
    final Offset d = Offset(-normal.dy, normal.dx);
    canvas.drawLine(at - d * 4 + normal * 4, at + d * 4 - normal * 4, p);
  }

  /// A number written along its own line, never across it, and only where it
  /// does not cover another label. Returns whether it was written.
  bool _labelAlong(Canvas canvas, TextPainter tp, Offset at, double angle) {
    var a = angle;
    if (a > math.pi / 2) a -= math.pi;
    if (a < -math.pi / 2) a += math.pi;
    // The box a rotated label takes on the glass, so the check is against what
    // he sees and not against the text's unrotated width.
    final double c = math.cos(a).abs(), sn = math.sin(a).abs();
    final Rect box = Rect.fromCenter(
      center: at,
      width: tp.width * c + tp.height * sn,
      height: tp.width * sn + tp.height * c,
    );
    if (!_free(box)) return false;
    _taken.add(box);
    labelSink?.add(box);
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(a);
    tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
    canvas.restore();
    return true;
  }

  /// The angle a wall was drawn at, fixed on the drawing.
  ///
  /// A square wall carries no number: 0, 90, 180 and 270 are what a plan is made
  /// of, and printing them on every wall would bury the one that is not. A wall
  /// at 37 degrees is the one that has to be told twice - once while the finger
  /// is down and the chip says it, and once on the paper after the finger is up.
  void _angles(Canvas canvas) {
    for (final PlanWall w in source.walls) {
      final double deg = segmentAngleDeg(w.a, w.b);
      if (squareAngle(deg)) continue;
      final Offset o = view.toScreen(w.a);
      final Offset e = view.toScreen(w.b);
      final double span = (e - o).distance;
      if (span < 26) continue;
      final double r = math.min(26.0, span * 0.5);
      final double sweep = math.atan2(e.dy - o.dy, e.dx - o.dx);
      // The ray the angle is read from: east, which is where a bearing starts.
      canvas.drawLine(
        o,
        o + Offset(r + 5, 0),
        Paint()
          ..color = t.muted.op(0.45)
          ..strokeWidth = 0.9,
      );
      canvas.drawArc(
        Rect.fromCircle(center: o, radius: r),
        0,
        sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = t.amber.op(0.9),
      );
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: '${angleText(deg)}\u00b0',
          style: label.copyWith(fontSize: 10, color: t.amber, fontWeight: FontWeight.w700),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      // The number goes where nothing else is written, and it is tried from
      // several places before giving up. An arc with no number on it is a mark
      // that means nothing, so a wall whose angle cannot be written is a wall
      // left unlabelled rather than a wall with a bare arc beside it.
      Offset? at;
      Rect? box;
      for (final double f in <double>[0.5, 0.32, 0.7]) {
        for (final double rad in <double>[r + 13, r + 26, r + 40]) {
          final Offset cand = o + Offset(math.cos(sweep * f), math.sin(sweep * f)) * rad;
          final Rect b = Rect.fromLTWH(
            cand.dx - tp.width / 2 - 3,
            cand.dy - tp.height / 2 - 1,
            tp.width + 6,
            tp.height + 2,
          );
          if (!_free(b)) continue;
          at = cand;
          box = b;
          break;
        }
        if (at != null) break;
      }
      if (at == null || box == null) continue;
      _taken.add(box);
      canvas.drawRRect(
        RRect.fromRectAndRadius(box, const Radius.circular(3)),
        Paint()..color = t.surface.op(0.92),
      );
      tp.paint(canvas, Offset(at.dx - tp.width / 2, at.dy - tp.height / 2));
    }
  }

  /// The measurement: the two points, the line between them, and the reading.
  /// It is drawn away from the line and never on top of another line, because a
  /// measurement nobody can read is a measurement nobody took.
  /// The angle between the two walls the tool named: both walls traced in the
  /// reading's colour, and the degrees written at the corner they meet at. A
  /// reading, not an element: it is drawn on top and it never becomes a row.
  void _angleRead(Canvas canvas) {
    final String? a = angleA, b = angleB;
    if (a == null) return;
    PlanWall? wa, wb;
    for (final PlanWall w in source.walls) {
      if (w.id == a) wa = w;
      if (w.id == b) wb = w;
    }
    if (wa == null) return;
    final Paint mark = Paint()
      ..color = t.amber.op(0.95)
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(view.toScreen(wa.a), view.toScreen(wa.b), mark);
    if (wb == null) return;
    canvas.drawLine(view.toScreen(wb.a), view.toScreen(wb.b), mark);
    final Offset da = wa.b - wa.a, db = wb.b - wb.a;
    if (da.distance < 1e-9 || db.distance < 1e-9) return;
    final double cos =
        (da.dx * db.dx + da.dy * db.dy) / (da.distance * db.distance);
    final double raw = math.acos(cos.clamp(-1.0, 1.0)) * 180 / math.pi;
    final double deg = raw > 90 ? 180 - raw : raw;

    // Where the two lines meet: the corner he is reading. Two walls in line have
    // no corner, and the reading is written between their midpoints instead of
    // at a point that does not exist.
    final double den = da.dx * db.dy - da.dy * db.dx;
    final Offset at = den.abs() < 1e-9
        ? (wa.mid + wb.mid) / 2
        : wa.a + da * (((wb.a - wa.a).dx * db.dy - (wb.a - wa.a).dy * db.dx) / den);
    final Offset p = view.toScreen(at);
    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: '${deg.toStringAsFixed(deg == deg.roundToDouble() ? 0 : 1)}\u00b0',
        style: label.copyWith(
          fontSize: 12,
          color: t.amber,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final Offset box = p + const Offset(10, -10);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(box.dx - 3, box.dy - 1, tp.width + 6, tp.height + 2),
        const Radius.circular(3),
      ),
      Paint()..color = t.surface.op(0.85),
    );
    tp.paint(canvas, box);
  }

  void _measure(Canvas canvas, Size size) {
    final Offset? a = measureA;
    final Offset? b = measureB;
    if (a == null) return;
    final Offset as = view.toScreen(a);
    final Paint mark = Paint()
      ..color = t.green
      ..strokeWidth = 1.6;
    canvas.drawCircle(as, 5, Paint()..color = t.green);
    if (b == null) return;
    final Offset bs = view.toScreen(b);
    canvas.drawCircle(bs, 5, Paint()..color = t.green);
    _dashed(canvas, as, bs, mark);
    final Offset mid = (as + bs) / 2;
    // The length is the drawing's, in metres - not the distance on the glass.
    // A measurement in pixels is a number about the phone, not about the room.
    final Offset d = bs - as;
    final double len = (b - a).distance;
    // The offset is in screen pixels, so the direction is normalised on the
    // screen distance: dividing it by the length in metres put the chip a
    // thousand pixels away and clamped it to the bottom of the canvas.
    final double sLen = d.distance;
    final Offset n = sLen < 1e-6 ? const Offset(0, -1) : Offset(-d.dy / sLen, d.dx / sLen);
    final double dx = b.dx - a.dx, dy = b.dy - a.dy;
    final String text =
        '${lengthText(len)} m · ${angleText(segmentAngleDeg(a, b))}° · Δx ${lengthText(dx.abs())} · Δy ${lengthText(dy.abs())}';
    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: text,
        style: label.copyWith(fontSize: 12, color: t.green, fontWeight: FontWeight.w700),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: size.width - 28);
    // The reading goes where nothing else is written. Two walls 1.20 m apart put
    // their own labels 46 px from the line, which is exactly where a chip at a
    // fixed 46 px used to land: it covered the label of the wall it was measuring
    // against. So the distance from the line is tried from both sides, near then
    // far, and the first place that is empty wins.
    final List<Offset> tries = <Offset>[
      mid + n * 30,
      mid - n * 30,
      mid + n * 62,
      mid - n * 62,
      mid + n * 96,
      mid - n * 96,
    ];
    double x = 0, y = 0;
    for (final Offset cand in tries) {
      x = cand.dx.clamp(tp.width / 2 + 8, math.max(tp.width / 2 + 8, size.width - tp.width / 2 - 8));
      y = cand.dy.clamp(tp.height / 2 + 8, math.max(tp.height / 2 + 8, size.height - tp.height / 2 - 8));
      final Rect box = Rect.fromLTWH(x - tp.width / 2 - 8, y - tp.height / 2 - 4, tp.width + 16, tp.height + 8);
      if (_free(box)) break;
    }
    final RRect r = RRect.fromRectAndRadius(
      Rect.fromLTWH(x - tp.width / 2 - 8, y - tp.height / 2 - 4, tp.width + 16, tp.height + 8),
      const Radius.circular(7),
    );
    canvas.drawRRect(r, Paint()..color = t.surface.op(0.95));
    canvas.drawRRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = t.green.op(0.6),
    );
    tp.paint(canvas, Offset(x - tp.width / 2, y - tp.height / 2));
  }

  void _pending(Canvas canvas) {
    final Offset? a = anchor;
    final Offset? c = cursor;
    if (a == null || c == null) return;
    final Offset as = view.toScreen(a), cs = view.toScreen(c);
    final Paint p = Paint()
      ..color = t.blue
      ..strokeWidth = 1.6;
    _dashed(canvas, as, cs, p);
    canvas.drawCircle(as, 4, Paint()..color = t.blue);
    // The point the drawing will actually take, marked as such.
    canvas.drawCircle(
      cs,
      7,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = t.blue,
    );
    final SnapHit? h = hit;
    if (h != null && h.kind != SnapKind.free) {
      canvas.drawCircle(cs, 2.2, Paint()..color = t.blue);
    }
  }

  /// The end being dragged: the wall ghosted to where it would go, with the
  /// point marked and the length it would have. A wall that jumped into its new
  /// place only on release would be a wall he moved blind.
  void _movingEnd(Canvas canvas) {
    final String? id = movingId;
    final Offset? to = moveTo;
    if (id == null || to == null) return;
    PlanWall? wall;
    for (final PlanWall w in source.walls) {
      if (w.id == id) wall = w;
    }
    if (wall == null) return;
    final Offset fixed = movingStart ? wall.b : wall.a;
    final Offset fs = view.toScreen(fixed), ts = view.toScreen(to);
    canvas.drawLine(
      fs,
      ts,
      Paint()
        ..color = t.blue.op(0.6)
        ..strokeWidth = 2,
    );
    canvas.drawCircle(
      ts,
      8,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..color = t.blue,
    );
    drawText(
      canvas,
      '${lengthText((to - fixed).distance)} m',
      (fs + ts) / 2,
      label.copyWith(fontSize: 11, color: t.blue, fontWeight: FontWeight.w600),
    );
  }

  void _dashed(Canvas canvas, Offset a, Offset b, Paint p) {
    final double total = (b - a).distance;
    if (total < 1) return;
    final Offset u = (b - a) / total;
    for (double d = 0; d < total; d += 9) {
      final double e = math.min(d + 5, total);
      canvas.drawLine(a + u * d, a + u * e, p);
    }
  }

  void _scaleBar(Canvas canvas, Size size) {
    final double m = view.pxPerM > 60 ? 1 : (view.pxPerM > 25 ? 2 : 5);
    final double px = m * view.pxPerM;
    final double y = size.height - 18;
    final Paint p = Paint()
      ..color = t.muted
      ..strokeWidth = 1.2;
    canvas.drawLine(Offset(14, y), Offset(14 + px, y), p);
    canvas.drawLine(Offset(14, y - 4), Offset(14, y + 4), p);
    canvas.drawLine(Offset(14 + px, y - 4), Offset(14 + px, y + 4), p);
    drawText(
      canvas,
      '${m.toStringAsFixed(0)} m',
      Offset(14 + px / 2, y - 9),
      label.copyWith(fontSize: 10, color: t.muted),
    );
  }

  /// The words that have to arrive before he lifts his finger: what caught the
  /// point, the length and the angle it is at, and the two hints that only mean
  /// anything while the run is still being drawn.
  void _readout(Canvas canvas, Size size) {
    final Offset? a = anchor;
    final Offset? c = cursor;
    final SnapHit? h = hit;
    // Nothing being drawn, nothing to say: a chip left standing after the wall
    // is committed reads 0.00 m / 0 deg / GRID, which is a snap that is not
    // running and a length that is not there.
    if (a == null || c == null || h == null) return;
    if (!pendingIsDrawn(a, c)) return;

    final List<(String, Color)> lines = <(String, Color)>[];
    final double len = (c - a).distance;
    final String word = tr(snapWord(h.kind));
    // The numbers first and the Arabic word last: the chip is laid out left to
    // right, so a word in front of the numbers would sit at the wrong end of
    // them once the right-to-left run was resolved.
    lines.add(('${lengthText(len)} m · ${angleText(segmentAngleDeg(a, c))}° · $word', t.blue));

    if (h.kind == SnapKind.close) {
      lines.add((tr('the shape closes here'), t.green));
    }
    if (h.kind == SnapKind.equalRun && h.lengthM != null) {
      lines.add((
        trf('this wall is now as long as {0} ({1} m)', <String>[h.targetId ?? '', lengthText(h.lengthM!)]),
        t.amber,
      ));
    }
    // Close to the wall opposite, but not on it: the room he thinks is square is
    // not, and the drawing says how far out it is before he lifts his finger.
    // Nothing is corrected - the length he drew stays the length he drew, and a
    // wall quietly stretched to 5.00 would be the app changing his number.
    if (h.kind != SnapKind.equalRun) {
      final NearRunMatch? near = nearEqualRun(
        anchor: a,
        to: c,
        runs: <PlanRunM>[for (final PlanWall w in source.walls) PlanRunM(w.id, w.a, w.b)],
      );
      if (near != null) {
        lines.add((
          trf('close to {0} ({1} m) - {2} m out', <String>[
            near.run.id,
            lengthText(near.lengthM),
            lengthText(near.gapM),
          ]),
          t.amber,
        ));
      }
    }

    var y = 14.0;
    for (final (String text, Color color) in lines) {
      final TextPainter tp = TextPainter(
        text: TextSpan(text: text, style: label.copyWith(fontSize: 12, color: color, fontWeight: FontWeight.w600)),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: size.width - 28);
      final RRect r = RRect.fromRectAndRadius(
        Rect.fromLTWH(14, y, tp.width + 16, tp.height + 8),
        const Radius.circular(7),
      );
      canvas.drawRRect(r, Paint()..color = t.surface.op(0.94));
      canvas.drawRRect(
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = color.op(0.55),
      );
      tp.paint(canvas, Offset(22, y + 4));
      y += tp.height + 14;
    }
  }

  @override
  bool shouldRepaint(PlanCanvasPainter old) =>
      old.view.pxPerM != view.pxPerM ||
      old.view.origin != view.origin ||
      old.source != source ||
      old.anchor != anchor ||
      old.cursor != cursor ||
      old.hit?.kind != hit?.kind ||
      old.hit?.point != hit?.point ||
      old.selectedId != selectedId ||
      old.selectedItemId != selectedItemId ||
      old.showDimensions != showDimensions ||
      old.measureA != measureA ||
      old.measureB != measureB ||
      old.angleA != angleA ||
      old.angleB != angleB ||
      !setEquals(old.overlappingItems, overlappingItems) ||
      old.movingId != movingId ||
      old.moveTo != moveTo ||
      old.t != t;
}
