import 'package:flutter/material.dart';

import '../../data/models.dart';
import '../../engine/design/model/building_model.dart';
import '../../painters/plan_painter.dart';
import '../../state/app_state.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/pressable.dart';
import '../../widgets/section_card.dart';
import '../../widgets/sheet.dart';
import '../../widgets/tag.dart';

/// Structural plan with layer toggles and key figures.
/// [fill] = true when the parent gives a bounded height (desktop row).
class PlanCard extends StatelessWidget {
  const PlanCard({Key? key, this.fill = true, this.drawingHeight = 280}) : super(key: key);

  final bool fill;
  final double drawingHeight;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final AppState app = context.app;
    final bool ar = context.isAr;

    // The drawing is the project's own geometry or it is nothing. It used to be
    // a sample's plan - 15 x 12 m, twelve columns, a 140 mm slab - drawn under
    // whatever project was open, so the one picture that says "this is your
    // building" was of another building.
    final model = app.model;
    if (model == null) {
      return SectionCard(
        fill: fill,
        title: context.tr('Structural plan', 'المسقط الإنشائي'),
        subtitle: context.tr('Not defined yet', 'لسه مش متعرّف'),
        child: _NoPlan(ar: ar, onOpenInputs: () => app.setNav('inputs')),
      );
    }

    final double planW = model.xSpans.fold<double>(0, (double a, double b) => a + b);
    final double planD = model.ySpans.fold<double>(0, (double a, double b) => a + b);
    final String size = '${planW.toStringAsFixed(1)} × ${planD.toStringAsFixed(1)}';

    return SectionCard(
      fill: fill,
      title: context.tr('Structural plan', 'المسقط الإنشائي'),
      subtitle: context.tr('Typical floor · $size m', 'دور متكرر · $size م'),
      trailing: Tag(
        'N.T.S.',
        tooltip: context.tr('Not to scale', 'غير مرسوم بمقياس'),
      ),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints box) {
          final Widget sheet = Sheet(
            child: CustomPaint(
              size: Size.infinite,
              painter: PlanPainter(
                t: t,
                layers: Set<PlanLayer>.of(app.planLayers),
                label: ts(context, size: 10.5, color: t.muted),
                xs: _cumulative(model.xSpans),
                ys: _cumulative(model.ySpans),
              ),
            ),
          );

          final bool sideBySide = box.maxWidth >= 520;
          if (sideBySide) {
            final Widget row = Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Expanded(child: sheet),
                const SizedBox(width: 16),
                SizedBox(
                  width: 172,
                  child: SingleChildScrollView(
                    physics: const ClampingScrollPhysics(),
                    child: _SidePanel(ar: ar, model: model),
                  ),
                ),
              ],
            );
            return fill ? row : SizedBox(height: drawingHeight, child: row);
          }

          return Column(
            mainAxisSize: fill ? MainAxisSize.max : MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (fill) Expanded(child: sheet) else SizedBox(height: drawingHeight, child: sheet),
              const SizedBox(height: 12),
              const _LayerChips(),
            ],
          );
        },
      ),
    );
  }
}

class _SidePanel extends StatelessWidget {
  const _SidePanel({Key? key, required this.ar, required this.model}) : super(key: key);

  final bool ar;
  final BuildingModel model;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final String m = ar ? 'م' : 'm';
    final String mm = ar ? 'مم' : 'mm';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          context.tr('LAYERS', 'الطبقات'),
          style: ts(context, size: 10.5, weight: FontWeight.w600, color: t.faint, spacing: ar ? 0 : 0.9),
        ),
        const SizedBox(height: 8),
        const _LayerChips(),
        const SizedBox(height: 14),
        Container(height: 1, color: t.border),
        const SizedBox(height: 8),
        _Stat(
          context.tr('Bays X', 'بحور X'),
          '${model.xSpans.length} × ${model.xSpans.first.toStringAsFixed(2)} $m',
        ),
        _Stat(
          context.tr('Bays Y', 'بحور Y'),
          '${model.ySpans.length} × ${model.ySpans.first.toStringAsFixed(2)} $m',
        ),
        _Stat(
          context.tr('Columns / floor', 'أعمدة الدور'),
          '${(model.xSpans.length + 1) * (model.ySpans.length + 1)}',
        ),
        _Stat(context.tr('Slab', 'البلاطة'), '${(model.slabThicknessM * 1000).round()} $mm'),
        _Stat(context.tr('Largest column', 'أكبر عمود'), '${(model.columnSideM * 1000).round()} $mm'),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value, {Key? key}) : super(key: key);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    return SizedBox(
      height: 22,
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ts(context, size: 12, color: t.muted),
            ),
          ),
          Text(value, maxLines: 1, style: ts(context, size: 12, weight: FontWeight.w600, tnum: true)),
        ],
      ),
    );
  }
}

