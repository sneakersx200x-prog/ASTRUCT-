// The project's own sheet: what this design was made on.
//
// A reviewer opens a report at the project before he opens it at any member.
// Without this sheet the numbers have no context: a slab designed on an f_cu
// nobody wrote down, a wind pressure on an exposure nobody stated, and a set
// of assumptions the app made quietly on the way. The sheet names the inputs,
// names the site, and lists - in one place - every value the app chose itself.
//
// Nothing here computes. Each row is read from the project's own record, and a
// row whose value the project does not hold is printed as not entered rather
// than as a plausible default: the difference between a datum and a default is
// the difference this sheet exists to show.
import 'package:pdf/widgets.dart' as pw;

import '../engine/input/project/climate_project.dart';
import '../engine/input/project/geotech_project.dart';
import '../engine/input/project/project.dart';
import '../engine/input/project/wind_project.dart';
import '../engine/input/tools/wind_tables.dart';
import '../engine/results/project_reading.dart';
import 'doc_l10n.dart';
import 'report_fonts.dart';
import 'report_shell.dart';
import 'site_report.dart';

/// The project's facts, as the sheet prints them.
List<(String, String)> projectDataRows(Project project, String lang) {
  final bool ar = DocLang.isArabic(lang);
  final List<(String, String)> rows = <(String, String)>[
    (docTr(lang, 'The project'), project.name),
  ];
  final String? client = project.value<String>('project', 'client');
  if (client != null && client.trim().isNotEmpty) {
    rows.add((docTr(lang, 'The client'), client));
  }
  rows.add((
    docTr(lang, 'The design code'),
    'ECP 203-2025 · ${docTr(lang, 'the concrete code')}',
  ));
  rows.add((
    docTr(lang, 'The loads code'),
    'ECP 201-2012 · ${docTr(lang, 'wind chapter 7 and seismic chapter 8')}',
  ));

  final double? fcu = project.value<num>('slab', 'fcu')?.toDouble();
  final double? fy = project.value<num>('slab', 'fy')?.toDouble();
  final double? cover = project.value<num>('cover', 'slab')?.toDouble();
  final double? live = project.value<num>('loads', 'live')?.toDouble();
  rows.add((
    docTr(lang, 'f_cu'),
    fcu == null ? docTr(lang, 'not entered') : '${fcu.toStringAsFixed(0)} N/mm²',
  ));
  rows.add((
    docTr(lang, 'f_y'),
    fy == null ? docTr(lang, 'not entered') : '${fy.toStringAsFixed(0)} N/mm²',
  ));
  rows.add((
    docTr(lang, 'The cover'),
    cover == null
        ? docTr(lang, 'not entered')
        : '${cover.toStringAsFixed(0)} mm · table 4-13',
  ));

  final WindPage? wind = decodeWindPage(
    project.value<String>(kWindModule, kWindInputKey),
  );
  final WindExposure? exposure = wind?.inputs.exposure;
  rows.add((
    docTr(lang, 'The exposure'),
    exposure == null
        ? docTr(lang, 'not entered: no exposure was assumed')
        : '${exposure.label} · table (7-3) p.7-88',
  ));
  rows.add((
    docTr(lang, 'The live load'),
    live == null
        ? docTr(lang, 'not entered')
        : '${live.toStringAsFixed(2)} kN/m²',
  ));

  final GeotechInputs ground = geotechOf(project);
  rows.add((
    docTr(lang, 'The founding level'),
    ground.foundingDepthM <= 0
        ? docTr(lang, 'not entered')
        : '${ground.foundingDepthM.toStringAsFixed(2)} m ${docTr(lang, 'below ground')}',
  ));
  if (ar) return rows;
  return rows;
}

