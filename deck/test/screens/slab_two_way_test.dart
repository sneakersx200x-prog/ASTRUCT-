// The two-way panel, held to the engine: the thickness, its route, the moments
// and the steel on the card are designTwoWaySolid's own.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_schedule.dart';
import 'package:astruct/engine/design/slab/slab_two_way.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/slab/slab_extras.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Widget _host(Widget child) {
  final AppState s = AppState(webFonts: false);
  return AppScope(
    state: s,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
      debugShowCheckedModeBanner: false,
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
}

void main() {
  setUpAll(() => useLanguageForSession('en'));

  testWidgets('the thickness and the steel are the engine\'s',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(460, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(_host(const SlabTwoWayCard(fcu: 30, fy: 400)));
    await tester.pump();
    await tester.enterText(
      find.byKey(const ValueKey<String>('tw_wu')),
      '12',
    );
    await tester.pump();

    final TwoWayDesign? d = designTwoWaySolid(
      shortSpan: 4,
      longSpan: 5,
      wuKnm2: 12,
      wDeadKnm2: 6,
      wLiveKnm2: 3,
      fcu: 30,
      fy: 400,
      coverMm: 25,
      barMm: 12,
      shortContinuity: 0,
      longContinuity: 0,
    );
    expect(d, isNotNull, reason: 'the engine must design this panel');

    expect(
      find.text('${d!.thickness.toStringAsFixed(0)} mm'),
      findsWidgets,
      reason: 'the adopted thickness is not the engine\'s',
    );
    expect(
      find.text(d.thicknessPath.route.name),
      findsOneWidget,
      reason: 'the thickness route is not the engine\'s',
    );
    expect(
      find.text('${d.mPosShort.toStringAsFixed(2)} kNm/m'),
      findsWidgets,
      reason: 'the sagging moment is not the engine\'s',
    );
    expect(
      find.text(
        '${d.asPosShort.toStringAsFixed(0)} / '
        '${d.asNegShort.toStringAsFixed(0)} mm2/m',
      ),
      findsOneWidget,
      reason: 'the short direction steel is not the engine\'s',
    );

    // The schedule is the same design counted mark by mark, and its total is
    // the sum of its own rows.
    final double total = slabBarSchedule(d, fcu: 30)
        .fold<double>(0, (double a, SlabScheduleRow r) => a + r.weightKg);
    expect(
      find.text('${total.toStringAsFixed(1)} kg'),
      findsOneWidget,
      reason: 'the steel total the schedule counts is not on the card',
    );
  });
}
