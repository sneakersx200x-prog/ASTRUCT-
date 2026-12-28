// The slab sheet as a file, composed the way the set composes it.
//
// `ReportBuild.slabSheet` returned a whole document of one sheet and its only
// callers were tests: the app makes documents through `ReportSet`, so that
// builder was a second way to make the same sheet and nothing in lib used it.
// The sheet itself is `ReportBuild.slabSheetPage`, which the set already takes,
// and a test that wants bytes composes them here - the same three lines the set
// runs, not a second implementation of the page.
import 'dart:typed_data';

import 'package:pdf/widgets.dart' as pw;

import 'package:astruct/engine/design/slab/slab_engine.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/report/identity.dart';
import 'package:astruct/report/report_build.dart';
import 'package:astruct/report/report_fonts.dart';

Future<Uint8List> slabSheetBytes({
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
  final ReportFonts f = await ReportFonts.load();
  final pw.Document doc = pw.Document(
    compress: compress,
    title: '$member — ${project.name}',
    author: kAppName,
    creator: kAppName,
    producer: kAppName,
  );
  doc.addPage(
    ReportBuild.slabSheetPage(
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
