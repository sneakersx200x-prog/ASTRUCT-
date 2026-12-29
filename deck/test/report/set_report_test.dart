// The set: one document, a cover that is an index, and the member sheets.
//
// Without it every element is its own file and the engineer assembles the report
// by hand - which is what he was doing, and why he says the report does not come
// out. The numbers here are read off the file the builder produces: a cover
// saying four sheets over a file of five is the fault this holds out.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/report/report_fonts.dart';
import 'package:astruct/report/set_report.dart';
import '../support/out.dart';

/// The page count the PDF declares in its page tree.
///
/// The old count matched page objects one by one and missed one on the real
/// documents - four pages read as three - so the number it gave was about the
/// writer's object layout, not about the paper. `/Count` is the page tree's own
/// statement of how many pages follow, which is the number a reader counts.
int _pages(List<int> bytes) {
  final String text = String.fromCharCodes(bytes);
  final RegExpMatch? m = RegExp(r'/Type\s*/Pages[^>]*?/Count\s+(\d+)').firstMatch(text) ??
      RegExp(r'/Count\s+(\d+)').firstMatch(text);
  return m == null ? -1 : int.parse(m.group(1)!);
}

pw.Page _blank(ReportFonts f, String title) => pw.Page(
  pageFormat: PdfPageFormat.a4,
  build: (pw.Context c) => pw.Center(
    child: pw.Text(title, style: pw.TextStyle(font: f.latin, fontSize: 14)),
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the set is one file: a cover, then one sheet per member', () async {
    final SetReport set = SetReport(
      lang: 'en',
      project: Project(name: 'Nile building'),
      members: <SetMember>[
        SetMember(
          title: 'Slab',
          subtitle: 'S1',
          pages: (ReportFonts f, int a, int b) => <pw.Page>[_blank(f, 'slab')],
        ),
        SetMember(
          title: 'Beam',
          subtitle: 'B2',
          pages: (ReportFonts f, int a, int b) => <pw.Page>[
            _blank(f, 'beam 1'),
            _blank(f, 'beam 2'),
          ],
        ),
      ],
    );
    final List<int> bytes = await set.build();
    expect(bytes.length, greaterThan(1000));
    // Cover + 1 slab + 2 beam = 4 pages, and the cover's own count says 4.
    expect(_pages(bytes), 4);
    expect(set.sheetCount, 4);
    final String text = String.fromCharCodes(bytes);
    expect(text.contains('/Type /Page') || text.contains('/Type/Page'), isTrue);
  });

  test('a member with no result is named in the index and takes no sheet',
      () async {
    final SetReport set = SetReport(
      lang: 'en',
      project: Project(name: 'Nile building'),
      members: <SetMember>[
        SetMember(
          title: 'Slab',
          subtitle: 'S1',
          pages: (ReportFonts f, int a, int b) => <pw.Page>[_blank(f, 'slab')],
        ),
        const SetMember(
          title: 'Column',
          subtitle: 'C1',
          absent: true,
          pages: _none,
        ),
      ],
    );
    final List<int> bytes = await set.build();
    // The cover plus the slab: the absent column is an index line, not a sheet.
    expect(_pages(bytes), 2);
    expect(set.sheetCount, 2);
  });

  test('the file is stamped with who made it', () async {
    final SetReport set = SetReport(
      lang: 'en',
      project: Project(name: 'Nile building'),
      members: <SetMember>[
        SetMember(
          title: 'Slab',
          subtitle: 'S1',
          pages: (ReportFonts f, int a, int b) => <pw.Page>[_blank(f, 'slab')],
        ),
      ],
    );
    final List<int> bytes = await set.build();
    outputFile('set-sample.pdf').writeAsBytesSync(bytes);
    final String text = String.fromCharCodes(bytes);
    expect(text, contains('ASTRUCT'));
  });

  test('a project with nothing computed is refused by name, not given an '
      'empty document', () {
    expect(
      () => SetReport.forProject(
        Project(name: 'Nile building'),
        members: (Project p) => const <SetMember>[
          SetMember(title: 'Slab', subtitle: 'S1', absent: true, pages: _none),
        ],
      ),
      throwsA(isA<SetReportEmpty>()),
    );
  });

  test('the name on the file is the credit line, spelled once', () {
    // This file had `Mamoud` where the credit line says `Mamdouh`. A name
    // spelled wrong on a report an engineer signs is the small carelessness the
    // whole sheet is judged by, so the set reads the one that is written down.
    expect(SetReport.author, contains('Mamdouh'));
    expect(SetReport.author, contains('Abdelrahman'));
  });

  test('forProject keeps a member that was not computed in the index', () {
    final SetReport set = SetReport.forProject(
      Project(name: 'Nile building'),
      members: (Project p) => <SetMember>[
        SetMember(
          title: 'Slab',
          subtitle: 'S1',
          pages: (ReportFonts f, int a, int b) => <pw.Page>[_blank(f, 'slab')],
        ),
        const SetMember(
          title: 'Column',
          subtitle: 'C1',
          absent: true,
          pages: _none,
        ),
      ],
    );
    expect(set.members.length, 2);
    expect(set.members.where((SetMember m) => m.absent).length, 1);
  });
}

List<pw.Page> _none(ReportFonts f, int a, int b) => const <pw.Page>[];
