// The deck's quantities ring, fed by the engines and nothing else.
//
// Three datasets, one at a time: the concrete by the part it is summed from,
// the steel by the bar it is detailed with, and the cement by what it is used
// for. Each dataset has its own engine behind it, and a dataset that engine
// cannot produce carries no slices - the card prints the reason instead of a
// ring drawn from a number nobody computed.
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../materials/building_concrete.dart';
import '../materials/quantity_board.dart';
import 'dashboard_palette.dart';
import 'deck_format.dart';
import 'deck_panel.dart';
import 'system/tokens.dart';

/// The colour a slice is drawn in. A name, not a colour: the data layer has no
/// business knowing whether the card is on paper or on the dark sheet, and the
/// same bar keeps its colour in both.
enum DeckTone {
  blue,
  teal,
  violet,
  amber,
  rose,
  cyan,
  lime,
  orange,
  pink;

  Color colour(bool dark) => switch (this) {
        DeckTone.blue => dark ? DeckDark.blue : DeckLight.blue,
        DeckTone.teal => dark ? DeckDark.teal : DeckLight.teal,
        DeckTone.violet => dark ? DeckDark.violet : DeckLight.violet,
        DeckTone.amber => dark ? DeckDark.amber : DeckLight.amber,
        DeckTone.rose => dark ? DeckDark.rose : DeckLight.rose,
        DeckTone.cyan => dark ? DeckDark.cyan : DeckLight.cyan,
        DeckTone.lime => dark ? DeckDark.lime : DeckLight.lime,
        DeckTone.orange => dark ? DeckDark.orange : DeckLight.orange,
        DeckTone.pink => dark ? DeckDark.pink : DeckLight.pink,
      };
}

/// One labelled share of a composition: what it is, and the number the engine
/// gave it.
class DeckSlice {
  const DeckSlice({
    required this.labelEn,
    required this.labelAr,
    required this.value,
    required this.tone,
  });

  final String labelEn;
  final String labelAr;
  final double value;
  final DeckTone tone;

  String label(bool isAr) => isAr ? labelAr : labelEn;
}

/// One dataset of the ring: what it counts, its unit, its slices, and - when
/// the engine cannot fill it - why not.
class DeckRing {
  const DeckRing({
    required this.titleEn,
    required this.titleAr,
    required this.unitEn,
    required this.unitAr,
    required this.decimals,
    required this.slices,
    required this.subtitleEn,
    required this.subtitleAr,
    this.missingEn,
    this.missingAr,
  });

  final String titleEn;
  final String titleAr;
  final String unitEn;
  final String unitAr;
  final int decimals;
  final List<DeckSlice> slices;

  /// What the split is by, in the reader's language: the element, the bar, the
  /// use.
  final String subtitleEn;
  final String subtitleAr;

  /// Why this dataset has no slices, in the engine's own terms. Null when it
  /// has slices: a ring that is drawn and explained at once is two answers.
  final String? missingEn;
  final String? missingAr;

  double get total => slices.fold<double>(0, (double a, DeckSlice s) => a + s.value);

  bool get hasSlices => slices.isNotEmpty && total > 0;

  String title(bool isAr) => isAr ? titleAr : titleEn;
  String subtitle(bool isAr) => isAr ? subtitleAr : subtitleEn;
  String unit(bool isAr) => isAr ? unitAr : unitEn;
  String? missing(bool isAr) => isAr ? missingAr : missingEn;
}

/// The three datasets the card switches between.
class DeckDonut {
  const DeckDonut({this.concrete, this.steel, this.cement});

  final DeckRing? concrete;
  final DeckRing? steel;
  final DeckRing? cement;

  static const DeckDonut none = DeckDonut();

