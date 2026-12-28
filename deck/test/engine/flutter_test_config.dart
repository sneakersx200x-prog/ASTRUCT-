// The engine's translation hooks, wired once for every test under test/engine.
//
// The engine does not import the dictionary: it prints its sentences through
// two hooks declared in `lib/engine/input/text/language.dart`, and the defaults
// there are identity - `(String s) => s`. In the app, `AppState` wires them to
// `tr` and `arOf` at launch, which is right: the engine has no business knowing
// what a dictionary is.
//
// A test does not launch the app, so it gets the identity defaults, and an
// engine that prints a translated sentence through an unwired hook prints
// English without complaining. The failure is not an error: it is a sentence
// that reads fine, in the wrong language, and only a test that says so catches
// it. That is the same shape as a number that looks right and is not.
//
// This file runs before every test file in this directory (and its
// subdirectories), so a new engine test needs to remember nothing. The guard in
// `hooks_wired_test.dart` fails if this wiring goes away.
import 'dart:async';

import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  translateKey = tr;
  arabicOf = arOf;
  await testMain();
}
