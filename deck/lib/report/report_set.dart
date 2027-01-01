import 'dart:typed_data';

import 'package:pdf/widgets.dart' as pw;

import '../engine/design/model/building_model.dart';
import '../engine/design/slab/slab_ribbed_for_model.dart';
import '../engine/input/project/project.dart';
import '../engine/results/project_reading.dart';
import 'doc_l10n.dart';
import 'element_summary.dart';
import 'plate_pages.dart';
import 'report_build.dart';
import 'panelled_report.dart';
import 'project_data_report.dart';
import 'report_fonts.dart';
import 'report_inputs.dart';
import 'set_report.dart';

/// The one entry point that turns a project into a document.
///
/// Everything under this folder could make a sheet and nothing could make a
/// report: the builders had no caller, so the app could not produce a document
/// at all. This is the caller. It reads the project, builds a member for every
/// module the project can supply, names every module it cannot, and hands the
/// whole set back as bytes.
///
/// The shop drawings hang here too: [platePages] is where the composer and the
/// register are called, so a plate set is part of the same document and not a
/// second button with its own idea of what the project contains.
class ReportSet {
  const ReportSet._();

  /// The set a project makes, as a PDF.
  static Future<Uint8List> build({
    required Project project,
    required String lang,
    DateTime? date,
    ReportInputs? inputs,

    /// The plates, from the composer. A caller that has laid out a plate set
    /// hands its pages here and they join this document; the seam is a
    /// parameter rather than a second entry point, so there is one place that
    /// decides what the project's report contains.
    List<pw.Page> Function(ReportFonts fonts)? plates,

    /// The designs the project already computed, when the caller has them.
    /// A caller that hands the reading here gets the column sheets in the set;
    /// nothing is solved twice, and the pages are the same design the screens
    /// showed.
    ProjectReading? reading,

    /// The building the project describes, when the caller has it. The slab
    /// panel's design load comes from here: the stored key is a copy, and a
    /// copy nobody refreshes is a number from another day.
    BuildingModel? model,
  }) async {
    final ReportInputs read =
        inputs ?? ReportInputs.of(project, model: model, lang: lang);
    // The designs the set prints are the caller's, and only the caller's.
    //
    // This used to solve the project here when no reading was handed in, so a
    // press could not write a set with no columns in it. The solve is the whole
    // reading - 4,487 ms of a blocked frame on the reference project, measured
    // on `4a270f0` - and it ran on the main isolate at the moment a man pressed
    // the button, which is the hang this work exists to remove. The app no
    // longer calls this with a null reading: its button waits for the reading
    // it already runs off the UI thread, and says it is computing instead of
    // making the file. A set built from a null reading still prints every
    // member that does not need a design (the cover, the index, the slab), and
    // the columns and beams it cannot print are the caller's to supply - which
    // is what the `reading` parameter is for.
    final ProjectReading? designs = reading;
    final List<SetMember> members = <SetMember>[];
    // A ribbed building's slabs are ribbed: the one-way solid sheet would print
    // a member that is not in the building, and its title was the only place
    // that said so.
    final RibbedPanels ribbed = model == null
        ? const RibbedPanels(
            panels: <RibbedPanel>[],
            missing: <String>[],
            refused: <String>[],
          )
        : ribbedPanelsForModel(model);
    for (final RibbedPanel panel in ribbed.panels) {
      members.add(
        SetMember(
          title: docTr(lang, 'Ribbed slab'),
          subtitle: '${project.name} · ${panel.id}',
          pages: (fonts, firstPage, sheetCount) => <pw.Page>[
            ReportBuild.ribbedSlabSheetPage(
              lang: lang,
              project: project,
              panel: panel,
              f: fonts,
              date: date,
              sheetNumber: firstPage,
              sheetCount: sheetCount,
            ),
          ],
        ),
      );
    }
    if (ribbed.panels.isEmpty && read.slab != null && read.panel != null) {
      members.add(
        SetMember(
          title: docTr(lang, 'Slab'),
          subtitle: project.name,
          pages: (fonts, firstPage, sheetCount) => <pw.Page>[
            ReportBuild.slabSheetPage(
              lang: lang,
              project: project,
              inputs: read.slab!,
              panel: read.panel!,
              f: fonts,
              member: docTr(lang, 'Solid slab panel'),
              date: date,
              sheetNumber: firstPage,
              sheetCount: sheetCount,
            ),
          ],
        ),
      );
    }
    // The column sheets: the groups the design already made, one page each.
    //
    // The set said "the project holds no designs for them" over a column
    // design the app had already computed and printed on its own page. The
    // reading carries it; this is the reader.
    // The project's own sheet: the inputs the design was made on, the site,
    // and every value the app chose itself. It comes first because it is what
    // a reviewer reads first, and it carries the site rather than giving it a
    // sheet of its own: a place and three readings do not fill a sheet.
    members.add(
      SetMember(
        title: docTr(lang, 'Project data'),
        subtitle: project.name,
        pages: (fonts, firstPage, sheetCount) => <pw.Page>[
          ProjectDataReport.page(
            project: project,
            lang: lang,
            f: fonts,
            reading: reading,
            date: date,
            sheetNumber: firstPage,
            sheetCount: sheetCount,
          ),
        ],
      ),
    );

    // One sheet per element type, from the reading the set prints: the column
    // groups, the beam lines, the pads, the caps, the stair and the ties were
    // designed and had no member, so the file held the slab and the shop
    // drawings and read as a report of half a building. The slab's own sheet
    // above is the slab's page; the summary list leaves it out so one element
    // is not two sheets.
    if (designs != null) {
      members.addAll(
        elementSummaryMembers(
          project: project,
          lang: lang,
          reading: designs,
          date: date,
          except: const <ElementFamily>{ElementFamily.slab},
        ),
      );
    }

    // The crossed beams: a module the screen designs and the set printed
    // nothing about, which made it half a module. It is a member only when the
    // project holds a panel; a set that listed a page of blanks would be
    // telling the reviewer the panel exists.
    final List<(String, String)> panelled = panelledReportRows(project, lang);
    if (panelled.isNotEmpty) {
      members.add(
        SetMember(
          title: docTr(lang, 'Crossed beams'),
          subtitle: project.name,
          pages: (fonts, firstPage, sheetCount) => <pw.Page>[
            PanelledReport.page(
              project: project,
              lang: lang,
              f: fonts,
              date: date,
              sheetNumber: firstPage,
              sheetCount: sheetCount,
            ),
          ],
        ),
      );
    }

    // A family the project asked for and the chain could not design is named
    // on the index with the reason. The list used to hold the slab and nothing
    // else - `read.absent` only ever carries the slab - so a project whose
    // columns were refused printed a cover that said nothing about them, which
    // reads as a set that has no such member.
    if (designs != null) {
      for (final ElementFamily family in ElementFamily.values) {
        if (family == ElementFamily.slab) continue;
        final String? why = family.absentIn(designs, project, lang);
        if (why == null) continue;
        members.add(
          SetMember(
            title: docTr(lang, family.titleIn('en')),
            subtitle: '',
            absent: true,
            reason: why,
            pages: (fonts, firstPage, sheetCount) => <pw.Page>[],
          ),
        );
      }
    }
    for (final MapEntry<String, String> e in read.absent.entries) {
      // An empty reason is a member the reader could not read and will not
      // explain on paper: it is still named, because a set that silently
      // leaves the slab out reads as a set that has no slab.
      members.add(
        SetMember(
          title: docTr(lang, _memberTitle(e.key)),
          subtitle: '',
          absent: true,
          reason: docGap(lang, e.value),
          pages: (fonts, firstPage, sheetCount) => <pw.Page>[],
        ),
      );
    }
    if (plates != null) {
      members.add(
        SetMember(
          title: docTr(lang, 'Shop drawings'),
          subtitle: project.name,
          pages: (fonts, firstPage, sheetCount) => plates(fonts),
        ),
      );
    }
    // A cover over no sheets is not a report: the same refusal the set makes,
    // said here because the set is built from a member list this file decided.
    // "Nothing computed" is a sentence about content, not about the list: a
    // member that only says why it is missing is a member that carries no
    // sheet, and a set of those is the same empty cover. A set that carries
    // one computed member - the columns, with the beams still waiting - is a
    // report and prints.
    // What the set can print, as opposed to what it can list: the project's
    // own sheet is added for every project, including one that holds a name
    // and nothing else, so "the list is not empty" was never the question.
    // A project that carries a design, a slab section, a panel or a plate set
    // has something to print; one that carries none of them has a cover over
    // no sheets, whatever the list holds.
    final bool carriesSomething = designs != null ||
        read.slab != null ||
        panelled.isNotEmpty ||
        plates != null ||
        ribbed.panels.isNotEmpty;
    if (members.isEmpty ||
        members.every((SetMember m) => m.absent) ||
        !carriesSomething) {
      throw SetReportEmpty(
        docTrf(
          lang,
          'Nothing is computed for "{0}", so there is no report to make: the '
          'set would be a cover over no sheets.',
          <String>[project.name],
        ),
      );
    }
    final SetReport set = SetReport(
      lang: lang,
      project: project,
      members: members,
      date: date,
    );
    return Uint8List.fromList(await set.build());
  }

  /// The member's name on the index, from the module key.
  static String _memberTitle(String module) => switch (module) {
    'slab' => 'Slab',
    'columns' => 'Column',
    'beams' => 'Beam',
    'footings' => 'Footing',
    _ => module,
  };

  /// The plates the composer lays out, one page each.
  ///
  /// Empty here on purpose: the composer and the register belong to the shop
  /// drawings, and this is the one place they hang off - [build]'s `plates`
  /// parameter. A plate set is part of the project's report and not a second
  /// button with its own idea of what the project holds.
  static List<pw.Page> platePages({
    required BuildingModel model,
    required Project project,
    required ReportFonts fonts,
    List<String>? refusals,
  }) => <pw.Page>[
    // The beams first, then the pads they sit on: the set a reader opens
    // in the order he builds it, and every plate comes from the same model
    // and the same project.
    ...beamPlatePages(
      model: model,
      project: project,
      latin: fonts.latin,
      arabic: fonts.arabic,
      refusals: refusals,
    ),
    ...footingPlatePages(
      model: model,
      project: project,
      latin: fonts.latin,
      arabic: fonts.arabic,
      refusals: refusals,
    ),
  ];
}
