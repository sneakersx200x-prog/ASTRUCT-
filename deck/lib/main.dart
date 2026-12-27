import 'package:flutter/material.dart';

import 'app.dart';
import 'update/update_gate.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AstructApp());
  // The launch half of the update check. It is fired and not awaited: the splash
  // and the home screen are already there when the answer comes back, and a
  // check that cannot find out says nothing beyond a line in its log. The gate
  // waits for the navigator before it puts the notice up.
  UpdateGate.checkAtLaunch(appNavigatorKey);
}
