import '../engine/design/slab/slab_engine.dart';
import '../engine/input/project/project.dart';
import '../report/doc_l10n.dart';
import '../report/readiness.dart';
import '../report/report_action.dart' show ReportAction;
import '../report/report_inputs.dart';
import 'dxf_document.dart';
import 'slab_dxf.dart';

/// One element's shop drawing, ready to be written as a `.dxf`.
///
/// A drawing on its own is not an export: every builder in this folder returned
/// a [DxfDocument] and nothing in the app could hand one to the engineer, which
/// is the same fault the PDF report had before [ReportSet] existed - a writer
/// with no caller. This is the caller for the drawings, and it takes the same
/// [ReportInputs] the PDF set takes, so the two documents cannot disagree about
/// what the project holds.
class DxfSheet {
  const DxfSheet({
    required this.member,
    required this.title,
    required this.projectName,
    required this.document,
  });

  /// The module the drawing is of: `slab`, `beams`, `columns`, `footings`.
  final String member;

  /// What the drawing is called on the sheet and in the index.
  final String title;

  final String projectName;
  final DxfDocument document;

  /// The file itself. Written here and not by the caller, so the bytes a test
  /// measures are the bytes the engineer opens.
  String get dxf => document.toDxf();

  /// The name a man looks for later: the member, then the project.
  String get fileName =>
      ReportAction.fileName(title, projectName, extension: 'dxf');
}

/// What the DXF set can draw, in the one shape the PDF set answers in too.
///
/// The name is kept because the drawings' callers ask the drawings' question;
/// the answer is [DocumentReadiness], read from the same [ReportInputs] the
/// report reads, so the two documents cannot disagree about the project.
typedef DxfReadiness = DocumentReadiness;

/// The set of shop drawings a project makes, as DXF.
///
/// It draws what [ReportInputs] can read, and names what it cannot. That is
/// deliberately the same boundary the PDF set has: the two documents are two
/// views of one reading of the project, so a module the report cannot read is a
/// module the drawings cannot draw, and saying so in both places is one defect
/// reported once instead of two documents that disagree.
class DxfSet {
  const DxfSet._();

  /// What this project can be drawn as, before anything is built.
  ///
  /// The same answer the PDF set gets, from the same reading of the project: a
  /// module the report cannot read is a module the drawings cannot draw.
  static DxfReadiness readiness(ReportInputs read, {String lang = 'en'}) =>
      DocumentReadiness.of(read, lang: lang);

  /// The drawings, from the project and from nothing else.
  ///
  /// Empty when [ReportInputs] reads nothing: a set of no drawings is refused by
  /// the caller rather than written as a file with a header and no entity.
  static List<DxfSheet> build({
    required Project project,
    ReportInputs? inputs,
    String lang = 'en',
    String revision = 'A',
    String member = 'Solid slab panel',
  }) {
    final ReportInputs read = inputs ?? ReportInputs.of(project);
    final List<DxfSheet> out = <DxfSheet>[];
    if (read.slab != null && read.panel != null) {
      out.add(
        DxfSheet(
          member: 'slab',
          title: docTr(lang, member),
          projectName: project.name,
          document: SlabDxf.document(
            project: project,
            inputs: read.slab!,
            panel: read.panel!,
            member: docTr(lang, member),
            revision: revision,
            lang: lang,
          ),
        ),
      );
    }
    return out;
  }

}

/// A slab the project holds but that no panel can be designed from is not a
/// drawing: [SlabInputs] with no [PanelResult] is a section with no design, and
/// a shop drawing of it would print bars nobody sized.
///
/// Kept as a named refusal so a caller can say what is missing instead of
/// writing an empty file.
class DxfSetEmpty implements Exception {
  DxfSetEmpty(this.message);
  final String message;

  @override
  String toString() => message;
}
