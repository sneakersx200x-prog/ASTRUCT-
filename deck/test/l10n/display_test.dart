import 'package:astruct/engine/input/text/reference.dart';
import 'package:flutter_test/flutter_test.dart';

/// `display()` is the one place a finished line is made safe to print.
///
/// The seven cases below are the shapes the deck actually holds: an Arabic
/// line with a bare reference, one already isolated, English (untouched), a
/// mixed reference, a plain number that is not a reference, a page reference,
/// and a line with two references.
void main() {
  test('an Arabic line with a bare reference is isolated', () {
    expect(display('جدول 4-8 و 4-9', rtl: true), 'جدول \u20664-8\u2069 و \u20664-9\u2069');
  });

  test('a line already isolated is left exactly as it is', () {
    const String line = 'جدول \u20664-8\u2069 و \u20664-9\u2069';
    expect(display(line, rtl: true), line);
    // Twice is the same as once: no nested isolates, no stray marks.
    expect(display(display(line, rtl: true), rtl: true), line);
  });

  test('English is untouched', () {
    const String line = 'Table 4-8 and 4-9, clause 6-8-3-2';
    expect(display(line, rtl: false), line);
  });

  test('a mixed reference keeps its letter outside the isolate', () {
    expect(display('بند 4-2-2-4-ب', rtl: true), 'بند \u20664-2-2-4\u2069-ب');
  });

  test('a plain number is not a reference', () {
    const String line = 'نص 4 من 8';
    expect(display(line, rtl: true), line);
  });

  test('a page reference is isolated', () {
    expect(display('p.2-39', rtl: true), 'p.\u20662-39\u2069');
  });

  test('a run inside a longer isolate is left alone', () {
    // The projects list prints the saved date inside one isolate that also
    // carries the time. The dash-joined date is already safe; wrapping it again
    // nests the marks and moves the line by a pixel - the golden caught it.
    const String line = '\u20662026-12-27 14:05\u2069';
    expect(display(line, rtl: true), line);
  });

  test('a line with two references isolates both', () {
    expect(
      display('جدول 2-25 / 2-26 / 2-28', rtl: true),
      'جدول \u20662-25\u2069 / \u20662-26\u2069 / \u20662-28\u2069',
    );
  });
}
