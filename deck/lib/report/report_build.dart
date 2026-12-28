import 'dart:typed_data';

import 'package:pdf/widgets.dart' as pw;

import '../engine/design/seismic/seismic_engine.dart';
import 'identity.dart';
import '../engine/design/slab/slab_engine.dart';
import '../engine/input/project/project.dart';
import 'doc_l10n.dart';
import 'report_fonts.dart';
import 'seismic_report.dart';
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
    // The sheet's own name is a key in the dictionary, not a literal that
    // happens to be English: the guard on sheet labels counts a bare string.
    final String name = member ?? docTr(lang, 'Seismic design sheet');
    final doc = pw.Document(
      compress: compress,
      title: '$member — ${project.name}',
      author: kAppName,
      creator: kAppName,
      producer: kAppName,
    );
    doc.addPage(
      slabSheetPage(
        lang: lang,
        project: project,
        inputs: inputs,
        panel: panel,
        member: member,
        revision: revision,
        isDemo: isDemo,
        date: date,
        f: f,
      ),
    );
    return doc.save();
  }

  /// The same sheet as a page, for a set that is already holding a document.
  ///
  /// A set cannot add another document's bytes to its own: the pages are what
  /// it takes. The builder and the set therefore share this one function, so a
  /// sheet in a set is the sheet the button makes and not a second version of
  /// it.
  static pw.Page slabSheetPage({
    required String lang,
    required Project project,
    required SlabInputs inputs,
    required PanelResult panel,
    required ReportFonts f,
    required String member,
    String revision = 'A',
    bool isDemo = false,
    DateTime? date,
  }) =>
      SlabReport(
        lang: lang,
        project: project,
        inputs: inputs,
        panel: panel,
        member: member,
        revision: revision,
        isDemo: isDemo,
        date: date,
      ).page(f);

  /// The seismic sheet's pages, for the set that composes the document.
  ///
  /// There was a second builder here that returned a whole PDF of this one
  /// sheet, and nothing in lib called it: the set is the only entry point that
  /// turns a project into a document, so a standalone builder was a copy of the
  /// same sheet waiting to disagree with it. The sheet is constructed here and
  /// nowhere else; the set asks for its pages.
  static List<pw.Page> seismicSheetPages({
    required String lang,
    required Project project,
    required SeismicReport report,
    required ReportFonts f,
    String? member,
    String revision = 'A',
    bool isDemo = false,
    DateTime? date,
    int sheetNumber = 1,
    int sheetCount = 1,
  }) {
    // The sheet's own name is a key in the dictionary, not a literal that
    // happens to be English: the guard on sheet labels counts a bare string.
    final String name = member ?? docTr(lang, 'Seismic design sheet');
    return SeismicSheet(
      lang: lang,
      project: project,
      report: report,
      member: name,
      revision: revision,
      isDemo: isDemo,
      date: date,
      sheetNumber: sheetNumber,
      sheetCount: sheetCount,
    ).pages(f);
  }
}
