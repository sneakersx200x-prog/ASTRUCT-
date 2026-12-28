// A measurement that prints to the console is a number nobody sees again.
//
// Every measurement test writes its numbers here, into docs/measurements.md,
// under its own marker: the file is the record, the test is how it is refreshed.
import 'dart:io';

/// Write [lines] into `docs/measurements.md` under [key], dated today.
///
/// The block between the two markers is replaced whole, so re-running a
/// measurement updates its entry instead of appending a second copy of it.
void recordMeasurement(String key, String title, List<String> lines) {
  final File file = File('docs/measurements.md');
  final String stamp = DateTime.now().toIso8601String().substring(0, 10);
  final String block = <String>[
    '<!-- $key -->',
    '### $title',
    '',
    'Measured $stamp by `test/engine/*_test.dart`.',
    '',
    ...lines,
    '',
    '<!-- /$key -->',
  ].join('\n');

  final String existing = file.existsSync() ? file.readAsStringSync() : '';
  final int start = existing.indexOf('<!-- $key -->');
  final int end = existing.indexOf('<!-- /$key -->');
  String out;
  if (start >= 0 && end > start) {
    out = existing.replaceRange(start, end + '<!-- /$key -->'.length, block);
  } else {
    final String head = existing.isEmpty
        ? '# Measurements\n\nNumbers this repository measured, with the date '
              'they were measured and the test that measures them.\n\n'
        : '${existing.trimRight()}\n\n';
    out = '$head$block\n';
  }
  file.writeAsStringSync(out);
}
