// An asset that no test reads dies silently: the build goes green, the screen
// opens empty on the user's phone, and the fixture-based tests keep passing
// because the fixture is not the asset.
//
// This test reads the file the way the app reads it - through rootBundle, at
// the path pubspec.yaml declares - and it pins the row count. A file with one
// row is still "not empty", so "more than zero" is not the assertion; 445 is.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _asset = 'docs/references/table-page-map.tsv';
const _pageCount = 445;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the page map ships in the bundle at the path pubspec declares', () async {
    final text = await rootBundle.loadString(_asset);
    expect(text, isNotEmpty,
        reason: '$_asset is declared in pubspec.yaml but the bundle returned '
            'nothing - the path in pubspec and the path on disk disagree');
    expect(text, contains('pdf_page'),
        reason: '$_asset came back without its header row');
  });

  test('the shipped map has one row per PDF page, not just a few', () async {
    final text = await rootBundle.loadString(_asset);
    final rows = text
        .split('\n')
        .where((l) => l.trim().isNotEmpty && !l.startsWith('#'))
        .toList();
    expect(rows.length, _pageCount,
        reason: 'the print has $_pageCount pages; ${rows.length} rows means a '
            'page is missing from the map, and a missing page reads as a page '
            'that does not exist');
    expect(int.parse(rows.first.split('\t').first), 1);
    expect(int.parse(rows.last.split('\t').first), _pageCount);
  });
}