  /// Read from the engines.
  ///
  /// [board] is the takeoff's own board, [parts] the building's concrete split
  /// into the four volumes it is summed from, and [steelByDiameter] the bar
  /// schedule's own rows summed by bar. Every one of them is nullable, and a
  /// null stays null: the card says which engine did not answer.
  static DeckDonut of({
    QuantityBoard? board,
    BuildingConcreteParts? parts,
    Map<double, double>? steelByDiameter,
  }) {
    final String whyConcrete = parts == null
        ? 'the building\'s concrete is not computed: the takeoff has not run'
        : 'the building holds no concrete';
    final String whyConcreteAr = parts == null
        ? 'خرسانة المبنى مش محسوبة: الحصر ما اشتغلش'
        : 'المبنى مفيهوش خرسانة';

    // The ring's total is the tile's total. The tile prints the takeoff's own
    // volume, which is the building's four parts with the waste the takeoff
    // adds on top of them; the ring splits that same volume, so the two cards
    // cannot print two answers for one cubic metre. The factor is the
    // takeoff's, read back off the two numbers - not a rate chosen here.
    final double partsTotal = parts?.totalM3 ?? 0;
    final double? boardConcrete = board?.concreteM3;
    final double scale = (boardConcrete != null && boardConcrete > 0 && partsTotal > 0)
        ? boardConcrete / partsTotal
        : 1.0;

    final DeckRing concrete = DeckRing(
      titleEn: 'RC concrete',
      titleAr: 'خرسانة مسلحة',
      unitEn: 'm³',
      unitAr: 'م³',
      decimals: 1,
      subtitleEn: 'by structural element',
      subtitleAr: 'حسب العنصر الإنشائي',
      slices: parts == null || !parts.any
          ? const <DeckSlice>[]
          : <DeckSlice>[
              DeckSlice(labelEn: 'Slabs', labelAr: 'بلاطات', value: parts.slabsM3 * scale, tone: DeckTone.blue),
              DeckSlice(labelEn: 'Beams', labelAr: 'كمرات', value: parts.beamsM3 * scale, tone: DeckTone.teal),
              DeckSlice(labelEn: 'Columns', labelAr: 'أعمدة', value: parts.columnsM3 * scale, tone: DeckTone.violet),
              DeckSlice(labelEn: 'Footings', labelAr: 'قواعد', value: parts.footingsM3 * scale, tone: DeckTone.amber),
            ],
      missingEn: whyConcrete,
      missingAr: whyConcreteAr,
    );

    final List<DeckSlice> steelSlices = <DeckSlice>[];
    if (steelByDiameter != null) {
      final List<double> dias = steelByDiameter.keys.toList()..sort();
      for (int i = 0; i < dias.length; i++) {
        final double d = dias[i];
        final double kg = steelByDiameter[d]!;
        if (kg <= 0) continue;
        steelSlices.add(
          DeckSlice(
            labelEn: 'Ø${deckNum(d, 0)} mm',
            labelAr: 'Ø${deckNum(d, 0)} مم',
            value: kg / 1000,
            tone: <DeckTone>[
              DeckTone.cyan,
              DeckTone.blue,
              DeckTone.violet,
              DeckTone.pink,
              DeckTone.orange,
              DeckTone.lime,
            ][steelSlices.length % 6],
          ),
        );
      }
    }
    final DeckRing steel = DeckRing(
      titleEn: 'Reinforcing steel',
      titleAr: 'حديد التسليح',
      unitEn: 't',
      unitAr: 'طن',
      decimals: 2,
      subtitleEn: 'by bar diameter · after waste',
      subtitleAr: 'حسب القطر · بعد الهالك',
      slices: steelSlices,
      missingEn: steelByDiameter == null
          ? 'the bar schedule is not built: the project holds no grades or no design load'
          : 'the bar schedule has no counted bar to split by diameter',
      missingAr: steelByDiameter == null
          ? 'جدول التسليح مش متبني: المشروع مفيهوش رتب أو مفيش حمل تصميم'
          : 'جدول التسليح مفيهوش سيخ محسوب يتقسم بالأقطار',
    );

    final Map<String, double> byUse = board?.cementByUse ?? const <String, double>{};
    final List<DeckSlice> cementSlices = <DeckSlice>[];
    for (final MapEntry<String, double> e in byUse.entries) {
      if (e.value <= 0) continue;
      cementSlices.add(
        DeckSlice(
          labelEn: _useEn(e.key),
          labelAr: _useAr(e.key),
          value: e.value,
          tone: _useTone(e.key),
        ),
      );
    }
    final DeckRing cement = DeckRing(
      titleEn: 'Cement',
      titleAr: 'الأسمنت',
      unitEn: 't',
      unitAr: 'طن',
      decimals: 1,
      subtitleEn: 'by cement use',
      subtitleAr: 'حسب استخدام الأسمنت',
      slices: cementSlices,
      missingEn: 'the takeoff has not run, so no cement is counted by use',
      missingAr: 'الحصر ما اشتغلش، فالأسمنت مش محسوب بالاستخدام',
    );

    return DeckDonut(concrete: concrete, steel: steel, cement: cement);
  }
}

