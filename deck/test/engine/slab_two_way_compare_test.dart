// Two-way panels printed field by field, so the old engine and this one can be
// compared by numbers: 3x3 spans by three short-edge continuity cases, 27 rows.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/slab/slab_two_way.dart';

void main() {
  test('print two-way panels', () {
    for (final double s in <double>[3.0, 4.0, 5.0]) {
      for (final double l in <double>[5.0, 6.5, 8.0]) {
        for (final int sc in <int>[0, 1, 2]) {
          final TwoWayDesign? d = designTwoWaySolid(
            shortSpan: s,
            longSpan: l,
            wuKnm2: 12.0,
            wDeadKnm2: 7.0,
            wLiveKnm2: 5.0,
            fcu: 30,
            fy: 400,
            coverMm: 20,
            barMm: 12,
            shortContinuity: sc,
            longContinuity: 1,
          );
          if (d == null) {
            // ignore: avoid_print
            print('TW $s $l $sc null');
            continue;
          }
          // ignore: avoid_print
          print('TW $s $l $sc ratio=${d.ratio.toStringAsFixed(3)} '
              't=${d.thickness.toStringAsFixed(1)} tReq=${d.thicknessRequired.toStringAsFixed(1)} '
              'mPosS=${d.mPosShort.toStringAsFixed(2)} mNegS=${d.mNegShort.toStringAsFixed(2)} '
              'mPosL=${d.mPosLong.toStringAsFixed(2)} mNegL=${d.mNegLong.toStringAsFixed(2)} '
              'mMinTop=${d.mMinTop.toStringAsFixed(2)} '
              'code=${d.mPosShortCode.toStringAsFixed(2)}/${d.mPosLongCode.toStringAsFixed(2)} '
              'table=${d.mPosShortTable.toStringAsFixed(2)}/${d.mPosLongTable.toStringAsFixed(2)}');
        }
      }
    }
  });
}
