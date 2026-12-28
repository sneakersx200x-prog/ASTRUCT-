import 'dart:typed_data';

import 'package:pdf/widgets.dart' as pw;

import '../engine/design/seismic/seismic_engine.dart';
import '../engine/input/project/project.dart';
import '../engine/results/seismic_base_shear.dart';
import 'doc_l10n.dart';
import 'report_build.dart';
import 'report_fonts.dart';
import 'report_inputs.dart';
import 'seismic_report.dart';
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
  }) async {
    final ReportInputs read = inputs ?? ReportInputs.of(project);
    final List<SetMember> members = <SetMember>[];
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
    if (plates != null) {
      members.add(
        SetMember(
          title: docTr(lang, 'Shop drawings'),
          subtitle: project.name,
          pages: (fonts, firstPage, sheetCount) => plates(fonts),
        ),
      );
    }
    // The seismic action, read from the project's own input blob. The sheet
    // existed and nothing in lib asked for it: `seismicReportOf` had no caller,
    // so a project whose seismic page was filled printed a report with no
    // seismic sheet, and a reader took the silence for a building with no
    // seismic action.
    final ({SeismicReport? report, String reason}) seismic =
        seismicFor(project);
    final SeismicReport? seismicReport = seismic.report;
    if (seismicReport != null) {
      members.add(
        SetMember(
          title: docTr(lang, 'Seismic'),
          subtitle: project.name,
          pages: (fonts, firstPage, sheetCount) => <pw.Page>[
            ...SeismicSheet(
              lang: lang,
              project: project,
              report: seismicReport,
              member: docTr(lang, 'Seismic'),
              date: date,
              sheetNumber: firstPage,
              sheetCount: sheetCount,
            ).pages(fonts),
          ],
        ),
      );
    } else if (members.isNotEmpty) {
      // Named, not dropped: a set that leaves the seismic action out reads as a
      // set that checked and found none.
      members.add(
        SetMember(
          title: docTr(lang, 'Seismic'),
          subtitle: '',
          absent: true,
          reason: seismic.reason,
          pages: (fonts, firstPage, sheetCount) => <pw.Page>[],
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
      date: date,
    );
    return Uint8List.fromList(await set.build());
  }

  /// The seismic run this project's report carries, or why it carries none.
  ///
  /// One place decides it, so the sheet and the index cannot disagree about
  /// whether the project has a seismic action: the index row and the sheet are
  /// built from the same answer.
  static ({SeismicReport? report, String reason}) seismicFor(Project project) {
    final SeismicReport? report = seismicReportOf(project);
    if (report == null) {
      return (
        report: null,
        reason: 'the seismic page has not been filled for this project',
      );
    }
    return (report: report, reason: '');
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
