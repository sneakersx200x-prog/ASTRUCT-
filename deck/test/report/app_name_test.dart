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
  /// Strings that contain the name but do not print it: a repository path, a
  /// user agent, a file schema. They are named here, one by one, so that a new
  /// one has to be argued for instead of slipping in.
  /// One exception, and it has to stay one: a path in somebody else's system.
  /// The user agents and the feedback schema were the other three, and they are
  /// built from the constant now - an identifier that contains the name is still
  /// the name, and a second spelling of it drifts like any other.
  const Map<String, String> notTheName = <String, String>{
    'lib/update/release_source.dart': 'the repository URL, a path in GitHub',
  };

  test('nothing in the app spells the name out', () {
    // Every place that prints the name, not only the reports: a guard that
    // watches one folder and believes it watches the product is a guard on one
    // screen. The DXF header and the plate's title block print it too, and they
    // are not in lib/report.
    final List<String> offenders = <String>[];
    for (final FileSystemEntity e in Directory('lib').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      if (e.path.endsWith('identity.dart')) continue;
      if (notTheName.containsKey(e.path)) continue;
      final String text = e.readAsStringSync();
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
