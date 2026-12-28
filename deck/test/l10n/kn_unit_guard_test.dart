import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The kilonewton is a Latin unit: kN, kN.m, kN/m2.
///
/// The deck printed it in Arabic letters in 91 places - ك.ن, ك.ن.م, ك.نيوتن,
/// ك.ن/م² - while every other unit it prints is Latin. A unit spelled in Arabic
/// letters inside an Arabic sentence is a run that reorders, and it also reads
/// as a word rather than a symbol: the reader has to work out that ك.ن is a
/// unit at all.
///
/// This guard holds no baseline and no count. A baseline would let the number
/// sit where it is; the number here is zero, and it stays zero.
///
/// One file is exempt, and the exemption is the file itself rather than a
/// count: `lib/dxf/sheet_frame.dart` holds the words a number may not be
/// parted from, and the Arabic spellings in it are read back off sheets that
/// were printed before this change. Removing them would break the line
/// breaking on an old project's sheet.
void main() {
  final lib = Directory('lib');
  final exempt = 'lib/dxf/sheet_frame.dart';

  // Longest first so a match is reported with the spelling it actually has.
  const spellings = ['ك.نيوتن', 'ك.ن.م', 'ك.ن'];

  test('no source prints the kilonewton in Arabic letters', () {
    final hits = <String>[];
    for (final entity in lib.listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final path = entity.path.replaceAll(r'\', '/');
      if (path == exempt) continue;
      final lines = entity.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        for (final spelling in spellings) {
          if (lines[i].contains(spelling)) {
            hits.add('$path:${i + 1}: $spelling');
          }
        }
      }
    }
    expect(hits, isEmpty,
        reason: 'the unit is kN, kN.m, kN/m2; the words around it stay Arabic');
  });

  test('the exempt file still reads the old spellings, and says why', () {
    final file = File(exempt);
    expect(file.existsSync(), isTrue);
    final text = file.readAsStringSync();
    expect(text.contains('ك.ن'), isTrue,
        reason: 'the exemption is for sheets printed before this change');
    expect(text.contains('kN'), isTrue,
        reason: 'and it must still hold the Latin spelling it now prints');
  });
}
