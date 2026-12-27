import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

void main() {
  test('pdf text measures inside a Theme wrapper', () {
    final ctx = pw.Context(document: PdfDocument());
    final w = pw.Theme(
      data: pw.ThemeData.base(),
      child: pw.Text('x' * 386, style: const pw.TextStyle(fontSize: 8)),
    );
    w.layout(ctx, pw.BoxConstraints(maxWidth: 60));
    // ignore: avoid_print
    print('HEIGHT=${w.box?.height}');
    expect(w.box?.height, greaterThan(100));
  });
}
