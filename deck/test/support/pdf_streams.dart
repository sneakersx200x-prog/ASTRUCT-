// What a PDF's page really draws.
//
// The pdf package deflates page content, so a test that counts path operators
// in the saved bytes counts whatever the compressor emitted: it passes by luck
// and goes red when the drawing grows. The streams are inflated first, and the
// operators are counted where they exist.
import 'dart:io';

/// Every Flate stream in the PDF, inflated and joined.
String inflateStreams(List<int> bytes) {
  final String raw = String.fromCharCodes(bytes);
  final StringBuffer out = StringBuffer();
  int i = 0;
  while (true) {
    final int s = raw.indexOf('stream', i);
    if (s < 0) break;
    int start = s + 6;
    if (raw[start] == '\r') start++;
    if (raw[start] == '\n') start++;
    final int e = raw.indexOf('endstream', start);
    if (e < 0) break;
    try {
      out.write(
          String.fromCharCodes(ZLibDecoder().convert(bytes.sublist(start, e))));
      out.write('\n');
    } on FormatException {
      // Not a deflated stream (fonts, metadata): skipped.
    }
    i = e + 9;
  }
  return out.toString();
}

/// How many path segments the page draws: the `l` operator, one per line.
int lineOperators(List<int> bytes) => RegExp(r'(?<![A-Za-z])l(?![A-Za-z])')
    .allMatches(inflateStreams(bytes))
    .length;

/// How many images the document carries, counted in the saved bytes: an image
/// XObject's dictionary is not deflated, so it is found where it is written.
int imageCount(List<int> bytes) =>
    '/Subtype/Image'.allMatches(String.fromCharCodes(bytes)).length;
