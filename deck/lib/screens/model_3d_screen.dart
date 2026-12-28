// The building in three dimensions: the page the drawing is read on.
//
// The model is the project's own, read through modelFor3D - the same spans, the
// same walls the plan holds, the same pads the footings module placed. A screen
// that took AppState.model as it is would draw a frame with no walls and look
// finished anyway.
//
// The layers are the reading, not the design: the walls are context in a
// structural view, so they open closed, and closing one is a statement about the
// picture only - the box stays in the model and the bill still counts it.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../engine/design/model/building_model.dart';
import '../engine/design/model/model_from_project.dart';
import '../l10n/l10n.dart';
import '../painters/building_3d.dart';
import '../state/app_state.dart';
import '../theme/text.dart';
import '../theme/tokens.dart';

class Model3DScreen extends StatefulWidget {
  const Model3DScreen({super.key});

  @override
  State<Model3DScreen> createState() => _Model3DScreenState();
}

class _Model3DScreenState extends State<Model3DScreen> {
  /// Where the page opens: 35 degrees round so two faces are in the picture and
  /// the depth reads, at the painter's own pitch. A view straight on is an
  /// elevation, and a beam behind a beam is one beam.
  static const double _openingYaw = 35 * math.pi / 180;

  double _yaw = _openingYaw;
  double _pitch = Building3DPainter.defaultPitch;
  B3Layers _layers = const B3Layers();

  Offset? _last;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final BuildingModel? model = modelFor3D(context.app.project);

    if (model == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            tr('the building needs its geometry before it can be drawn'),
            textAlign: TextAlign.center,
            style: ts(context, size: 13, color: t.muted),
          ),
        ),
      );
    }

    final List<B3Box> boxes = shownBy(buildBuildingBoxes(model), _layers);

    return Column(
      children: <Widget>[
        _bar(t),
        Expanded(
          child: GestureDetector(
            onPanStart: (DragStartDetails d) => _last = d.localPosition,
            onPanUpdate: (DragUpdateDetails d) {
              final Offset last = _last ?? d.localPosition;
              final Offset step = d.localPosition - last;
              _last = d.localPosition;
              setState(() {
                _yaw += step.dx * 0.01;
                _pitch = (_pitch + step.dy * 0.25).clamp(-60.0, 85.0);
              });
            },
            onPanEnd: (DragEndDetails d) => _last = null,
            child: CustomPaint(
              painter: Building3DPainter(
                boxes: painterOrder(boxes, _yaw, pitch: _pitch),
                ink: t.text,
                soft: t.muted,
                ground: t.surface,
                yaw: _yaw,
                pitch: _pitch,
                sitePolygon: model.siteGeometry?.outline,
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ],
    );
  }

  Widget _bar(AppTokens t) {
    Widget layer(String key, bool on, B3Layers next) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: FilterChip(
        label: Text(tr(key), style: ts(context, size: 11)),
        selected: on,
        onSelected: (bool _) => setState(() => _layers = next),
        visualDensity: VisualDensity.compact,
        selectedColor: t.blue.withValues(alpha: 0.25),
      ),
    );

    return Container(
      constraints: const BoxConstraints(minHeight: 46),
      decoration: BoxDecoration(
        color: t.surface,
        border: Border(bottom: BorderSide(color: t.border)),
      ),
      // Wrapped, not scrolled: five chips on a 360 px phone do not fit on one
      // line, and a chip that is off the edge is a layer he cannot reach.
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
        child: Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            Text(tr('3D model'), style: ts(context, size: 12, weight: FontWeight.w700)),
            layer('Slabs', _layers.slabs, _layers.copyWith(slabs: !_layers.slabs)),
            layer('Walls', _layers.walls, _layers.copyWith(walls: !_layers.walls)),
            layer('Beams', _layers.beams, _layers.copyWith(beams: !_layers.beams)),
            layer('Columns', _layers.columns, _layers.copyWith(columns: !_layers.columns)),
            layer('Footings', _layers.footings, _layers.copyWith(footings: !_layers.footings)),
          ],
        ),
      ),
    );
  }
}
