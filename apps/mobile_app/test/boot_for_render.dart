// What the app has done before the first screen builds, for a test that
// photographs a screen.
//
// Five times in one night a golden turned out to be a picture of something the
// user never sees: 45 white screens because the harness had no theme, 32 with
// the DEBUG ribbon, two start screens that never painted, two in the light
// theme, and the modules page counting 0 / 39 on a phone that shows 36 / 39.
// Every one of them was a fresh install photographed as if it were the app.
//
// So the boot is one function, and it does what `main()` does before the first
// frame: the settings (language and theme), the module states, the project.
// A golden that does not call it is a picture of a first launch, and
// `zz_render_boot_guard_test` fails it by name.
import 'dart:convert';
import 'dart:io';

import 'package:astruct/app_settings.dart';
import 'package:astruct/app_state.dart';
import 'package:astruct/design/module_state.dart';

/// The state the app is in when the user opens it, not when it is installed.
///
/// [project] is the fixture the test wants to photograph; it is applied after
/// the settings so the theme and the language the project was saved with are
/// the ones the screen draws.
Future<void> bootForRender({void Function()? project}) async {
  await AppSettings.instance.load();
  AppState.instance.adoptStoredTheme();
  AppState.instance.adoptStoredLanguage();

  // The module states come from the asset the app ships. `rootBundle` is not
  // always wired in a test, so the file on disk is read instead: it is the same
  // JSON, and a missing file leaves every module in progress, which is the
  // honest reading of an unknown.
  final file = File('assets/module_state.json');
  if (file.existsSync()) {
    debugLoadModuleStates(file.readAsStringSync());
  } else {
    // ignore: avoid_print
    print('bootForRender: assets/module_state.json is not on disk; every module '
        'will read in progress, and a modules page photographed here shows '
        '0 / ${_catalogueLength()}');
  }

  project?.call();
}

int _catalogueLength() {
  try {
    final raw = File('assets/module_state.json').readAsStringSync();
    final body = jsonDecode(raw) as Map<String, dynamic>;
    return (body['modules'] as Map<String, dynamic>? ?? const {}).length;
  } catch (_) {
    return 0;
  }
}