class _LayerChips extends StatelessWidget {
  const _LayerChips({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final List<MapEntry<PlanLayer, String>> items = <MapEntry<PlanLayer, String>>[
      MapEntry<PlanLayer, String>(PlanLayer.grid, context.tr('Grid', 'المحاور')),
      MapEntry<PlanLayer, String>(PlanLayer.slabs, context.tr('Slabs', 'البلاطات')),
      MapEntry<PlanLayer, String>(PlanLayer.beams, context.tr('Beams', 'الكمرات')),
      MapEntry<PlanLayer, String>(PlanLayer.columns, context.tr('Columns', 'الأعمدة')),
      MapEntry<PlanLayer, String>(PlanLayer.dims, context.tr('Dimensions', 'الأبعاد')),
    ];
    return Wrap(
      spacing: 5,
      runSpacing: 5,
      children: <Widget>[
        for (final MapEntry<PlanLayer, String> e in items)
          _LayerChip(
            label: e.value,
            selected: app.planLayers.contains(e.key),
            onTap: () => app.togglePlanLayer(e.key),
          ),
      ],
    );
  }
}

class _LayerChip extends StatelessWidget {
  const _LayerChip({
    Key? key,
    required this.label,
    required this.selected,
    required this.onTap,
  }) : super(key: key);

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    return Pressable(
      onTap: onTap,
      radius: 8,
      color: selected ? t.hover : Colors.transparent,
      border: Border.all(color: selected ? t.borderStrong : t.border),
      padding: const EdgeInsets.symmetric(horizontal: 7),
      child: SizedBox(
        height: 27,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(selected ? Icons.check_rounded : Icons.add_rounded, size: 13, color: selected ? t.text : t.faint),
            const SizedBox(width: 4),
            Text(
              label,
              maxLines: 1,
              style: ts(context, size: 12, weight: FontWeight.w500, color: selected ? t.text : t.muted),
            ),
          ],
        ),
      ),
    );
  }
}

/// The plan's grid lines from its spans: 0, then the running total.
List<double> _cumulative(List<double> spans) {
  final out = <double>[0];
  for (final double s in spans) {
    out.add(out.last + s);
  }
  return out;
}

/// What the card says when the project holds no plan yet: the drawing is gone,
/// and the way to give it one is a button, not a picture of a building he never
/// entered.
class _NoPlan extends StatelessWidget {
  const _NoPlan({Key? key, required this.ar, required this.onOpenInputs}) : super(key: key);

  final bool ar;
  final VoidCallback onOpenInputs;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(Icons.architecture_outlined, size: 26, color: t.faint),
            const SizedBox(height: 10),
            Text(
              ar ? 'المسقط لسه مش متعرّف' : 'The plan is not defined yet',
              textAlign: TextAlign.center,
              style: ts(context, size: 13.5, weight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              ar
                  ? 'أدخل بحور البلان وارتفاع الدور في شاشة المدخلات، والرسمة تترسم من مشروعك'
                  : 'Enter the plan bays and the storey height in Inputs, and the drawing is drawn from your project',
              textAlign: TextAlign.center,
              style: ts(context, size: 12, color: t.muted),
            ),
            const SizedBox(height: 12),
            Pressable(
              onTap: onOpenInputs,
              radius: 10,
              color: t.surfaceAlt,
              border: Border.all(color: t.border),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              child: Text(
                ar ? 'افتح المدخلات' : 'Open Inputs',
                style: ts(context, size: 12.5, weight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
