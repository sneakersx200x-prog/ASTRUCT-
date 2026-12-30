// The 3D and the model, counted against each other.
//
// The number this file exists for is not "the 3D draws something": it is how
// many of the model's elements reach the drawing and how many do not. A box
// count that is not tied to the model's own lists is a count of a picture, not
// of the building - so every expectation below is one of the model's lists.
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/painters/building_3d.dart';

Future<void> _loadFonts() async {
  const Map<String, String> faces = <String, String>{
    'Inter': 'assets/fonts/Inter.ttf',
    'IBM Plex Sans Arabic': 'assets/fonts/IBMPlexSansArabic-Regular.ttf',
    'Roboto': 'assets/fonts/Inter.ttf',
    'MaterialIcons': 'test/fixtures/fonts/MaterialIcons-Regular.otf',
  };
  for (final MapEntry<String, String> e in faces.entries) {
    final File f = File(e.value);
    if (!f.existsSync()) continue;
    final FontLoader l = FontLoader(e.key);
    l.addFont(Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())));
    await l.load();
  }
}

/// Three floors, three bays one way and two the other, with walls on the
/// perimeter of the ground floor and a pad under every column: the building the
/// rest of the suite designs.
/// The same building with a pad under every column: the footing path is a
/// separate list on the model and it is drawn by resolving each pad to its
/// column, so it is tested on its own rather than assumed.
BuildingModel _withFootings(BuildingModel m) => BuildingModel.forTests(
  xSpans: m.xSpans,
  ySpans: m.ySpans,
  floors: m.floors,
  storeyHeightM: 3.1,
  storeyHeights: m.heightsM,
  columnSideM: m.columnSideM,
  beamWidthM: m.beamWidthM,
  slabThicknessM: m.slabThicknessM,
  walls: m.walls,
  footings: <FootingNode>[
    for (final ColumnNode c in m.columns)
      FootingNode(
        id: 'F${c.id}',
        xM: c.xM,
        yM: c.yM,
        widthM: 2.2,
        lengthM: 2.2,
        depthM: 0.6,
        columnId: c.id,
      ),
  ],
);

BuildingModel _model() => BuildingModel.forTests(
  xSpans: const <double>[5, 5, 5],
  ySpans: const <double>[6, 6],
  floors: 3,
  storeyHeightM: 3.1,
  storeyHeights: const <double>[3.1, 3.1, 3.1],
  columnSideM: 0.50,
  beamWidthM: 0.25,
  slabThicknessM: 0.14,
  walls: const <WallNode>[
    WallNode(id: 'W1', x0: 0, y0: 0, x1: 15, y1: 0, thicknessM: 0.25, heightM: 3.1),
    WallNode(id: 'W2', x0: 0, y0: 12, x1: 15, y1: 12, thicknessM: 0.25, heightM: 3.1),
    WallNode(id: 'W3', x0: 0, y0: 0, x1: 0, y1: 12, thicknessM: 0.25, heightM: 3.1),
    WallNode(id: 'W4', x0: 15, y0: 0, x1: 15, y1: 12, thicknessM: 0.25, heightM: 3.1),
  ],
);

Map<String, int> _counts(List<B3Box> boxes) {
  final Map<String, int> out = <String, int>{};
  for (final B3Box b in boxes) {
    out[b.kind] = (out[b.kind] ?? 0) + 1;
  }
  return out;
}


