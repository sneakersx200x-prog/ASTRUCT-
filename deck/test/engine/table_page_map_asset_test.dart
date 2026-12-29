// An asset that no test reads dies silently: the build goes green, the screen
// opens empty on the user's phone, and the fixture-based tests keep passing
// because the fixture is not the asset.
//
// This test reads the file the app reads - rootBundle, at the path pubspec
// declares - and it parses it with the same rule the screen uses: eight
// tab-separated columns and an address in the first one. A file that exists but
// whose columns moved parses to zero rows, and a screen showing "0 tables" for
// it would be reporting its own read as a fact about the code.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _asset = 'docs/references/table-page-map.tsv';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the table register ships in the bundle at the path pubspec declares', () async {
    final text = await rootBundle.loadString(_asset);
    expect(text, isNotEmpty,
        reason: '$_asset is declared in pubspec.yaml but the bundle returned '
            'nothing - the path in pubspec and the path on disk disagree');
  });

  test('the register parses: eight columns and an address in the first', () async {
    final text = await rootBundle.loadString(_asset);
    final address = RegExp(r'^\d+(?:-\d+)*(?:-[\u0621-\u064A]\u0640?)?$');
    final rows = <List<String>>[];
    for (final line in text.split('\n')) {
      if (line.trim().isEmpty || line.trimLeft().startsWith('#')) continue;
      final cells = line.split('\t');
      if (cells.length < 8) continue;
      if (!address.hasMatch(cells[0].trim())) continue;
      rows.add(cells);
    }
    expect(rows.length, greaterThan(40),
        reason: 'the register parsed ${rows.length} rows. The screen refuses to '
            'print a count at all when this is zero, because zero here is the '
            'app failing to read, not the code having no tables');
  });

  test('the page map is a different file with a different job', () async {
    // The map answers "which PDF page is printed 6-43". The register answers
    // "which page is table 2-25 printed on". They were briefly the same file,
    // and the register - the one the app ships - was overwritten by the map.
    final text = await rootBundle.loadString(_asset);
    expect(text, isNot(contains('pdf_page | printed_page')),
        reason: '$_asset has the page map header; the map belongs in '
            'docs/references/pdf-page-map.tsv');
  });
}
