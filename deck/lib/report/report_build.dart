import 'dart:typed_data';

import 'package:pdf/widgets.dart' as pw;

import '../engine/design/slab/flat_slab.dart';
import '../engine/design/slab/slab_engine.dart';
import '../engine/input/project/project.dart';
import 'flat_slab_report.dart';
import 'report_fonts.dart';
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
      ).page(f),
    );
    return doc.save();
  }

  /// The flat slab's two sheets, from the engine's own inputs and result.
  ///
  /// [defaultFields] is the count the screen keeps: while the project still
  /// holds the app's own suggestions the sheet says NOT COMPUTED, which is the
  /// same word the screen carries and not a second opinion.
  static Future<Uint8List> flatSlabSheet({
    required String lang,
    required Project project,
    required FlatSlabInput inputs,
    required FlatSlabResult result,
    String member = 'Flat slab panel',
    String revision = 'A',
    bool isDemo = false,
    DateTime? date,
    int defaultFields = 0,
    bool compress = true,
  }) async {
    final f = await ReportFonts.load();
    final doc = pw.Document(
      compress: compress,
      title: '$member \u2014 ${project.name}',
      author: 'ASTRUCT',
      creator: 'ASTRUCT',
      producer: 'ASTRUCT',
    );
    final writer = FlatSlabReport(
      lang: lang,
      project: project,
      input: inputs,
      result: result,
      member: member,
      revision: revision,
      isDemo: isDemo,
      date: date,
      defaultFields: defaultFields,
    );
    doc
      ..addPage(writer.page(f))
      ..addPage(writer.detailingPage(f));
    return doc.save();
  }
}