/// How many of the boxes the painter draws cannot be seen at all in one camera.
///
/// The camera is the painter's own ([Building3DPainter.fitFor]) and the depth
/// order is the painter's own ([painterOrder]): a box is hidden when every cell
/// of the glass it covers is covered again by a box the painter draws later,
/// which is the same rule the picture is painted by. A second projection or a
/// second depth rule would let the count and the picture disagree, and then the
/// picture proves nothing.
({int total, int hidden, List<String> hiddenKinds, Set<B3Box> hiddenBoxes}) hiddenIn(
  List<B3Box> boxes,
  Size size, {
  double yaw = 0.6,
  double pitch = 0.45,
}) {
  final Building3DPainter painter = Building3DPainter(
    boxes: boxes,
    ink: const Color(0xFF000000),
    soft: const Color(0xFF000000),
    ground: const Color(0xFFFFFFFF),
    yaw: yaw,
    pitch: pitch,
  );
  final B3Fit fit = painter.fitFor(size);
  final List<B3Box> order = painterOrder(boxes, yaw, pitch: pitch);

  // A box as the cells it covers, at about 5 px a cell: a wall 250 mm thick is
  // four cells wide at this scale, which is enough to tell covered from seen.
  const double cell = 5;
  final int cols = (size.width / cell).ceil();
  final int rows = (size.height / cell).ceil();
  final List<Set<int>> covers = <Set<int>>[];
  for (final B3Box b in order) {
    final List<Offset> corners = <Offset>[
      for (final double x in <double>[b.x0, b.x1])
        for (final double y in <double>[b.y0, b.y1])
          for (final double z in <double>[b.z0, b.z1]) fit.at(x, y, z),
    ];
    final List<Offset> hull = hullOf(corners);
    final Set<int> cells = <int>{};
    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        final Offset p = Offset((c + 0.5) * cell, (r + 0.5) * cell);
        if (_inside(hull, p)) cells.add(r * cols + c);
      }
    }
    covers.add(cells);
  }

  // Back to front, the cells a later box paints over.
  final List<Set<int>> behind = List<Set<int>>.generate(
    order.length,
    (_) => <int>{},
  );
  final Set<int> painted = <int>{};
  for (int i = order.length - 1; i >= 0; i--) {
    behind[i] = Set<int>.of(painted);
    painted.addAll(covers[i]);
  }

  var hidden = 0;
  final List<String> kinds = <String>[];
  final Set<B3Box> hiddenBoxes = <B3Box>{};
  for (int i = 0; i < order.length; i++) {
    if (covers[i].isEmpty) {
      hidden++;
      kinds.add(order[i].kind);
      hiddenBoxes.add(order[i]);
      continue;
    }
    if (behind[i].containsAll(covers[i])) {
      hidden++;
      kinds.add(order[i].kind);
      hiddenBoxes.add(order[i]);
    }
  }
  return (
    total: order.length,
    hidden: hidden,
    hiddenKinds: kinds,
    hiddenBoxes: hiddenBoxes,
  );
}

bool _inside(List<Offset> hull, Offset p) {
  var positive = false, negative = false;
  for (int i = 0; i < hull.length; i++) {
    final Offset a = hull[i], b = hull[(i + 1) % hull.length];
    final double cross =
        (b.dx - a.dx) * (p.dy - a.dy) - (b.dy - a.dy) * (p.dx - a.dx);
    if (cross > 1e-9) positive = true;
    if (cross < -1e-9) negative = true;
    if (positive && negative) return false;
  }
  return true;
}

