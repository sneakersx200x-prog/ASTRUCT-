import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/stair/sheet_labels.dart';
import 'package:astruct/engine/design/stair/stair_detailing.dart';
import 'package:astruct/engine/design/stair/stair_drawings.dart';
import 'package:astruct/engine/design/stair/stair_engine.dart';
import 'package:astruct/engine/design/stair/stair_space.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/report/stair_report.dart';

/// The sample the user's own sheet was made from.
StairSheets _sheets() {
  const space = StairSpaceInput(
    openingLengthMm: 4900,
    openingWidthMm: 2300,
    stairWidthMm: 1100,
  );
  const base = StairInput(fy: 400, fcu: 25, coverMm: 20);
  final project = Project(name: 'ASTRUCT - SAMPLE STAIR');
  project.setValue('model', 'storeyHeightM', 3.0);
  final solved = StairSpaceSolver.solve(space, project: project);
  final detail = StairDetailer.detail(
    spaceInput: space,
    base: base,
    space: solved,
  );
  return StairDrawing.sheets(detail);
}

const double _band = 46;
const double _captionH = 26;
const double _barBand = 15;
const double _gap = 14;

// A3 landscape less the shell's margins, the box the drawing is laid into.
const double _w = 1114;
const double _h = 589;


StairViewScale _scaleOf(StairSheetFit fit, StairView v) =>
    fit.views.firstWhere((s) => s.view.title == v.title);

StairSheetFit _fit() => StairSheetLayout.chooseScales(
      _sheets(),
      width: _w,
      height: _h,
      band: _band,
      captionH: _captionH,
      barBand: _barBand,
      gap: _gap,
    );

