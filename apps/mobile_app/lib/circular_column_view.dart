// The circular column on screen: the type inside the columns module.
//
// The engine (lib/circular_column.dart) answers with the twelve directions and
// the checks; this draws them and nothing else. Every number on the surface is
// the engine's - a value it could not compute prints as a dash and its check
// says not computed, so a reader never sees a blank where a number should be
// and never sees a number the engine did not produce.

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'app_state.dart';
import 'circular_column.dart';
import 'design/tokens.dart';
import 'l10n.dart';
import 'number_input.dart';

class CircularColumnView extends StatefulWidget {
  const CircularColumnView({
    super.key,
    this.seedDiameterMm,
    this.seedPuKn,
    this.seedMxKnm,
    this.seedMyKnm,
    this.onState,
  });

  /// The state the section's own checks come to, told to the sheet that holds
  /// it: the badge at the top of the screen is the element's verdict, and a
  /// badge that disagreed with the line under it is a screen nobody can trust.
  final ValueChanged<CircularState>? onState;

  /// The load of the governing rectangular column, so the round section opens on
  /// the same demand the rest of the screen is showing. Editable, like every
  /// other field here.
  final double? seedDiameterMm;
  final double? seedPuKn;
  final double? seedMxKnm;
  final double? seedMyKnm;

  @override
  State<CircularColumnView> createState() => _CircularColumnViewState();
}

class _CircularColumnViewState extends State<CircularColumnView> {
  late final TextEditingController _d = TextEditingController(
    text: (widget.seedDiameterMm ?? 600).toStringAsFixed(0),
  );
  late final TextEditingController _bars = TextEditingController(text: '8');
  late final TextEditingController _barDia = TextEditingController(text: '16');
  late final TextEditingController _linkDia = TextEditingController(text: '8');
  late final TextEditingController _linkSpacing = TextEditingController(
    text: '200',
  );
  late final TextEditingController _height = TextEditingController(
    text: ((AppState.instance.model.storeyHeightM) * 1000).toStringAsFixed(0),
  );
  late final TextEditingController _pu = TextEditingController(
    text: (widget.seedPuKn ?? 2000).toStringAsFixed(0),
  );
  late final TextEditingController _mx = TextEditingController(
    text: (widget.seedMxKnm ?? 100).toStringAsFixed(0),
  );
  late final TextEditingController _my = TextEditingController(
    text: (widget.seedMyKnm ?? 60).toStringAsFixed(0),
  );

  double _v(TextEditingController c) =>
      parseNumber(normalizeNumberText(c.text.trim())) ?? 0;

  CircularColumnInput get _input {
    final config = columnsConfigFromAppState();
    return CircularColumnInput(
      diameterMm: _v(_d),
      clearHeightMm: _v(_height),
      coverMm: config.coverMm,
      barDiaMm: _v(_barDia),
      linkDiaMm: _v(_linkDia),
      bars: _v(_bars).round(),
      linkSpacingMm: _v(_linkSpacing),
      puKn: _v(_pu),
      mxKnm: _v(_mx),
      myKnm: _v(_my),
      fcu: config.fcu ?? 0,
      fy: config.fy ?? 0,
      braced: config.braced,
    );
  }

