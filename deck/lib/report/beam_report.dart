import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'identity.dart';
import '../engine/design/beam/beam_design.dart';
import '../engine/design/beam/continuous_beam.dart';
import '../engine/input/project/project.dart';
import '../engine/input/tools/bar_schedule.dart';
import '../painters/beam_section_geometry.dart';
import '../painters/beam_section_painter.dart';
import 'bar_shape.dart';
import '../theme/tokens.dart';
import 'doc_digits.dart';
import 'doc_l10n.dart';
import 'report_fonts.dart';
import 'report_shell.dart';
import 'sheet_drawing_page.dart';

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
/// The height the section is drawn for, in points: 56 mm of paper.
const double _sectionPaperHeight = 46 / 25.4 * 72;

/// The width the section is drawn in, in paper millimetres: the section's own
/// proportions at the height above, plus the depth dimension beside it and the
/// pad on both sides. A drawing sized to a round 60 mm left the section a
/// narrow strip in the middle of a wide white box; this is the section's own
/// shape, so the pen is the drawing's and not the paper's.
double _sectionPaperWidthMm(
  BeamDesign design,
  BeamDesignInputs inputs,
  double heightMm,
) {
  final double w = inputs.widthMm <= 0 ? 1 : inputs.widthMm;
  final double d = design.depthMm <= 0 ? w : design.depthMm;
  final double sectionH = heightMm - 15 - 3;
  return sectionH * w / d + 12 + 2 * 3;
}

/// The tallest the section is drawn: past this the drawing stops being a
/// section on a sheet and starts being a poster. The numbers keep their 2.6 mm
/// at any size, because the page places them in millimetres and does not scale
/// them with the drawing.
const double _sectionMaxHeightMm = 150;

/// Why the beam has no section to draw, or null when it has one. A sheet that
/// prints "250 × 0 mm" and a blank box is a sheet that pretends to know a
/// section it was never given.
String? beamSizeRefusal(BeamDesignInputs inputs, BeamDesign design,
        [String lang = 'en']) =>
    inputs.widthMm <= 0 || design.depthMm <= 0
        ? docTr(lang, 'NO SECTION: the width or the depth is not entered, so '
            'the sheet has no section to draw. Enter the section and print '
            'again.')
        : null;

class BeamSheet {
  const BeamSheet._();

  /// The page, from the shell every sheet shares: the same margins, the same
  /// title block, the same footer, in the sheet's own language.
  /// How tall the section is drawn, in millimetres: the room the sheet gives
  /// it in points, capped, and never smaller than the old fixed size.
  static double _sectionDrawnHeightMm(double heightPt) {
    final double roomMm = heightPt / ptPerMm;
    final double want = roomMm > _sectionMaxHeightMm
        ? _sectionMaxHeightMm
        : roomMm;
    return want < _sectionPaperHeight / ptPerMm
        ? _sectionPaperHeight / ptPerMm
        : want;
  }

