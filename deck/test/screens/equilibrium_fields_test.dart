// The three numbers the sliding and overturning rows are compared with have a
// door.
//
// The engine read `footings/frictionCoefficient`, `requiredSlidingFactor` and
// `requiredOverturningFactor`; the footings card printed them as read-only
// lines. Nothing in the app wrote them, so a project that was not the reference
// building could not make the two checks at all: 24 rows said "not computed"
// and the page they were on offered no field to fix it.
//
// The field is the project's key, and an emptied field is cleared rather than
// set to zero: the factor is the engineer's decision about the ground, and a
// zero would be the app making it.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/screens/foundation/footings_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Project _project() {
  final Project p = referenceProject(name: 'قواعد');
  // The reference building carries the three; this fixture is a project that
  // does not, which is every project the engineer starts.
  p.setValue('footings', 'frictionCoefficient', null);
  p.setValue('footings', 'requiredSlidingFactor', null);
  p.setValue('footings', 'requiredOverturningFactor', null);
  return p;
}

void main() {
  testWidgets('the equilibrium numbers are fields, and they reach the project',
      (WidgetTester tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project());
    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
          builder: (BuildContext c, Widget? w) =>
              Directionality(textDirection: TextDirection.rtl, child: w!),
          home: const Scaffold(body: FootingsScreen()),
        ),
      ),
    );
    await tester.pump();

    const Map<String, String> typed = <String, String>{
      'frictionCoefficient': '0.55',
      'requiredSlidingFactor': '1.5',
      'requiredOverturningFactor': '1.5',
    };
    for (final MapEntry<String, String> e in typed.entries) {
      expect(find.byKey(ValueKey<String>(e.key)), findsOneWidget,
          reason: '${e.key} has no field on the card');
      await tester.enterText(find.byKey(ValueKey<String>(e.key)), e.value);
      await tester.pump();
      expect(state.project!.maybeNumber('footings', e.key),
          double.parse(e.value),
          reason: '${e.key} did not reach the project');
    }

    // Emptied: the key goes, so the check refuses instead of comparing with a
    // zero the engineer never wrote.
    await tester.enterText(
        find.byKey(const ValueKey<String>('frictionCoefficient')), '');
    await tester.pump();
    expect(state.project!.has('footings', 'frictionCoefficient'), isFalse);
  });
}
