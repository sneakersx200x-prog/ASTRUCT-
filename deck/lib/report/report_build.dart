import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../engine/design/frame/beam_model.dart';
import '../engine/design/frame/influence_line.dart';
import '../engine/design/slab/slab_engine.dart';
import '../engine/input/project/project.dart';
import 'report_fonts.dart';
import 'influence_report.dart';
import 'slab_report.dart';

/// Turning a writer's page into a file.
///
/// One place, so every report the app makes is the same kind of document: the
/// same producer line, the same title, the same two faces. A writer that made
/// its own `pw.Document` would set its own metadata and the file would not say
/// which app made it.
class ReportBuild {
  const ReportBuild._();

  /// The slab sheet, from the engine's own inputs and result.
  static Future<Uint8List> slabSheet({
    required String lang,
    required Project project,
    required SlabInputs inputs,
    required PanelResult panel,
    String member = 'Solid slab panel',
    String revision = 'A',
    bool isDemo = false,
    DateTime? date,
    bool compress = true,

    /// The paper the sheet is printed on; A4 when it is not named.
    PdfPageFormat? paper,
  }) async {
    final f = await ReportFonts.load();
    final doc = pw.Document(
      compress: compress,
      title: '$member — ${project.name}',
      author: 'ASTRUCT',
      creator: 'ASTRUCT',
      producer: 'ASTRUCT',
    );
    doc.addPage(
      SlabReport(
        lang: lang,
        project: project,
        inputs: inputs,
        panel: panel,
        member: member,
        revision: revision,
        isDemo: isDemo,
        date: date,
      ).page(f, paper: paper),
    );
    return doc.save();
  }

  /// The combined sheet: every influence line of one beam drawn over its span,
  /// with the values the lines were drawn from in a table under them.
  static Future<Uint8List> influenceSheet({
    required String lang,
    required Project project,
    required BeamModel model,
    required InfluenceSet set,
    double? sectionX,
    String member = 'Influence lines',
    String revision = 'A',
    bool isDemo = false,
    DateTime? date,
    bool compress = true,

    /// The paper the sheet is printed on; A4 when it is not named.
    PdfPageFormat? paper,
  }) async {
    final f = await ReportFonts.load();
    final doc = pw.Document(
      compress: compress,
      title: '$member — ${project.name}',
      author: 'ASTRUCT',
      creator: 'ASTRUCT',
      producer: 'ASTRUCT',
    );
    // The set decides how many sheets it takes: one when the lines fit, and
    // the values first and then the panels when they do not.
    final report = InfluenceReport(
      lang: lang,
      project: project,
      model: model,
      set: set,
      sectionX: sectionX,
      member: member,
      revision: revision,
      date: date,
      isDemo: isDemo,
    );
    for (final page in report.pages(f, paper: paper)) {
      doc.addPage(page);
    }
    return doc.save();
  }
}