String _useEn(String key) => switch (key) {
      'structural concrete' || 'structural' => 'Structural concrete',
      'masonry' => 'Masonry',
      'plaster' => 'Plaster',
      'floors' => 'Floors',
      _ => key,
    };

String _useAr(String key) => switch (key) {
      'structural concrete' || 'structural' => 'خرسانة إنشائية',
      'masonry' => 'مباني',
      'plaster' => 'محارة',
      'floors' => 'أرضيات',
      _ => key,
    };

DeckTone _useTone(String key) => switch (key) {
      'structural concrete' || 'structural' => DeckTone.violet,
      'masonry' => DeckTone.orange,
      'plaster' => DeckTone.cyan,
      'floors' => DeckTone.lime,
      _ => DeckTone.rose,
    };

/// The card: the switch, the ring, and the key beside it.
class DeckDonutCard extends StatefulWidget {
  const DeckDonutCard({
    super.key,
    required this.donut,
    required this.isAr,
    this.ringSize = 132,
  });

  final DeckDonut donut;
  final bool isAr;
  final double ringSize;

  @override
  State<DeckDonutCard> createState() => _DeckDonutCardState();
}

class _DeckDonutCardState extends State<DeckDonutCard> {
  int _mode = 0;

  DeckRing? get _ring => switch (_mode) {
        1 => widget.donut.steel,
        2 => widget.donut.cement,
        _ => widget.donut.concrete,
      };

  @override
  Widget build(BuildContext context) {
    final Palette p = Palette.of(Theme.of(context).brightness);
    final bool dark = p.brightness == Brightness.dark;
    final bool ar = widget.isAr;
    final DeckRing? ring = _ring;

    final Widget body;
    if (ring == null || !ring.hasSlices) {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _EmptyRing(
            text: ring?.missing(ar) ??
                (ar ? 'مفيش بيانات للعرض ده' : 'this view has no data'),
          ),
        ],
      );
    } else {
      final Widget legend = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (int i = 0; i < ring.slices.length; i++)
            Container(
              height: 30,
              decoration: BoxDecoration(
                border: i == 0 ? null : Border(top: BorderSide(color: p.border)),
              ),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      color: ring.slices[i].tone.colour(dark),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      ring.slices[i].label(ar),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Type.body(p).copyWith(fontSize: 12.5),
                    ),
                  ),
                  Text(
                    deckNum(ring.slices[i].value, ring.decimals),
                    style: Type.value(p).copyWith(fontSize: 12.5),
                  ),
                  SizedBox(
                    width: 38,
                    child: Text(
                      '${(ring.slices[i].value / ring.total * 100).toStringAsFixed(0)}%',
                      textAlign: TextAlign.end,
                      style: Type.caption(p).copyWith(fontSize: 11),
                    ),
                  ),
                ],
              ),
            ),
        ],
      );

      body = LayoutBuilder(
        builder: (BuildContext context, BoxConstraints box) {
          final Widget wheel = SizedBox(
            width: widget.ringSize,
            height: widget.ringSize,
            child: _Ring(
              ring: ring,
              dark: dark,
              palette: p,
              centreLabel: ring.title(ar),
              isAr: ar,
            ),
          );
          if (box.maxWidth >= 300) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                wheel,
                const SizedBox(width: Space.md),
                Expanded(child: legend),
              ],
            );
          }
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(child: wheel),
              const SizedBox(height: Space.sm),
              legend,
            ],
          );
        },
      );
    }

    return DeckPanel(
      title: ar ? 'توزيع الكميات' : 'Quantities breakdown',
      subtitle: ring?.subtitle(ar),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              for (final (int, String, String) m in <(int, String, String)>[
                (0, 'Concrete', 'خرسانة'),
                (1, 'Steel', 'حديد'),
                (2, 'Cement', 'أسمنت'),
              ]) ...<Widget>[
                if (m.$1 > 0) const SizedBox(width: 6),
                Expanded(
                  child: _ModeChip(
                    label: ar ? m.$3 : m.$2,
                    on: _mode == m.$1,
                    onTap: () => setState(() => _mode = m.$1),
                    p: p,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: Space.md),
          body,
        ],
      ),
    );
  }
}

