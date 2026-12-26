// A key is not a sentence.
//
// `ElementSchedule.kind` was assigned `tr('Slab')`, so on an Arabic screen the
// field held «بلاطة» and every comparison against 'Slab' found nothing - the
// bar schedule test that groups two identical panels saw zero slabs, and any
// code that groups or merges by kind was reading a display string. The fix is
// the rule below: translation happens where a value is drawn, never where it is
// stored.
//
// The test scans `lib/` for a model assignment whose right-hand side is a call
// to tr/trf, on a field whose name says it is data rather than a caption.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Fields that are data: they are compared, grouped, counted or persisted.
///
/// `name` and `unit` are deliberately absent: a card's name and a row's unit are
/// captions, and translating them where they are built is correct.
const _dataFields = [
  'kind',
  'type',
  'status',
  'mode',
  'category',
  'code',
  'tag',
];

void main() {
  test('no model field is assigned a translated string', () {
    final offenders = <String>[];
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'));
    final assign = RegExp(
      r'^\s*(?:this\.)?(' + _dataFields.join('|') + r')\s*:\s*(tr|trf)\(',
    );
    for (final f in files) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (assign.hasMatch(lines[i])) {
          offenders.add('${f.path}:${i + 1}: ${lines[i].trim()}');
        }
      }
    }
    expect(offenders, isEmpty, reason: 'a stored field is translated');
  });
}
