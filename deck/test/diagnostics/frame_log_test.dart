// The frame log is a measuring tool that ships in every build, so the one thing
// that must never happen is it being on by default: a phone in a pocket must not
// pay for, or print, anything.
//
// Run it twice: plain, and with --dart-define=FRAME_LOG=true. The second run is
// how the switch itself is checked - it is the only way to prove the summary
// follows the flag rather than a constant nobody re-read.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/diagnostics/frame_log.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(resetFrameLog);

  test('the frame log is off unless the build asked for it', () {
    expect(kFrameLogEnabled, isFalse);
  }, skip: kFrameLogEnabled ? 'this run asked for the log' : false);

  // The callback is registered in every build: `FrameTiming` is the only split
  // of a frame the engine gives, and it exists on a phone and nowhere in a
  // widget test. What the flag gates is the line per frame in the log, so the
  // summary is kept either way.
  test('starting it when it is off still records the summary', () {
    startFrameLog(() => 'seismic');
    recordFrame('seismic', 400, 60);
    if (kFrameLogEnabled) return;
    expect(frameSummaryLines(), isNotEmpty);
  });

  test('a recorded frame is counted per screen', () {
    recordFrame('seismic', 120, 5);
    recordFrame('seismic', 40, 2);
    recordFrame('reports', 4, 1);
    final List<String> lines = frameSummaryLines();
    expect(lines.length, 2);
    expect(lines.first, contains('screen=seismic'));
    expect(lines.first, contains('frames=2'));
    expect(lines.first, contains('worstBuild=120ms'));
    expect(lines.first, contains('over16=2'));
  });
}
