import 'dart:typed_data';

import 'package:pdf/widgets.dart' as pw;

import '../engine/design/slab/slab_engine.dart';
import '../engine/design/stair/stair_detailing.dart';
import '../engine/input/project/project.dart';
import 'report_fonts.dart';
import 'slab_report.dart';
import 'stair_report.dart';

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
        sheetCount: 2,
      ).page(f),
    );
    return doc.save();
  }

  /// The stair sheet, from the engine's own detail.
  static Future<Uint8List> stairSheet({
    required String lang,
    required Project project,
    required StairDetail detail,
    String member = 'Stair',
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
      StairReport(
        lang: lang,
        project: project,
        detail: detail,
        member: member,
        revision: revision,
        isDemo: isDemo,
        date: date,
        sheetCount: 2,
      ).page(f),
    );
    doc.addPage(
      StairReport(
        lang: lang,
        project: project,
        detail: detail,
        member: member,
        revision: revision,
        isDemo: isDemo,
        date: date,
        sheetNumber: 2,
        sheetCount: 2,
      ).drawingPage(f),
    );
    return doc.save();
  }
}