  /// The section, as the marks it is made of.
  static BeamSectionGeometry _sectionGeometry(
    BeamDesign design,
    BeamDesignInputs inputs,
    double heightMm,
  ) =>
      BeamSectionGeometry.build(
        paperW: _sectionPaperWidthMm(design, inputs, heightMm),
        paperH: heightMm,
        design: design,
        inputs: inputs,
        barCall: BeamSectionPainter.barCallFor(design, inputs),
        withBarCall: false,
      );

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
      subtitle: docTr(lang, 'ECP 203-2025 · reinforced concrete beam · one line'),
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
      // The section, drawn by the beam's own painter and placed as an image at
      // the page's own resolution: a stretched thumbnail is a drawing nobody can
      // measure, and a beam sheet without the steel in it is not a sheet.
      // Printed at the size it was authored at, never stretched: the section
      // is laid out for 56 mm on paper, so its numbers print at 3 mm. Handing
      // the page's whole remaining height to it would blow the drawing up and
      // take the numbers with it.
      drawing: (double height) => pw.Center(
        child: pw.Column(
        mainAxisSize: pw.MainAxisSize.min,
        children: [
          if (beamSizeRefusal(inputs, design, lang) != null)
            pw.LayoutBuilder(
              builder: (pw.Context ctx, pw.BoxConstraints? c) =>
                  ReportShell.paragraph(
                ctx,
                lang,
                beamSizeRefusal(inputs, design, lang)!,
                pw.TextStyle(
                  font: ReportShell.isArabic(lang) ? f.arabic : f.latin,
                  fontSize: 9,
                  color: PdfColors.black,
                ),
                maxWidth: c?.maxWidth ?? ReportShell.pageWidth,
              ),
            )
          else ...<pw.Widget>[
            // The drawing takes the room the sheet gives it, up to a cap. A
            // fixed 46 mm left two thirds of an A3 empty; and the numbers do
            // not grow with it, because the page places them in millimetres.
            sheetDrawing(
              marks: _sectionGeometry(
                      design, inputs, _sectionDrawnHeightMm(height))
                  .marks,
              labels: _sectionGeometry(
                      design, inputs, _sectionDrawnHeightMm(height))
                  .labels,
              fonts: f,
              widthMm: _sectionPaperWidthMm(
                  design, inputs, _sectionDrawnHeightMm(height)),
              heightMm: _sectionDrawnHeightMm(height),
            ),
            pw.SizedBox(height: 6),
            // The bar call under the section, in the sheet's own text: the same
            // line the drawing sets, from the same function, so the drawing and
            // the page cannot disagree about the steel.
            pw.Text(
              BeamSectionPainter.barCallFor(design, inputs),
              style: pw.TextStyle(
                font: f.latin,
                fontSize: 8,
                color: PdfColors.black,
              ),
            ),
          ],
        ],
        ),
      ),
      flow: <pw.Widget>[
        ReportShell.section(f, lang, 'FLEXURE', <pw.Widget>[
          ReportShell.row(
            f,
            lang,
            'Design moment  M',
            docNumber(lang, moment.toStringAsFixed(1)),
            'kN·m',
            'from the continuous-beam solve, before redistribution',
            'ARITHMETIC ONLY',
          ),
          ReportShell.steelRow(
            f,
            lang,
            'Steel required  As+',
            docNumber(lang, design.asPosMm2.toStringAsFixed(0)),
            'mm²',
            'sagging, from M',
            'DESIGN',
            shape: ScheduleShape.straight,
            diaMm: inputs.bottomBarMm,
          ),
          ReportShell.steelRow(
            f,
            lang,
            'Steel required  As-',
            docNumber(lang, design.asNegMm2.toStringAsFixed(0)),
            'mm²',
            'hogging, over the supports',
            'DESIGN',
            shape: ScheduleShape.straight,
            diaMm: inputs.topBarMm,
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
          // This row printed "Moment capacity" over `design.muKNm`, which is
          // not a capacity: it is the moment the section is designed for, after
          // redistribution. On a beam where the two differ the sheet showed a
          // capacity below its own demand, tagged PASS, because the check
          // behind the tag is against Mu lim and not against the demand. The
          // label now says what the number is.
          ReportShell.row(
            f,
            lang,
            'Design moment after redistribution  Mu',
            docNumber(lang, design.muKNm.toStringAsFixed(1)),
            'kN·m',
            (design.muKNm - moment).abs() < 0.05
                ? 'no redistribution: the moment the section is designed for, '
                    'against Mu lim '
                    '${docNumber(lang, design.muLimKNm.toStringAsFixed(1))}'
                : 'the moment the section is designed for after '
                    'redistribution, against Mu lim '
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
          // The stress and the two numbers it was read against used to share
          // one row, and the row read `0.89` beside `q cu 0.54 and q u,max
          // 3.13` tagged PASS. q cu is not a limit: it is what the concrete
          // carries alone, and 0.89 over it is why the beam has stirrups. The
          // limit is q u,max, and it is now the only number beside the tag.
          ReportShell.row(
            f,
            lang,
            'Shear stress  q',
            docNumber(lang, design.qMPa.toStringAsFixed(2)),
            'N/mm²',
            'against q u,max '
                '${docNumber(lang, design.qUmaxMPa.toStringAsFixed(2))} '
                '(Eq 4-27), the section\'s own limit',
            design.qMPa <= design.qUmaxMPa ? 'PASS' : 'FAIL',
          ),
          ReportShell.row(
            f,
            lang,
            'Concrete alone carries  q cu',
            docNumber(lang, design.qcuMPa.toStringAsFixed(2)),
            'N/mm²',
            design.qMPa <= design.qcuMPa
                ? 'the stress is inside it: the concrete carries the shear alone'
                : 'the stress is over it: the stirrups below carry the excess',
            'CODE',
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
      minDrawingHeight: beamSizeRefusal(inputs, design, lang) == null ? 150 : 0,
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
      author: kAppName,
      creator: kAppName,
      producer: kAppName,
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
