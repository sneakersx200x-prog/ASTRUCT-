// The frame page stores its joint rows, once per revision, without a write
// loop.
//
// The save happens after the frame is drawn (a post-frame callback), because
// writing during build is a write on every rebuild. The guard that keeps it to
// one write per revision is the part a test has to hold: the write itself moves
// the project's revision, so an unguarded save would write, rebuild, write
// again, and a page that thrashes the project file looks exactly like a page
// that works until the disk is full.
//
// What this measures: the page draws, a result lands on the project, its counts
// are the engine's own rows, and settling the page again writes nothing more.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/frame/frame_joint_checks.dart';
import 'package:astruct/engine/design/frame/frame_joints_result.dart';
import 'package:astruct/engine/design/frame/portal_frame_engine.dart';
import 'package:astruct/engine/design/seismic/seismic_engine.dart' show DuctilityLevel;
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/screens/frame/portal_frame_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';

class _MemoryFiles implements ProjectFiles {
  final Map<String, String> held = <String, String>{};
  @override
  String get path => '(memory)';
  @override
  Future<void> delete(String name) async => held.remove(name);
  @override
  Future<bool> exists(String name) async => held.containsKey(name);
  @override
  Future<List<String>> names() async => held.keys.toList();
  @override
  Future<String> read(String name) async => held[name]!;
  @override
  Future<void> write(String name, String contents) async =>
      held[name] = contents;
}

const PortalFrameInput _stated = PortalFrameInput(
  fcu: 30,
  fy: 420,
  spanM: 6,
  heightM: 4,
  beamWidthMm: 250,
  beamDepthMm: 600,
  columnWidthMm: 300,
  columnDepthMm: 500,
  coverMm: 50,
  deadKNm: 20,
  liveKNm: 10,
  columnFaceBars: 2,
  columnSideBars: 1,
  columnBarMm: 16,
  topBarMm: 16,
  bottomBarMm: 16,
  stirrupMm: 8,
  ductility: DuctilityLevel.adequate,
  columnStirrupSpacingMm: 100,
  beamAxisOffsetMm: 0,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the page stores its joint rows once, and settling writes nothing',
      (WidgetTester tester) async {
    final Project project = Project(name: 'frame');
    final AppState app = AppState(
      webFonts: false,
      store: ProjectStore(files: _MemoryFiles()),
    )..openProject(project);

    await tester.pumpWidget(
      AppScope(
        state: app,
        child: MaterialApp(
          theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
          builder: (BuildContext c, Widget? child) => Directionality(
            textDirection: TextDirection.rtl,
            child: child ?? const SizedBox.shrink(),
          ),
          debugShowCheckedModeBanner: false,
          home: const Scaffold(body: PortalFrameScreen(initial: _stated)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final FrameJointsResult? stored = FrameJointsResult.read(app.project);
    expect(stored, isNotNull,
        reason: 'the page ran the frame, so the result is on the project');
    expect(stored!.checked, allJointChecks(_stated).length,
        reason: 'the count is the engine\'s own rows');
    expect(stored.failed, frameJointFailures(allJointChecks(_stated)).length);

    // The loop this test exists for: a write that moves the revision, a
    // rebuild that sees the new revision, a write again.
    final int writes = app.project!.writeCount;
    await tester.pumpAndSettle();
    await tester.pumpAndSettle();
    expect(app.project!.writeCount, writes,
        reason: 'settling the page again must not write the project again');
    expect(FrameJointsResult.read(app.project), isNotNull,
        reason: 'and the result is still the current one');
  });
}
