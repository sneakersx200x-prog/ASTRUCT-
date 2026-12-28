import 'dart:typed_data';

import 'package:pdf/widgets.dart' as pw;

import '../engine/input/project/project.dart';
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
    if (read.seismic != null) {
      members.add(
        SetMember(
          title: docTr(lang, 'Seismic'),
          subtitle: project.name,
          pages: (fonts, firstPage, sheetCount) => <pw.Page>[
            SeismicSheet.page(
              f: fonts,
              lang: lang,
              project: project,
              report: read.seismic!,
              date: date,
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
      date: date,
    );
    return Uint8List.fromList(await set.build());
  }

  /// The members this project can export, and the reason for each one it
  /// cannot - in one call.
  ///
  /// A screen that asks "is this ready" in its own words drifts from the set
  /// the first time either side changes: the button says ready and the set
  /// refuses, or the reverse. The question is answered here, from the same
  /// [ReportInputs] the set is built from, so the list a screen draws and the
  /// document it makes cannot disagree.
  ///
  /// Every member the set knows about comes back, ready or not: a screen that
  /// shows only the ready ones hides the modules the project cannot export,
  /// which is the state the engineer needs to see.
  static List<MemberReadiness> readiness(
    Project? project, {
    String lang = 'en',
    bool plates = false,
  }) {
    if (project == null) {
      return <MemberReadiness>[
        for (final String m in memberOrder)
            MemberReadiness(
            m,
            title: docTr(lang, _memberTitle(m)),
            reason: docTr(lang, 'no project is open'),
          ),
      ];
    }
    final ReportInputs read = ReportInputs.of(project);
    final bool slabReady = read.slab != null && read.panel != null;
    return <MemberReadiness>[
      for (final String m in memberOrder)
        MemberReadiness(
          m,
          title: docTr(lang, _memberTitle(m)),
          reason: switch (m) {
            'slab' => slabReady
                ? ''
                : (read.absent['slab'] ??
                    docTr(lang, 'the slab screen has saved no panel the engine designed')),
            'seismic' => read.seismic != null
                ? ''
                : (read.absent['seismic'] ??
                    docTr(lang, 'the seismic screen has saved no input the engine ran')),
            shopDrawingsModule => plates
                ? ''
                : docTr(lang, 'the composer has not laid out the plates'),
            // A module with no sheet builder in the set is not ready, however
            // full the project is: a button over a sheet that does not exist is
            // the same lie as a button over one the set will drop.
            _ => read.absent[m] ??
                docTr(lang, 'the set has no sheet for this module yet'),
          },
        ),
    ];
  }

  /// The module key the composer writes its plates under. A key, not a label:
  /// the name the engineer reads comes from [_memberTitle] and the dictionary.
  // sheet: deliberately English - a module key, and the label is looked up by it.
  static const String shopDrawingsModule = 'shop drawings';

  /// The members the set can carry, in the order the engineer reads them.
  static const List<String> memberOrder = <String>[
    'slab',
    'seismic',
    'columns',
    'beams',
    'footings',
    'walls',
    'plan',
    shopDrawingsModule,
  ];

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

/// One member of the set, and whether the project can export it.
class MemberReadiness {
  const MemberReadiness(this.module, {this.title = '', this.reason = ''});

  /// The module key the set knows this member by.
  final String module;

  /// The member's name in the reader's language: what the screen puts on the
  /// row. The key is for the caller to switch on, the title is for the man.
  final String title;

  /// Why it cannot be exported, in the sheet's words. Empty when it can.
  final String reason;

  bool get ready => reason.isEmpty;
}
