import 'package:flutter/material.dart';

import '../../engine/design/model/building_model.dart';
import '../../painters/elevation_painter.dart';
import '../../state/app_state.dart';
import '../../theme/text.dart';
import '../../theme/tokens.dart';
import '../../widgets/pressable.dart';
import '../../widgets/section_card.dart';
import '../../widgets/sheet.dart';

/// Building elevation with levels and storey heights.
class ElevationCard extends StatelessWidget {
  const ElevationCard({Key? key, this.fill = true, this.drawingHeight = 280}) : super(key: key);

  final bool fill;
  final double drawingHeight;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final bool ar = context.isAr;
    final AppState app = context.app;

    // The elevation is the project's own storey heights or it is nothing. It
    // used to be a sample's five storeys to 15.5 m under every project.
    final model = app.model;
    if (model == null) {
      return SectionCard(
        fill: fill,
        title: context.tr('Building elevation', 'الواجهة الرأسية'),
        subtitle: context.tr('Not defined yet', 'لسه مش متعرّف'),
        child: _NoElevation(ar: ar, onOpenInputs: () => app.setNav('inputs')),
      );
    }

    final List<double> levels = <double>[0];
    final List<double> heights = model.storeyHeights ??
        List<double>.filled(model.floors, model.storeyHeightM);
    for (final double h in heights) {
      levels.add(levels.last + h);
    }
    final String height = levels.last.toStringAsFixed(2);
    final List<String> storeys = _storeyLabels(ar, levels.length - 1);

    final Widget sheet = Sheet(
      child: CustomPaint(
        size: Size.infinite,
        painter: ElevationPainter(
          t: t,
          label: ts(context, size: 10.5, color: t.muted),
          levels: levels,
          xs: _cumulative(model.xSpans),
          storeyLabels: storeys,
        ),
      ),
    );

    return SectionCard(
      fill: fill,
      title: context.tr('Building elevation', 'الواجهة الرأسية'),
      subtitle: context.tr(
        '${model.floors} floors · $height m · levels in m${_defaultHeight(app, ar)}',
        '${model.floors} أدوار · $height م · المناسيب بالمتر${_defaultHeight(app, ar)}',
      ),
      // The "max floors" tag that used to sit here read 6 from the sample data
      // and no engine rule backs it: a limit on his building with no source is
      // a claim, not a reading. It comes back when the limit has an owner.
      child: fill ? sheet : SizedBox(height: drawingHeight, child: sheet),
    );
  }
}

/// Says so when the storey height on the drawing is the app's, not the
/// project's: 3.1 m of storey is a drawing of a building nobody described.
String _defaultHeight(AppState app, bool ar) {
  final bool set = app.project?.has('model', 'storeyHeightM') ?? false;
  if (set) return '';
  return ar ? ' · ارتفاع الدور افتراضي' : ' · storey height is a default';
}

List<double> _cumulative(List<double> spans) {
  final out = <double>[0];
  for (final double s in spans) {
    out.add(out.last + s);
  }
  return out;
}

/// One label per storey, the ground floor first.
List<String> _storeyLabels(bool ar, int count) {
  const List<String> arNames = <String>[
    'أرضي', 'أول', 'ثاني', 'ثالث', 'رابع', 'خامس', 'سادس', 'سابع', 'ثامن', 'تاسع',
    'عاشر', 'حادي عشر', 'ثاني عشر',
  ];
  return List<String>.generate(count, (int i) {
    if (ar) return i < arNames.length ? arNames[i] : '${i + 1}';
    return i == 0 ? 'GF' : 'F$i';
  });
}

/// The elevation card with no project dimensions: no drawing, and a way to
/// give it some.
class _NoElevation extends StatelessWidget {
  const _NoElevation({Key? key, required this.ar, required this.onOpenInputs}) : super(key: key);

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
            Icon(Icons.height, size: 26, color: t.faint),
            const SizedBox(height: 10),
            Text(
              ar ? 'المسقط لسه مش متعرّف' : 'The plan is not defined yet',
              textAlign: TextAlign.center,
              style: ts(context, size: 13.5, weight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              ar
                  ? 'أدخل عدد الأدوار وارتفاع الدور في شاشة المدخلات، والواجهة تترسم من مشروعك'
                  : 'Enter the floors and the storey height in Inputs, and the elevation is drawn from your project',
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