class _EmptyRing extends StatelessWidget {
  const _EmptyRing({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final Palette p = Palette.of(Theme.of(context).brightness);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: Space.md, vertical: Space.lg),
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(Radii.control),
        border: Border.all(color: p.border),
      ),
      child: Text(text, style: Type.caption(p).copyWith(height: 1.5)),
    );
  }
}

class _ModeChip extends StatelessWidget {
  const _ModeChip({
    required this.label,
    required this.on,
    required this.onTap,
    required this.p,
  });

  final String label;
  final bool on;
  final VoidCallback onTap;
  final Palette p;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: 30,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: on ? p.textPrimary : Colors.transparent,
          borderRadius: BorderRadius.circular(Radii.control),
          border: Border.all(color: on ? p.textPrimary : p.border),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Type.caption(p).copyWith(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: on ? p.background : p.textSecondary,
          ),
        ),
      ),
    );
  }
}

/// The ring itself, with its centre figure.
class _Ring extends StatelessWidget {
  const _Ring({
    required this.ring,
    required this.dark,
    required this.palette,
    required this.centreLabel,
    required this.isAr,
  });

  final DeckRing ring;
  final bool dark;
  final Palette palette;
  final String centreLabel;
  final bool isAr;

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: <Widget>[
        Positioned.fill(
          child: CustomPaint(
            painter: _RingPainter(
              values: <double>[for (final DeckSlice s in ring.slices) s.value],
              colours: <Color>[for (final DeckSlice s in ring.slices) s.tone.colour(dark)],
              track: palette.border,
              thickness: 18,
            ),
          ),
        ),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              deckNum(ring.total, ring.decimals),
              style: Type.valueLarge(palette).copyWith(fontSize: 20),
            ),
            const SizedBox(height: 2),
            Text(ring.unit(isAr), style: Type.unit(palette)),
            const SizedBox(height: 1),
            SizedBox(
              width: 96,
              child: Text(
                centreLabel,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Type.caption(palette).copyWith(fontSize: 10),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// The ring: one arc per slice, with a gap between neighbours so two slices of
/// one colour still read as two.
class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.values,
    required this.colours,
    required this.track,
    required this.thickness,
  });

  final List<double> values;
  final List<Color> colours;
  final Color track;
  final double thickness;

  /// The gap between two neighbouring arcs, degrees: two slices of one colour
  /// still read as two.
  static const double gapDeg = 2.6;

  @override
  void paint(Canvas canvas, Size size) {
    final double side = size.shortestSide;
    final Offset c = size.center(Offset.zero);
    final double r = side / 2 - thickness / 2;
    if (r <= 0) return;
    final Rect rect = Rect.fromCircle(center: c, radius: r);

    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = thickness
        ..color = track,
    );

    final double total = values.fold<double>(0, (double a, double b) => a + b);
    if (total <= 0 || values.isEmpty) return;

    final int n = values.length;
    final double gap = n > 1 ? gapDeg * math.pi / 180.0 : 0.0;
    final double usable = 2 * math.pi - gap * n;
    double start = -math.pi / 2;
    for (int i = 0; i < n; i++) {
      final double full = usable * values[i] / total;
      if (full > 0.002) {
        canvas.drawArc(
          rect,
          start + gap / 2,
          full,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = thickness
            ..strokeCap = StrokeCap.butt
            ..isAntiAlias = true
            ..color = colours[i % colours.length],
        );
      }
      start += full + gap;
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.track != track ||
      old.thickness != thickness ||
      old.values.length != values.length ||
      old.colours.length != colours.length ||
      <int>[for (int i = 0; i < values.length; i++) i].any(
        (int i) => old.values[i] != values[i] || old.colours[i] != colours[i],
      );
}
