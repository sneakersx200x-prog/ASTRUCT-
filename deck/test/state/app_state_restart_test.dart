// The restart: the language and the theme are on the phone, not in the object.
//
// This is the test the four consts were about. The app used to open in English
// and dark every launch whatever he had chosen, because the choice lived in the
// state object and the state object was built fresh. So the test builds the
// state, changes both, lets the write land, and then builds a **second** state
// from the same folder - the same thing a lock and a reopen does - and asks it
// what it is.
//
// The folder is a temporary one, and the store is handed to it through the same
// [ProjectFiles] seam the app uses, so nothing here is a second way in.
import 'dart:io';

import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/settings_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory dir;
  late SettingsStore settings;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('astruct-settings');
    settings = SettingsStore(files: IoProjectFiles(dir));
    currentLanguage = 'en';
  });

  tearDown(() {
    currentLanguage = 'en';
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  test('the app opens in English and dark when the phone holds nothing', () async {
    final AppState first = await AppState.fromDisk(settings: settings);
    expect(first.isAr, isFalse);
    expect(first.themeMode, ThemeMode.dark);
  });

  test('the language survives a restart', () async {
    final AppState first = await AppState.fromDisk(settings: settings);
    expect(first.isAr, isFalse, reason: 'the app did not start where the file is empty');

    first.setArabic(true);
    await first.settingsWritten;
    expect(File('${dir.path}/$kSettingsFile').existsSync(), isTrue,
        reason: 'the choice was never written, so there is nothing to read back');

    final AppState second = await AppState.fromDisk(settings: settings);
    expect(second.isAr, isTrue, reason: 'the app came back up in the language it forgot');
    expect(currentLanguage, 'ar',
        reason: 'the state says Arabic and the engine is still reading English');
  });

  test('the theme survives the same restart', () async {
    final AppState first = await AppState.fromDisk(settings: settings);
    expect(first.themeMode, ThemeMode.dark);

    first.toggleTheme();
    await first.settingsWritten;

    final AppState second = await AppState.fromDisk(settings: settings);
    expect(second.themeMode, ThemeMode.light);
  });

  test('both choices survive together, which is the tap that changes both', () async {
    final AppState first = await AppState.fromDisk(settings: settings);
    first.setArabic(true);
    first.toggleTheme();
    await first.settingsWritten;

    final AppState second = await AppState.fromDisk(settings: settings);
    expect(second.isAr, isTrue);
    expect(second.themeMode, ThemeMode.light);
  });

  test('a settings file that cannot be read is the defaults, not a failed launch', () async {
    File('${dir.path}/$kSettingsFile').writeAsStringSync('not json at all');
    final AppState state = await AppState.fromDisk(settings: settings);
    expect(state.isAr, isFalse);
    expect(state.themeMode, ThemeMode.dark);
  });

  test('the settings file is not a project', () async {
    final AppState first = await AppState.fromDisk(settings: settings);
    first.setArabic(true);
    await first.settingsWritten;

    // ProjectStore.list reads every `.json` in the folder as a project, so a
    // settings file named that way would arrive in the projects list as one
    // that will not parse.
    final List<String> jsonNames = dir
        .listSync()
        .whereType<File>()
        .map((File f) => f.uri.pathSegments.last)
        .where((String n) => n.endsWith('.json'))
        .toList();
    expect(jsonNames, isEmpty, reason: 'the settings file would be listed as a project');
  });
}