void main() {
  group('the sheet has one budget', () {
    test('the chosen set of scales fits the sheet', () {
      final fit = StairSheetLayout.chooseScales(
        _sheets(),
        width: _w,
        height: _h,
        band: _band,
        captionH: _captionH,
        barBand: _barBand,
        gap: _gap,
      );
      final (w, h) = fit.footprint(
        band: _band,
        captionH: _captionH,
        barBand: _barBand,
        gap: _gap,
      );
      expect(w, lessThanOrEqualTo(_w));
      expect(h, lessThanOrEqualTo(_h));
      // All three views are on the sheet, not two of them.
      expect(fit.views, hasLength(3));
    });

    test('no finer set of scales fits the same sheet', () {
      final fit = StairSheetLayout.chooseScales(
        _sheets(),
        width: _w,
        height: _h,
        band: _band,
        captionH: _captionH,
        barBand: _barBand,
        gap: _gap,
      );
      final sheets = _sheets();
      final chosen = {
        'SIDE VIEW': fit.side.denominator,
        'PLAN': fit.plan.denominator,
        'DETAIL': fit.detail.denominator,
      };
      // Any set that is finer in at least one view and coarser in none must
      // fail: that is what "the finest set that fits" means.
      for (final a in StairArrangement.values) {
        for (final ds in kStairScaleLadder) {
          for (final dp in kStairScaleLadder) {
            for (final dd in kStairScaleLadder) {
              final finerOrEqual =
                  ds <= chosen['SIDE VIEW']! &&
                      dp <= chosen['PLAN']! &&
                      dd <= chosen['DETAIL']!;
              final strictlyFiner = ds < chosen['SIDE VIEW']! ||
                  dp < chosen['PLAN']! ||
                  dd < chosen['DETAIL']!;
              if (!finerOrEqual || !strictlyFiner) continue;
              final probe = StairSheetFit(
                arrangement: a,
                side: StairSheetLayout.scaleOf(sheets.side, ds),
                plan: StairSheetLayout.scaleOf(sheets.plan, dp),
                detail: StairSheetLayout.scaleOf(sheets.detail, dd),
              );
              final (w, h) = probe.footprint(
                band: _band,
                captionH: _captionH,
                barBand: _barBand,
                gap: _gap,
              );
              expect(
                w > _w || h > _h,
                isTrue,
                reason: 'a finer set (${probe.arrangement} 1:$ds 1:$dp 1:$dd) '
                    'also fits, so the search did not take the finest',
              );
            }
          }
        }
      }
    });

    test('a sheet too small for the three views is refused by name', () {
      expect(
        () => StairSheetLayout.chooseScales(
          _sheets(),
          width: 120,
          height: 120,
          band: _band,
          captionH: _captionH,
          barBand: _barBand,
          gap: _gap,
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('no view is bought with another view\'s legibility', () {
      final fit = StairSheetLayout.chooseScales(
        _sheets(),
        width: _w,
        height: _h,
        band: _band,
        captionH: _captionH,
        barBand: _barBand,
        gap: _gap,
      );
      expect(fit.side.denominator, lessThanOrEqualTo(50));
      expect(fit.plan.denominator, lessThanOrEqualTo(50));
      expect(fit.detail.denominator, lessThanOrEqualTo(10));
    });
  });

  group('the scale is a function of the body only', () {
    test('laying the labels out does not change the scale', () {
      final sheets = _sheets();
      for (final view in [sheets.side, sheets.plan, sheets.detail]) {
        final before = SheetLabelLayout.bodyBounds(view);
        // Lay the labels out, which is the step that used to feed back into
        // the bounds and shrink the drawing.
        final scale = _scaleOf(_fit(), view);
        SheetLabelLayout.of(
          view,
          widthPt: scale.widthPt,
          heightPt: scale.heightPt,
          ptPerMm: scale.ptPerMm,
          band: _band,
        );
        final after = SheetLabelLayout.bodyBounds(view);
        expect(after.minX, before.minX);
        expect(after.maxX, before.maxX);
        expect(after.minY, before.minY);
        expect(after.maxY, before.maxY);
      }
      // And the same sheet at the same box gives the same scales twice.
      StairSheetFit pick() => StairSheetLayout.chooseScales(
            _sheets(),
            width: _w,
            height: _h,
            band: _band,
            captionH: _captionH,
            barBand: _barBand,
            gap: _gap,
          );
      final a = pick();
      final b = pick();
      expect(b.side.denominator, a.side.denominator);
      expect(b.plan.denominator, a.plan.denominator);
      expect(b.detail.denominator, a.detail.denominator);
      expect(b.arrangement, a.arrangement);
    });
  });

  group('no label is cut, and none lands on another', () {
    test('every label is printed whole, in a band or in the table', () {
      final sheets = _sheets();
      final fit = _fit();
      for (final view in [sheets.side, sheets.plan, sheets.detail]) {
        final scale = _scaleOf(fit, view);
        final layout = SheetLabelLayout.of(
          view,
          widthPt: scale.widthPt,
          heightPt: scale.heightPt,
          ptPerMm: scale.ptPerMm,
          band: _band,
        );
        final printed = [
          ...layout.placed.map((l) => l.text),
          ...layout.listed,
        ].join(' | ');
        expect(printed.contains('…'), isFalse,
            reason: 'a label was truncated in ${view.title}');
        for (final t in view.texts) {
          expect(printed.contains(t.text), isTrue,
              reason: '"${t.text}" was neither placed nor listed');
        }
        for (final d in view.dims) {
          expect(printed.contains(d.text), isTrue,
              reason: 'the dimension "${d.text}" was neither placed nor listed');
        }
      }
    });

    test('no two label boxes overlap', () {
      final sheets = _sheets();
      final fit = _fit();
      for (final view in [sheets.side, sheets.plan, sheets.detail]) {
        final scale = _scaleOf(fit, view);
        final layout = SheetLabelLayout.of(
          view,
          widthPt: scale.widthPt,
          heightPt: scale.heightPt,
          ptPerMm: scale.ptPerMm,
          band: _band,
        );
        final ps = layout.placed;
        for (var i = 0; i < ps.length; i++) {
          for (var j = i + 1; j < ps.length; j++) {
            final a = ps[i], c = ps[j];
            final ah = a.size * 1.35, ch = c.size * 1.35;
            final hit = a.left < c.left + c.width &&
                c.left < a.left + a.width &&
                a.top < c.top + ch &&
                c.top < a.top + ah;
            expect(hit, isFalse,
                reason: '"${a.text}" and "${c.text}" print on top of each '
                    'other in ${view.title}');
          }
        }
      }
    });

    test('a dimension figure sits on its own line, inside the body', () {
      final sheets = _sheets();
      final fit = _fit();
      for (final view in [sheets.side, sheets.plan, sheets.detail]) {
        final scale = _scaleOf(fit, view);
        final ptPerMm = scale.ptPerMm;
        final b = SheetLabelLayout.bodyBounds(view);
        final heightPt = scale.heightPt;
        double xPt(double x) => (x - b.minX) * ptPerMm;
        double yPt(double y) => heightPt - (y - b.minY) * ptPerMm;
        final layout = SheetLabelLayout.of(
          view,
          widthPt: scale.widthPt,
          heightPt: heightPt,
          ptPerMm: ptPerMm,
          band: _band,
        );
        final figures =
            layout.placed.where((l) => l.mask).map((l) => l.text).toSet();
        for (final d in view.dims) {
          // A figure that became a balloon is accounted for by the table; the
          // ones printed on the drawing have to be on their own line.
          if (!figures.contains(d.text)) continue;
          final label = layout.placed.firstWhere((l) => l.text == d.text);
          final cx = label.left + label.width / 2;
          final cy = label.top + label.size * 0.55;
          final dx = d.b.x - d.a.x, dy = d.b.y - d.a.y;
          final len = math.sqrt(dx * dx + dy * dy);
          final nx = -dy / len, ny = dx / len;
          final p1x = xPt(d.a.x + nx * d.offset);
          final p1y = yPt(d.a.y + ny * d.offset);
          final p2x = xPt(d.b.x + nx * d.offset);
          final p2y = yPt(d.b.y + ny * d.offset);
          final lx = p2x - p1x, ly = p2y - p1y;
          final ll = lx * lx + ly * ly;
          final t = ll == 0 ? 0.0 : ((cx - p1x) * lx + (cy - p1y) * ly) / ll;
          final px = p1x + lx * t, py = p1y + ly * t;
          // The figure is centred on its line, give or take half its own
          // width: a riser's dimension line is 12 pt long and its figure is
          // 20 pt wide, so the figure overhangs the line and is still on it.
          final along = (t - 0.5).abs() * math.sqrt(ll);
          expect(along, lessThanOrEqualTo(label.width / 2 + label.size),
              reason: '"${d.text}" is printed along its line by '
                  '${along.toStringAsFixed(1)} pt, past the half-width '
                  'its own line allows');
          final off = math.sqrt(
            (cx - px) * (cx - px) + (cy - py) * (cy - py),
          );
          expect(off, lessThanOrEqualTo(label.size * 2.0),
              reason: '"${d.text}" is printed off its own line by '
                  '${off.toStringAsFixed(1)} pt');
          // And the line stays on the drawing, not out on empty paper.
          expect(d.a.x, greaterThanOrEqualTo(b.minX - 1));
          expect(d.b.x, lessThanOrEqualTo(b.maxX + 1));
          expect(d.a.y, greaterThanOrEqualTo(b.minY - 1));
          expect(d.b.y, lessThanOrEqualTo(b.maxY + 1));
        }
      }
    });
  });
}
