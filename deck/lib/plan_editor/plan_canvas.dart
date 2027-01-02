// The canvas: the drawing he puts his finger on.
//
// It is the whole screen while he draws, because a table that takes half the
// phone is half a drawing. The rows are a sheet he opens when he wants numbers;
// the canvas does not shrink to make room for them, it is covered and uncovered.
//
// One way to draw a wall: tap its start and tap its end, both of them taps that
// mean the wall. A finger that travels across the sheet moves the sheet. The
// drag-to-draw that used to sit beside it was the wrong trade on a phone: the
// same movement is how a man scrolls, and a scroll that draws is a wall he has
// to find and delete. The finger is never the last word either way - every
// point goes through [resolveSnap], which returns where the drawing wants it
// and what caught it, and the status line says which.
//
// The canvas owns no wall. It draws what [PlanSource] hands it and reports a run
// it finished; the screen writes that run into the project, and the next frame
// reads it back. A canvas that kept its own copy of the walls would show a
// building the project does not have the first time a row was edited.

import '../engine/design/model/member_keys.dart';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals, mapEquals, setEquals;
import 'package:flutter/material.dart';

import '../engine/design/model/building_model.dart';
import '../l10n/l10n.dart';
import '../painters/draw_utils.dart';
import '../state/app_state.dart';
import '../engine/design/model/axis_names.dart';
import '../painters/column_section_painter.dart';
import '../painters/element_ink.dart';
import '../theme/tokens.dart';
import 'member_sections.dart';
import 'plan_geometry.dart';
import 'plan_source.dart';

/// The tool in the man's hand, as the sheet draws it.
///
/// A tool he cannot see is a tool he finds by pressing: the bar showed which
/// button was lit, and the sheet said nothing at all about the thing that was
/// about to happen under his finger. The ring under the finger is the tool's
/// own shape - a cross for the pen, a tip for the eraser, a square for a
/// column, a line for a beam, an arrow for the bare sheet - and it sits on the
/// point the snap chose, so the ring and the length in the chip are the same
/// point and not two answers to one press.
enum PlanTool {
  none,
  pen,
  eraser,
  hand,
  column,
  beam,
  opening,
  item,
  measure,
  cut,
  place,
  angle,
}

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
/// How far a finger may be from a column or a crossing and still mean it, in
/// pixels. 8 was the old floor and it is not a touch target: at the plan's
/// opening scale (14.93 px/m) 8 px is under a sixth of a bay, and a man aiming
/// at a 400 mm column had to land inside a 1.2 mm circle on the glass. 22 is
/// still smaller than the gap between two crossings at any sane zoom, and it
/// is the reach a finger actually has.
const double kMemberReachPx = 22;

/// The shortest wall a drag can make, in metres: under this a drag is a slip
/// of the finger, not a wall.
const double kLeastWallM = 0.05;

/// What the bar says when a drag was too short to be a wall, or null when the
/// drag is long enough. Not a failed drag: a drag that ended where it started,
/// or a line of 3 cm. He drew a line and got nothing, so the words carry the
/// length - 'less than 5 cm' is a rule, '3 cm' is an answer.
String? shortLineMessage(double lengthM) {
  if (lengthM >= kLeastWallM) return null;
  final String cm = (lengthM * 100).toStringAsFixed(0);
  return trf(
    'the line is {0} cm and the least is 5 cm',
    <String>[cm],
  );
}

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
    this.onWallMoved,
    this.eraseMode = false,
    this.onWallErased,
    this.onItemErased,
    this.onOpeningErased,
    this.placeMode = false,
    this.onPlaceTap,
    this.onWallSelected,
    this.selectedId,
    this.onItemSelected,
    this.onItemMoved,
    this.selectedItemId,
    this.overlappingItems = const <String>{},
    this.measuring = false,
    this.measures = const <PlanMeasure>[],
    this.onMeasured,
    this.onMeasureErased,
    this.angleMode = false,
    this.showDimensions = true,
    this.settings = const SnapSettings(),
    this.bottomInset = 0,
    this.cutMode = false,
    this.onCutTap,
    this.readOnly = false,
    this.structure,
    this.onMemberTap,
    this.columnMode = false,
    this.onColumnTap,
    this.beamMode = false,
    this.onBeamTap,
    this.openingMode = false,
    this.onOpeningTap,
    this.itemMode = false,
    this.onItemTap,
    this.columnLoads = const <String, double>{},
    this.columnLoadsNote,
    this.structureGaps,
    this.gridOrigin = Offset.zero,
    this.onPenArmed,
    this.onDrawingChanged,
    this.onDrawDropped,
    this.penArmed = false,
    this.handMode = false,
    this.onCleared,
    this.sections = const <String, MemberSection>{},
    this.showSections = false,
  });

  /// Each member's section, from the design the engine ran, keyed the way the
  /// plan names the member. The drawing draws these numbers and computes none
  /// of them; a member missing here is a member the engine has not designed,
  /// and it gets no section rather than one on a default.
  final Map<String, MemberSection> sections;

  /// Whether the sections strip is drawn over the sheet. Off by default: it
  /// is a legend, and a legend that covers a span is worse than a legend one
  /// tap away.
  final bool showSections;

  final PlanSource source;

  /// The pen was picked up or put down. The page needs it because the bar's
  /// own line says the same thing as the badge on the sheet, and two copies of
  /// one instruction on a 360 px phone are two unreadable copies.
  final ValueChanged<bool>? onPenArmed;

  /// True while a drag that draws is running, false when it ends.
  ///
  /// The page needs it to get out of the way: the line that tells an empty
  /// sheet how to start sat in the middle of the drawing and printed itself
  /// over the wall being drawn in that same middle.
  final ValueChanged<bool>? onDrawingChanged;

  /// A drag that drew a preview and then ended without a wall, with the gate
  /// that stopped it. A drag the page showed him and then silently dropped is
  /// the failure he filmed: the line was on the sheet, the finger lifted, and
  /// nothing was said. The reason is reported so the page can say it.
  final ValueChanged<String>? onDrawDropped;

  /// Whether the pen is up. The page owns this: the Add menu picks the pen up
  /// and the double tap toggles it, and both write the one value the page
  /// holds. The canvas reads it and never keeps a second copy - a canvas that
  /// remembers its own pen and a menu that remembers another is a sheet that
  /// draws when the page says it is not drawing.
  final bool penArmed;

  /// The hand is down: the sheet is what the finger moves, and the pen draws
  /// nothing while it is.
  ///
  /// The bar had a hand button that only changed its own colour: the flag was
  /// set on the page and never reached the canvas, so a man who tapped it and
  /// dragged got a wall drawn across his drawing - the exact gesture the button
  /// exists to prevent. The pen keeps its state underneath, so lifting the hand
  /// puts the pen back the way it was.
  final bool handMode;

  /// A hold that named nothing: the sheet was pressed where no wall, no piece
  /// and no member is. The page lets go of what it was holding, because a
  /// delete button that outlives its target is a button aimed at nothing.
  final VoidCallback? onCleared;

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

  /// The column tool: a tap names a crossing and the project says whether it
  /// carries a column. A drawing where every crossing has one is a drawing
  /// where the tool has nothing to say, which is why it is a mode.
  final bool columnMode;

  /// A crossing was tapped with the column tool out: (x index, y index).
  final void Function(int i, int j)? onColumnTap;

  /// The beam tool: a tap on a span says whether it carries a beam. The span is
  /// named by the same key the selection uses, `beam:x:i,j` / `beam:y:i,j`, and
  /// the key is built from the grid - so a span with no beam on it can still be
  /// named, which is the whole point: the tool has to be able to put one back.
  final bool beamMode;

  /// A door or a window is in the hand: the tap names the wall and the place
  /// along it, and the opening is cut there. It used to need a wall held
  /// first, which is a second thing to do before the first one, and the tap on
  /// the wall is already the whole instruction.
  final bool openingMode;
  final void Function(String wallId, double alongM)? onOpeningTap;

  /// A piece of furniture is in the hand: the tap is where it stands.
  final bool itemMode;
  final void Function(Offset at)? onItemTap;
  final void Function(String memberId)? onBeamTap;

  /// What each column carries, kN, by the model's own key `col:i,j`.
  ///
  /// Empty is a real answer and it is not zero: the reaction comes from the
  /// column design, which needs the project's grades, and a page that has no
  /// design has no reaction to write. The drawing then says so on the sheet
  /// instead of writing a 0 under every column, which would read as a column
  /// carrying nothing.
  final Map<String, double> columnLoads;

  /// Why there are none, when there are none: the page knows whether the
  /// project has the grades at all or whether the frame is short a beam, and
  /// the drawing prints that sentence instead of a bare 'not computed'. A
  /// reader who is told the frame is incomplete goes and completes it; a reader
  /// told 'not computed' does not know whether to wait or to act.
  final String? columnLoadsNote;

  /// What the project is missing before the grid exists, as the project names
  /// it: the spans, the storeys, the column side, the beam width, the slab. A
  /// column or a beam placed with no grid has nothing to stand on, and the
  /// sheet says which input is missing instead of going quiet.
  final String? structureGaps;

  /// Where the model's (0, 0) sits on the plan, in model metres.
  ///
  /// The model's grid starts at nought and the drawing sits where he drew it: a
  /// room from 3.50 to 7.50 has its walls nowhere near the model's first line,
  /// and a column placed on the model's grid lands off the drawing. The origin
  /// is the plan's own corner, so the grid lines fall on his walls and a column
  /// stands where he put his finger - and nothing moves to make that true.
  final Offset gridOrigin;

  /// A wall whose end he dragged: its name, which end, and where it went.
  final void Function(String wallId, bool start, Offset to)? onWallEndMoved;

  /// A whole wall dragged by its body: both ends move by the same step, which
  /// is what AutoCAD does when an object is dragged - and what this sheet did
  /// not do: the finger on a wall moved the sheet under it instead.
  final void Function(String wallId, Offset a, Offset b)? onWallMoved;

  /// The eraser is in the hand: a tap on a wall or a piece deletes it, and the
  /// drawing takes the tap so nothing else acts on it. No dialog: undo is on
  /// the bar, and a tool that asks a question after every tap is not a tool.
  final bool eraseMode;
  final void Function(String wallId)? onWallErased;
  final void Function(String itemId)? onItemErased;

  /// The eraser took a door or a window: the opening's row goes. A hole in a
  /// wall is a thing on the sheet like a chair, and the eraser that takes the
  /// chair has to take the hole.
  final void Function(String openingId)? onOpeningErased;

  /// A copy is in the hand: the next tap on the sheet says where it goes. The
  /// drawing takes the tap so the tap neither selects nor draws behind it.
  final bool placeMode;
  final void Function(Offset at)? onPlaceTap;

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

  /// The measurements already on the sheet, in metres. A measurement he takes
  /// is written to the project and drawn from here, so it is still on the
  /// drawing after the tool goes away and after the project is reopened.
  final List<PlanMeasure> measures;

  /// The second point landed: the two points are a distance he wants kept.
  final void Function(Offset a, Offset b)? onMeasured;

  /// A saved measurement is to go: the eraser took its line, or a tap on its
  /// number took it. The index is where it sits in [measures].
  final void Function(int index)? onMeasureErased;

  /// True while the angle tool is out: a tap names a wall, a second tap names
  /// another, and the angle between their two directions is read out. It is the
  /// reading he wants on a room that is not square, after it is drawn - while he
  /// draws, the square snap already keeps the corners where he wants them.
  final bool angleMode;

  final TextStyle label;
  final SnapSettings settings;

  /// How much of the canvas the sheet covers at the bottom. The page sets it so
  /// a held element is centred in the part of the drawing he can see.
  final double bottomInset;

  /// Bumped when the space the canvas has changes shape - the rows sheet opening
  /// or closing. The drawing is fitted to the new space instead of being left
  /// half under the sheet.

  @override
  State<PlanCanvas> createState() => PlanCanvasState();
}

