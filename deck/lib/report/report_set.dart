import 'dart:typed_data';

import 'package:pdf/widgets.dart' as pw;

import '../engine/design/model/building_model.dart';
import '../engine/design/model/model_from_project.dart';
import '../engine/input/project/project.dart';
import 'doc_l10n.dart';
import 'report_build.dart';
import 'report_fonts.dart';
import '../engine/design/column/column_engine.dart';
import '../engine/design/foundation/footing_engine.dart';
import '../engine/design/loads/beam_loads.dart';
import '../engine/results/project_reading.dart';
import 'beam_report.dart';
import 'column_report.dart';
import 'footing_report.dart';
import 'plan_page.dart';
import 'quantities_page.dart';
import 'readiness.dart';
import 'report_inputs.dart';
import 'scope_page.dart';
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

  /// What the set can carry for a project, before any page is built.
  ///
  /// The same answer the drawings get, from the same [ReportInputs]: a module
  /// the report cannot read is a module neither document carries, and a screen
  /// asks this before it offers the button instead of pressing it to find out.
  static DocumentReadiness readiness(ReportInputs read, {String lang = 'en'}) =>
      DocumentReadiness.of(read, lang: lang);

  /// The set a project makes, as a PDF.
  static Future<Uint8List> build({
    required Project project,
    required String lang,
    DateTime? date,
    ReportInputs? inputs,
    String revision = 'A',
    /// The plates, from the composer. A caller that has laid out a plate set
    /// hands its pages here and they join this document; the seam is a
    /// parameter rather than a second entry point, so there is one place that
    /// decides what the project's report contains.
    List<pw.Page> Function(ReportFonts fonts)? plates,
  }) async {
    final ReportInputs read = inputs ?? ReportInputs.of(project);
    final List<SetMember> members = <SetMember>[];
    // The plan is read from the model, and drawn before the members are built:
    // a member's pages are made synchronously, so a picture that has to be
    // rendered first is rendered here and handed in.
    final BuildingModel? model = modelFor3D(project);
    final Uint8List? plan = model == null || model.panels.isEmpty
        ? null
        : await PlanPage.png(model);
    // The bill and the checks, from the one reading the results screen reads.
    // A chain that throws is named in the index rather than taking the whole
    // report down: a set with a slab sheet and a named gap is a set an engineer
    // can still use, and one that fails to build is not.
    ProjectReading? reading;
    String? readingWhy;
    if (model != null && model.panels.isNotEmpty) {
      try {
        reading = ProjectReading.read(project: project, model: model);
      } catch (e) {
        readingWhy = '$e';
      }
    }
    // The columns and the footings, from the same reading: a set that printed
    // the bill and the checks over a building whose columns have no sheet was a
    // report of a design the engineer could not read. A group the engine refused
    // still gets its page - the page names the refusal - because a missing sheet
    // reads as a column nobody designed.
    final ColumnsDesign? columns = reading?.columns;
    if (columns != null && columns.groups.isNotEmpty) {
      members.add(
        SetMember(
          title: docTr(lang, 'Columns'),
          subtitle: project.name,
          pages: (fonts, firstPage, sheetCount) => <pw.Page>[
            for (final ColumnGroupResult g in columns.groups)
              ColumnSheet.page(
                f: fonts,
                lang: lang,
                project: project,
                group: g,
                coverMm: columns.config.coverMm,
                revision: revision,
                date: date ?? DateTime.now(),
                sheetNumber: firstPage,
                sheetCount: sheetCount,
              ),
          ],
        ),
      );
    }
    final FootingsDesign? footings = reading?.footings;
    if (footings != null && footings.results.isNotEmpty) {
      members.add(
        SetMember(
          title: docTr(lang, 'Footings'),
          subtitle: project.name,
          pages: (fonts, firstPage, sheetCount) => <pw.Page>[
            for (final FootingResult r in footings.results)
              FootingSheet.page(
                f: fonts,
                lang: lang,
                project: project,
                result: r,
                coverMm: footings.config.coverOverrideMm ?? footings.config.coverMm,
                barDiaMm: 16,
                revision: revision,
                date: date ?? DateTime.now(),
                sheetNumber: firstPage,
                sheetCount: sheetCount,
              ),
          ],
        ),
      );
    }
    // The beams, one sheet per line. The design comes from
    // `designBeamLineWithLoads` - the function the column design itself calls
    // for every line it frames - over the same grades, so a beam sheet cannot
    // disagree with the column it meets. A line the engine refuses produces no
    // design and gets no sheet; the bill names it, and the set does not print a
    // blank section in its place.
    final List<(String, BeamLineDesign)> beams = <(String, BeamLineDesign)>[];
    if (model != null && columns != null) {
      for (final BeamLine line in model.beamLines) {
        final BeamLineDesign? d = designBeamLineWithLoads(
          model,
          line,
          fcu: columns.config.fcu,
          fy: columns.config.fy,
        );
        if (d != null) beams.add((line.name, d));
      }
    }
    if (beams.isNotEmpty) {
      members.add(
        SetMember(
          title: docTr(lang, 'Beams'),
          subtitle: project.name,
          pages: (fonts, firstPage, sheetCount) => <pw.Page>[
            for (final (String name, BeamLineDesign d) in beams)
              BeamSheet.page(
                f: fonts,
                lang: lang,
                project: project,
                design: d.design,
                result: d.result,
                inputs: d.inputs,
                member: 'Beam $name',
                revision: revision,
                date: date ?? DateTime.now(),
                sheetNumber: firstPage,
                sheetCount: sheetCount,
              ),
          ],
        ),
      );
    }
    if (read.slab != null && read.panel != null) {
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
            ),
          ],
        ),
      );
    }
    for (final MapEntry<String, String> e in read.absent.entries) {
      if (e.value.isEmpty) continue;
      members.add(
        SetMember(
          title: docTr(lang, _memberTitle(e.key)),
          subtitle: '',
          absent: true,
          reason: e.value,
          pages: (fonts, firstPage, sheetCount) => <pw.Page>[],
        ),
      );
    }
    if (reading != null && model != null) {
      final ProjectReading r = reading;
      members.add(
        SetMember(
          title: docTr(lang, 'Quantities and checks'),
          subtitle: project.name,
          pages: (fonts, firstPage, sheetCount) => <pw.Page>[
            QuantityPage.page(
              f: fonts,
              lang: lang,
              project: project,
              reading: r,
              model: model,
              member: 'Quantities and checks',
              revision: revision,
              date: date ?? DateTime.now(),
              sheetNumber: firstPage,
              sheetCount: sheetCount,
            ),
          ],
        ),
      );
    } else if (readingWhy != null) {
      members.add(
        SetMember(
          title: docTr(lang, 'Quantities and checks'),
          subtitle: '',
          absent: true,
          reason: readingWhy,
          pages: (fonts, firstPage, sheetCount) => <pw.Page>[],
        ),
      );
    }
    if (plan != null && model != null) {
      members.add(
        SetMember(
          title: docTr(lang, 'Structural plan'),
          subtitle: project.name,
          pages: (fonts, firstPage, sheetCount) => <pw.Page>[
            PlanPage.page(
              f: fonts,
              lang: lang,
              project: project,
              model: model,
              drawing: plan,
              member: 'Structural plan',
              revision: revision,
              date: date ?? DateTime.now(),
              sheetNumber: firstPage,
              sheetCount: sheetCount,
            ),
          ],
        ),
      );
    }
    // The page that says what the app does not design. It joins the set only
    // when the set has something in it: a cover over a scope page is the empty
    // report this builder refuses, and a limit is a limit of a set and not a
    // substitute for one.
    if (members.isNotEmpty) {
      members.add(
        SetMember(
          title: docTr(lang, "Outside the app's scope"),
          subtitle: '',
          pages: (fonts, firstPage, sheetCount) => <pw.Page>[
            ScopePage.page(
              f: fonts,
              lang: lang,
              project: project,
              member: "Outside the app's scope",
              revision: revision,
              date: date ?? DateTime.now(),
              sheetNumber: firstPage,
              sheetCount: sheetCount,
            ),
          ],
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
    if (members.isEmpty) {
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
      revision: revision,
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
  static List<pw.Page> platePages() => <pw.Page>[];
}
