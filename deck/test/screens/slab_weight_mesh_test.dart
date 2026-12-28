// The slab's own weight and the top mesh it asks for, held to their engines.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_self_weight.dart';
import 'package:astruct/engine/design/slab/slab_top_mesh.dart';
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

  testWidgets('the weight and the top mesh on the card are the engines\'',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(460, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(_host(const SlabWeightAndMeshCard()));
    await tester.pump();
    for (final (String key, String value) in <(String, String)>[
      ('sw_t', '200'),
      ('sw_g', '25'),
      ('sw_as', '800'),
    ]) {
      await tester.enterText(find.byKey(ValueKey<String>(key)), value);
    }
    await tester.pump();

    final SlabSelfWeight w = slabSelfWeight(
      const SlabSelfInputs(
        kind: SlabKind.solid,
        thicknessM: 0.200,
        concreteKnm3: 25,
      ),
    );
    expect(w.known, isTrue);
    expect(w.knm2, closeTo(5.0, 1e-9));
    expect(
      find.text('${w.knm2!.toStringAsFixed(3)} kN/m2'),
      findsOneWidget,
      reason: 'the weight the engine computed is not on the card',
    );

    final SlabTopMeshRequirement m = slabTopMeshRequirement(
      thicknessMm: 200,
      mainMm2PerM: 800,
    );
    expect(m.applies, isTrue);
    expect(
      find.text('${m.requiredMm2PerM.toStringAsFixed(1)} mm2/m'),
      findsOneWidget,
      reason: 'the top mesh the engine asks for is not on the card',
    );
    expect(
      find.text(m.fractionGoverns ? 'yes' : 'no'),
      findsWidgets,
      reason: 'which condition governs is not the engine\'s answer',
    );
  });
}
