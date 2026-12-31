import 'package:flutter/material.dart';

import 'app.dart';
import 'diagnostics/crash_log.dart';
import 'state/app_state.dart';
import 'update/update_gate.dart';

void main() {
  // The three doors a failure can come through are hooked before anything is
  // built, and the app's own entry point runs inside a guarded zone: a fault
  // that closes the app otherwise leaves nothing behind, and a `catch` that
  // swallows one leaves a screen that says nothing.
  CrashLog.install();
  CrashLog.guard(() {
    WidgetsFlutterBinding.ensureInitialized();
    // The language and the theme as the phone left them. The read is one small
    // file and it is awaited: the first frame is the frame that shows the
    // language, and a frame in English that flips to Arabic a moment later is
    // the flicker he complained about.
    // The launch cannot wait forever on a platform channel either: a read that
    // never completes is the same hang as one that throws. Whatever happens,
    // the app draws - with the defaults if that is the only thing available.
    AppState.fromDisk()
        .timeout(const Duration(seconds: 5), onTimeout: () => AppState(computeOffMain: true))
        .catchError((Object e, StackTrace st) {
          CrashLog.record(e, st);
          return AppState(computeOffMain: true);
        }).then((AppState state) {
      runApp(AstructApp(state: state));
    });
    // The launch half of the update check. It is fired and not awaited: the
    // splash and the home screen are already there when the answer comes back,
    // and a check that cannot find out says nothing beyond a line in its log.
    // The gate waits for the navigator before it puts the notice up.
    UpdateGate.checkAtLaunch(appNavigatorKey);
    // The other half: the phone came back to the app. Without this the check
    // ran once per launch, and a phone whose app is never closed never asked
    // again - the app is left open for days, so "on launch" is not a schedule.
    WidgetsBinding.instance.addObserver(ResumeCheck());
  });
}

/// The check that runs when the app comes back to the foreground.
///
/// It says only when the question may be asked; the gate holds the rules that
/// decide whether it is (a return moments after an answer is not a new
/// question, and the phone's one-question-a-day budget is the same one the
/// launch half spends). So a phone left open across a day asks again the next
/// time it is looked at, and a phone switched away from and back within a
/// minute asks nothing.
class ResumeCheck with WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    UpdateGate.checkAtLaunch(appNavigatorKey, onResume: true);
  }
}
