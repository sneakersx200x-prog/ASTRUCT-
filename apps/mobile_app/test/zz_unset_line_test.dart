// The line that names what the project has not set.
//
// It is built from a list the screens hand over, and each entry carries where
// the value is set as a second clause. Folded into one sentence the verb landed
// after the location - 'Combined footing haunch thickness - Footings screen,
// beside the single footing haunch is not set' - which a reader has to parse
// twice. This holds the shape for one reason, two and three, because a fix to
// the sentence alone breaks again on the next reason a screen adds.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:astruct/app_theme.dart';
import 'package:astruct/design/sheet_scaffold.dart';

import 'app_frame.dart';

Future<void> _loadFonts() async {
  for (final entry in {
    'Manrope': 'assets/fonts/Manrope.ttf',
    'NotoSansArabic': 'assets/fonts/NotoSansArabic-Regular.ttf',
  }.entries) {
    final file = File(entry.value);
    if (!file.existsSync()) continue;
    final loader = FontLoader(entry.key);
    loader.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
    await loader.load();
  }
}

void main() {
  setUpAll(_loadFonts);

  Future<void> pump(WidgetTester t, List<String> unset) async {
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: appTheme(Brightness.dark),
        builder: appSheetScope,
        home: Scaffold(
          body: SheetScaffold(
            title: 'Combined footing',
            subtitle: 'OWN DESIGN',
            tabs: const ['DESIGN'],
            tabIndex: 0,
            onTab: (_) {},
            unsetInputs: unset,
            children: const [SizedBox(height: 20)],
          ),
        ),
      ),
    );
    await t.pump();
  }

  testWidgets('one reason: the verb comes before the location', (t) async {
    await pump(t, ['Allowable bearing pressure — Footings screen']);
    expect(
      find.textContaining(
        'Not computed: Allowable bearing pressure is not set '
        '(Footings screen)',
      ),
      findsOneWidget,
    );
  });

  testWidgets('two reasons: the count is a clause of its own', (t) async {
    await pump(t, [
      'Allowable bearing pressure — Footings screen',
      'Concrete grade f_cu — Concrete mix screen',
    ]);
    expect(
      find.textContaining(
        'Not computed: Allowable bearing pressure is not set '
        '(Footings screen), and 1 more',
      ),
      findsOneWidget,
    );
  });

  testWidgets('three reasons: still one readable sentence', (t) async {
    await pump(t, [
      'Allowable bearing pressure — Footings screen',
      'Concrete grade f_cu — Concrete mix screen',
      'Steel grade f_y — Slab screen',
    ]);
    expect(
      find.textContaining(
        'Not computed: Allowable bearing pressure is not set '
        '(Footings screen), and 2 more',
      ),
      findsOneWidget,
    );
    // The provisional tag rides with it: a number under this line is not a
    // design, and the tag says so before the first number.
    expect(find.text('PROVISIONAL'), findsOneWidget);
  });

  testWidgets('a reason with no location reads as one sentence', (t) async {
    await pump(t, ['Allowable bearing pressure']);
    expect(
      find.textContaining('Not computed: Allowable bearing pressure is not set'),
      findsOneWidget,
    );
    expect(find.textContaining('()'), findsNothing);
  });
}