/// Every value the app chose itself, in one list.
///
/// Two kinds sit here and they are not the same thing, so each line says which
/// it is: a value the app assumed (and the design was made on it), and an
/// input the project never stated (and the app assumed nothing in its place).
/// The second kind is a refusal the reviewer has to see, and a sheet that
/// listed only the first would read as if the second did not exist.
List<String> projectAssumptionLines(
  Project project,
  ProjectReading? reading,
  String lang,
) {
  final List<String> out = <String>[];
  for (final String a in reading?.assumedFootingInputs ?? const <String>[]) {
    out.add('${docTr(lang, 'assumed')}: $a');
  }
  final WindPage? wind = decodeWindPage(
    project.value<String>(kWindModule, kWindInputKey),
  );
  if (wind?.inputs.exposure == null) {
    out.add(
      '${docTr(lang, 'not assumed')}: '
      '${docTr(lang, 'the exposure is not entered, so no k was read')}',
    );
  }
  if (project.value<num>('cover', 'slab') == null) {
    out.add(
      '${docTr(lang, 'not assumed')}: '
      '${docTr(lang, 'the cover is not entered, so no cover was chosen for it')}',
    );
  }
  final ClimateInput? climate = decodeClimateInput(
    project.value<String>(kClimateModule, kClimateInputKey),
  );
  if (climate?.placeId == null) {
    out.add(
      '${docTr(lang, 'not assumed')}: '
      '${docTr(lang, 'no site is recorded, so no wind speed and no zone were read')}',
    );
  }
  return out;
}

/// The project data sheet.
class ProjectDataReport {
  const ProjectDataReport._();

  static pw.Page page({
    required Project project,
    required String lang,
    required ReportFonts f,
    ProjectReading? reading,
    DateTime? date,
    int sheetNumber = 1,
    int sheetCount = 1,
  }) {
    final List<(String, String)> facts = projectDataRows(project, lang);
    final List<(String, String)> site = siteReportRows(project, lang);
    final List<String> assumptions = projectAssumptionLines(
      project,
      reading,
      lang,
    );

    pw.Widget block(String heading, List<(String, String)> rows) =>
        ReportShell.section(f, lang, heading, <pw.Widget>[
          for (final (String, String) r in rows)
            pw.Row(
              children: <pw.Widget>[
                ReportShell.cell(f, lang, r.$1, 96),
                ReportShell.cell(f, lang, r.$2, 150),
              ],
            ),
        ]);

    return ReportShell.page(
      f: f,
      lang: lang,
      member: docTr(lang, 'Project data'),
      subtitle: docTr(lang, 'what this design was made on'),
      projectName: project.name,
      revision: 'A',
      date: date ?? DateTime.now(),
      isDemo: false,
      meta: <(String, String)>[for (final r in facts.take(4)) (r.$1, r.$2)],
      flow: <pw.Widget>[
        block(docTr(lang, 'The project'), facts),
        pw.SizedBox(height: 8),
        if (site.isNotEmpty) ...<pw.Widget>[
          block(docTr(lang, 'The site'), site),
          pw.SizedBox(height: 8),
        ],
        ReportShell.section(f, lang, docTr(lang, 'The assumptions'), <pw.Widget>[
          // A cell, not a bare Text: the shell shapes an Arabic sentence and
          // falls back to the Latin face for the runs inside it. Written as one
          // Text the assumptions printed as a jumble of letters - an Arabic
          // sentence laid in one run with a Latin letter in the middle.
          if (assumptions.isEmpty)
            ReportShell.cell(
              f,
              lang,
              docTr(lang, 'no value was assumed and no input is missing'),
              240,
            )
          else
            for (final String a in assumptions)
              ReportShell.cell(f, lang, a, 240),
        ]),
      ],
      drawing: (double h) => pw.SizedBox.shrink(),
      showDrawing: false,
      note: docTr(
        lang,
        'a value the project does not hold is printed as not entered, and no '
        'default stands in its place',
      ),
      documentTitle: docTr(lang, 'Project data'),
      sheetNumber: sheetNumber,
      sheetCount: sheetCount,
    );
  }
}
