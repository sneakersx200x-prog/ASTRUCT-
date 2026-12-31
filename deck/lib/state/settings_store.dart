// The two choices that outlive a launch: the language and the theme.
//
// They used to live in the state object and nowhere else, so every cold start
// was English and dark whatever he had chosen: he changes the language, locks
// the phone, opens the app, and it has forgotten. A choice the app forgets is
// not a setting.
//
// The file is kept beside the projects, on the same [ProjectFiles] seam, so a
// test drives it against a folder in /tmp and the app drives it against the
// documents folder - one code path, no second way in.
//
// It is not a `.json` file on purpose: [ProjectStore.list] reads every `.json`
// in the folder as a project, and a settings file that parses as a project with
// no name is a project the list has to explain.
import 'dart:convert';

import 'project_files.dart';
import 'project_store.dart';

/// The name of the settings file in the projects folder.
const String kSettingsFile = 'settings.prefs';

/// What the app keeps between launches.
class AppSettings {
  const AppSettings({this.isAr = false, this.dark = true, this.units = 'm'});

  /// The language the app opens in.
  final bool isAr;

  /// The theme the app opens in.
  final bool dark;

  /// The length unit the app prints: 'm' or 'mm'.
  ///
  /// A unit is a value the app holds and the pages read, not a word in a
  /// settings file: the field is here so the next launch keeps the answer, and
  /// the reader is [AppState.units] and the pages that ask it.
  final String units;

  Map<String, Object?> toJson() => <String, Object?>{
        'language': isAr ? 'ar' : 'en',
        'theme': dark ? 'dark' : 'light',
        'units': units == 'mm' ? 'mm' : 'm',
      };

  /// What a file holds. A missing or unreadable field is the app's own default
  /// and never an exception: a settings file is the smallest thing on the
  /// phone, and a launch that refuses to start over it is worse than a launch
  /// in the wrong theme.
  static AppSettings fromJson(Map<String, Object?> j) => AppSettings(
        isAr: j['language'] == 'ar',
        dark: j['theme'] != 'light',
        units: j['units'] == 'mm' ? 'mm' : 'm',
      );

  @override
  bool operator ==(Object other) =>
      other is AppSettings &&
      other.isAr == isAr &&
      other.dark == dark &&
      other.units == units;

  @override
  int get hashCode => Object.hash(isAr, dark);

  @override
  String toString() => 'AppSettings(${isAr ? 'ar' : 'en'}, ${dark ? 'dark' : 'light'})';
}

/// The settings file: one read at launch, one write per change.
class SettingsStore {
  SettingsStore({ProjectFiles? files, this.folderPath}) : _files = files;

  final ProjectFiles? _files;

  /// The folder the app was told to use, when a test or a screen set one.
  final String? folderPath;

  Future<ProjectFiles>? _opening;

  Future<ProjectFiles> files() {
    final ProjectFiles? held = _files;
    if (held != null) return Future<ProjectFiles>.value(held);
    return _opening ??= openProjectFiles(rootPath: folderPath);
  }

  /// What the phone holds, or the app's own defaults when it holds nothing
  /// readable. A read that fails is not a launch that fails.
  Future<AppSettings> read() async {
    try {
      final ProjectFiles f = await files();
      if (!await f.exists(kSettingsFile)) return const AppSettings();
      final Object? decoded = jsonDecode(await f.read(kSettingsFile));
      if (decoded is! Map<String, dynamic>) return const AppSettings();
      return AppSettings.fromJson(decoded);
    } catch (_) {
      return const AppSettings();
    }
  }

  /// Writes [s] and answers the way every other save in the app answers: a
  /// result, with the step and the path when it failed.
  Future<SaveResult> write(AppSettings s) async {
    ProjectFiles? f;
    try {
      f = await files();
      await f.write(kSettingsFile, jsonEncode(s.toJson()));
      return SaveResult.saved(DateTime.now());
    } catch (e) {
      return SaveResult.failed(StorageFailure(
        'save the settings',
        f?.path ?? folderPath ?? '(no folder)',
        '$e',
      ));
    }
  }
}
