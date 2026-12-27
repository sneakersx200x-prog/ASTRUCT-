import 'package:astruct/app.dart';
import 'package:astruct/data/mock_data.dart';
import 'package:astruct/data/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double _sum(List<Slice> s) => s.fold<double>(0.0, (double a, Slice b) => a + b.value);

void main() {
  test('sample compositions add up to the workbook totals', () {
    expect(_sum(Sample.concreteByElement), closeTo(Sample.concreteM3, 0.01));
    expect(_sum(Sample.steelByDiameter), closeTo(Sample.steelT, 0.01));
    expect(_sum(Sample.cementByUse), closeTo(Sample.cementT, 0.01));
    expect(_sum(Sample.sandByUse), closeTo(Sample.sandM3, 0.01));
    expect(_sum(Sample.bricksSplit), closeTo(Sample.bricks, 0.5));
  });

  test('review rows match the review count', () {
    final int n = Sample.checks.where((CheckRow c) => c.status == CheckStatus.review).length;
    expect(n, Sample.reviewCount);
  });

  test('fmtNum groups thousands', () {
    expect(fmtNum(86415.97, 0), '86,416');
    expect(fmtNum(4186.859, 0), '4,187');
    expect(fmtNum(275.00959, 1), '275.0');
  });

  testWidgets('dashboard builds on desktop and tablet sizes', (WidgetTester tester) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    // Phone sizes are checked on a device: flutter_test's Ahem font is 1 em wide per glyph.
    const List<Size> sizes = <Size>[Size(1920, 1080), Size(1000, 1200)];
    for (final Size size in sizes) {
      tester.view.physicalSize = size;
      // Tear the app down before building it again: the same const widget at the
      // same place is updated in place, so the second size would open on the
      // shell the first size had already entered, with no way in to press.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(const AstructApp(webFonts: false));
      await tester.pump(const Duration(seconds: 1));
      // The app opens on the start screen and stays there until the way in is
      // pressed. There is no clip to play in a test, so the button is on the
      // first frame; before it is pressed there is no shell and no dashboard.
      // This test used to look for the dashboard here, so it asserted against a
      // screen that had not been reached yet.
      expect(find.text('Start'), findsOneWidget);
      await tester.tap(find.text('Start'));
      await tester.pumpAndSettle();
      // The page's own title: the results board, not the nav item's word.
      expect(find.text('Results board'), findsWidgets);
      expect(tester.takeException(), isNull);
    }
  });
}