class PlanCanvasState extends State<PlanCanvas> {
  final Map<int, Offset> _pointers = <int, Offset>{};

  /// The finger the drawing belongs to: the first one down. Every other
  /// pointer is a palm, a resting thumb or a second finger looking around, and
  /// while a wall is being drawn it is ignored rather than obeyed.
  int? _primary;

  /// True when the drawing tool is armed. A drag on the sheet moves it; the
  /// pen is picked up by a double tap, because a page that draws on every
  /// movement cannot be moved at all - the man who reported it said "every time
  /// I go to move it draws by itself", and a sheet you cannot pan is a sheet
  /// you cannot read.

  /// The sheet's own transform, for the tests that have to prove a drag moved
  /// it: the picture shows the move, and the number says by how much.
  @visibleForTesting
  PlanView get view => _view;


  /// The last tap, for the double tap that arms the pen. The page takes raw
  /// pointer events, so the gesture is recognised here rather than by a
  /// GestureDetector that would swallow the drags the pen needs.
  DateTime? _lastTapAt;
  Offset? _lastTapPoint;
  PlanView _view = const PlanView();
  /// The size the drawing was last fitted into. The drawing is fitted once per
  /// viewport, not once per widget: a pane opening under the sheet takes room
  /// from the canvas, and a plan that keeps its old scale in a smaller box has
  /// its bottom edge cut off - a drawing tool that hides part of the drawing
  /// when the engineer inspects it. A new viewport is a new fit; the same
  /// viewport is never re-fitted, so drawing a wall still does not move the
  /// sheet under his finger.
  Size? _fitSize;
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

  /// The finger moved the sheet. A gesture that panned is not a tap, whatever
  /// the finger was over when it came up: the pan keeps its own running
  /// position, so by the time the finger lifts the distance from where it went
  /// down is zero, and a page that read that as a tap left an anchor behind on
  /// every attempt to look at the other end of the drawing.
  bool _panned = false;

  /// The end of a wall under the finger when it went down, if there was one. A
  /// drag that starts on an end moves that wall; a drag that starts anywhere
  /// else draws a new one. Two different jobs, and the finger says which.
  ({String id, bool start})? _moving;
  Offset? _moveTo;

  /// The wall whose body the finger went down on, where it went down, and how
  /// far it has travelled since.
  String? _movingWall;
  Offset _wallGrab = Offset.zero;
  Offset _wallDelta = Offset.zero;

  /// True between a long press being recognised and the finger coming up. The
  /// release of a hold is not a tap: without this, holding a wall to select it
  /// would also finish the wall that was being drawn, and a hold would draw.
  bool _held = false;

  /// The pen, when the page does not own it.
  ///
  /// A canvas used on its own - the plan on a results page, a test - has no
  /// page to hold the pen, and a double tap there still picks it up. When the
  /// page does hold it (onPenArmed given), the page's value is the only one
  /// read, so the menu and the gesture cannot disagree.
  bool _ownPen = false;

  /// Whether the pen is up, from wherever it is owned.
  bool get _armed => widget.onPenArmed == null ? _ownPen : widget.penArmed;

  /// Whether a finger on the sheet draws. The hand takes that away without
  /// taking the pen away: the pen is still picked up when the hand lifts.
  bool get _draws => _armed && !widget.handMode;

  /// The tool the sheet is holding, in the order the bar decides it: the
  /// eraser and the hand are their own modes, a column and a beam are taps
  /// that place something, the pen draws, and with none of them the sheet is
  /// the thing under the finger.
  PlanTool get _tool {
    if (widget.eraseMode) return PlanTool.eraser;
    if (widget.handMode) return PlanTool.hand;
    if (widget.columnMode) return PlanTool.column;
    if (widget.beamMode) return PlanTool.beam;
    if (widget.openingMode) return PlanTool.opening;
    if (widget.itemMode) return PlanTool.item;
    if (_draws) return PlanTool.pen;
    if (widget.measuring) return PlanTool.measure;
    if (widget.cutMode) return PlanTool.cut;
    if (widget.placeMode) return PlanTool.place;
    if (widget.angleMode) return PlanTool.angle;
    return PlanTool.none;
  }

  /// Whether the tool in his hand takes the drag as well as the tap.
  ///
  /// The pen draws with a drag and the hand pans with one, so those two leave
  /// the drag alone. Everything else owns it: a tool that takes the tap and
  /// leaves the drag to the wall is how the ruler drew a wall behind itself.
  /// The switch names every value, so a tool added to [PlanTool] does not
  /// compile until it is decided here, and the list is pinned in the test as
  /// well - a new mode is a red test, not a silent wall.
  static bool toolOwnsDrag(PlanTool t) => switch (t) {
        PlanTool.none || PlanTool.pen || PlanTool.hand => false,
        PlanTool.eraser ||
        PlanTool.column ||
        PlanTool.beam ||
        PlanTool.opening ||
        PlanTool.item ||
        PlanTool.measure ||
        PlanTool.cut ||
        PlanTool.place ||
        PlanTool.angle =>
          true,
      };

  /// Where the finger is on the glass, while it is on the glass. A phone has
  /// no hover, so this is the whole life of the cursor: down to up.
  Offset? get _finger {
    final int? p = _primary;
    if (p != null && _pointers.containsKey(p)) return _pointers[p];
    return _pointers.isEmpty ? null : _pointers.values.first;
  }

  /// Where a one-finger drag that draws a wall started, in model metres.
  Offset? _dragFrom;

  /// The piece of furniture being dragged, and where its centre is going.
  String? _movingItem;
  Offset? _itemTo;

  /// The two ends of the measurement being taken, if the tool is out.
  Offset? _mA;
  Offset? _mB;

  /// Where the saved measurements' numbers were drawn, in canvas coordinates.
  /// The painter fills it every frame, so a tap on a number knows which
  /// measurement it is standing on - the number is the thing in his way, and
  /// the shortest way to be rid of it is to touch it.
  final List<Rect> _measureChips = <Rect>[];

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

  /// Where the saved measurements' numbers are on the glass, so a test can
  /// touch one instead of guessing at pixels.
  List<Rect> get measureChips => List<Rect>.unmodifiable(_measureChips);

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
  void done() {
    setState(() {
      _anchor = null;
      _chainFirst = null;
      _cursor = null;
      _hit = null;
    });
    // DONE ends the command, so the pen comes up with it. A pen left armed after
    // the run ends draws the next drag that was meant to look around the sheet:
    // the user finishes a wall, drags to see the rest of the plan, and gets a
    // wall he did not ask for. That is the fault the hand button exists to work
    // around, and it should not need working around.
    if (widget.onPenArmed == null) {
      setState(() => _ownPen = false);
    } else {
      widget.onPenArmed!.call(false);
    }
  }

