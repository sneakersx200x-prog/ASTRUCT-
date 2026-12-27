import 'package:flutter/material.dart';

import 'app.dart';
import 'diagnostics/crash_log.dart';
import 'update/update_gate.dart';

void main() {
  // The three doors a failure can come through are hooked before anything is
  // built, and the app's own entry point runs inside a guarded zone: a fault
  // that closes the app otherwise leaves nothing behind, and a `catch` that
  // swallows one leaves a screen that says nothing.
  CrashLog.install();
  CrashLog.guard(() {
    WidgetsFlutterBinding.ensureInitialized();
    runApp(const AstructApp());
    // The launch half of the update check. It is fired and not awaited: the
    // splash and the home screen are already there when the answer comes back,
    // and a check that cannot find out says nothing beyond a line in its log.
    // The gate waits for the navigator before it puts the notice up.
    UpdateGate.checkAtLaunch(appNavigatorKey);
  });
}
