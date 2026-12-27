// The deck's building-elevation card: the storeys, their heights and the pad
// under the frame, all from the model and the footing design.
//
// The drawing is the shared elevation painter, so the card and the results page
// show one building drawn one way. The card carries the model's own floor
// count, its storey heights and the largest pad the footing design sized; with
// no project open there is no elevation, and the card says so rather than
// drawing a five-storey frame the app invented.
import 'package:material_ui/material_ui.dart';

import '../building_model.dart';
import '../footing_engine.dart';
import 'dashboard_palette.dart';
import 'deck_format.dart';
import 'deck_panel.dart';
import 'elevation_drawing.dart';
import 'system/tokens.dart';

class DeckElevation {
  const DeckElevation({
    this.floors,
    this.storeyM,
    this.totalM,
    this.slabM,
    this.padWidthM,
    this.padThicknessM,
  });

  final int? floors;

  /// The mean storey height the drawing is laid out at. The model can hold a
  /// different height per floor; the total below is their sum, so the two
  /// numbers cannot disagree about the height of the building.
  final double? storeyM;

  /// Floor to the top of the last slab, m: the sum of the model's own storey
  /// heights.
  final double? totalM;

  final double? slabM;

  /// The largest pad the footing design produced, m. Null when no footing has
  /// been designed.
  final double? padWidthM, padThicknessM;

  bool get hasDrawing => floors != null && storeyM != null && totalM != null;

  static const DeckElevation none = DeckElevation();

  /// [model] is null when no project is open; [footings] is the design's own
  /// result list, or null when the design refused.
  static DeckElevation of({
    BuildingModel? model,
    List<FootingResult>? footings,
  }) {
    if (model == null) return none;
    final int floors = model.floors < 1 ? 1 : model.floors;
    final List<double> heights = model.storeyHeights ?? const <double>[];
    final double total = heights.length == floors
        ? heights.fold<double>(0, (double a, double b) => a + b)
        : floors * model.storeyHeightM;
    double? padW, padT;
    if (footings != null && footings.isNotEmpty) {
      padW = footings.map((FootingResult r) => r.sizeBM).reduce((double a, double b) => a > b ? a : b);
      padT = footings.map((FootingResult r) => r.thicknessMm / 1000).reduce((double a, double b) => a > b ? a : b);
    }
    return DeckElevation(
      floors: floors,
      storeyM: total / floors,
      totalM: total,
      slabM: model.slabThicknessM,
      padWidthM: padW,
      padThicknessM: padT,
    );
  }
}

class DeckElevationCard extends StatelessWidget {
  const DeckElevationCard({
    super.key,
    required this.elevation,
    required this.isAr,
    this.drawingHeight = 196,
  });

  final DeckElevation elevation;
  final bool isAr;
  final double drawingHeight;

  @override
  Widget build(BuildContext context) {
    final Palette p = Palette.of(Theme.of(context).brightness);
    final bool dark = p.brightness == Brightness.dark;
    final bool ar = isAr;
    final DeckElevation e = elevation;

    final String subtitle = !e.hasDrawing
        ? (ar ? 'مفيش مشروع مفتوح' : 'no project is open')
        : (ar
            ? '${e.floors} أدوار × ${deckNum(e.storeyM!, 2)} م · ${deckNum(e.totalM!, 2)} م إجمالي'
            : '${e.floors} storeys × ${deckNum(e.storeyM!, 2)} m · ${deckNum(e.totalM!, 2)} m total');

    // The section, or the sentence that says why there is none; the figures
    // under it are printed either way, so the card keeps its shape and the dash
    // says which numbers are missing.
    final List<Widget> parts = <Widget>[];
    if (!e.hasDrawing) {
      parts.add(
        DeckEmptyBody(
          text: ar
              ? 'الواجهة بتتترسم من أرتفاع الأدوار في المشروع. مفيش مشروع مفتوح، فمفيش واجهة.'
              : 'The elevation is drawn from the project\'s storey heights. No project is open, so there is no elevation.',
        ),
      );
      parts.add(const SizedBox(height: Space.sm));
    } else {
      parts.addAll(<Widget>[
              SizedBox(
                height: drawingHeight,
                width: double.infinity,
                child: CustomPaint(
                  painter: StoreyElevationPainter(
                    floors: e.floors!,
                    storeyM: e.storeyM!,
                    slabM: e.slabM ?? 0,
                    padWidthM: e.padWidthM,
                    padThicknessM: e.padThicknessM,
                    line: p.textSecondary,
                    faint: p.textSecondary,
                    ink: p.textPrimary,
                    accent: dark ? DeckDark.blue : DeckLight.blue,
                    surfaceTone: dark ? DeckDark.surfaceAlt : DeckLight.surfaceAlt,
                  ),
                ),
              ),
      ]);
    }

    // The figures, printed whether or not the section is: a card whose rows
    // vanish with the project looks like a card with nothing to say.
    if (parts.isNotEmpty) parts.add(const SizedBox(height: Space.sm));
    parts.addAll(<Widget>[
              const SizedBox(height: Space.sm),
          DeckFigureRow(
                label: ar ? 'منسوب آخر بلاطة' : 'Top of the last slab',
            value: e.totalM == null
                ? null
                : '${deckNum(e.totalM!, 2)} ${ar ? 'م' : 'm'}',
              ),
          DeckFigureRow(
                label: ar ? 'سماكة البلاطة' : 'Slab thickness',
            value: e.slabM == null
                ? null
                : '${deckNum(e.slabM! * 1000, 0)} ${ar ? 'مم' : 'mm'}',
              ),
          DeckFigureRow(
                label: ar ? 'أكبر قاعدة' : 'Largest pad',
            value: e.padWidthM == null
                ? null
                : '${deckNum(e.padWidthM!, 2)} × ${deckNum(e.padThicknessM!, 2)} ${ar ? 'م' : 'm'}',
              ),
    ]);

    final Widget body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: parts,
    );

    return DeckPanel(
      title: ar ? 'الواجهة الرأسية' : 'Building elevation',
      subtitle: subtitle,
      child: body,
    );
  }
}
