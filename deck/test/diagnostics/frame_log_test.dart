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
  setUp(resetFrameLog);

  test('the frame log is off unless the build asked for it', () {
    expect(kFrameLogEnabled, isFalse);
  }, skip: kFrameLogEnabled ? 'this run asked for the log' : false);

  test('starting it when it is off throws nothing and records nothing', () {
    startFrameLog(() => 'seismic');
    recordFrame('seismic', 400, 60);
    expect(frameSummaryLines(), isEmpty);
  }, skip: kFrameLogEnabled ? 'this run asked for the log' : false);

  test('a recorded frame is counted per screen', () {
    recordFrame('seismic', 120, 5);
    recordFrame('seismic', 40, 2);
    recordFrame('reports', 4, 1);
    final List<String> lines = frameSummaryLines();
    if (!kFrameLogEnabled) {
      expect(lines, isEmpty);
      return;
    }
    expect(lines.length, 2);
    expect(lines.first, contains('screen=seismic'));
    expect(lines.first, contains('frames=2'));
    expect(lines.first, contains('worstBuild=120ms'));
    expect(lines.first, contains('over16=2'));
  });
}
