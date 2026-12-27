// The language the app is showing, as an input.
//
// It used to be read off the app's state object, and that one line made every
// engine that prints a word depend on the interface: the dictionary imported
// the state singleton, the models imported the dictionary, and a design could
// not be computed without a screen being there. The language is a value the app
// holds and the model reads, so it belongs here with the other inputs.
//
// Nothing in this file imports Flutter. The app sets [currentLanguage] when the
// language changes, and a test that judges the engine's own words sets
// [useLanguageForSession] so one test cannot decide the next one's verdict.
library;

String _current = 'en';
String? _override;

/// The language in force: the session's, when a test set one, otherwise the
/// app's.
String get currentLanguage => _override ?? _current;

/// The language the app holds. It opens in English, as the app always has:
/// the project's own choice, when it has one, is what makes it Arabic.
set currentLanguage(String code) => _current = code == 'ar' ? 'ar' : 'en';

/// The session's language, set without touching what the app holds.
void useLanguageForSession(String code) => _override = code == 'ar' ? 'ar' : 'en';

/// Hands the language back to the app, so a test that set it cannot leak into
/// the next one.
void clearLanguageOverride() => _override = null;
