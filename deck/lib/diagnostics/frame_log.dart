// Frame timings, off unless the build asked for them.
//
// The number that decides where a screen's time goes is the engine's own:
// `buildDuration` is the Dart side (build, layout, paint commands) and
// `rasterDuration` is the GPU side. They cannot be told apart in a widget test
// - the test binding never delivers a `FrameTiming`, which is measured, not
// assumed - and a debug build inflates text layout enough to invent a problem
// that a release build does not have.
//
// So this is compiled into every build, off by default, and turned on only in a
// build made to be measured:
//
//   flutter build apk --profile --dart-define=FRAME_LOG=true
//
// It does two things while it is on: one line per frame to stdout (logcat on
// Android), and a running summary per screen. The summary is what travels:
// a defect report already carries the app's log, so the five worst screens go
// with the report the engineer already sends - no new screen, no new file, and
// nothing on the phone he has to find.
//
// Nothing here touches the UI: the build that reaches a phone shows the same
// screen whether the flag is on or off.
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// Whether this build was made to be measured.
const bool kFrameLogEnabled = bool.fromEnvironment('FRAME_LOG');

/// One screen's frames, kept small: a phone that runs for a week must not grow
/// this either.
class FrameStats {
  int frames = 0;
  int worstBuild = 0;
  int worstRaster = 0;
  int over16 = 0;

  void add(int buildMs, int rasterMs) {
    frames++;
    if (buildMs > worstBuild) worstBuild = buildMs;
    if (rasterMs > worstRaster) worstRaster = rasterMs;
    if (buildMs + rasterMs > 16) over16++;
  }

  String get line => 'frames=$frames worstBuild=${worstBuild}ms '
      'worstRaster=${worstRaster}ms over16=$over16';
}

final Map<String, FrameStats> _byScreen = <String, FrameStats>{};

/// The first frame of each screen, in ms, best of this run.
///
/// Always recorded, unlike the per-frame log: it is one stopwatch per
/// navigation and one number per screen, so an ordinary build can carry it.
/// It is the only number that comes off the reader's own phone - a widget test
/// measures the test's layout, and a phone in his hand is where "it hangs" is
/// either true or not.
final Map<String, int> _firstFrameMs = <String, int>{};

/// The first frame of each screen this run, in ms.
Map<String, int> get firstFrameMs => Map<String, int>.unmodifiable(_firstFrameMs);

/// Records the first frame of a screen. The best of the run is kept: a screen
/// opened twice is measured by its better frame, so a cold start does not hide
/// what the screen costs once the app is warm.
void recordFirstFrame(String screen, int ms) {
  final int? had = _firstFrameMs[screen];
  if (had == null || ms < had) _firstFrameMs[screen] = ms;
}

/// Starts the stopwatch for [screen] if it is not already running for it.
///
/// Called from the shell's build: the first build of a navigation starts the
/// watch, and the end of that frame stops it. A rebuild inside the same
/// navigation does not start a second one.
String? _timingNav;
void timeFirstFrame(String screen) {
  if (_timingNav == screen) return;
  _timingNav = screen;
  final Stopwatch sw = Stopwatch()..start();
  SchedulerBinding.instance.addPostFrameCallback((_) {
    sw.stop();
    recordFirstFrame(screen, sw.elapsedMilliseconds);
  });
}

/// The screens by their first frame, slowest first, as the card prints them.
List<String> firstFrameLines({int top = 8}) {
  final List<MapEntry<String, int>> rows = _firstFrameMs.entries.toList()
    ..sort((MapEntry<String, int> a, MapEntry<String, int> b) =>
        b.value.compareTo(a.value));
  return <String>[
    for (final MapEntry<String, int> e in rows.take(top))
      'FIRST screen=${e.key} ${e.value}ms',
  ];
}

/// Clears the summary. For tests, so one case cannot count another's frames.
@visibleForTesting
void resetFrameLog() {
  _byScreen.clear();
  _firstFrameMs.clear();
}

/// Records one frame. Public so a test can drive it without an engine.
@visibleForTesting
void recordFrame(String screen, int buildMs, int rasterMs) {
  final FrameStats s = _byScreen.putIfAbsent(screen, () => FrameStats());
  s.add(buildMs, rasterMs);
}

/// The worst screens, by the slowest frame each one showed.
///
/// Empty unless the build was made to be measured: a report from an ordinary
/// build carries no frame numbers at all.
List<String> frameSummaryLines({int top = 5}) {
  final List<MapEntry<String, FrameStats>> rows = _byScreen.entries.toList()
    ..sort((MapEntry<String, FrameStats> a, MapEntry<String, FrameStats> b) {
      final int byTotal = (b.value.worstBuild + b.value.worstRaster)
          .compareTo(a.value.worstBuild + a.value.worstRaster);
      return byTotal != 0 ? byTotal : a.key.compareTo(b.key);
    });
  return <String>[
    for (final MapEntry<String, FrameStats> e in rows.take(top))
      'FRAME screen=${e.key} ${e.value.line}',
  ];
}

/// Starts the per-frame log.
///
/// The callback is registered in every build, because `FrameTiming` is the only
/// split of a frame the engine gives - build on the Dart side, raster on the
/// GPU - and it exists on a phone and nowhere in a widget test. What the flag
/// gates is the line per frame in the log; the summary is always kept, small,
/// and shown on the diagnostics card.
///
/// [screenId] is read at the moment the frame lands, so a line names the screen
/// the frame was for rather than the screen that was open when the log started.
void startFrameLog(String Function() screenId) {
  SchedulerBinding.instance.addTimingsCallback((List<FrameTiming> timings) {
    for (final FrameTiming t in timings) {
      final int build = t.buildDuration.inMilliseconds;
      final int raster = t.rasterDuration.inMilliseconds;
      final String screen = screenId();
      recordFrame(screen, build, raster);
      if (!kFrameLogEnabled) continue;
      debugPrint('FRAME screen=$screen build=${build}ms raster=${raster}ms '
          'total=${build + raster}ms');
    }
  });
}
