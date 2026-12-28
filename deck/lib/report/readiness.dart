import 'doc_l10n.dart';
import 'report_inputs.dart';

/// What a project's documents can carry, and why they cannot carry the rest.
///
/// The PDF set and the DXF set are two views of one reading of the project
/// ([ReportInputs]), so they share one answer: a module the report cannot read is
/// a module the drawings cannot draw, and saying it twice in two places is how
/// the two documents come to disagree.
///
/// A module that is not in the set is named with the reason and never dropped. A
/// cover that silently leaves the column out reads as a set that has no column,
/// and a disabled button with no sentence beside it reads as a button that is
/// broken.
class DocumentReadiness {
  const DocumentReadiness({required this.ready, required this.absent});

  /// The modules the set can carry, in the order the documents print them.
  final List<String> ready;

  /// Module to the reason it is not carried, in the document's own language.
  final Map<String, String> absent;

  /// Whether the export button has anything to do.
  bool get canExport => ready.isNotEmpty;

  /// Every reason on one line, for a screen that has one line to print.
  String get why => absent.entries
      .where((MapEntry<String, String> e) => e.value.isNotEmpty)
      .map((MapEntry<String, String> e) => '${e.key}: ${e.value}')
      .join(' · ');

  /// The modules a complete set would carry, in reading order.
  static const List<String> modules = <String>[
    'slab',
    'beams',
    'columns',
    'footings',
  ];

  /// The one answer, read from the inputs the document is built from.
  ///
  /// Read without building a document: a screen asks this to decide whether the
  /// button is live, and a button that builds a sheet to find out whether it can
  /// build one is a button that is slow and still wrong.
  static DocumentReadiness of(ReportInputs read, {String lang = 'en'}) {
    final List<String> ready = <String>[];
    final Map<String, String> absent = <String, String>{};
    for (final String m in modules) {
      if (m == 'slab') {
        if (read.slab != null && read.panel != null) {
          ready.add(m);
          continue;
        }
        // The reader's own words for the slab: one reader, one reason. When the
        // report has no sentence for it the slab is simply not computed, which
        // is what the index prints too.
        final String reason = read.absent['slab'] ?? '';
        absent[m] = reason.isEmpty ? docTr(lang, 'not computed') : reason;
        continue;
      }
      // The other three are not read from the project yet, so there is nothing
      // to carry and the line says which module and why, not "error".
      absent[m] = docTrf(
        lang,
        'the report does not read the {0} from the project yet',
        <String>[docTr(lang, moduleTitle(m))],
      );
    }
    return DocumentReadiness(ready: ready, absent: absent);
  }

  /// The index line's name for a module, the same words both sets use.
  static String moduleTitle(String module) => switch (module) {
        'slab' => 'Slab',
        'beams' => 'Beam',
        'columns' => 'Column',
        'footings' => 'Footing',
        _ => module,
      };
}