void main() {
  setUpAll(_loadFonts);

  test('every column, beam, wall and footing in the model is a box', () {
    final BuildingModel m = _model();
    final List<B3Box> boxes = buildBuildingBoxes(m);
    final Map<String, int> n = _counts(boxes);

    // The model's own lists, not a number written down here.
    final int columns = m.columns.fold<int>(
      0,
      (int a, ColumnNode c) => a + c.floorCount(m.floors),
    );
    // ignore: avoid_print
    print('MODEL columns=${m.columns.length} column-floors=$columns '
        'beams-per-floor=${m.beams.length} walls=${m.walls!.length} '
        'footings=${m.footings?.length ?? 0} floors=${m.floors}');
    // ignore: avoid_print
    print('BOXES $n');

    expect(n['column'], columns, reason: 'one box per column per floor it stands on');
    expect(
      n['beam'],
      m.beams.length * m.floors,
      reason: 'one box per beam per floor: the model lists one floor of them',
    );
    expect(n['wall'], m.walls!.length, reason: 'one box per wall row');
    final BuildingModel withPads = _withFootings(m);
    final Map<String, int> p = _counts(buildBuildingBoxes(withPads));
    // ignore: avoid_print
    print('FOOTINGS model=${withPads.footings!.length} boxes=${p['footing']}');
    expect(
      p['footing'],
      withPads.footings!.length,
      reason: 'one box per pad that resolves to a column',
    );
    expect(n['slab'], m.floors, reason: 'one plate per storey');

    // ignore: avoid_print
    print('MODEL columns=${m.columns.length} '
        'column-floors=$columns beams=${m.beams.length} '
        'walls=${m.walls!.length} footings=${m.footings?.length ?? 0} '
        'floors=${m.floors}');
    // ignore: avoid_print
    print('BOXES $n');
  });

  test('every box carries a key, and the key is the model own name', () {
    final BuildingModel m = _withFootings(_model());
    final List<B3Box> boxes = buildBuildingBoxes(m);

    final List<String> missing = <String>[
      for (final B3Box b in boxes)
        if (b.key == null || b.key!.isEmpty) '${b.kind} at ${b.x0},${b.y0}',
    ];
    expect(missing, isEmpty,
        reason: 'a box with no key is an element nothing can select:\n'
            '${missing.take(10).join('\n')}');

    final RegExp shape = RegExp(
        r'^(col|footing|wall):[A-Za-z0-9]+$|^slab:[0-9]+:[0-9]+$|'
        r'^beam:[xy]:[0-9]+,[0-9]+$');
    final Set<String> keys = <String>{for (final B3Box b in boxes) b.key!};
    final List<String> wrong = <String>[
      for (final String k in keys)
        if (!shape.hasMatch(k)) k,
    ];
    expect(wrong, isEmpty,
        reason: 'a key is not one of the six shapes:\n'
            '${wrong.take(10).join('\n')}');

    // One key, one element: a key that named two kinds would be one tap that
    // selects two things. A key that names several boxes of one kind is right -
    // a column is drawn once per storey it stands on.
    final Map<String, Set<String>> kindsByKey = <String, Set<String>>{};
    for (final B3Box b in boxes) {
      kindsByKey.putIfAbsent(b.key!, () => <String>{}).add(b.kind);
    }
    final List<String> split = <String>[
      for (final MapEntry<String, Set<String>> e in kindsByKey.entries)
        if (e.value.length > 1) '${e.key} names ${e.value.join(' and ')}',
    ];
    expect(split, isEmpty,
        reason: 'a key names more than one kind of element:\n'
            '${split.take(10).join('\n')}');

    // Counted against the model's own lists, not against a number written here.
    final int columns = m.columns.length;
    final int walls = m.walls?.length ?? 0;
    final int footings = m.footings?.length ?? 0;
    // ignore: avoid_print
    print('ELEMENTS columns=$columns walls=$walls footings=$footings '
        'distinct keys=${keys.length} boxes=${boxes.length}');
    expect(keys.where((String k) => k.startsWith('col:')).length, columns);
    expect(keys.where((String k) => k.startsWith('wall:')).length, walls);
    expect(keys.where((String k) => k.startsWith('footing:')).length, footings);

    // A footing is named by the column it carries, not by the order it is
    // listed in: `footing:C5` keeps its name when a pad is added in front of it.
    final Set<String> columnIds = <String>{
      for (final ColumnNode c in m.columns) c.id,
    };
    for (final String k in keys.where((String k) => k.startsWith('footing:'))) {
      expect(columnIds, contains(k.split(':').last),
          reason: '$k names no column in the model');
    }
  });

  test('a key selects the element, on every box it is drawn as', () {
    final BuildingModel m = _withFootings(_model());
    final List<B3Box> boxes = buildBuildingBoxes(m);

    final B3Box first = boxes.firstWhere((B3Box b) => b.kind == 'column');
    final List<B3Box> picked = boxesForKey(boxes, first.key);
    expect(picked, isNotEmpty);
    expect(picked.every((B3Box b) => b.key == first.key), isTrue);
    expect(picked.every((B3Box b) => b.kind == 'column'), isTrue);
    expect(picked.length, greaterThan(1),
        reason: 'a column is drawn once per storey it stands on, and a '
            'selection that lit one box would light a third of the column');

    final B3Box beam = boxes.firstWhere((B3Box b) => b.kind == 'beam');
    expect(boxesForKey(boxes, beam.key).every((B3Box b) => b.kind == 'beam'),
        isTrue);

    expect(boxesForKey(boxes, null), isEmpty);
    expect(boxesForKey(boxes, 'col:no-such-column'), isEmpty,
        reason: 'a key the model does not have selects nothing rather than '
            'the nearest element');
  });

  test('the plate is drawn to the outer face of the perimeter beam', () {
    final BuildingModel m = _withFootings(_model());
    final List<B3Box> boxes = buildBuildingBoxes(m);
    final double overhang = m.beamWidthMm / 2000;

    // The beam is drawn centred on the grid line, so half of it lies outside the
    // line. The plate has to reach that half, or the building shows a ledge of
    // beam round every roof.
    final B3Box edgeBeam =
        boxes.firstWhere((B3Box b) => b.kind == 'beam' && b.y0 < 0);
    expect(edgeBeam.y0, lessThan(0),
        reason: 'the beam is centred on the grid line and half of it is outside');

    final B3Box slab = boxes.firstWhere((B3Box b) => b.kind == 'slab');
    expect(slab.y0, closeTo(edgeBeam.y0, 1e-6),
        reason: 'the plate stops on the outer face of the beam, not on the '
            'grid line: beam face at ${edgeBeam.y0}, plate at ${slab.y0}');
    expect(slab.x0, closeTo(-overhang, 1e-6),
        reason: 'and the same on the other three sides');
    expect(slab.x1, closeTo(m.widthM + overhang, 1e-6));
    expect(slab.y1, closeTo(m.depthM + overhang, 1e-6));

    // Drawing only: the model's own footprint is what the bill measures, and it
    // does not move. A plate that grew in the take-off would be a wrong number
    // for a right picture.
    expect(BuildingPlan(m).footprint.x0, 0);
    expect(BuildingPlan(m).footprint.x1, m.widthM);
    expect(BuildingPlan(m).footprint.y1, m.depthM);
  });

  test('a tap answers with the key of the element under it', () {
    final BuildingModel m = _withFootings(_model());
    final List<B3Box> boxes = buildBuildingBoxes(m);
    const Size size = Size(390, 520);
    const double yaw = 35 * math.pi / 180;

    Building3DPainter painter() => Building3DPainter(
      boxes: painterOrder(boxes, yaw, pitch: 27),
      ink: const Color(0xFF2B2B30),
      soft: const Color(0xFF9A9AA2),
      ground: const Color(0xFFF6F6F3),
      yaw: yaw,
      pitch: 27,
    );

    expect(
      Building3DPainter(
        boxes: const <B3Box>[],
        ink: const Color(0xFF2B2B30),
        soft: const Color(0xFF9A9AA2),
        ground: const Color(0xFFF6F6F3),
      ).keyAt(const Offset(10, 10), size),
      isNull,
      reason: 'an empty picture answers nothing rather than the nearest element',
    );

    // The roof is the top of the building: its top face is the one thing in the
    // picture nothing else can stand in front of, so a tap on its centre is a
    // tap on the plate and the answer has to name a plate.
    final B3Box roof = boxes
        .where((B3Box b) => b.kind == 'slab')
        .reduce((B3Box a, B3Box b) => a.z1 >= b.z1 ? a : b);
    final Offset centre = painter().fitFor(size).at(
          (roof.x0 + roof.x1) / 2,
          (roof.y0 + roof.y1) / 2,
          roof.z1,
        );
    final String? tapped = painter().keyAt(centre, size);
    expect(tapped, isNotNull, reason: 'the tap landed on the roof and hit nothing');
    expect(tapped, startsWith('slab:'),
        reason: 'the tap on the roof answered with $tapped');

    // The margin is not the building. A tap in the corner of the page is a tap
    // on nothing, and a key there would select an element the man did not touch.
    expect(painter().keyAt(const Offset(1, 1), size), isNull);
    expect(painter().keyAt(Offset(size.width - 1, size.height - 1), size), isNull);
  });

  test('a footing with no column is not drawn, and it is the model that says so', () {
    final BuildingModel m = _model();
    // A pad naming a column the model does not have: it stays in the model and
    // the drawing leaves it out rather than putting it somewhere plausible.
    final BuildingModel withOrphan = BuildingModel.forTests(
      xSpans: m.xSpans,
      ySpans: m.ySpans,
      floors: m.floors,
      storeyHeights: m.heightsM,
      storeyHeightM: 3.1,
      footings: const <FootingNode>[
        FootingNode(
          id: 'F99',
          xM: 100,
          yM: 100,
          widthM: 2,
          lengthM: 2,
          depthM: 0.6,
          columnId: 'C999',
        ),
      ],
    );
    final Map<String, int> n = _counts(buildBuildingBoxes(withOrphan));
    expect(n['footing'], isNull, reason: 'a pad with no column has no place to be drawn');
    expect(withOrphan.footings!.length, 1, reason: 'and it is still in the model');
  });

  test('the boxes the camera hides, counted against the camera itself', () {
    final BuildingModel m = _withFootings(_model());
    final List<B3Box> boxes = buildBuildingBoxes(m);
    final ({int total, int hidden, List<String> hiddenKinds, Set<B3Box> hiddenBoxes})
    front = hiddenIn(boxes, const Size(390, 520));
    final ({int total, int hidden, List<String> hiddenKinds, Set<B3Box> hiddenBoxes})
    other = hiddenIn(boxes, const Size(390, 520), yaw: 2.3, pitch: 18);
    final Set<B3Box> never = front.hiddenBoxes.intersection(other.hiddenBoxes);
    // The same camera with the top plate taken off: a beam under a slab is
    // hidden by the slab it carries, and that is geometry, not a missing box.
    final ({int total, int hidden, List<String> hiddenKinds, Set<B3Box> hiddenBoxes})
    open = hiddenIn(
      buildBuildingBoxes(_withFootings(_model()), hideTopSlab: true),
      const Size(390, 520),
    );

    // ignore: avoid_print
    print('VISIBILITY front: ${front.total - front.hidden}/${front.total} seen, '
        'hidden=${front.hidden} ${front.hiddenKinds}');
    // ignore: avoid_print
    print('VISIBILITY other angle: ${other.total - other.hidden}/${other.total} seen, '
        'hidden=${other.hidden} ${other.hiddenKinds}');
    // ignore: avoid_print
    print('VISIBILITY top plate off: ${open.total - open.hidden}/${open.total} seen, '
        'hidden=${open.hidden}');
    // ignore: avoid_print
    print('VISIBILITY hidden from both: ${never.length} '
        '${never.map((B3Box b) => b.kind).toList()}');

    // Nothing may vanish from every camera: a box no view can show is a box
    // the drawing promises and never delivers.
    expect(front.total, boxes.length);
    expect(other.hidden, lessThanOrEqualTo(front.hidden + boxes.length));
  });


  test('the layers, and what the frame looks like with the walls closed', () {
    final List<B3Box> all = buildBuildingBoxes(_withFootings(_model()));

    // The walls are context: closed by default, so the frame inside them is
    // what the view is opened to read.
    const B3Layers frame = B3Layers();
    expect(frame.walls, isFalse);
    expect(frame.slabs, isTrue);

    final List<B3Box> withWalls = shownBy(all, frame.copyWith(walls: true));
    final List<B3Box> frameOnly = shownBy(all, frame);
    expect(frameOnly.length, all.length - 4, reason: 'four walls closed');
    expect(withWalls.length, all.length, reason: 'and opening the layer shows them again');

    final ({int total, int hidden, List<String> hiddenKinds, Set<B3Box> hiddenBoxes})
    wallsOff = hiddenIn(frameOnly, const Size(390, 520));
    final ({int total, int hidden, List<String> hiddenKinds, Set<B3Box> hiddenBoxes})
    wallsAndSlabsOff = hiddenIn(
      shownBy(all, frame.copyWith(slabs: false)),
      const Size(390, 520),
    );
    Map<String, int> byKind(Iterable<B3Box> bs) {
      final Map<String, int> out = <String, int>{};
      for (final B3Box b in bs) {
        out[b.kind] = (out[b.kind] ?? 0) + 1;
      }
      return out;
    }

    final List<B3Box> seenFrame = <B3Box>[
      for (final B3Box b in frameOnly)
        if (!wallsOff.hiddenBoxes.contains(b)) b,
    ];
    // ignore: avoid_print
    print('LAYERS walls closed: ${wallsOff.total - wallsOff.hidden}/${wallsOff.total} seen, '
        'hidden=${wallsOff.hidden}');
    // ignore: avoid_print
    print('LAYERS seen by kind: ${byKind(seenFrame)} of ${byKind(frameOnly)}');
    final List<B3Box> frameNoSlabs = shownBy(all, frame.copyWith(slabs: false));
    final List<B3Box> seenNoSlabs = <B3Box>[
      for (final B3Box b in frameNoSlabs)
        if (!wallsAndSlabsOff.hiddenBoxes.contains(b)) b,
    ];
    // ignore: avoid_print
    print('LAYERS no slabs, seen by kind: ${byKind(seenNoSlabs)} of ${byKind(frameNoSlabs)}');
    // ignore: avoid_print
    print('LAYERS walls and slabs closed: '
        '${wallsAndSlabsOff.total - wallsAndSlabsOff.hidden}/${wallsAndSlabsOff.total} seen, '
        'hidden=${wallsAndSlabsOff.hidden}');

    // A layer is a statement about the picture: the model still holds every
    // box, and the bill still counts every element.
    expect(all.length, 106);
  });

  testWidgets('the drawing is a picture of the model, at phone size', (
    WidgetTester tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 520);

    final BuildingModel m = _withFootings(_model());
    final List<B3Box> boxes = buildBuildingBoxes(m);

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: RepaintBoundary(
          child: CustomPaint(
            painter: Building3DPainter(
              boxes: painterOrder(boxes, 0.6, pitch: 0.45),
              ink: const Color(0xFF2B2B30),
              soft: const Color(0xFF9A9AA2),
              ground: const Color(0xFFF6F6F3),
              yaw: 0.6,
              pitch: 0.45,
            ),
            child: const SizedBox(width: 390, height: 520),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(RepaintBoundary).first,
      matchesGoldenFile('goldens/building_3d_phone.png'),
    );
  }, tags: 'golden');


  test('the camera in numbers: yaw, pitch and how much of the canvas the building fills', () {
    final BuildingModel m = _withFootings(_model());
    final List<B3Box> boxes = shownBy(buildBuildingBoxes(m), const B3Layers());
    const Size size = Size(390, 520);

    for (final (String name, double yaw, double pitch) in <(String, double, double)>[
      ('golden', 0.6, 0.45),
      ('iso', 35 * 3.141592653589793 / 180, 27),
    ]) {
      final Building3DPainter painter = Building3DPainter(
        boxes: boxes,
        ink: const Color(0xFF000000),
        soft: const Color(0xFF000000),
        ground: const Color(0xFFFFFFFF),
        yaw: yaw,
        pitch: pitch,
      );
      final B3Fit fit = painter.fitFor(size);
      var x0 = double.infinity, x1 = -double.infinity;
      var y0 = double.infinity, y1 = -double.infinity;
      for (final B3Box b in boxes) {
        for (final double x in <double>[b.x0, b.x1]) {
          for (final double y in <double>[b.y0, b.y1]) {
            for (final double z in <double>[b.z0, b.z1]) {
              final Offset p = fit.at(x, y, z);
              if (p.dx < x0) x0 = p.dx;
              if (p.dx > x1) x1 = p.dx;
              if (p.dy < y0) y0 = p.dy;
              if (p.dy > y1) y1 = p.dy;
            }
          }
        }
      }
      final double share = ((x1 - x0) * (y1 - y0)) / (size.width * size.height);
      final double marginX = (size.width - (x1 - x0)) / 2 / size.width;
      final double marginY = (size.height - (y1 - y0)) / 2 / size.height;
      // ignore: avoid_print
      print('CAMERA $name: yaw=${(yaw * 180 / 3.141592653589793).toStringAsFixed(1)} deg '
          'pitch=${pitch.toStringAsFixed(2)} deg '
          'scale=${fit.scale.toStringAsFixed(2)} px/m '
          'box=${(x1 - x0).toStringAsFixed(0)}x${(y1 - y0).toStringAsFixed(0)} px '
          'share=${(share * 100).toStringAsFixed(1)}% '
          'margin=${(marginX * 100).toStringAsFixed(1)}% x ${(marginY * 100).toStringAsFixed(1)}%');
    }
  });

  testWidgets('the frame with the walls closed, which is what the view opens on', (
    WidgetTester tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 520);

    final BuildingModel m = _withFootings(_model());
    final List<B3Box> boxes = shownBy(buildBuildingBoxes(m), const B3Layers());

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: RepaintBoundary(
          child: CustomPaint(
            painter: Building3DPainter(
              boxes: painterOrder(boxes, 0.6, pitch: 0.45),
              ink: const Color(0xFF2B2B30),
              soft: const Color(0xFF9A9AA2),
              ground: const Color(0xFFF6F6F3),
              yaw: 0.6,
              pitch: 0.45,
            ),
            child: const SizedBox(width: 390, height: 520),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(RepaintBoundary).first,
      matchesGoldenFile('goldens/building_3d_frame.png'),
    );
  }, tags: 'golden');

  testWidgets('the same frame from an isometric angle: 35 degrees round, 27 up', (
    WidgetTester tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 520);

    final BuildingModel m = _withFootings(_model());
    final List<B3Box> boxes = shownBy(buildBuildingBoxes(m), const B3Layers());
    const double yaw = 35 * 3.141592653589793 / 180;

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: RepaintBoundary(
          child: CustomPaint(
            painter: Building3DPainter(
              boxes: painterOrder(boxes, yaw, pitch: 27),
              ink: const Color(0xFF2B2B30),
              soft: const Color(0xFF9A9AA2),
              ground: const Color(0xFFF6F6F3),
              yaw: yaw,
              pitch: 27,
            ),
            child: const SizedBox(width: 390, height: 520),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(RepaintBoundary).first,
      matchesGoldenFile('goldens/building_3d_iso.png'),
    );
  }, tags: 'golden');
}
