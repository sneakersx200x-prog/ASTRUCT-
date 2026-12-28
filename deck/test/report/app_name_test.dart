// The product's name is one constant.
//
// The header printed it from kAppName and the PDF metadata spelled it out by
// hand in five writers: the same name in two places is the same bug as the same
// number in two places, and the day one of them is edited the tool ships under
// two names. A name is not text in a file; it is a constant, and every place
// that prints it reads the constant.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/report/identity.dart';

void main() {
  test('no report writer spells the name out', () {
    final List<String> offenders = <String>[];
    for (final FileSystemEntity e
        in Directory('lib/report').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      if (e.path.endsWith('identity.dart')) continue;
      final String text = e.readAsStringSync();
      // The literal, in quotes, anywhere but the constant's own file.
      if (RegExp("'$kAppName'").hasMatch(text)) offenders.add(e.path);
    }
    expect(offenders, isEmpty,
        reason: 'these files print the product name without reading kAppName');
  });

  test('the name the constant holds is the name the product is', () {
    expect(kAppName, 'ASTRUCT');
    expect(Ownership.productLine, startsWith(kAppName));
  });
}
