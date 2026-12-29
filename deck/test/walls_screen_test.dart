import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/screens/walls/walls_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

/// The wall's page: it has to mount with a project that holds no grid, and it
/// has to say why rather than draw a wall the app placed.
void main() {
  testWidgets('the wall page mounts and says what it is waiting for', (
    WidgetTester t,
  ) async {
    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    await t.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: WallsScreen()),
          ),
        ),
      ),
    );
    await t.pump();
    expect(find.byType(WallsScreen), findsOneWidget);
    expect(find.textContaining('الحوائط'), findsWidgets);
  });
}
