// The three foundation pages, opened the way the reader opens them: from the
// router, with no arguments, on a project that holds every number.
//
// Each of them took its design as a constructor argument that only a test ever
// passed, so the routed page opened on "the design did not run" over a project
// whose numbers were all there. A page that designs on its own defaults is a
// page that prints an invented number in the shape of a real one; these tests
// hold the wire, not the arithmetic - the engines have their own.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/screens/foundation/footings_screen.dart';
import 'package:astruct/screens/foundation/tie_beams_screen.dart';
import 'package:astruct/screens/frame/portal_frame_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Project _project() => Project(
  name: 'b501q',
  modules: <String, Map<String, dynamic>>{
    'model': <String, dynamic>{
      'xSpans': <double>[5, 5],
      'ySpans': <double>[6, 6],
      'floors': 2,
      'storeyHeights': <double>[3.0, 3.0],
      'columnSideM': 0.5,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.14,
    },
    'slab': <String, dynamic>{'fcu': 30.0, 'fy': 400.0, 'cover': 20.0},
    'footings': <String, dynamic>{
      'qAllow': 200.0,
      'foundingDepth': 1.5,
      'cover': 50.0,
      'fcu': 30.0,
      'fy': 400.0,
      'serviceRatio': 1.5,
    },
  },
);

Widget _page(AppState state, Widget child) => AppScope(
  state: state,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
    home: Scaffold(body: child),
  ),
);

void main() {
  late AppState state;
  late Project project;

  setUp(() {
    state = AppState(isAr: false, webFonts: false);
    project = _project();
    state.openProject(project);
  });

  tearDown(() => state.dispose());

  testWidgets('the footings page from the router designs on the project\'s own '
      'columns', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(460, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(_page(state, const FootingsScreen()));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('the column design did not run'),
      findsNothing,
      reason: 'the page was handed no design and did not read the project',
    );
  });

  testWidgets('the tie beam page from the router measures between the pads the '
      'footings page sized', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(460, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(_page(state, const TieBeamsScreen()));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('No footing has reached this screen'),
      findsNothing,
      reason: 'the page was handed no model and no pads, and read neither',
    );
  });

  testWidgets('the portal frame keeps its numbers in the project, and opens on '
      'them again', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(460, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(_page(state, const PortalFrameScreen()));
    await tester.pumpAndSettle();

    // The span is the first field on the page, and the field's own label says
    // so: a test that types into "whatever is first" and then reads a different
    // key passes on the wrong field for a year.
    final Finder span = find.byWidgetPredicate((Widget w) =>
        w is TextField && w.decoration?.labelText == 'Span length');
    expect(span, findsOneWidget, reason: 'the frame page has no span field');
    await tester.enterText(span, '6');
    await tester.pump();
    debugPrint('portalFrame after typing 6 into the span: '
        '${project.modules['portalFrame']}');
    expect(project.maybeNumber('portalFrame', 'span'), 6,
        reason: 'the number he typed never reached the project: the module holds '
            '${project.modules['portalFrame']}');

    // Close the page and open it again: the field reads the project.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await tester.pumpWidget(_page(state, const PortalFrameScreen()));
    await tester.pumpAndSettle();

    final Iterable<TextField> fields =
        tester.widgetList<TextField>(find.byType(TextField));
    expect(
      fields.any((TextField f) => f.controller?.text == '6'),
      isTrue,
      reason: 'the frame opened on the app\'s own span, not the project\'s',
    );
  });
}