  @override
  void dispose() {
    for (final c in [
      _d,
      _bars,
      _barDia,
      _linkDia,
      _linkSpacing,
      _height,
      _pu,
      _mx,
      _my,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final result = circularColumnDesign(_input);
    final worst = _worst(result.checks);
    if (widget.onState != null) {
      // After the frame: the sheet's badge is above this widget, and telling it
      // during build is a setState inside a build.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onState!(worst);
      });
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _headline(context, worst),
        const SizedBox(height: 10),
        _fields(context),
        const SizedBox(height: 12),
        _section(context),
        const SizedBox(height: 12),
        _directions(context, result),
        const SizedBox(height: 12),
        _checks(context, result),
      ],
    );
  }

  CircularState _worst(List<CircularCheck> checks) {
    if (checks.any((c) => c.state == CircularState.fail)) {
      return CircularState.fail;
    }
    if (checks.any((c) => c.state == CircularState.review)) {
      return CircularState.review;
    }
    if (checks.any((c) => c.state == CircularState.notComputed)) {
      return CircularState.notComputed;
    }
    return CircularState.pass;
  }

  Color _tone(BuildContext context, CircularState s) => switch (s) {
    CircularState.pass => context.palette.pass,
    CircularState.fail => context.palette.fail,
    CircularState.review => context.palette.review,
    CircularState.notComputed => context.palette.muted,
    CircularState.notApplicable => context.palette.muted,
  };

  Widget _headline(BuildContext context, CircularState worst) {
    final tone = _tone(context, worst);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: tone.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: tone, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Text(
            tr('Circular column'),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: context.palette.ink,
            ),
          ),
          const Spacer(),
          Text(
            trf('the section checks: {0}', [tr(worst.label)]),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: tone,
            ),
          ),
        ],
      ),
    );
  }

  Widget _fields(BuildContext context) {
    final rows = <(String, TextEditingController)>[
      ('D', _d),
      ('bars', _bars),
      ('bar Ø', _barDia),
      ('link Ø', _linkDia),
      ('link c/c', _linkSpacing),
      ('clear height', _height),
      ('Pu', _pu),
      ('Mx', _mx),
      ('My', _my),
    ];
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (label, c) in rows)
          SizedBox(
            width: 104,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr(label),
                  style: TextStyle(fontSize: 9.5, color: context.palette.muted),
                ),
                TextField(
                  controller: c,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: (_) => setState(() {}),
                  style: TextStyle(fontSize: 12, color: context.palette.ink),
                  decoration: InputDecoration(
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(6),
                      borderSide: BorderSide(color: context.palette.hairline),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _section(BuildContext context) {
    final d = _v(_d);
    final bars = _v(_bars).round();
    final barDia = _v(_barDia);
    final linkDia = _v(_linkDia);
    final cover = columnsConfigFromAppState().coverMm;
    return Container(
      height: 210,
      decoration: BoxDecoration(
        color: context.palette.card,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: context.palette.hairline),
      ),
      child: CustomPaint(
        painter: CircularSectionPainter(
          diameterMm: d,
          bars: bars,
          barDiaMm: barDia,
          linkDiaMm: linkDia,
          coverMm: cover,
          palette: context.palette,
          label: tr('section'),
        ),
      ),
    );
  }

  Widget _directions(BuildContext context, CircularColumnResult result) {
    if (result.directions.isEmpty) {
      return Text(
        tr(
          'The twelve directions are not computed: the section has no capacity '
          'to report until the grade and the diameter are entered.',
        ),
        style: TextStyle(fontSize: 10, color: context.palette.muted),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tr('The twelve directions'),
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: context.palette.ink,
          ),
        ),
        const SizedBox(height: 6),
        _row(context, [
          tr('deg'),
          tr('capacity kNm'),
          tr('neutral axis mm'),
        ], header: true),
        for (final d in result.directions)
          _row(context, [
            d.angleDeg.toStringAsFixed(0),
            d.capacityKnm == null ? '—' : d.capacityKnm!.toStringAsFixed(1),
            d.neutralAxisMm == null ? '—' : d.neutralAxisMm!.toStringAsFixed(0),
          ]),
      ],
    );
  }

  Widget _checks(BuildContext context, CircularColumnResult result) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tr('The checks'),
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: context.palette.ink,
          ),
        ),
        const SizedBox(height: 6),
        _row(context, [
          tr('check'),
          tr('value'),
          tr('against'),
          tr('state'),
        ], header: true),
        for (final c in result.checks)
          _row(context, [
            tr(c.name),
            _shown(c),
            _shown(c, limit: true),
            tr(c.state.label),
          ], tone: _tone(context, c.state)),
      ],
    );
  }

  /// One row's value, with the unit it is in. The steel ratio is a ratio, and
  /// printed as 0.010 beside a 0.006 floor a reader can take it for a
  /// percentage: it prints as 1.01 % against 0.60 %.
  String _shown(CircularCheck c, {bool limit = false}) {
    final v = limit ? c.limit : c.value;
    if (v == null) return '—';
    if (c.name == 'steel ratio') return '${(v * 100).toStringAsFixed(2)} %';
    return _num(v);
  }

  /// A value as a reader needs it: whole numbers for the millimetres, two
  /// decimals for a length in metres, and three below one - the steel ratio is
  /// 0.010 against a 0.006 floor, and two decimals printed both as 0.01: a pass
  /// with no visible margin and no visible reason.
  String _num(double v) {
    final a = v.abs();
    if (a >= 100) return v.toStringAsFixed(0);
    if (a >= 1) return v.toStringAsFixed(2);
    return v.toStringAsFixed(3);
  }

  Widget _row(
    BuildContext context,
    List<String> cells, {
    bool header = false,
    Color? tone,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          for (var i = 0; i < cells.length; i++)
            Expanded(
              flex: i == 0 ? 3 : 2,
              child: Text(
                cells[i],
                textAlign: i == 0 ? TextAlign.start : TextAlign.end,
                style: TextStyle(
                  fontSize: header ? 9 : 10,
                  fontWeight: header ? FontWeight.w600 : FontWeight.w400,
                  color: header
                      ? context.palette.muted
                      : (i == cells.length - 1 && tone != null
                            ? tone
                            : context.palette.inkSoft),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The section as a cut: the circle, the link inside the cover, the bars on
/// their own radius, and the diameter dimensioned under it.
class CircularSectionPainter extends CustomPainter {
  const CircularSectionPainter({
    required this.diameterMm,
    required this.bars,
    required this.barDiaMm,
    required this.linkDiaMm,
    required this.coverMm,
    required this.palette,
    required this.label,
  });

  final double diameterMm;
  final int bars;
  final double barDiaMm;
  final double linkDiaMm;
  final double coverMm;
  final SheetPalette palette;
  final String label;

  @override
  void paint(Canvas canvas, Size size) {
    if (diameterMm <= 0 || size.shortestSide <= 0) return;
    final centre = Offset(size.width / 2, size.height / 2 - 8);
    final maxR = math.min(size.width, size.height) * 0.36;
    final scale = (2 * maxR) / diameterMm; // px per mm
    final r = diameterMm * scale / 2;

    // The concrete.
    final concrete = Paint()
      ..color = palette.fill
      ..style = PaintingStyle.fill;
    canvas.drawCircle(centre, r, concrete);
    final edge = Paint()
      ..color = palette.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    canvas.drawCircle(centre, r, edge);

    // The link, at the cover.
    final linkR = r - coverMm * scale;
    if (linkR > 0) {
      final link = Paint()
        ..color = palette.mutedDeep
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.0, linkDiaMm * scale);
      canvas.drawCircle(centre, linkR, link);
    }

    // The bars, on their own radius.
    final barR = r - (coverMm + linkDiaMm + barDiaMm / 2) * scale;
    if (barR > 0 && bars > 0) {
      final bar = Paint()
        ..color = palette.rebar
        ..style = PaintingStyle.fill;
      final br = math.max(2.0, barDiaMm * scale / 2);
      for (var i = 0; i < bars; i++) {
        final a = 2 * math.pi * i / bars - math.pi / 2;
        canvas.drawCircle(
          centre + Offset(barR * math.cos(a), barR * math.sin(a)),
          br,
          bar,
        );
      }
    }

    // The diameter, under the section.
    final dimY = centre.dy + r + 18;
    final dim = Paint()
      ..color = palette.muted
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(centre.dx - r, dimY),
      Offset(centre.dx + r, dimY),
      dim,
    );
    canvas.drawLine(
      Offset(centre.dx - r, centre.dy + r),
      Offset(centre.dx - r, dimY + 4),
      dim,
    );
    canvas.drawLine(
      Offset(centre.dx + r, centre.dy + r),
      Offset(centre.dx + r, dimY + 4),
      dim,
    );
    final text = TextPainter(
      text: TextSpan(
        text: 'D ${diameterMm.toStringAsFixed(0)}',
        // The app's own face: a TextPainter inherits no theme, so without the
        // family the dimension printed in whatever the platform defaults to -
        // and in a golden, as a row of boxes.
        style: TextStyle(
          fontFamily: 'Manrope',
          fontSize: 10,
          color: palette.muted,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    text.paint(canvas, Offset(centre.dx - text.width / 2, dimY + 4));

    final caption = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          fontFamily: 'Manrope',
          fontSize: 9,
          color: palette.muted,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    caption.paint(canvas, Offset(8, 6));
  }

  @override
  bool shouldRepaint(CircularSectionPainter old) =>
      old.diameterMm != diameterMm ||
      old.bars != bars ||
      old.barDiaMm != barDiaMm ||
      old.linkDiaMm != linkDiaMm ||
      old.coverMm != coverMm ||
      old.palette != palette;
}
