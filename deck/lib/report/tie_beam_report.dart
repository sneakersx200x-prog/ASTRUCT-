import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../engine/design/foundation/tie_beam_engine.dart';
import '../engine/input/project/project.dart';
import 'doc_digits.dart';
import 'doc_l10n.dart';
import 'report_fonts.dart';
import 'report_shell.dart';

/// The tie beams as a sheet.
///
/// The engine computes them and the screen shows them, and until this file the
/// project's report had no line of them: steel that is calculated and never
/// handed to the engineer. The sheet is the same runs the screen lists - the
/// clear length between two footing faces, the section the project states, the
/// steel on both faces - with the quantities and, on the row, where the axial
/// force came from.
class TieBeamSheet {
  const TieBeamSheet._();

  /// One row per run, and the totals the bill reads.
  ///
  /// The tuple is the sheet's row shape: label, value, unit, note, and which
  /// block it belongs to. Nothing here is computed: every number is a field of
  /// [TieBeamDesign].
  static List<(String, String, String, String, String)> rows(
    TieBeamDesign d,
    String lang,
  ) =>
      <(String, String, String, String, String)>[
        for (final TieBeamRun r in d.runs)
          (
            r.id,
            '${r.fromColumn} - ${r.toColumn} · '
                '${docNumber(lang, r.clearLengthM.toStringAsFixed(2))} m · '
                '${docNumber(lang, r.widthMm.toStringAsFixed(0))} × '
                '${docNumber(lang, r.depthMm.toStringAsFixed(0))} mm',
            'kg',
            '${docNumber(lang, r.steelKg.toStringAsFixed(1))} kg · '
                '${r.barCount} Ø${r.barMm.round()} a face'
                '${r.axialKN == null ? '' : ' · axial '
                    '${docNumber(lang, r.axialKN!.toStringAsFixed(1))} kN '
                    '(${r.axialCase})'}',
            'DESIGN',
          ),
        (
          'Runs',
          '${d.count}',
          '-',
          '${docNumber(lang, d.lengthM.toStringAsFixed(2))} m of tie',
          'QUANTITY',
        ),
        (
          'Steel',
          d.steelKg.toStringAsFixed(1),
          'kg',
          'the design, against the sheet\'s rate: '
              '${docNumber(lang, d.sheetSteelKg.toStringAsFixed(0))} kg',
          'QUANTITY',
        ),
        (
          'Concrete',
          d.concreteM3.toStringAsFixed(2),
          'm³',
          'the ties only',
          'QUANTITY',
        ),
        (
          'Formwork',
          d.formworkM2.toStringAsFixed(1),
          'm²',
          'both sides',
          'QUANTITY',
        ),
      ];

  static pw.Page page({
    required ReportFonts f,
    required String lang,
    required Project project,
    required TieBeamDesign design,
    String member = 'Tie beams',
    String revision = 'A',
    DateTime? date,
    bool isDemo = false,
    int sheetNumber = 1,
    int sheetCount = 1,
  }) {
    final List<(String, String, String, String, String)> all =
        rows(design, lang);
    final List<(String, String, String, String, String)> runs =
        all.where((r) => r.$5 == 'DESIGN').toList();
    final List<(String, String, String, String, String)> totals =
        all.where((r) => r.$5 == 'QUANTITY').toList();
    return ReportShell.page(
      f: f,
      lang: lang,
      member: docTr(lang, member),
      subtitle: docTr(lang, 'ECP 203-2025 · foundation ties between pads'),
      projectName: project.name,
      revision: revision,
      date: date ?? DateTime.now(),
      isDemo: isDemo,
      meta: <(String, String)>[
        ('Runs', '${design.count}'),
        (
          'Section',
          design.runs.isEmpty
              ? '-'
              : '${design.runs.first.widthMm.toStringAsFixed(0)} × '
                  '${design.runs.first.depthMm.toStringAsFixed(0)} mm',
        ),
        (
          'Length',
          '${docNumber(lang, design.lengthM.toStringAsFixed(2))} m',
        ),
        ('Steel', '${docNumber(lang, design.steelKg.toStringAsFixed(1))} kg'),
      ],
      flow: <pw.Widget>[
        ReportShell.section(f, lang, 'TIES', <pw.Widget>[
          for (final (String, String, String, String, String) r in runs)
            ReportShell.row(f, lang, r.$1, r.$2, r.$3, r.$4, r.$5),
        ]),
        ReportShell.section(f, lang, 'QUANTITIES', <pw.Widget>[
          for (final (String, String, String, String, String) r in totals)
            ReportShell.row(
                f, lang, r.$1, docNumber(lang, r.$2), r.$3, r.$4, r.$5),
        ]),
      ],
      drawing: (double height) => pw.SizedBox(),
      showDrawing: false,
      note: docTr(
        lang,
        'Every number here is a field of the tie design: the length is the '
        'clear distance between two footing faces, the section is the '
        'project\'s, and the steel is the larger of the moment and the minimum '
        'of cl 6-7-1 item 2 (p.6-69). The seismic axial force is not designed '
        'on: no tie stands in the frame analysis, and cl 6-11-3-3 (p.6-108) is '
        'not read yet. Where an axial is printed it is the horizontal base '
        'reaction at the run\'s end, with its case, and it is named as the '
        'assumption it is.',
      ),
      documentTitle: docTr(lang, member),
      sheetNumber: sheetNumber,
      sheetCount: sheetCount,
    );
  }

  /// The sheet as a PDF on its own, for a caller that exports one member.
  static Future<Uint8List> pdf({
    required String lang,
    required Project project,
    required TieBeamDesign design,
    String member = 'Tie beams',
    String revision = 'A',
    DateTime? date,
    bool isDemo = false,
  }) async {
    final ReportFonts f = await ReportFonts.load();
    final pw.Document doc = pw.Document();
    doc.addPage(
      page(
        f: f,
        lang: lang,
        project: project,
        design: design,
        member: member,
        revision: revision,
        date: date,
        isDemo: isDemo,
      ),
    );
    return Uint8List.fromList(await doc.save());
  }
}
