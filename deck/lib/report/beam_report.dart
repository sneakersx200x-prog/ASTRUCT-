import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../engine/design/beam/beam_design.dart';
import '../engine/design/beam/continuous_beam.dart';
import '../engine/input/project/project.dart';
import 'doc_digits.dart';
import 'doc_l10n.dart';
import 'report_fonts.dart';
import 'report_shell.dart';

/// One beam as a sheet: the loads it carries, the section that came out, the
/// steel, and the shear, every number read from the engine's own result.
///
/// The old app had this as `BeamPdfReport` and it did not come across. The deck
/// has `designBeamLine` and `ContinuousBeam.solve` and nothing that puts them on
/// paper, so a beam could be designed and not reported.
///
/// A row's source is a field, not a number typed here: `As` on the sheet is
/// `design.asPosMm2` or it is not printed. A sheet an engineer signs cannot carry
/// a number whose provenance is the report.
class BeamSheet {
  const BeamSheet._();

  /// The page, from the shell every sheet shares: the same margins, the same
  /// title block, the same footer, in the sheet's own language.
  static pw.Page page({
    required ReportFonts f,
    required String lang,
    required Project project,
    required BeamDesign design,
    required ContinuousBeamResult result,
    required BeamDesignInputs inputs,
    String member = 'Beam',
    String revision = 'A',
    DateTime? date,
    bool isDemo = false,
    int sheetNumber = 1,
    int sheetCount = 1,
  }) {
    final double spanM = result.spans.isEmpty ? 0 : result.spans.first.lengthM;
    final double moment = result.designMoment;
    final double shear = result.designShearAtFace(inputs.columnWidthM);
    return ReportShell.page(
      f: f,
      lang: lang,
      member: docTr(lang, member),
      subtitle: 'ECP 203-2025 · reinforced concrete beam · one line',
      projectName: project.name,
      revision: revision,
      date: date ?? DateTime.now(),
      isDemo: isDemo,
      meta: <(String, String)>[
        ('Section', '${inputs.widthMm.round()} × ${design.depthMm.round()} mm'),
        ('f_cu', '${docNumber(lang, inputs.fcu.toStringAsFixed(0))} N/mm²'),
        ('f_y', '${docNumber(lang, inputs.fy.toStringAsFixed(0))} N/mm²'),
        ('Cover', '${docNumber(lang, inputs.coverMm.toStringAsFixed(0))} mm'),
        ('Span', '${docNumber(lang, spanM.toStringAsFixed(2))} m'),
      ],
      // The beam's section is drawn by the section painter, which belongs to
      // the screens' side of the deck; this sheet carries the numbers and the
      // prose, and the drawing is handed in when it exists. A blank box is
      // better than a drawing the report invented.
      drawing: (double height) => pw.SizedBox(height: height),
      flow: <pw.Widget>[
        ReportShell.section(f, lang, 'FLEXURE', <pw.Widget>[
          ReportShell.row(
            f,
            lang,
            'Design moment  M',
            docNumber(lang, moment.toStringAsFixed(1)),
            'kN·m',
            'the span\'s own moment',
            'ARITHMETIC ONLY',
          ),
          ReportShell.row(
            f,
            lang,
            'Steel required  As+',
            docNumber(lang, design.asPosMm2.toStringAsFixed(0)),
            'mm²',
            'sagging, from M',
            'DESIGN',
          ),
          ReportShell.row(
            f,
            lang,
            'Steel required  As-',
            docNumber(lang, design.asNegMm2.toStringAsFixed(0)),
            'mm²',
            'hogging, over the supports',
            'DESIGN',
          ),
          ReportShell.row(
            f,
            lang,
            'Minimum steel  As min',
            docNumber(lang, design.asMinMm2.toStringAsFixed(0)),
            'mm²',
            'ECP 203-2025, the smaller of the two rules',
            'CODE',
          ),
          ReportShell.row(
            f,
            lang,
            'Moment capacity  Mu',
            docNumber(lang, design.muKNm.toStringAsFixed(1)),
            'kN·m',
            'the section as detailed, against Mu lim '
                '${docNumber(lang, design.muLimKNm.toStringAsFixed(1))}',
            design.flexureOk ? 'PASS' : 'FAIL',
          ),
        ]),
        pw.SizedBox(height: 8),
        ReportShell.section(f, lang, 'SHEAR', <pw.Widget>[
          ReportShell.row(
            f,
            lang,
            'Design shear  Q',
            docNumber(lang, shear.toStringAsFixed(1)),
            'kN',
            'at the face of the support',
            'ARITHMETIC ONLY',
          ),
          ReportShell.row(
            f,
            lang,
            'Concrete stress  q',
            docNumber(lang, design.qMPa.toStringAsFixed(2)),
            'N/mm²',
            'against q cu ${docNumber(lang, design.qcuMPa.toStringAsFixed(2))} '
                'and q u,max ${docNumber(lang, design.qUmaxMPa.toStringAsFixed(2))}',
            design.qMPa <= design.qUmaxMPa ? 'PASS' : 'FAIL',
          ),
          ReportShell.row(
            f,
            lang,
            'Stirrups',
            'Ø${docNumber(lang, inputs.stirrupMm.toStringAsFixed(0))} @ '
                '${docNumber(lang, design.stirrupSpacingMm.toStringAsFixed(0))}',
            'mm',
            'spacing required, against a maximum of '
                '${docNumber(lang, design.stirrupMaxSpacingMm.toStringAsFixed(0))} mm',
            'DESIGN',
          ),
        ]),
      ],
      note: docTr(
        lang,
        'Every number on this sheet is a field of the beam design: the moment '
        'from the continuous-beam solve, the steel from the section design, the '
        'shear at the support face. Nothing here is typed in by the report.',
      ),
      documentTitle: docTr(lang, member),
      // The sheet has no drawing of its own yet, so its drawing floor is the
      // smallest a sheet carries rather than the 150 pt a drawn view needs: a
      // floor the drawing does not use is a band of empty paper on every beam.
      minDrawingHeight: 0,
      sheetNumber: sheetNumber,
      sheetCount: sheetCount,
    );
  }

  /// The sheet as bytes, for a caller that wants one member on its own rather
  /// than the whole set.
  static Future<Uint8List> pdf({
    required String lang,
    required Project project,
    required BeamDesign design,
    required ContinuousBeamResult result,
    required BeamDesignInputs inputs,
    String member = 'Beam',
    String revision = 'A',
    DateTime? date,
    bool isDemo = false,
  }) async {
    final ReportFonts f = await ReportFonts.load();
    final pw.Document doc = pw.Document(
      title: '$member — ${project.name}',
      author: 'ASTRUCT',
      creator: 'ASTRUCT',
      producer: 'ASTRUCT',
    );
    doc.addPage(page(
      f: f,
      lang: lang,
      project: project,
      design: design,
      result: result,
      inputs: inputs,
      member: member,
      revision: revision,
      date: date,
      isDemo: isDemo,
    ));
    return doc.save();
  }
}
