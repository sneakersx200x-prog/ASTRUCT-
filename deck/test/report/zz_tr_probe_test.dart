import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/report/doc_l10n.dart';

void main() {
  test('probe', () {
    for (final s in <String>[
      'ELEVATION',
      'All dimensions in millimetres unless noted otherwise.',
      '1. All dimensions in millimetres unless noted otherwise.',
      'HORIZONTAL: phi 10 @ 200 c/c, both faces',
    ]) {
      // ignore: avoid_print
      print('PROBE "$s" -> "${docTr('ar', s)}"');
    }
  });
}
