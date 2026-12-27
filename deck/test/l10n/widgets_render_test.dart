@Tags(<String>['diagnostic'])
library;

// The two l10n widgets, in both languages and both grounds, at a real face.
//
// A widget nobody has looked at is not a widget that works: this writes four
// images and the reader decides. The faces are the deck's own files on disk -
// Inter for the Latin and IBM Plex Sans Arabic for the Arabic - because a
// render in the system font says nothing about a page that ships another one.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:astruct/design/sheet_field.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/design/sheet_value.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/theme/tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _loadFonts() async {
  const Map<String, String> faces = <String, String>{
    'Inter': 'assets/fonts/Inter.ttf',
    'IBM Plex Sans Arabic': 'assets/fonts/IBMPlexSansArabic-Regular.ttf',
    'Roboto': 'assets/fonts/Inter.ttf',
  };
  for (final MapEntry<String, String> e in faces.entries) {
    final File f = File(e.value);
    if (!f.existsSync()) continue;
    final FontLoader l = FontLoader(e.key);
    l.addFont(Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())));
    if (e.key == 'Roboto') {
      final File ar = File('assets/fonts/IBMPlexSansArabic-Regular.ttf');
      if (ar.existsSync()) {
        l.addFont(Future<ByteData>.value(ByteData.sublistView(ar.readAsBytesSync())));
      }
    }
    await l.load();
  }
}

class _Demo extends StatefulWidget {
  const _Demo();
  @override
  State<_Demo> createState() => _DemoState();
}

class _DemoState extends State<_Demo> {
  final TextEditingController filled = TextEditingController(text: '140');
  final TextEditingController empty = TextEditingController(text: '');

  @override
  void dispose() {
    filled.dispose();
    empty.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    return Scaffold(
      backgroundColor: t.bg,
      body: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SheetValue(
            label: 'Thickness  t',
            value: '140',
            unit: 'mm',
            source: 'Slabs!I17',
            state: 'PASS',
            stateColor: t.green,
          ),
          SheetValue(
            label: 'Concrete  fcu',
            value: '30',
            unit: 'N/mm²',
            source: 'the project\'s grade',
          ),
          SheetValue(
            label: 'Moment  Mx',
            value: '10.7 / 15.2',
            unit: 'kN·m',
            state: 'REVIEW',
            stateColor: t.amber,
          ),
          SheetValue(
            label: 'Eccentricity',
            value: '-12.5',
            unit: 'mm',
          ),
          SheetValue(
            label: 'Anchorage',
            value: SheetValue.missingValue,
            unit: 'kN',
            state: 'REVIEW',
          ),
          const SizedBox(height: 10),
          SheetField(
            label: 'Clear cover',
            controller: filled,
            unit: 'mm',
            source: 'written to the sheet',
          ),
          SheetField(
            label: 'Sustained share of the live load',
            controller: empty,
            unit: '%',
            hint: 'not stated',
          ),
        ],
      ),
      ),
    );
  }
}

void main() {
  setUpAll(_loadFonts);

  Future<void> shoot(WidgetTester t, String name, {required bool arabic, required bool dark}) async {
    t.view.physicalSize = const Size(430, 620);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    final AppState state = AppState(
      isAr: arabic,
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      webFonts: false,
    );
    addTearDown(state.dispose);
    // The dictionary and the unit map read the language the app holds, not the
    // state object: a render that only set the state would draw English words
    // inside an Arabic layout and prove nothing.
    currentLanguage = arabic ? 'ar' : 'en';
    addTearDown(() => currentLanguage = 'en');
    await t.pumpWidget(
      RepaintBoundary(
        key: const ValueKey<String>('shot'),
        child: AppScope(
          state: state,
          child: Builder(
            builder: (BuildContext context) {
              final AppState s = AppScope.of(context);
              return MaterialApp(
                debugShowCheckedModeBanner: false,
                themeMode: s.themeMode,
                theme: AppTheme.build(Brightness.light, isAr: s.isAr, webFonts: false),
                darkTheme: AppTheme.build(Brightness.dark, isAr: s.isAr, webFonts: false),
                builder: (BuildContext context, Widget? child) => Directionality(
                  textDirection: s.isAr ? TextDirection.rtl : TextDirection.ltr,
                  child: child ?? const SizedBox.shrink(),
                ),
                home: const _Demo(),
              );
            },
          ),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 300));
    final RenderRepaintBoundary boundary =
        t.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey<String>('shot')));
    await t.runAsync(() async {
      final ui.Image image = await boundary.toImage(pixelRatio: 2.0);
      final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
      File('/downloads/deck-widgets-$name.png').writeAsBytesSync(data!.buffer.asUint8List());
      // ignore: avoid_print
      print('shot $name ${image.width}x${image.height}');
    });
    await t.pumpWidget(const SizedBox.shrink());
  }

  testWidgets('ar dark', (WidgetTester t) => shoot(t, 'ar-dark', arabic: true, dark: true));
  testWidgets('ar light', (WidgetTester t) => shoot(t, 'ar-light', arabic: true, dark: false));
  testWidgets('en dark', (WidgetTester t) => shoot(t, 'en-dark', arabic: false, dark: true));
  testWidgets('en light', (WidgetTester t) => shoot(t, 'en-light', arabic: false, dark: false));
}
