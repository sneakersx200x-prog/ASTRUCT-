import '../engine/design/slab/slab_engine.dart';
import '../engine/input/project/project.dart';
import '../report/doc_l10n.dart';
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

/// What the DXF set can draw from a project, and why it cannot draw the rest.
///
/// The same shape the PDF set's index prints: a module the set cannot read is
/// named with the reason, and not dropped. A set that silently leaves the column
/// out reads as a set that has no column, and a disabled button with no sentence
/// beside it reads as a button that is broken.
class DxfReadiness {
  const DxfReadiness({required this.drawable, required this.absent});

  /// The modules this set can draw, in the order the drawings are written.
  final List<String> drawable;

  /// Module to the reason it is not drawn, in the sheet's words.
  final Map<String, String> absent;

  /// Whether the export button has anything to do.
  bool get canExport => drawable.isNotEmpty;

  /// Every reason on one line, for a screen that has one line to print.
  String get why => absent.entries
      .where((MapEntry<String, String> e) => e.value.isNotEmpty)
      .map((MapEntry<String, String> e) => '${e.key}: ${e.value}')
      .join(' · ');
}

/// The set of shop drawings a project makes, as DXF.
///
/// It draws what [ReportInputs] can read, and names what it cannot. That is
/// deliberately the same boundary the PDF set has: the two documents are two
/// views of one reading of the project, so a module the report cannot read is a
/// module the drawings cannot draw, and saying so in both places is one defect
/// reported once instead of two documents that disagree.
class DxfSet {
  const DxfSet._();

  /// The modules a complete set would carry. Named here so readiness can say
  /// "not drawn" about each one instead of saying nothing.
  static const List<String> modules = <String>['slab', 'beams', 'columns', 'footings'];

  /// What this project can be drawn as, before anything is built.
  ///
  /// Read on its own, without building a document: a screen asks this to decide
  /// whether the button is live, and a button that builds a drawing to find out
  /// whether it can build one is a button that is slow and still wrong.
  static DxfReadiness readiness(ReportInputs read, {String lang = 'en'}) {
    final List<String> drawable = <String>[];
    final Map<String, String> absent = <String, String>{};
    for (final String m in modules) {
      if (m == 'slab') {
        if (read.slab != null && read.panel != null) {
          drawable.add(m);
          continue;
        }
        // The PDF set's own words for the slab: one reader, one reason. When
        // the report has no sentence for it the slab is simply not computed,
        // which is what the index prints too.
        final String reason = read.absent['slab'] ?? '';
        absent[m] = reason.isEmpty ? docTr(lang, 'not computed') : reason;
        continue;
      }
      // The other three are not read from the project yet - by the report or by
      // this set - so there is nothing to draw and the line says which module
      // and why, not "error".
      absent[m] = docTrf(
        lang,
        'the report does not read the {0} from the project yet',
        <String>[docTr(lang, _moduleTitle(m))],
      );
    }
    return DxfReadiness(drawable: drawable, absent: absent);
  }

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

  /// The index line's name for a module, the same words the PDF set uses.
  static String _moduleTitle(String module) => switch (module) {
        'slab' => 'Slab',
        'beams' => 'Beam',
        'columns' => 'Column',
        'footings' => 'Footing',
        _ => module,
      };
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
