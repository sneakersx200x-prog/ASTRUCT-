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
import '../engine/design/model/footings_for_3d.dart';
import '../engine/design/model/model_from_project.dart';
import '../l10n/l10n.dart';
import '../painters/building_3d.dart';
import '../state/app_state.dart';
import '../theme/text.dart';
import '../theme/tokens.dart';
import '../widgets/bidi_text.dart';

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

  /// The element the man last tapped, by the key the model gives it. Null when
  /// he has tapped nothing, and the picture is then drawn with nothing washed.
  String? _selectedKey;

  /// The building this page draws, kept against the project's revision pair.
  ///
  /// This page is rebuilt on every frame of a rotation, and the model was built
  /// twice on each one: once for the frame, and once again with the pads on it.
  /// The building has not changed between two frames of a turn, so that was two
  /// constructions per frame for a picture nobody had edited. It is rebuilt when
  /// the project changes, on the same key the design cache uses, and not before.
  int _modelKey = -1;
  int _boxKey = -1;
  List<B3Box>? _boxes;
  BuildingModel? _base;
  PadsFor3D? _pads;
  BuildingModel? _model;

  void _keepModel(AppState app) {
    final int key = Object.hash(app.revision.value, app.valueRevision.value);
    if (key == _modelKey) return;
    _modelKey = key;
    final BuildingModel? base = modelFor3D(app.project);
    _base = base;
    if (base == null) {
      _pads = null;
      _model = null;
      return;
    }
    // The pads come from the state, computed off the UI thread: this call used
    // to run the whole footing design inside build - 5,952 ms of the frame on
    // the reference building. Null is "not yet", and the page says so with the
    // same sentence the assistant prints rather than drawing a building with
    // no pads under it.
    final PadsFor3D? pads = app.padsFor3D(base);
    _pads = pads;
    _model = pads == null
        ? base
        : (modelFor3D(app.project, footings: pads.pads) ?? base);
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    _keepModel(context.app);
    final BuildingModel? base = _base;

    if (base == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                tr('3D model'),
                textAlign: TextAlign.center,
                style: ts(context, size: 14, weight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                tr('the building needs its geometry before it can be drawn'),
                textAlign: TextAlign.center,
                style: ts(context, size: 13, color: t.muted),
              ),
              const SizedBox(height: 8),
              Text(
                tr('enter the spans and the floors on Project data, and the building appears here'),
                textAlign: TextAlign.center,
                style: ts(context, size: 12, color: t.muted),
              ),
            ],
          ),
        ),
      );
    }

    // The pads, from the soil numbers the project holds. A layer chip that
    // reads on over nothing is a claim about the picture, so the chip follows
    // what actually reached the model: no pad, no check mark.
    // Null while the pads are being computed off the UI thread: the solid is
    // drawn without them and the page says which half is still coming, in the
    // same sentence the assistant prints. A bar that showed "no pads" for a
    // building whose pads had not been designed yet would be the page claiming
    // a result it does not have.
    final PadsFor3D? pads = _pads ?? context.app.padsFor3D(base);
    final BuildingModel model = _model ?? base;

    // The boxes are the building, not the view: turning the camera does not
    // change one of them, and they were rebuilt on every frame of a turn.
    final int boxKey = Object.hash(_modelKey, _layers);
    if (boxKey != _boxKey || _boxes == null) {
      _boxKey = boxKey;
      _boxes = shownBy(buildBuildingBoxes(model), _layers);
    }
    final List<B3Box> boxes = _boxes!;

    return Column(
      children: <Widget>[
        if (pads == null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Text(
              tr(context.app.designFailed
                  ? 'the design stopped - the reason is in the log; open the '
                      'project again'
                  : 'computing the design - the answers arrive when it lands'),
              style: ts(context, size: 12, color: t.muted),
            ),
          )
        else
          _bar(t, pads),
        Expanded(
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints c) {
              final Building3DPainter painter = Building3DPainter(
                boxes: painterOrder(boxes, _yaw, pitch: _pitch),
                ink: t.text,
                soft: t.muted,
                ground: t.surface,
                yaw: _yaw,
                pitch: _pitch,
                sitePolygon: model.siteGeometry?.outline,
                selectedKey: _selectedKey,
              );
              return GestureDetector(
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
                // A tap reads the picture the same way the eye does: the painter
                // answers with the key of the element whose face is under the
                // finger, through the camera that drew it. A second tap on the
                // same element puts it down again - a highlight that cannot be
                // cleared is a highlight that is always there.
                onTapUp: (TapUpDetails d) {
                  final String? key = painter.keyAt(d.localPosition, c.biggest);
                  setState(() {
                    _selectedKey = key == _selectedKey ? null : key;
                  });
                },
                child: CustomPaint(
                  painter: painter,
                  child: const SizedBox.expand(),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  /// The reason the footings layer has nothing to draw, in the page's language.
  ///
  /// The chip said `Footings · not computed` and stopped there: a closed control
  /// with no reason sends the reader to the code, and a picture with no pads
  /// looked like a building with no footings. The key and its values travel
  /// with the refusal, so this translates instead of printing the engine's
  /// English on an Arabic page.
  /// The first clause of a refusal, with its clause number if it carries one.
  ///
  /// A reason reads as a wall on a 360 px phone: the sentence a reader needs is
  /// before the first colon, and the arithmetic behind it is what the row above
  /// the picture is not for. The clause number travels with the headline
  /// because it is the one thing that sends the reader to the page.
  String _headline(String said, String key) {
    // The clause number is read off the key, not off the translated sentence:
    // an Arabic sentence writes the clause in its own words and the number
    // would be lost, and the number is the one thing that sends a reader to the
    // page.
    final RegExpMatch? clause = RegExp(r'cl [0-9]+(-[0-9]+)+').firstMatch(key);
    final int colon = said.indexOf(':');
    final String head = colon < 0 ? said.trim() : said.substring(0, colon).trim();
    return clause == null ? head : '$head · ${clause.group(0)}';
  }

  String _whyNoFootings(PadsFor3D pads) {
    final String? key = pads.refusalKey;
    if (key != null) {
      final String said =
          pads.refusalArgs.isEmpty ? tr(key) : trf(key, pads.refusalArgs);
      final int more = pads.refusalCount - 1;
      final String headline = _headline(said, key);
      return more > 0 ? '$headline · +$more' : headline;
    }
    final String? said = pads.whyNot;
    if (said == null) return tr('the footings are not computed');
    // A sentence the engine built itself: it has no key to translate, and
    // printing it is better than printing nothing at all.
    return said;
  }

  Widget _bar(AppTokens t, PadsFor3D pads) {
    final bool hasFootings = pads.draws;
    Widget layer(String key, bool on, B3Layers next, {bool present = true}) =>
        Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: FilterChip(
        // A chip that is greyed out and says nothing is the same defect as a
        // bare dash in a table: the reader sees a closed control and has to
        // open the code to learn why. The chip carries its reason.
        label: Text(
          present ? tr(key) : '${tr(key)} · ${tr('not computed')}',
          style: ts(context, size: 11),
        ),
        selected: present && on,
        onSelected:
            present ? (bool _) => setState(() => _layers = next) : null,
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
      // The title is the page's name, not a chip: it sits above the chips, at
      // the edge, so it can never be read as a layer and never wraps into the
      // row as a fourth control.
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
            child: Text(
              tr('3D model'),
              style: ts(context, size: 12, weight: FontWeight.w700),
            ),
          ),
          SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                layer('Slabs', _layers.slabs, _layers.copyWith(slabs: !_layers.slabs)),
                layer('Walls', _layers.walls, _layers.copyWith(walls: !_layers.walls)),
                layer('Beams', _layers.beams, _layers.copyWith(beams: !_layers.beams)),
                layer('Columns', _layers.columns, _layers.copyWith(columns: !_layers.columns)),
                layer('Footings', _layers.footings, _layers.copyWith(footings: !_layers.footings),
                    present: hasFootings),
              ],
            ),
          ),
          // Why the footings layer is off, in the page's own words. A chip
          // that says "not computed" and stops is a control that tells the
          // reader something is missing and not what, which is the same defect
          // as a refusal printed with its slots in it.
          if (!hasFootings)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
              child: BidiText(
                _whyNoFootings(pads),
                style: ts(context, size: 11, color: t.amber),
              ),
            ),
        ],
      ),
    );
  }
}