  void _updateCursor(Offset screen) {
    final Offset raw = _view.toModel(screen);
    // A drag that draws a wall has an anchor too: the point the finger went
    // down on. Without it the square, the forty-five, the right angle and the
    // length match all skipped on the gesture a phone draws with, and only the
    // grid was left - the snap was working for taps and asleep for drags.
    final Offset? anchor = _anchor ?? (_dragging ? _dragFrom : null);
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
  /// The grid crossing under a finger, or null when the finger is between
  /// crossings: the column tool places a column on a crossing, not near one.
  (int, int)? _crossingAt(Offset p) {
    final BuildingModel? m = widget.structure;
    if (m == null) return null;
    final double reach = math.max(m.columnSideM, kMemberReachPx / _view.pxPerM);
    (int, int)? best;
    double bestD = reach;
    for (int i = 0; i < m.xLines.length; i++) {
      for (int j = 0; j < m.yLines.length; j++) {
        final double d = (p -
                Offset(m.xLines[i] + widget.gridOrigin.dx, m.yLines[j] + widget.gridOrigin.dy))
            .distance;
        // The nearest crossing, not the first one in the list: with a reach
        // wide enough for a finger, two crossings can both be inside it, and
        // the first one is then the wrong one half the time.
        if (d <= bestD) {
          bestD = d;
          best = (i, j);
        }
      }
    }
    return best;
  }

  /// The rule, in one sentence: **within [kMemberReachPx] of a column or a
  /// crossing the nearest one wins, and a finger that lands on empty sheet
  /// inside that reach still means the member** - the member is preferred over
  /// the bare canvas, the wall keeps its own band, and outside the reach the
  /// press is the sheet's.
  String? _memberAt(Offset p) {
    final BuildingModel? m = widget.structure;
    if (m == null) return null;
    final List<double> xs = <double>[for (final double v in m.xLines) v + widget.gridOrigin.dx];
    final List<double> ys = <double>[for (final double v in m.yLines) v + widget.gridOrigin.dy];
    if (xs.length < 2 || ys.length < 2) return null;
    final double side = m.columnSideM > 0 ? m.columnSideM : 0.3;
    final double reach = math.max(side / 2, kMemberReachPx / _view.pxPerM);
    String? nearest;
    double bestD = reach;
    for (int i = 0; i < xs.length; i++) {
      for (int j = 0; j < ys.length; j++) {
        final double d = (p - Offset(xs[i], ys[j])).distance;
        if (d <= bestD) {
          bestD = d;
          nearest = columnKeyOf(i, j);
        }
      }
    }
    if (nearest != null) return nearest;
    final double bw = m.beamWidthM > 0 ? m.beamWidthM : 0.25;
    final double reachB = math.max(bw / 2, 8 / _view.pxPerM);
    for (int i = 0; i < xs.length; i++) {
      if ((p.dx - xs[i]).abs() <= reachB &&
          p.dy >= ys.first &&
          p.dy <= ys.last) {
        return beamKeyOf('x', i, _spanIndex(ys, p.dy));
      }
    }
    for (int j = 0; j < ys.length; j++) {
      if ((p.dy - ys[j]).abs() <= reachB &&
          p.dx >= xs.first &&
          p.dx <= xs.last) {
        // `beam:y:j,span`: the line first and the span second, the same order
        // the member card reads. The two were the other way round here, and a
        // horizontal beam opened a card for a span on a line that has no such
        // span - the card said the member was not a beam of the model.
        return beamKeyOf('y', j, _spanIndex(xs, p.dx));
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

  /// How far the finger is from a saved measurement's line, on the glass.
  double _measureDistance(Offset screen, PlanMeasure m) {
    final Offset a = _view.toScreen(m.a), b = _view.toScreen(m.b);
    final Offset ab = b - a;
    final double l2 = ab.distanceSquared;
    if (l2 < 1e-12) return (screen - a).distance;
    final Offset ap = screen - a;
    final double t = ((ap.dx * ab.dx + ap.dy * ab.dy) / l2).clamp(0.0, 1.0);
    return (a + ab * t - screen).distance;
  }

  /// The saved measurement under the finger, by its line: the eraser takes a
  /// measurement the way it takes a wall, so he has one model and not two.
  int? _measureAt(Offset screen) {
    int? best;
    double bestD = 18;
    for (int i = 0; i < widget.measures.length; i++) {
      final double d = _measureDistance(screen, widget.measures[i]);
      if (d <= bestD) {
        bestD = d;
        best = i;
      }
    }
    return best;
  }

  /// The opening under the finger: its band on the wall, widened by the snap's
  /// tolerance, so a finger on the door is on the door and not on the wall
  /// behind it.
  String? _openingAt(Offset p) {
    final double pad = widget.settings.tolerancePx / (_view.pxPerM <= 0 ? 1 : _view.pxPerM) / 2;
    for (final PlanOpening o in widget.source.openings) {
      PlanWall? wall;
      for (final PlanWall w in widget.source.walls) {
        if (w.id == o.wallId) wall = w;
      }
      if (wall == null) continue;
      final double len = wall.lengthM;
      if (len < 1e-9) continue;
      final Offset dir = (wall.b - wall.a) / len;
      final Offset a = wall.a + dir * o.fromM;
      final Offset b = wall.a + dir * (o.fromM + o.widthM);
      final Offset ab = b - a;
      final double l2 = ab.distanceSquared;
      if (l2 < 1e-12) continue;
      final Offset ap = p - a;
      final double t = ((ap.dx * ab.dx + ap.dy * ab.dy) / l2).clamp(0.0, 1.0);
      if (((a + ab * t) - p).distance <= wall.thicknessM / 2 + pad) return o.id;
    }
    return null;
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

  /// How far along [wallId] the point [p] sits, in metres from its start: where
  /// the tap landed on the wall, so the door is cut where he touched it.
  double _alongWall(String wallId, Offset p) {
    for (final PlanWall w in widget.source.walls) {
      if (w.id != wallId) continue;
      final Offset ab = w.b - w.a;
      final double l2 = ab.distanceSquared;
      if (l2 < 1e-12) return 0;
      final Offset ap = p - w.a;
      return ((ap.dx * ab.dx + ap.dy * ab.dy) / l2).clamp(0.0, 1.0) * math.sqrt(l2);
    }
    return 0;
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
    // Centred in what he can see, not in what the canvas measures: the sheet
    // floats over the bottom of the drawing, and a wall centred on the whole
    // canvas lands under it - held, and invisible.
    final double visible = math.max(s.height - widget.bottomInset, 1);
    setState(() {
      _view = _view.panned(Offset(s.width / 2, visible / 2) - _view.toScreen(model));
    });
  }

  /// The end of a wall under [p], within the tolerance a snap uses: the same
  /// finger that would catch the point catches the end.
  ({String id, bool start})? _endAt(Offset p) {
    // The same reach the members got, and for the same reason: a fingertip is
    // about 40 px across, and a 14 px end is a target a thumb misses. Inside
    // the reach the end wins over the bare sheet; outside it the press is the
    // sheet's and the finger pans.
    final double reachPx = math.max(widget.settings.tolerancePx.toDouble(), kMemberReachPx);
    final double tol = reachPx / (_view.pxPerM <= 0 ? 1 : _view.pxPerM);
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
    final double len = (b - a).distance;
    final String? short = shortLineMessage(len);
    if (short != null) {
      widget.onDrawDropped?.call(short);
      return;
    }
    widget.onWallDrawn?.call(a, b);
  }

  void _onDown(PointerDownEvent e) {
    _pointers[e.pointer] = e.localPosition;
    if (_pointers.length == 1) {
      _primary = e.pointer;
      _downScreen = e.localPosition;
      _dragging = false;
      _panned = false;
      _held = false;
      final Offset at = _view.toModel(e.localPosition);
      // The tool takes nothing. With the pen in his hand a finger draws, and
      // it draws from the point under it even when that point is the end of a
      // wall he just drew: the end used to be taken first, so the gesture he
      // makes to carry a wall on - down on its end, drag away - moved the old
      // wall's end and made an angle instead of starting the next wall. The
      // same for the hand: no piece, no end, no body.
      final bool taking = !widget.handMode && !_draws;
      final String? item = (widget.cutMode || !taking) ? null : _itemAt(at);
      final ({String id, bool start})? picked =
          (widget.cutMode || item != null || !taking) ? null : _endAt(at);
      setState(() {
        _movingItem = item;
        _itemTo = item == null ? null : at;
        _moving = picked;
        _moveTo = picked == null ? null : _view.toModel(e.localPosition);
        // A finger on a wall's body takes the wall, so a drag moves it. The
        // ends are checked first (a finger on an end moves that end) and the
        // furniture before both. With the pen up a drag draws instead, and
        // nothing is taken: the wall stays where it is.
        final String? body =
            (taking && !_draws && !widget.cutMode && picked == null && item == null)
                ? _wallAt(at)
                : null;
        _movingWall = body;
        _wallGrab = at;
        _wallDelta = Offset.zero;
        _updateCursor(e.localPosition);
        // Where a drag that draws starts: the snapped point under the finger.
        // Only when the finger took nothing: a finger that went down on a
        // wall's end is moving that end, and a finger on a piece of furniture
        // is moving the furniture. A draw that started anyway would leave a
        // wall behind the thing the man meant to move.
        if (_draws && _moving == null && _movingItem == null) {
          _dragFrom = _hit?.point ?? _view.toModel(e.localPosition);
        }
      });
      if (_dragFrom != null) widget.onDrawingChanged?.call(true);
    } else if (_pointers.length == 2) {
      // A hand holding a phone rests on the glass, and a long thumb reaches
      // past the line it is drawing: on a real phone a second contact during a
      // drag is the rule, not the exception. While the pen is down and a line
      // is running, that contact is ignored outright - it does not zoom, it
      // does not take the preview away, and it does not end the draw. Looking
      // around with two fingers stays what two fingers do when nothing is
      // being drawn.
      // The line has to be RUNNING for a second contact to be ignored: a palm
      // lands after the finger has started to move. Two fingers that land
      // before anything has moved are a deliberate look around, and the sheet
      // moves - that is what two fingers are for.
      if (_draws && _dragging) return;
      final List<Offset> p = _pointers.values.toList();
      _pinchStart = (p[0] - p[1]).distance;
      _pinchFocal = (p[0] + p[1]) / 2;
      _dragging = false;
      _downScreen = null;
      // Two fingers are looking around, not drawing: the draw that the first
      // finger may have started is dropped, or lifting the second finger would
      // land a wall across everything the pan went past.
      _dragFrom = null;
      widget.onDrawingChanged?.call(false);
    }
  }

  void _onMove(PointerMoveEvent e) {
    if (!_pointers.containsKey(e.pointer)) return;
    final Offset before = _pointers[e.pointer]!;
    _pointers[e.pointer] = e.localPosition;

    final bool drawing = _draws && _dragging;
    if (drawing && _primary != null && e.pointer != _primary) return;
    if (_pointers.length >= 2 && !drawing) {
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
    // Nothing grabbed: the finger is moving the sheet, and it moves it whether
    // the pen is down or up. A sheet that draws the moment a finger travels is
    // a sheet that turns every scroll, every wobble and every attempt to look
    // at the other end of the drawing into a wall nobody asked for.
    // The pen is up: one finger draws, the way it does in CAD. The line runs
    // from where the finger went down to where it is now, and lifting the
    // finger ends it. Looking around stays on two fingers, which the pinch
    // branch above has already taken.
    if (_movingWall != null) {
      final Offset delta = _view.toModel(e.localPosition) - _wallGrab;
      setState(() => _wallDelta = delta);
      return;
    }
    if (_draws && _moving == null && _movingItem == null) {
      setState(() => _updateCursor(e.localPosition));
      return;
    }
    if (_movingItem == null && _moving == null) {
      final Offset delta = e.localPosition - before;
      if (delta != Offset.zero) {
        setState(() {
          _view = _view.panned(delta);
          // A pan is looking around, not drawing: the snap chip and the pending
          // wall go with it. Left standing, they read as a wall the finger drew
          // on its way across the sheet, and the chip states a length for a line
          // nobody is drawing.
          _cursor = null;
          _hit = null;
        });
        _panned = true;
        _downScreen = e.localPosition;
      }
      return;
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
      // A drag draws nothing: the drawing starts with a tap that means it, and
      // a second tap ends the wall. This used to start a wall from wherever the
      // finger went down, so the drag that was meant to look around left an
      // anchor behind and the next tap drew a line from it.
      _updateCursor(e.localPosition);
    });
    if (before == e.localPosition) return;
  }

  void _onUp(PointerUpEvent e) {
    final bool wasSingle = _pointers.length == 1;
    _pointers.remove(e.pointer);
    if (e.pointer == _primary) _primary = null;
    if (_pointers.isNotEmpty) return;

    // One tap, decided once: the finger went down, stayed within 8 px, and did
    // not pan. Everything a tap means below is gated on it, because a gesture
    // that moved the sheet is not a tap on whatever it happened to be over when
    // it lifted. Before this, a drag that ended on a wall's end or on a crossing
    // started a wall, cut a wall or flipped a beam: the same accident as a drag
    // that drew, one layer down.
    final bool tap = !_panned &&
        _downScreen != null &&
        (e.localPosition - _downScreen!).distance <= 8;

    if (wasSingle && tap && widget.placeMode) {
      final Offset at = _view.toModel(e.localPosition);
      setState(() {
        _moving = null;
        _moveTo = null;
        _movingItem = null;
        _itemTo = null;
        _movingWall = null;
        _wallDelta = Offset.zero;
        _anchor = null;
        _chainFirst = null;
        _cursor = null;
        _hit = null;
        _dragging = false;
        _downScreen = null;
      });
      widget.onPlaceTap?.call(at);
      return;
    }
    if (wasSingle && tap && widget.eraseMode) {
      final Offset at = _view.toModel(e.localPosition);
      final int? measure = _measureAt(e.localPosition);
      final String? opening = measure == null ? _openingAt(at) : null;
      final String? item = measure == null && opening == null ? _itemAt(at) : null;
      final String? wall = measure == null && opening == null && item == null ? _wallAt(at) : null;
      setState(() {
        // The eraser takes the tap: nothing else may also act on it.
        _moving = null;
        _moveTo = null;
        _movingItem = null;
        _itemTo = null;
        _movingWall = null;
        _wallDelta = Offset.zero;
        _anchor = null;
        _chainFirst = null;
        _cursor = null;
        _hit = null;
        _dragging = false;
        _downScreen = null;
      });
      if (measure != null) widget.onMeasureErased?.call(measure);
      if (opening != null) widget.onOpeningErased?.call(opening);
      if (item != null) widget.onItemErased?.call(item);
      if (wall != null) widget.onWallErased?.call(wall);
      return;
    }
    if (wasSingle && tap && widget.cutMode) {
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
    if (wasSingle && tap && widget.angleMode && _hit != null) {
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
    if (wasSingle && tap && widget.measuring) {
      // A tap on a number he already has takes that measurement away: the
      // number is what is in his way, and reaching for it is the shortest way
      // to be rid of it. This is read before the point is taken, or the same
      // tap would both start a measurement and delete one.
      for (int i = 0; i < _measureChips.length && i < widget.measures.length; i++) {
        if (!_measureChips[i].contains(e.localPosition)) continue;
        setState(() {
          _mA = null;
          _mB = null;
          _dragging = false;
          _downScreen = null;
        });
        widget.onMeasureErased?.call(i);
        return;
      }
      if (_hit == null) return;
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
      final Offset? a = _mA, b = _mB;
      if (a != null && b != null) {
        // The second point closes the measurement, and it is kept: he asked for
        // the distance to stay on the sheet. The live pair is cleared at once -
        // the saved row is drawn from the same two points, so nothing moves and
        // the next tap starts a new measurement instead of measuring a third
        // point off the one he just took.
        widget.onMeasured?.call(a, b);
        setState(() {
          _mA = null;
          _mB = null;
        });
      }
      return;
    }
    // The double tap: the one gesture that picks the pen up and puts it down.
    if (wasSingle &&
        tap &&
        !widget.cutMode &&
        !widget.measuring &&
        !widget.angleMode &&
        _moving == null &&
        _movingItem == null) {
      final DateTime now = DateTime.now();
      final DateTime? lastAt = _lastTapAt;
      final Offset? lastPoint = _lastTapPoint;
      if (lastAt != null &&
          lastPoint != null &&
          now.difference(lastAt) < const Duration(milliseconds: 400) &&
          (lastPoint - e.localPosition).distance < 28) {
        setState(() {
          // The page owns the pen when it asked for it: the toggle is
          // reported there. On a canvas nobody owns, the canvas keeps it.
          final bool next = !_armed;
          if (widget.onPenArmed == null) {
            _ownPen = next;
          } else {
            widget.onPenArmed!(next);
          }
          _anchor = null;
          _chainFirst = null;
          _cursor = null;
          _hit = null;
          _dragging = false;
          _downScreen = null;
        });
        _lastTapAt = null;
        _lastTapPoint = null;
        return;
      }
      _lastTapAt = now;
      _lastTapPoint = e.localPosition;
    }
    // A tap on a wall's body holds it, with the pen up or down. Before this the
    // only way to hold a wall was a long press: a tap with the pen up started a
    // wall on top of the one under the finger (measured at 390: one wall in,
    // two out), and a tap with the pen down fell into the branch below that
    // says a pen-down tap names nothing. A tap on an end still draws from that
    // end - that is how a corner is drawn - so only the body holds.
    if (wasSingle &&
        tap &&
        !widget.cutMode &&
        !widget.eraseMode &&
        !widget.measuring &&
        !widget.angleMode &&
        !widget.placeMode &&
        // A tap is not a drag: with the pen in his hand a tap on a wall still
        // selects it, and the drag that carries the drawing on draws. The
        // column, the beam, the door and the furniture own the tap, because
        // their place is a tap - and a door is cut by tapping the wall it sits
        // in, so a wall body must not take that tap first (measured: the door
        // tool armed, a tap on the wall, and nothing but a selected wall).
        !widget.columnMode &&
        !widget.beamMode &&
        !widget.openingMode &&
        !widget.itemMode &&
        _movingItem == null &&
        _moving == null) {
      final Offset at = _view.toModel(e.localPosition);
      final String? body = _endAt(at) == null ? _wallAt(at) : null;
      if (body != null) {
        setState(() {
          _anchor = null;
          _chainFirst = null;
          _cursor = null;
          _hit = null;
          _dragging = false;
          _downScreen = null;
        });
        widget.onWallSelected?.call(body);
        return;
      }
    }
    if (_held) {
      // A long press on a wall holds it - but a press that turned into a drag
      // with the pen down has drawn a line, and the line is what the man asked
      // for. Ending it here left the preview on the sheet and the wall nowhere,
      // which is the same silent drop the page is being taught to name.
      final bool drew = _draws && _dragging && _dragFrom != null;
      if (drew) {
        _held = false;
      } else {
        setState(() {
          _held = false;
          _dragging = false;
          _downScreen = null;
          _moving = null;
          _moveTo = null;
        });
        return;
      }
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
    final String? wallId = _movingWall;
    if (wasSingle && wallId != null) {
      final Offset delta = _wallDelta;
      setState(() {
        _movingWall = null;
        _wallDelta = Offset.zero;
        _dragging = false;
        _downScreen = null;
      });
      if (delta.distance > 0.02) {
        PlanWall? wall;
        for (final PlanWall w in widget.source.walls) {
          if (w.id == wallId) wall = w;
        }
        if (wall != null) {
          widget.onWallMoved?.call(wallId, wall.a + delta, wall.b + delta);
        }
        return;
      }
      // A finger that went down on a wall and did not move tapped it: the tap
      // goes on to the drawing, which selects it.
    }
    final ({String id, bool start})? moving = _moving;
    final Offset? to = _moveTo;
    if (wasSingle && moving != null) {
      if (_dragging && to != null) {
        setState(() {
          widget.onWallEndMoved?.call(moving.id, moving.start, to);
          _moving = null;
          _moveTo = null;
          _dragging = false;
          _downScreen = null;
        });
        return;
      }
      // A finger that went down on an end and did not move has not dragged
      // anything: it tapped. The tap belongs to the drawing, which is the only
      // way a wall can start exactly on another wall's end - the end is under
      // the finger that means to draw from it, and the snap has already put the
      // point there. Swallowing this tap made the corner a handle and nothing
      // else, so a room could be drawn beside a wall and never from it.
      setState(() {
        _moving = null;
        _moveTo = null;
        _dragging = false;
        _downScreen = null;
      });
    }
    final Offset? dragFrom = _dragFrom;
    _dragFrom = null;
    if (dragFrom != null) widget.onDrawingChanged?.call(false);
    // A lift that ended a line the man was actually drawing and did not make
    // a wall: the pen went up under his finger. A tap is not this - a tap with
    // the pen armed places the next point of a chain, and reporting it as a
    // dropped line put a red bar on the page for the most ordinary gesture on
    // it. Only a drag that moved says anything.
    if (dragFrom != null && _dragging && !_draws) {
      widget.onDrawDropped?.call(tr('the pen went up mid-drag'));
    }
    // An armed tool owns the drag the way it owns the tap: the ruler is dragged
    // like a ruler in any drawing program, and a wall behind the ruler is the
    // engine being broken, not a feature.
    if (dragFrom != null && widget.measuring) {
      final Offset to = _hit?.point ?? _view.toModel(e.localPosition);
      setState(() {
        _mA = null;
        _mB = null;
        _anchor = null;
        _chainFirst = null;
        _cursor = null;
        _dragging = false;
        _downScreen = null;
        _hit = null;
      });
      widget.onMeasured?.call(dragFrom, to);
      return;
    }
    // The same rule for every tool that takes the tap: it takes the drag too.
    // The tools that took the tap and left the drag to the wall were the fault,
    // not the exception.
    final bool toolHoldsTheDrag = PlanCanvasState.toolOwnsDrag(_tool);
    if (_draws && _dragging && dragFrom != null && !toolHoldsTheDrag) {
      // A drag with the pen up is a wall: the finger went down at one point and
      // lifted at another, and that is the line. The chain carries on from the
      // point the finger left, so a room is four drags and no extra taps.
      final Offset to = _hit?.point ?? _view.toModel(e.localPosition);
      setState(() {
        _commit(dragFrom, to);
        _anchor = to;
        _chainFirst = null;
        _cursor = to;
        _dragging = false;
        _downScreen = null;
      });
      return;
    }
    if (wasSingle && tap && widget.openingMode) {
      final Offset at = _view.toModel(e.localPosition);
      final String? wall = _wallAt(at);
      setState(() {
        _dragging = false;
        _downScreen = null;
        _anchor = null;
        _chainFirst = null;
        _cursor = null;
        _hit = null;
      });
      if (wall == null) {
        widget.onDrawDropped?.call(tr('a door or a window is cut in a wall: tap the wall'));
        return;
      }
      widget.onOpeningTap?.call(wall, _alongWall(wall, at));
      return;
    }
    if (wasSingle && tap && widget.itemMode) {
      final Offset at = _view.toModel(e.localPosition);
      setState(() {
        _dragging = false;
        _downScreen = null;
        _anchor = null;
        _chainFirst = null;
        _cursor = null;
        _hit = null;
      });
      widget.onItemTap?.call(at);
      return;
    }
    if (wasSingle && tap && widget.beamMode) {
      final String? key = _memberAt(_view.toModel(e.localPosition));
      if (key == null && widget.structure == null) {
        // A beam runs on a span between grid lines, and the spans come from the
        // grid. A tap that hits nothing is a tool that says nothing; the gap is
        // named instead.
        widget.onDrawDropped?.call(trf(
          'a beam runs on the grid, and the grid is not entered: {0}',
          <String>[widget.structureGaps ?? ''],
        ));
        setState(() {
          _dragging = false;
          _downScreen = null;
          _anchor = null;
          _chainFirst = null;
        });
        return;
      }
      setState(() {
        _dragging = false;
        _downScreen = null;
        _anchor = null;
        _chainFirst = null;
      });
      if (key != null && key.startsWith('beam:')) {
        widget.onBeamTap?.call(key);
      } else if (key != null && key.startsWith('col:')) {
        // The beam tool was tapped on a column: the column is the end of a
        // beam, not the beam.
        widget.onDrawDropped?.call(tr('that is a column: a beam runs on the span beside it'));
      } else {
        widget.onDrawDropped?.call(tr('a beam runs between two columns: tap the span between them'));
      }
      return;
    }
    if (wasSingle && tap && widget.columnMode) {
      final (int, int)? i = _crossingAt(_view.toModel(e.localPosition));
      if (i == null && widget.structure == null) {
        // The column stands where the grid lines cross, and the grid is built
        // from the spans and the storeys. A project with a plan drawn and no
        // grid has no crossing anywhere, so the tap did nothing and said
        // nothing - which reads as a broken tool. It names what is missing.
        widget.onDrawDropped?.call(trf(
          'a column stands where the grid crosses, and the grid is not entered: {0}',
          <String>[widget.structureGaps ?? ''],
        ));
        setState(() {
          _dragging = false;
          _downScreen = null;
        });
        return;
      }
      setState(() {
        _dragging = false;
        _downScreen = null;
        _anchor = null;
        _chainFirst = null;
      });
      if (i != null) {
        widget.onColumnTap?.call(i.$1, i.$2);
      } else {
        // The grid is here and the tap still missed every crossing: the tool
        // did nothing and said nothing, which reads as a broken button.
        widget.onDrawDropped?.call(tr('a column stands on a crossing: tap where two grid lines meet'));
      }
      return;
    }
    // A tool that places with a tap owns the tap: the column and the beam are
    // read further down, and this branch used to take their taps first and
    // answer nothing at all - the second column of a pair landed nowhere while
    // the first one worked.
    if (wasSingle &&
        tap &&
        _hit != null &&
        !_draws &&
        !widget.columnMode &&
        !widget.beamMode &&
        !widget.openingMode &&
        !widget.itemMode) {
      // The pen is down: a tap on the sheet names nothing and draws nothing.
      setState(() {
        _anchor = null;
        _chainFirst = null;
        _cursor = null;
        _dragging = false;
        _downScreen = null;
      });
      // A tap on the bare sheet lets go of what was held: he selected a wall,
      // and the empty part of the drawing says he is done with it. Only when
      // there is something to let go of, and only when nothing is under the
      // finger - the tap on the element is how its section opens.
      final bool holding = widget.selectedId != null || widget.selectedItemId != null;
      if (holding) {
        final Offset bare = _view.toModel(e.localPosition);
        if (_memberAt(bare) == null && _wallAt(bare) == null && _itemAt(bare) == null) {
          widget.onCleared?.call();
        }
      }
      return;
    }
    if (wasSingle && tap && _hit != null) {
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
        if (size.width > 0 && size.height > 0 && size != _fitSize) {
          _fitSize = size;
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
              dragFrom: _dragging ? _dragFrom : null,
              hit: _hit,
              movingId: _moving?.id,
              movingStart: _moving?.start ?? false,
              moveTo: _moveTo,
              movingWallId: _movingWall,
              movingWallDelta: _wallDelta,
              selectedId: widget.selectedId,
              selectedItemId: widget.selectedItemId,
              overlappingItems: widget.overlappingItems,
              measureA: _mA,
              measureB: _mB,
              measures: widget.measures,
              chipSink: _measureChips,
              angleA: _angA,
              angleB: _angB,
              showDimensions: widget.showDimensions,
              structure: widget.structure,
              columnLoads: widget.columnLoads,
              columnLoadsNote: widget.columnLoadsNote,
              readOnly: widget.readOnly,
              labelSink: _labels,
              balloonSink: _balloons,
              penArmed: _draws,
              gridOrigin: widget.gridOrigin,
              tool: _tool,
              finger: _finger,
              snapAt: _hit == null ? null : _view.toScreen(_hit!.point),
              sections: widget.sections,
              showSections: widget.showSections,
            ),
          ),
        );
        // A picture takes no gesture: a finger on the results page's plan must
        // not draw a wall, drag an end or open a tool.
        if (widget.readOnly) return painted;
        // The pen's state, on the sheet: a mode with no sign of itself is a mode
        // the man discovers by drawing a line he did not want.
        final Widget withBadge = Stack(
          children: <Widget>[
            Positioned.fill(child: painted),
            if (_draws)
              // The badge sat centred across the top, and the column cards
              // sit at the top-start: on an Arabic page the two landed on top
              // of each other and the card's 500x500 / 10Ø16 / cover 25 were
              // half covered by a mode hint. A hint that hides a number is
              // worse than no hint - the number is what he came for.
              Positioned(
                top: 14,
                left: 12,
                child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: t.amber.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: t.amber.withValues(alpha: 0.7)),
                    ),
                    child: Text(
                      tr('Drawing on: two taps stop it'),
                      style: TextStyle(fontSize: 11, color: t.amber),
                    ),
                  ),
              ),
          ],
        );
        return GestureDetector(
          onLongPressStart: (LongPressStartDetails d) {
            // The tool wins here too: a long press with the pen in his hand
            // is the start of a line he is taking his time over, not a hold on
            // whatever happens to be under the finger.
            if (_draws) return;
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
              if (member != null) {
                widget.onMemberTap?.call(member);
                return;
              }
              // Nothing here to name: the page lets go of whatever it held.
              _held = false;
              widget.onCleared?.call();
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
            child: withBadge,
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
    this.dragFrom,
    this.hit,
    this.movingId,
    this.movingStart = false,
    this.moveTo,
    this.movingWallId,
    this.movingWallDelta = Offset.zero,
    this.selectedId,
    this.selectedItemId,
    this.overlappingItems = const <String>{},
    this.measureA,
    this.measureB,
    this.measures = const <PlanMeasure>[],
    this.chipSink,
    this.angleA,
    this.angleB,
    this.showDimensions = true,
    this.structure,
    this.columnLoads = const <String, double>{},
    this.columnLoadsNote,
    this.readOnly = false,
    this.labelSink,
    this.balloonSink,
    this.penArmed = false,
    this.sections = const <String, MemberSection>{},
    this.showSections = false,
    this.gridOrigin = Offset.zero,
    this.tool = PlanTool.none,
    this.finger,
    this.snapAt,
  });

  final AppTokens t;
  final PlanView view;
  final PlanSource source;
  final TextStyle label;
  final Offset? anchor;
  final Offset? cursor;

  /// The tool the sheet is holding, and where the finger is, in the canvas's
  /// own pixels. Null finger is a finger that is not on the glass.
  /// Where the model's (0, 0) sits on the plan, in model metres.
  final Offset gridOrigin;

  final PlanTool tool;
  final Offset? finger;

  /// The point the snap chose, in canvas pixels: the ring sits here and not
  /// under the raw finger, so what he sees is what the wall will use.
  final Offset? snapAt;

  /// Where the finger went down on a draw that is still running, before any
  /// wall exists to anchor the run.
  ///
  /// The first wall of a plan had no line and no length while it was being
  /// drawn: both are painted from [anchor], and [anchor] is only set when a
  /// wall is committed, so the sheet stayed exactly as it was from the finger
  /// going down to the finger coming up (two shots of it were byte for byte
  /// the same). A drag that shows nothing is a drag the man lifts halfway.
  final Offset? dragFrom;

  final SnapHit? hit;

  /// The box the readout took on the last frame, so a test can ask where it
  /// was instead of reading it off a picture.
  Rect? _readoutRect;
  Rect? get readoutRect => _readoutRect;

  /// The wall whose body is in the hand, and how far the finger has taken it.
  final String? movingWallId;
  final Offset movingWallDelta;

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
  final List<PlanMeasure> measures;

  /// Where each saved measurement's number landed, collected for the canvas to
  /// hit-test a tap against.
  final List<Rect>? chipSink;
  final String? angleA;
  final String? angleB;
  final bool showDimensions;

  /// The pen is up, and the badge on the sheet says so. The snap chip starts
  /// below the badge rather than under it: two pills on one line is one pill
  /// nobody finishes reading.
  final bool penArmed;

  /// The members' sections, keyed `col:i,j`. Empty on a canvas whose project
  /// holds no design.
  final Map<String, MemberSection> sections;

  /// The sections strip, drawn only when the page asks for it.
  ///
  /// A card painted inside the drawing covers the drawing: the strip sat in
  /// the top right corner and hid grid line 4 and the 5.00 span beside it.
  /// The marks on the columns stay - a mark is 15 by 12 px on the column it
  /// names - and the strip is the legend, on demand.
  final bool showSections;


  /// The structural grid, when this painter is drawing one instead of walls.
  final BuildingModel? structure;

  /// The column reactions the page has, by `col:i,j`. Empty when no design ran.
  final Map<String, double> columnLoads;

  /// The reason there are none, in the page's words.
  final String? columnLoadsNote;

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

  /// The sheet the labels are being written on. A label that would leave it is
  /// moved back inside instead of being cut by the edge of the canvas - a
  /// number half outside the drawing is a number that reads as another one.
  Size _sheet = Size.zero;

  /// Whether a label fits here without covering one already on the drawing.
  bool _free(Rect r) {
    for (final Rect o in _taken) {
      if (r.overlaps(o.deflate(1))) return false;
    }
    return true;
  }

  @override
  void paint(Canvas canvas, Size size) {
    _sheet = size;
    _readoutRect = null;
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
    _savedMeasures(canvas, size);
    _angleRead(canvas);
    _pending(canvas);
    _movingEnd(canvas);
    _scaleBar(canvas, size);
    if (!readOnly) _readout(canvas, size);
    if (!readOnly) _toolCursor(canvas, size);
  }
  /// The structural plan, in this drawing's own language.
  ///
  /// The grid under it is the one already drawn, a metre by a metre. A beam is a
  /// band of the model's own beam width along a column line; a column is a
  /// square of the model's own section at a crossing; the spans are chained
  /// along the top and the left edge with the same ticks, the same blue and the
  /// same numbers a wall's chain uses. Nothing is drawn that the model does not
  /// hold: a grid with no spans is not a building.
  /// The members' sections, on the drawing: a strip of sections along the top
  /// of the sheet, and a type mark on every column that carries one.
  ///
  /// A section drawn at each column was the first thing tried, and it was
  /// unreadable: the box landed on the reaction under the column and the two
  /// numbers were written over each other. A drawing states a type once and
  /// marks where it is used, which is what this is: S1, S2, S3 above, and the
  /// mark on the column.
  ///
  /// Every number is the design's: the drawing computes no bar, no cover and no
  /// size. A member the engine has not designed has no section and gets no mark,
  /// rather than a section drawn on a default that nobody can tell from an
  /// answer.
  void _sections(Canvas canvas, Size size) {
    final BuildingModel? m = structure;
    if (sections.isEmpty || m == null) return;

    // One type per distinct section, in the order the columns are drawn, so the
    // marks on the plan and the strip agree without either sorting the other.
    final Map<String, String> typeOf = <String, String>{};
    final List<(String, MemberSection)> types = <(String, MemberSection)>[];
    for (final ColumnNode c in m.columns) {
      final MemberSection? s = sections[columnKeyOf(c.i, c.j)];
      if (s == null) continue;
      final String sig = '${s.sizeText}|${s.barText}|${s.coverMm}';
      String? mark;
      for (final (String, MemberSection) t in types) {
        if ('${t.$2.sizeText}|${t.$2.barText}|${t.$2.coverMm}' == sig) {
          mark = t.$1;
          break;
        }
      }
      if (mark == null) {
        mark = 'S${types.length + 1}';
        types.add((mark, s));
      }
      typeOf[columnKeyOf(c.i, c.j)] = mark;
    }
    if (types.isEmpty) return;

    final TextStyle call = label.copyWith(fontSize: 9, color: t.blue, fontWeight: FontWeight.w600);
    final TextStyle small = label.copyWith(fontSize: 8, color: t.muted);

    // The marks: a letter and a number on the column, so the strip can be read
    // against the plan without a leader crossing it.
    for (final MapEntry<String, String> e in typeOf.entries) {
      final List<String> ij = e.key.substring(4).split(',');
      final int i = int.parse(ij[0]);
      final int j = int.parse(ij[1]);
      ColumnNode? node;
      for (final ColumnNode c in m.columns) {
        if (c.i == i && c.j == j) {
          node = c;
          break;
        }
      }
      if (node == null) continue;
      final Offset at = view.toScreen(Offset(node.xM, node.yM));
      // On the column itself, not in a corner beside it. A mark in the corner
      // landed on the beam's own load number and hid its first digit and its
      // unit: `14.7 kN/م` read as `4.7 kN/...`, which is a different number in a
      // different unit. The column square is the one place on the sheet that is
      // this column's and nobody else's.
      final Rect tag = Rect.fromCenter(center: at, width: 15, height: 12);
      canvas.drawRRect(
        RRect.fromRectAndRadius(tag, const Radius.circular(2)),
        Paint()..color = t.surface.op(0.9),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(tag, const Radius.circular(2)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8
          ..color = t.blue.op(0.8),
      );
      drawText(canvas, e.value, tag.center, call.copyWith(fontSize: 8));
    }

    // The strip is a legend, and a legend on the drawing is a card over the
    // drawing: here it hid grid line 4 and the 5.00 span beside it. It is
    // drawn only when the page asks for it; the marks on the columns stay,
    // because a mark sits on the column it names.
    if (showSections) {
      // The strip: one section per type, its concrete, its bars and its cover.
      // On a panel, because a label the grid runs through is a label nobody
      // finishes reading: the grid lines crossed `الغطاء 25` and broke it in two.
      var x = size.width - 12;
      const double top = 10;
      final double panelW = types.length * 76.0 + 16;
      final Rect panel = Rect.fromLTWH(
        math.max(size.width - panelW - 6, 4),
        top - 6,
        math.min(panelW, size.width - 8),
        78,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(panel, const Radius.circular(6)),
        Paint()..color = t.surface.op(0.94),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(panel, const Radius.circular(6)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8
          ..color = t.border,
      );
      for (final (String mark, MemberSection s) in types) {
        final double longest = math.max(s.bMm, s.hMm);
        if (longest <= 0) continue;
        final double k = 24 / longest;
        final double w = s.bMm * k, h = s.hMm * k;
        final Rect box = Rect.fromLTWH(x - w - 16, top + 24 - h / 2, w, h);
        canvas.drawRect(
          box,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.1
            ..color = t.blue.op(0.9),
        );
        final double inset = (s.coverMm + s.tieDiaMm) * k;
        if (box.width > 2 * inset + 2 && box.height > 2 * inset + 2) {
          canvas.drawRect(
            box.deflate(inset),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 0.7
              ..color = t.blue.op(0.5),
          );
        }
        final Paint bar = Paint()..color = t.blue;
        for (final (double bx, double by) in ColumnSectionPainter.positionsFor(
          shape: ColumnShape.rectangular,
          bMm: s.bMm,
          hMm: s.hMm,
          barCount: s.barCount,
          coverMm: s.coverMm,
          tieDiaMm: s.tieDiaMm,
          barDiaMm: s.barDiaMm,
        )) {
          canvas.drawCircle(box.topLeft + Offset(bx * k, by * k), 1.0, bar);
        }
        drawText(canvas, mark, Offset(box.left - 8, box.center.dy), call);
        drawText(canvas, s.sizeText, Offset(box.center.dx, top + 42), call);
        drawText(canvas, s.barText, Offset(box.center.dx, top + 52), small.copyWith(color: t.blue.op(0.85)));
        // The cover in a word: `c25` is a Latin letter in an Arabic drawing, and
        // a reader who does not know the shorthand reads a name, not a cover.
        drawText(
          canvas,
          '${tr('Cover')} ${s.coverMm.toStringAsFixed(0)}',
          Offset(box.center.dx, top + 61),
          small,
        );
        x = box.left - 22;
      }
    }
  }

  void _structure(Canvas canvas, Size size) {
    final BuildingModel m = structure!;
    final List<double> xs = <double>[for (final double v in m.xLines) v + gridOrigin.dx];
    final List<double> ys = <double>[for (final double v in m.yLines) v + gridOrigin.dy];
    if (xs.length < 2 || ys.length < 2) return;
    final double x0 = xs.first, x1 = xs.last, y0 = ys.first, y1 = ys.last;
    final double bw = m.beamWidthM > 0 ? m.beamWidthM : 0.25;

    // The grid, on the sheet: the lines the columns stand on and the beams run
    // along, at the plan's own origin so they fall on the walls he drew. A
    // column tool that places on a crossing nobody can see is a tool that looks
    // broken while it works.
    final Paint gridInk = Paint()
      ..strokeWidth = 0.8
      ..color = t.blue.op(0.20);
    for (final double x in xs) {
      canvas.drawLine(view.toScreen(Offset(x, y0)), view.toScreen(Offset(x, y1)), gridInk);
    }
    for (final double y in ys) {
      canvas.drawLine(view.toScreen(Offset(x0, y)), view.toScreen(Offset(x1, y)), gridInk);
    }

    // The beams: one band per column line, between the outermost crossings.
    final Color beamInk = inkFor(StructuralElement.beam, t);
    final Paint beamFill = Paint()..color = beamInk.op(0.12);
    final Paint beamEdge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = beamInk.op(0.8);
    // The beams as the model holds them, span by span: a line the project took
    // a span out of is two runs, and a band drawn down the whole line would
    // show a beam over a gap nobody asked to be carried.
    for (final BeamLine line in m.beamLines) {
      for (final BeamNode b in line.beams) {
        final double at = line.alongX
            ? m.yLines[line.gridIndex] + gridOrigin.dy
            : m.xLines[line.gridIndex] + gridOrigin.dx;
        final Offset a = line.alongX
            ? Offset(b.startM, at)
            : Offset(at, b.startM);
        final Offset z = line.alongX
            ? Offset(b.startM + b.spanM, at)
            : Offset(at, b.startM + b.spanM);
        final Rect r = line.alongX
            ? Rect.fromPoints(
                view.toScreen(Offset(a.dx, a.dy - bw / 2)),
                view.toScreen(Offset(z.dx, z.dy + bw / 2)),
              )
            : Rect.fromPoints(
                view.toScreen(Offset(a.dx - bw / 2, a.dy)),
                view.toScreen(Offset(z.dx + bw / 2, z.dy)),
              );
        canvas.drawRect(r, beamFill);
        canvas.drawRect(r, beamEdge);
      }
    }

    // The columns: the model's own section, solid, at every crossing.
    final double side = m.columnSideM > 0 ? m.columnSideM : 0.3;
    final Color columnInk = inkFor(StructuralElement.column, t);
    final Paint colFill = Paint()..color = columnInk.op(0.85);
    final Paint colEdge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = columnInk;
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

    // What each member carries, written on the member: the beam's line load in
    // kN/m along its span, and the column's reaction in kN beside it.
    //
    // A drawing that carries no load number is a shape. The number the engineer
    // checks first is whether the beam he drew is carrying a slab's worth or a
    // wall's, and that is this number - not the moment, which is downstream of
    // it and on another page.
    //
    // Nothing here is computed: the line load is the engine's own
    // [BeamNode.lineLoadKNm] and the reaction is the column design's. A member
    // the engine has not reached says so in words, because a 0 under a beam is
    // the claim that it carries nothing, and no design said that.
    final TextStyle loadStyle = label.copyWith(
      fontSize: 9,
      color: t.text,
      fontWeight: FontWeight.w700,
    );
    for (final BeamLine line in m.beamLines) {
      for (final BeamNode b in line.beams) {
        if (b.spanM < 1.0) continue;
        final double at = line.alongX
            ? m.yLines[line.gridIndex] + gridOrigin.dy
            : m.xLines[line.gridIndex] + gridOrigin.dx;
        final double from = b.startM, to = b.startM + b.spanM;
        final Offset p1 = line.alongX ? view.toScreen(Offset(from, at)) : view.toScreen(Offset(at, from));
        final Offset p2 = line.alongX ? view.toScreen(Offset(to, at)) : view.toScreen(Offset(at, to));
        final double? w = b.lineLoadKNm;
        // The unit comes from the dictionary, not from this painter: the card
        // and the schedule write the same load with the same unit, and a unit
        // typed here is a second answer to one question.
        final String text =
            w == null ? tr('not computed') : '${w.toStringAsFixed(1)} ${unitOf('kN/m')}';
        _chainText(
          canvas,
          p1,
          p2,
          text,
          w == null ? loadStyle.copyWith(color: t.amber) : loadStyle,
          // A fixed distance off the line, and off it sideways in the other
          // direction: a number written on its own line is a number with a line
          // through it.
          line.alongX ? const Offset(0, -10) : const Offset(-10, 0),
          line.alongX ? 0 : -math.pi / 2,
        );
      }
    }
    int noReaction = 0;
    for (final ColumnNode c in m.columns) {
      final double? r = columnLoads[columnKeyOf(c.i, c.j)];
      final Offset at = view.toScreen(Offset(c.xM, c.yM));
      // A column with no reaction says so, in its own place. A sheet where some
      // columns carry a number and the rest carry nothing reads as if those
      // columns carry nothing - and nothing is a claim, not a gap.
      final String text = r == null
          ? tr('not computed')
          : '${r.toStringAsFixed(0)} ${unitOf('kN')}';
      if (r == null) noReaction++;
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: text,
          style: r == null ? loadStyle.copyWith(color: t.amber) : loadStyle,
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      // In the bay the column stands in, just under the beam it carries and to
      // the right of its own line: directly below the column is where the
      // vertical beam's own load number hangs, and the two cannot both be read
      // there. Off the line and off the band, with the paper under it.
      _labelAlong(
        canvas,
        tp,
        at + Offset(half + 4 + tp.width / 2, half + 8 + tp.height / 2),
        0,
        knock: true,
      );
    }
    if (noReaction > 0) {
      // One line for the whole sheet, and the reason in it: the design did not
      // run, or the frame it ran on is short a beam. A reader told the frame is
      // incomplete goes and completes it; a reader told 'not computed' does not
      // know whether to wait or to act.
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: columnLoadsNote ?? '${tr('column reactions')}: ${tr('not computed')}',
          style: loadStyle.copyWith(color: t.amber),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      final Offset at = Offset(size.width - tp.width - 10, size.height - tp.height - 10);
      _knock(canvas, at & tp.size);
      tp.paint(canvas, at);
    }

    // A column a removed beam left on its own, ringed: the crossing still has
    // a column, and the beams that used to reach it are gone. Without the ring
    // the only way to know is to count the beams, which is exactly what a
    // drawing is supposed to save him.
    final Set<String> stranded = m.columnsMissingBeam;
    if (stranded.isNotEmpty) {
      final Paint ring = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = t.amber;
      for (final ColumnNode c in m.columns) {
        if (!stranded.contains(columnKeyOf(c.i, c.j))) continue;
        canvas.drawCircle(
          view.toScreen(Offset(c.xM, c.yM)),
          half + 4,
          ring,
        );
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

    // The axes, named the way every sheet in the set names them: the numbers
    // along X, the letters along Y, in bubbles at the end of each line. A tag
    // that says 'B2' is a place, and a place nobody can name is a place a man
    // describes with his finger.
    final TextStyle axisStyle = label.copyWith(
      fontSize: 10,
      color: t.text,
      fontWeight: FontWeight.w700,
    );
    // A bubble is never allowed off the sheet: the fit gives the chains their
    // room, and on a phone the letters have less margin than the numbers do, so
    // the position is pulled in until the whole circle is on the glass.
    Offset onSheet(Offset p) => Offset(
      p.dx.clamp(12.0, math.max(12.0, size.width - 12)),
      p.dy.clamp(12.0, math.max(12.0, size.height - 12)),
    );
    for (var i = 0; i < xs.length; i++) {
      final Offset at = onSheet(
        view.toScreen(Offset(xs[i], y1)) - const Offset(0, 1) * (out + 44),
      );
      _axisBubble(canvas, at, xAxisName(i), axisStyle);
    }
    for (var j = 0; j < ys.length; j++) {
      final Offset at = onSheet(
        view.toScreen(Offset(x0, ys[j])) - const Offset(1, 0) * (out + 44),
      );
      _axisBubble(canvas, at, yAxisName(j), axisStyle);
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
      // The sections last, on top: a callout drawn under a beam band is a
    // number the reader loses.
    _sections(canvas, size);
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
    _labelAlong(canvas, tp, at, a, knock: true);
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
    final (Offset ma0, Offset mb0) = _mitred(w);
    // The wall in the hand is drawn where the finger has taken it, so the drag
    // is the wall moving and not a number that changes when he lets go.
    final Offset shift = w.id == movingWallId ? movingWallDelta : Offset.zero;
    final Offset ma = ma0 + shift;
    final Offset mb = mb0 + shift;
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
          text: TextSpan(text: '${b.n}  ${b.text} ${unitOf('m')}', style: style),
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
  /// One axis, in a bubble: the drawing's own name for the line it stands on.
  void _axisBubble(Canvas canvas, Offset at, String name, TextStyle style) {
    final TextPainter tp = TextPainter(
      text: TextSpan(text: name, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final double r = math.max(tp.width, tp.height) / 2 + 5;
    // An axis name is a label like any other: it takes its place on the glass
    // and keeps the clearance rule, so a load number cannot be written over it.
    final Rect box = Rect.fromCircle(center: at, radius: r);
    if (!_free(box.inflate(_clear))) return;
    _taken.add(box);
    labelSink?.add(box);
    canvas.drawCircle(
      at,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..color = t.text.op(0.75),
    );
    tp.paint(canvas, at - Offset(tp.width / 2, tp.height / 2));
  }

  /// The paper under a number: the drawing's own ground, filled behind the text
  /// with a margin, so a line that runs through the label stops at its edge
  /// instead of crossing it. AutoCAD's text does this and a drawing that does
  /// not is read wrong at exactly the places it matters - a beam line through
  /// the middle of `525` makes it `5 5`.
  void _knock(Canvas canvas, Rect box) {
    canvas.drawRect(box.inflate(2), Paint()..color = t.bg);
  }

  /// Two numbers are never closer than this on the glass. A number touching
  /// another is a number nobody can read, and the answer is not to shrink them
  /// until they fit.
  static const double _clear = 4;

  bool _labelAlong(
    Canvas canvas,
    TextPainter tp,
    Offset at,
    double angle, {
    bool knock = false,
  }) {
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
    // The label is placed where the drawing asked for it, then moved until it
    // is wholly on the sheet and clear of everything already written. The
    // order is: where it belongs, then just below, just above, to the side.
    // None of them free is a label the sheet cannot hold, and a label the sheet
    // cannot hold is not written - not written over another number.
    Rect box2 = box;
    Offset at2 = at;
    for (final Offset try_ in <Offset>[
      Offset.zero,
      Offset(0, box.height + _clear * 2),
      Offset(0, -(box.height + _clear * 2)),
      Offset(box.width * 0.6, 0),
      Offset(-box.width * 0.6, 0),
    ]) {
      final Rect b = box.shift(try_);
      final double dx = b.left < 2
          ? 2 - b.left
          : (b.right > _sheet.width - 2 ? _sheet.width - 2 - b.right : 0);
      final double dy = b.top < 2
          ? 2 - b.top
          : (b.bottom > _sheet.height - 2 ? _sheet.height - 2 - b.bottom : 0);
      final Rect moved = b.shift(Offset(dx, dy));
      if (!_free(moved.inflate(_clear))) continue;
      box2 = moved;
      at2 = at + try_ + Offset(dx, dy);
      break;
    }
    if (box2 == box && !_free(box.inflate(_clear))) return false;
    _taken.add(box2);
    labelSink?.add(box2);
    if (knock) _knock(canvas, box2);
    if (box2 != box) {
      // A moved label is drawn where it was moved to, and it no longer needs
      // the rotation about its first position.
      canvas.save();
      canvas.translate(at2.dx, at2.dy);
      canvas.rotate(a);
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
      return true;
    }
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
      // Off the wall, not on it. The number used to be placed along the angle
      // itself, so on a wall lying close to east the bisector is the wall: the
      // 358.7 degrees of a nearly straight wall printed on top of its own line.
      // The step is perpendicular and tried on both sides; the arc still starts
      // at the wall's own end and reads the wall's own angle.
      final Offset perp = Offset(-math.sin(sweep), math.cos(sweep));
      final double lift = tp.height / 2 + 3;
      for (final double f in <double>[0.5, 0.32, 0.7]) {
        for (final double rad in <double>[r + 13, r + 26, r + 40]) {
          for (final double side in <double>[1, -1]) {
          final Offset cand = o +
              Offset(math.cos(sweep * f), math.sin(sweep * f)) * rad +
              perp * (lift * side);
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
    if (a == null) return;
    final Offset as = view.toScreen(a);
    canvas.drawCircle(as, 5, Paint()..color = t.green);
    final Offset? b = measureB;
    if (b == null) return;
    _drawMeasure(canvas, size, a, b);
  }

  /// Every measurement the project holds, drawn exactly like the live one, so
  /// a distance he took yesterday reads the same as one he is taking now.
  void _savedMeasures(Canvas canvas, Size size) {
    chipSink?.clear();
    for (final PlanMeasure m in measures) {
      _drawMeasure(canvas, size, m.a, m.b, saved: true);
    }
  }

  void _drawMeasure(Canvas canvas, Size size, Offset a, Offset b, {bool saved = false}) {
    final Offset as = view.toScreen(a);
    final Offset bs = view.toScreen(b);
    final Paint mark = Paint()
      ..color = t.green
      ..strokeWidth = 1.6;
    canvas.drawCircle(as, 5, Paint()..color = t.green);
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
        '${lengthText(len)} ${unitOf('m')} · ${angleText(segmentAngleDeg(a, b))}° · Δx ${lengthText(dx.abs())} · Δy ${lengthText(dy.abs())}';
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
    if (saved) chipSink?.add(r.outerRect);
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
    final Offset? a = anchor ?? dragFrom;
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
    if (h != null) _snapMark(canvas, cs, h.kind);
  }

  /// The mark that says what caught the point.
  ///
  /// The chip says it in his language, in a line of text under the finger; this
  /// says it at the point itself, where he is actually looking, and it says
  /// which one: a corner for square, a bar with a foot for a right angle, two
  /// bars for a matched length, a ring for the shape closing.
  void _snapMark(Canvas canvas, Offset at, SnapKind kind) {
    final Paint ink = Paint()
      ..color = t.blue
      ..strokeWidth = 1.8
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final Paint solid = Paint()..color = t.blue;
    switch (kind) {
      case SnapKind.free:
        return;
      case SnapKind.grid:
        canvas.drawLine(at + const Offset(-5, 0), at + const Offset(5, 0), ink);
        canvas.drawLine(at + const Offset(0, -5), at + const Offset(0, 5), ink);
      case SnapKind.diagonal:
        canvas.drawLine(at + const Offset(-5, 5), at + const Offset(5, -5), ink);
      case SnapKind.ortho:
        canvas.drawLine(at + const Offset(-6, 6), at + const Offset(6, 6), ink);
        canvas.drawLine(at + const Offset(6, 6), at + const Offset(6, -6), ink);
      case SnapKind.onWall:
        canvas.drawLine(at + const Offset(-8, 0), at + const Offset(8, 0), ink);
        canvas.drawCircle(at, 2.2, solid);
      case SnapKind.perpendicular:
        canvas.drawLine(at + const Offset(-7, 6), at + const Offset(7, 6), ink);
        canvas.drawLine(at + const Offset(0, 6), at + const Offset(0, -6), ink);
      case SnapKind.midpoint:
        canvas.drawPath(
          Path()
            ..moveTo(at.dx, at.dy - 6)
            ..lineTo(at.dx + 6, at.dy + 4)
            ..lineTo(at.dx - 6, at.dy + 4)
            ..close(),
          ink,
        );
      case SnapKind.endpoint:
        canvas.drawRect(Rect.fromCenter(center: at, width: 9, height: 9), ink);
      case SnapKind.close:
        canvas.drawCircle(at, 7, ink);
        canvas.drawCircle(at, 2.2, solid);
      case SnapKind.equalRun:
        canvas.drawLine(at + const Offset(-6, 1), at + const Offset(6, 1), ink);
        canvas.drawLine(at + const Offset(-6, 5), at + const Offset(6, 5), ink);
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
      '${lengthText((to - fixed).distance)} ${unitOf('m')}',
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
      '${m.toStringAsFixed(0)} ${unitOf('m')}',
      Offset(14 + px / 2, y - 9),
      label.copyWith(fontSize: 10, color: t.muted),
    );
  }

  /// The tool, under the finger.
  ///
  /// It is drawn last, over everything, because it is the thing that is about
  /// to happen and nothing on the sheet should be able to hide it. The hand
  /// draws a ring and nothing else: the sheet itself is what moves, and a
  /// glyph on it would read as a mark left behind.
  void _toolCursor(Canvas canvas, Size size) {
    final Offset? f = finger;
    if (f == null) return;
    final Offset at = snapAt ?? f;
    // The colour is the one each mode had before the enum learned its name:
    // the ruler, the cut, the copy and the angle never drew a cursor of their
    // own, and they still do not.
    final Color ink = switch (tool) {
      PlanTool.eraser => t.rose,
      PlanTool.hand => t.muted,
      PlanTool.none => t.muted,
      PlanTool.measure || PlanTool.cut || PlanTool.place || PlanTool.angle => t.muted,
      _ => t.blue,
    };
    final double r = tool == PlanTool.eraser ? 18 : 15;
    canvas.drawCircle(
      at,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = ink.op(0.9),
    );
    canvas.drawCircle(at, 1.8, Paint()..color = ink);
    final Paint pen = Paint()
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..color = ink.op(0.9);
    switch (tool) {
      case PlanTool.pen:
        // A cross: the point the wall starts from, said twice.
        canvas.drawLine(at + Offset(-r - 4, 0), at + Offset(-r + 1, 0), pen);
        canvas.drawLine(at + Offset(r - 1, 0), at + Offset(r + 4, 0), pen);
        canvas.drawLine(at + Offset(0, -r - 4), at + Offset(0, -r + 1), pen);
        canvas.drawLine(at + Offset(0, r - 1), at + Offset(0, r + 4), pen);
      case PlanTool.eraser:
        // The tip: a small square, the size of what one tap takes out.
        canvas.drawRect(Rect.fromCenter(center: at, width: 9, height: 9), pen);
      // The door and the chair drew the column's square before the enum named
      // them, and they draw it still: a mode added to the enum is a mode that
      // has to say what its cursor is.
      case PlanTool.column:
      case PlanTool.opening:
      case PlanTool.item:
        canvas.drawRect(Rect.fromCenter(center: at, width: 11, height: 11), pen);
      case PlanTool.beam:
        canvas.drawLine(at + const Offset(-8, 0), at + const Offset(8, 0), pen);
      // The modes that never drew a cursor of their own keep the bare arrow.
      case PlanTool.none:
      case PlanTool.measure:
      case PlanTool.cut:
      case PlanTool.place:
      case PlanTool.angle:
        // The bare sheet: an arrow, the thing a select tool looks like.
        canvas.drawLine(at + const Offset(0, 0), at + const Offset(0, 11), pen);
        canvas.drawLine(at + const Offset(0, 11), at + const Offset(4, 6), pen);
        canvas.drawLine(at + const Offset(0, 11), at + const Offset(-4, 6), pen);
      case PlanTool.hand:
        break;
    }
  }

  /// The words that have to arrive before he lifts his finger: what caught the
  /// point, the length and the angle it is at, and the two hints that only mean
  /// anything while the run is still being drawn.
  void _readout(Canvas canvas, Size size) {
    final Offset? a = anchor ?? dragFrom;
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
    lines.add(('${lengthText(len)} ${unitOf('m')} · ${angleText(segmentAngleDeg(a, c))}° · $word', t.blue));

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

    // The chip follows the finger, and it is never on the point he is drawing.
    //
    // Pinned in the corner, the number and the line were at two ends of the
    // glass and the eye travelled between them while the finger was still
    // deciding. On the point itself is worse: it covers the thing being drawn.
    // So it sits 20 px up and to the right of the finger, and near an edge it
    // turns over to the other side rather than leaving the sheet.
    final Offset? f = finger;
    const double gap = 20;
    var y = penArmed ? 46.0 : 14.0;
    for (final (String text, Color color) in lines) {
      final TextPainter tp = TextPainter(
        text: TextSpan(text: text, style: label.copyWith(fontSize: 12, color: color, fontWeight: FontWeight.w600)),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: math.min(size.width - 60, size.width * 0.45));
      final double w = tp.width + 16;
      final double h = tp.height + 8;
      double x = 14;
      double top = y;
      if (f != null) {
        // Up and to the right, unless that leaves the sheet.
        x = f.dx + gap;
        top = f.dy - gap - h;
        if (x + w > size.width - 8) x = f.dx - gap - w;
        if (top < 8) top = f.dy + gap;
        x = x.clamp(8.0, math.max(8.0, size.width - w - 8));
        top = top.clamp(8.0, math.max(8.0, size.height - h - 8));
      }
      final Rect box = Rect.fromLTWH(x, top, w, h);
      final RRect r = RRect.fromRectAndRadius(box, const Radius.circular(7));
      canvas.drawRRect(r, Paint()..color = t.surface.op(0.94));
      canvas.drawRRect(
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = color.op(0.55),
      );
      tp.paint(canvas, Offset(x + 8, top + 4));
      _readoutRect = _readoutRect == null ? box : _readoutRect!.expandToInclude(box);
      y = top + h + 6;
    }
  }

  @override
  bool shouldRepaint(PlanCanvasPainter old) =>
      old.view.pxPerM != view.pxPerM ||
      old.view.origin != view.origin ||
      old.source != source ||
      old.anchor != anchor ||
      old.cursor != cursor ||
      old.dragFrom != dragFrom ||
      old.hit?.kind != hit?.kind ||
      old.hit?.point != hit?.point ||
      old.penArmed != penArmed ||
      old.tool != tool ||
      old.finger != finger ||
      old.snapAt != snapAt ||
      old.showSections != showSections ||
      !mapEquals(old.sections, sections) ||
      old.selectedId != selectedId ||
      old.selectedItemId != selectedItemId ||
      old.showDimensions != showDimensions ||
      old.measureA != measureA ||
      old.measureB != measureB ||
      !listEquals(old.measures, measures) ||
      old.angleA != angleA ||
      old.angleB != angleB ||
      !setEquals(old.overlappingItems, overlappingItems) ||
      old.movingId != movingId ||
      old.moveTo != moveTo ||
      old.t != t;
}
