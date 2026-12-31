import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/plan_editor/plan_canvas.dart';
import 'package:astruct/plan_editor/plan_source.dart';
import 'package:astruct/theme/app_theme.dart';

List<Map<String, dynamic>> _rows() => <Map<String, dynamic>>[
  <String, dynamic>{
    'id': 'W1', 'x0': 1.0, 'y0': 1.0, 'x1': 4.0, 'y1': 1.0,
    't': 200, 'h': 3000, 'level': 0,
  },
];

void main() {
  test('a copy keeps the wall and lands where the finger is', () {
    final Map<String, dynamic>? copy =
        wallCopyRow(_rows(), 'W1', const Offset(2.5, 4.0));
    expect(copy, isNotNull);
    expect(copy!['id'], 'W2');
    // Same length, same angle, same section, same storey: it is the same wall.
    final double len = ((copy['x1'] as double) - (copy['x0'] as double)).abs();
    expect(len, closeTo(3.0, 1e-9));
    expect(copy['y0'], closeTo(4.0, 1e-9));
    expect(copy['y1'], closeTo(4.0, 1e-9));
    expect(copy['t'], 200);
    expect(copy['h'], 3000);
    // Its middle is where the finger was.
    expect(((copy['x0'] as double) + (copy['x1'] as double)) / 2, closeTo(2.5, 1e-9));
  });

  test('a copy of a wall with no thickness carries no thickness either', () {
    final List<Map<String, dynamic>> rows = <Map<String, dynamic>>[
      <String, dynamic>{'id': 'W1', 'x0': 0.0, 'y0': 0.0, 'x1': 3.0, 'y1': 0.0},
    ];
    final Map<String, dynamic> copy = wallCopyRow(rows, 'W1', const Offset(0, 2))!;
    expect(copy.containsKey('t'), isFalse,
        reason: 'the copy invented a thickness the source never had');
    expect(copy.containsKey('h'), isFalse);
  });

  test('a wall that is not there copies nothing', () {
    expect(wallCopyRow(_rows(), 'W9', Offset.zero), isNull);
  });

  testWidgets('a tap while a copy is in the hand says where it goes', (
    WidgetTester tester,
  ) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 640);
    addTearDown(tester.view.reset);
    Offset? placed;
    bool drawn = false;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
      home: Scaffold(
        body: PlanCanvas(
          source: const PlanSource(
            walls: <PlanWall>[],
            openings: <PlanOpening>[],
            hanging: <PlanHanging>[],
          ),
          label: const TextStyle(),
          placeMode: true,
          onPlaceTap: (Offset at) => placed = at,
          onWallDrawn: (Offset a, Offset b) => drawn = true,
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getRect(find.byType(PlanCanvas)).center);
    await tester.pumpAndSettle();
    expect(placed, isNotNull, reason: 'the tap did not say where the copy goes');
    expect(drawn, isFalse, reason: 'the tap drew a wall behind the copy');
  });
}
