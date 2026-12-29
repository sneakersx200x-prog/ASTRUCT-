// The stair's sheet: the design's own rows, on paper.
//
// Every row carries where its number came from, in the column beside it. The
// checks bring their own citation - the engine writes the clause and the
// printed page when it makes the check - so the sheet does not restate a
// clause it did not read. The quantities are this app's own arithmetic, and
// the column says so in those words rather than borrowing a clause number for
// a formula the code does not print.
//
// A row whose source the engine left empty prints a dash and not a blank: a
// blank reads as "no source needed", and a dash reads as "not established",
// which is the truth.
import 'dart:math' as math;

import 'package:pdf/widgets.dart' as pw;

import '../engine/design/stair/stair_detailing.dart';
import '../engine/design/stair/stair_takeoff.dart';
import '../engine/input/project/project.dart';
import 'doc_l10n.dart';
import 'report_fonts.dart';
import 'report_shell.dart';

/// One line of the sheet: the number, and where it came from.
class StairSheetRow {
  const StairSheetRow({
    required this.label,
    required this.value,
    required this.source,
    this.tag = '',
  });

  final String label;
  final String value;

  /// The clause and printed page, or the words that say this is the app's own
  /// arithmetic. Never empty: [StairSheet.dash] where nothing established it.
  final String source;
  final String tag;
}

/// The stair's page, written from the detail the engine made.
class StairSheet {
  StairSheet({
    required this.lang,
    required this.project,
    required this.detail,
    this.takeoff,
    this.mark = 'ST1',
    this.revision = 'A',
    this.isDemo = false,
    this.date,
    this.sheetNumber = 1,
    this.sheetCount = 1,
  });

  final String lang;

  /// The project the sheet reports on. The writer takes the project and not a
  /// name: a sheet that names the wrong building is filed against it.
  final Project project;

  final StairDetail detail;

  /// The bill's quantities for this stair, when the caller holds them. Left
  /// out, the sheet prints the checks alone rather than a zero.
  final StairTakeoff? takeoff;

  final String mark;
  final String revision;
  final bool isDemo;
  final DateTime? date;
  final int sheetNumber;
  final int sheetCount;

  /// What the source column prints where nothing established the number.
  static const String dash = '—';

  /// The most rows one page takes. The shell refuses a flow that runs past the
  /// foot rather than printing it clipped, so the sheet paginates itself.
  static const int rowsPerPage = 14;

  String get projectName => project.name;

  /// The checks, in the order the engine made them, then the quantities.
  ///
  /// The check's own `source` is the citation: the engine writes the clause
  /// and the printed page beside the number it computed, and a sheet that
  /// wrote its own would be a second reading of the code.
  List<StairSheetRow> get rows {
    final out = <StairSheetRow>[];
    for (final StairCheck c in detail.checks) {
      final String limit = c.limit.isEmpty ? '' : ' / ${c.limit}';
      out.add(
        StairSheetRow(
          label: c.name,
          value: '${c.value}$limit',
          source: c.source.trim().isEmpty ? dash : c.source,
          tag: _tag(c),
        ),
      );
    }
    final StairTakeoff? t = takeoff;
    if (t != null) {
      out
        ..add(
          StairSheetRow(
            label: docTr(lang, 'Concrete'),
            value: t.concreteM3.toStringAsFixed(3),
            source: docTrf(
              lang,
              'app formula · {0}',
              <String>[
                docTr(lang, 'waist on the slope, steps and half landing'),
              ],
            ),
          ),
        )
        ..add(
          StairSheetRow(
            label: docTr(lang, 'Reinforcement'),
            value: t.steelKg.toStringAsFixed(1),
            source: docTrf(
              lang,
              'app formula · {0}',
              <String>[docTr(lang, 'the bar schedule of this stair')],
            ),
          ),
        )
        ..add(
          StairSheetRow(
            label: docTr(lang, 'Formwork'),
            value: t.formworkM2.toStringAsFixed(2),
            source: docTrf(
              lang,
              'app formula · {0}',
              <String>[
                docTr(lang, 'soffit of both flights and the face of every riser'),
              ],
            ),
          ),
        );
    }
    return out;
  }

  /// The verdict tag, as the shell prints it: a check the code verifies, or
  /// arithmetic only.
  String _tag(StairCheck c) => switch (c.tag) {
    StairTag.codeVerified => 'CODE-VERIFIED',
    StairTag.arithmeticOnly => 'ARITHMETIC ONLY',
  };

  List<pw.Page> pages(ReportFonts f) {
    final List<StairSheetRow> all = rows;
    final int count = all.isEmpty ? 1 : ((all.length + rowsPerPage - 1) ~/ rowsPerPage);
    return <pw.Page>[
      for (int i = 0; i < count; i++)
        _page(
          f,
          all.isEmpty
              ? const <StairSheetRow>[]
              : all.sublist(
                  i * rowsPerPage,
                  math.min((i + 1) * rowsPerPage, all.length),
                ),
          i + 1,
          count,
        ),
    ];
  }

  pw.Page _page(
    ReportFonts f,
    List<StairSheetRow> rows,
    int number,
    int count,
  ) {
    final List<pw.Widget> flow = <pw.Widget>[
      ReportShell.heading(
        f,
        lang,
        docTr(lang, 'The design, the checks, and where each number came from'),
      ),
      pw.SizedBox(height: 2),
      for (final StairSheetRow r in rows)
        ReportShell.row(f, lang, r.label, r.value, '', r.source, r.tag),
    ];
    return ReportShell.page(
      f: f,
      lang: lang,
      member: '$mark',
      subtitle: docTr(
        lang,
        'ECP 203-2025 · the flight, the landing and the bars, and the clause '
        'or the formula behind every number',
      ),
      projectName: projectName,
      revision: revision,
      date: date ?? DateTime.now(),
      isDemo: isDemo,
      meta: const <(String, String)>[],
      flow: flow,
      showDrawing: false,
      drawing: (double height) => pw.SizedBox.shrink(),
      note: docTr(
        lang,
        'The source column names the clause and the printed page the number '
        'was read from. A row this app computed says "app formula" and does '
        'not borrow a clause number for it, and a row nothing established '
        'prints a dash.',
      ),
      documentTitle: docTr(lang, 'STAIR'),
      sheetNumber: number,
      sheetCount: count,
    );
  }
}
