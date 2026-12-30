import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/settings_store.dart';
import 'package:flutter_test/flutter_test.dart';

/// A store that cannot reach a folder, which is what a phone with no writable
/// directory, no plugin or a full disk looks like to the app.
class _BrokenStore extends SettingsStore {
  @override
  Future<ProjectFiles> files() =>
      Future<ProjectFiles>.error(StorageFailure('find a folder', 'none', 'x'));
}

void main() {
  test('a store that throws does not stop the launch', () async {
    // The doc comment on fromDisk promised this and the code did not do it:
    // the throw went out of the future, `main` never called runApp, and the app
    // stayed on the native splash with nothing on screen to say why.
    final AppState state = await AppState.fromDisk(settings: _BrokenStore());
    expect(state.isAr, isFalse, reason: 'the defaults, not an exception');
    expect(state.themeMode, isNotNull);
  });

  test('the store is still the one the app writes back through', () async {
    final _BrokenStore store = _BrokenStore();
    final AppState state = await AppState.fromDisk(settings: store);
    expect(state.settings, same(store));
  });
}
